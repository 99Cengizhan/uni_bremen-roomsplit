import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart'; // For date formatting
import 'expense_details_screen.dart';

class AllExpensesScreen extends StatefulWidget {
  const AllExpensesScreen({super.key});

  @override
  State<AllExpensesScreen> createState() => _AllExpensesScreenState();
}

class _AllExpensesScreenState extends State<AllExpensesScreen> {
  String sortBy = 'timestamp'; // default sort field

  Future<String?> getHouseholdIdForUser() async {
    final userEmail = FirebaseAuth.instance.currentUser!.email;
    final query =
        await FirebaseFirestore.instance
            .collection('households')
            .where('members', arrayContains: userEmail)
            .limit(1)
            .get();
    if (query.docs.isNotEmpty) {
      return query.docs.first.id;
    }
    return null;
  }

  String formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    return DateFormat('dd.MM.yyyy').format(date);
  }

  IconData getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'essen':
        return Icons.restaurant;
      case 'reise':
        return Icons.flight;
      case 'einkauf':
        return Icons.shopping_cart;
      case 'wohnen':
        return Icons.home;
      default:
        return Icons.category;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("💸 Alle Ausgaben"),
        backgroundColor: Colors.green,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() => sortBy = value);
            },
            icon: const Icon(Icons.sort),
            itemBuilder:
                (context) => [
                  const PopupMenuItem(
                    value: 'timestamp',
                    child: Text('📅 Nach Datum'),
                  ),
                  const PopupMenuItem(
                    value: 'amount',
                    child: Text('💰 Nach Betrag'),
                  ),
                  const PopupMenuItem(
                    value: 'category',
                    child: Text('🏷️ Nach Kategorie'),
                  ),
                ],
          ),
        ],
      ),
      body: FutureBuilder<String?>(
        future: getHouseholdIdForUser(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final householdId = snapshot.data!;

          return StreamBuilder<QuerySnapshot>(
            stream:
                FirebaseFirestore.instance
                    .collection('expenses')
                    .where('householdId', isEqualTo: householdId)
                    .orderBy(
                      sortBy,
                      descending: sortBy == 'timestamp' || sortBy == 'amount',
                    )
                    .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text("Fehler: ${snapshot.error}"));
              }

              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final expenses = snapshot.data!.docs;

              if (expenses.isEmpty) {
                return const Center(child: Text("Keine Ausgaben gefunden."));
              }

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: expenses.length,
                itemBuilder: (context, index) {
                  final data = expenses[index].data() as Map<String, dynamic>;
                  final docId = expenses[index].id;

                  final String title = data['title'] ?? 'Unbenannt';
                  final double amount = data['amount']?.toDouble() ?? 0.0;
                  final String category = data['category'] ?? 'Andere';
                  final Timestamp? timestamp = data['timestamp'] as Timestamp?;

                  return Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: CircleAvatar(
                        backgroundColor: Colors.green.shade100,
                        child: Icon(
                          getCategoryIcon(category),
                          color: Colors.green.shade700,
                        ),
                      ),
                      title: Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text("Kategorie: $category"),
                          if (timestamp != null)
                            Text("Datum: ${formatDate(timestamp)}"),
                        ],
                      ),
                      trailing: Text(
                        "€${amount.toStringAsFixed(2)}",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                          fontSize: 16,
                        ),
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => ExpenseDetailsScreen(expenseId: docId),
                          ),
                        );
                      },
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
