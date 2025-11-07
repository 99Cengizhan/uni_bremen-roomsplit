import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  double total = 0;
  Map<String, double> userTotals = {};
  Map<String, String> emailToName = {};
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadStatistics();
  }

  Future<void> loadStatistics() async {
    final userEmail = FirebaseAuth.instance.currentUser!.email;

    // 1️⃣ Haushalt finden
    final query =
        await FirebaseFirestore.instance
            .collection('households')
            .where('members', arrayContains: userEmail)
            .limit(1)
            .get();

    if (query.docs.isEmpty) {
      setState(() => isLoading = false);
      return;
    }

    final householdDoc = query.docs.first;
    final householdId = householdDoc.id;
    final members = List<String>.from(householdDoc['members'] ?? []);

    // 2️⃣ Namen aller Mitglieder laden
    final nameMap = <String, String>{};
    for (final email in members.toSet()) {
      final userQuery =
          await FirebaseFirestore.instance
              .collection('users')
              .where('email', isEqualTo: email)
              .limit(1)
              .get();

      if (userQuery.docs.isNotEmpty) {
        nameMap[email] = userQuery.docs.first['name'] ?? email;
      } else {
        nameMap[email] = email;
      }
    }

    // 3️⃣ Alle Ausgaben laden
    final expensesQuery =
        await FirebaseFirestore.instance
            .collection('expenses')
            .where('householdId', isEqualTo: householdId)
            .get();

    double sum = 0;
    final Map<String, double> userSums = {};

    for (var doc in expensesQuery.docs) {
      final data = doc.data();
      final amount = (data['amount'] ?? 0).toDouble();
      final payer = data['payer'] ?? 'Unbekannt';

      sum += amount;
      userSums[payer] = (userSums[payer] ?? 0) + amount;
    }

    setState(() {
      total = sum;
      userTotals = userSums;
      emailToName = nameMap;
      isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("📊 Monatsübersicht"),
        backgroundColor: Colors.green.shade700,
      ),
      body:
          isLoading
              ? const Center(child: CircularProgressIndicator())
              : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.savings,
                            size: 28,
                            color: Colors.green,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              "Gesamtausgaben:",
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Text(
                            "€${total.toStringAsFixed(2)}",
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      "💡 Ausgaben pro Mitglied",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...userTotals.entries.map((entry) {
                      final email = entry.key;
                      final name = emailToName[email] ?? email;
                      final amount = entry.value;

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: Colors.green,
                            child: Icon(Icons.person, color: Colors.white),
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(email),
                          trailing: Text(
                            "€${amount.toStringAsFixed(2)}",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
    );
  }
}
