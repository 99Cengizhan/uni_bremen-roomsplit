import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DebtDetailsScreen extends StatefulWidget {
  final String householdId;
  const DebtDetailsScreen({super.key, required this.householdId});

  @override
  State<DebtDetailsScreen> createState() => _DebtDetailsScreenState();
}

class _DebtDetailsScreenState extends State<DebtDetailsScreen> {
  Map<String, String> userNameMap = {};
  bool isLoadingUserNames = true;

  @override
  void initState() {
    super.initState();
    fetchUserNames();
  }

  Future<void> fetchUserNames() async {
    try {
      final usersSnapshot =
          await FirebaseFirestore.instance.collection('users').get();

      final nameMap = <String, String>{};
      for (final doc in usersSnapshot.docs) {
        final data = doc.data();
        final email = data['email'];
        final name = data['name'];
        if (email != null) {
          nameMap[email] = name ?? email;
        }
      }

      setState(() {
        userNameMap = nameMap;
        isLoadingUserNames = false;
      });
    } catch (e) {
      print('Fehler beim Laden der Benutzernamen: $e');
      setState(() {
        isLoadingUserNames = false;
      });
    }
  }

  Future<void> updatePaidStatus(
    String expenseId,
    String email,
    bool paid,
  ) async {
    await FirebaseFirestore.instance
        .collection('expenses')
        .doc(expenseId)
        .update({
          FieldPath(['paidStatus', email]): paid,
        });
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final currentUser = user?.email;

    if (currentUser == null) {
      return const Center(child: Text("Fehler: Kein eingeloggter Benutzer."));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Schulden-Details"),
        backgroundColor: Colors.indigo,
      ),
      body: StreamBuilder(
        stream:
            FirebaseFirestore.instance
                .collection('expenses')
                .where('householdId', isEqualTo: widget.householdId)
                .orderBy('timestamp', descending: true)
                .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("Noch keine Ausgaben."));
          }

          final expenses = snapshot.data!.docs;
          final List<Map<String, dynamic>> relevantExpenses = [];

          for (var doc in expenses) {
            final data = doc.data();
            final payer = data['payer'];
            final splitWith = List<String>.from(data['splitWith']);
            final amount = data['amount'] as num;
            final title = data['title'] ?? '';
            final timestamp = (data['timestamp'] as Timestamp).toDate();
            final paidStatus = Map<String, dynamic>.from(
              data['paidStatus'] ?? {},
            );

            final splitAmount = amount / splitWith.length;

            if (payer == currentUser || splitWith.contains(currentUser)) {
              relevantExpenses.add({
                'title': title,
                'amount': amount,
                'payer': payer,
                'splitWith': splitWith,
                'splitAmount': splitAmount,
                'timestamp': timestamp,
                'paidStatus': paidStatus,
                'docId': doc.id,
              });
            }
          }

          if (relevantExpenses.isEmpty) {
            return const Center(
              child: Text("Keine relevanten Schulden für dich."),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: relevantExpenses.length,
            itemBuilder: (context, index) {
              final expense = relevantExpenses[index];
              final docId = expense['docId'];
              final payer = expense['payer'];
              final title = expense['title'];
              final amount = expense['amount'];
              final splitWith = expense['splitWith'] as List<String>;
              final splitAmount = expense['splitAmount'] as num;
              final timestamp = expense['timestamp'] as DateTime;
              final paidStatus = Map<String, dynamic>.from(
                expense['paidStatus'] ?? {},
              );

              final isPayer = payer == currentUser;
              final dateFormatted = DateFormat('dd.MM.yyyy').format(timestamp);
              final isPaid = paidStatus[currentUser] ?? false;

              return Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 3,
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  childrenPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Row(
                    children: [
                      Icon(
                        isPayer
                            ? Icons.arrow_circle_up
                            : Icons.arrow_circle_down,
                        color: isPayer ? Colors.green : Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    dateFormatted,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  trailing: Text(
                    isPayer
                        ? "+${(splitAmount * (splitWith.length - 1)).toStringAsFixed(2)} €"
                        : "-${splitAmount.toStringAsFixed(2)} €",
                    style: TextStyle(
                      color: isPayer ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text("Gesamtbetrag"),
                      trailing: Text("${amount.toStringAsFixed(2)} €"),
                    ),
                    const Divider(),
                    if (isPayer)
                      ...splitWith
                          .where((m) => m != payer)
                          .map(
                            (member) => ListTile(
                              leading: const Icon(Icons.person_outline),
                              title: Text(userNameMap[member] ?? member),
                              subtitle: Text(
                                (paidStatus[member] ?? false)
                                    ? "Bezahlt"
                                    : "Schuldet dir",
                              ),
                              trailing: Text(
                                "+${splitAmount.toStringAsFixed(2)} €",
                                style: TextStyle(
                                  color:
                                      (paidStatus[member] ?? false)
                                          ? Colors.grey
                                          : Colors.green,
                                ),
                              ),
                            ),
                          )
                    else
                      CheckboxListTile(
                        value: isPaid,
                        onChanged: (val) async {
                          if (val != null) {
                            await updatePaidStatus(docId, currentUser, val);
                            setState(() {}); // UI neu laden
                          }
                        },
                        title: Text(userNameMap[payer] ?? payer),
                        subtitle: Text(isPaid ? "✅ Bezahlt" : "❌ Offen"),
                        secondary: const Icon(Icons.person),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
