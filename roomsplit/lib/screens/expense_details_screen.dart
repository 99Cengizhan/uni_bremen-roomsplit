import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'edit_expense_screen.dart';

class ExpenseDetailsScreen extends StatefulWidget {
  final String expenseId;

  const ExpenseDetailsScreen({super.key, required this.expenseId});

  @override
  State<ExpenseDetailsScreen> createState() => _ExpenseDetailsScreenState();
}

class _ExpenseDetailsScreenState extends State<ExpenseDetailsScreen> {
  Map<String, String> emailToName = {};

  String formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    return DateFormat('dd.MM.yyyy').format(date);
  }

  Future<void> loadUserNames(List<String> emails) async {
    final fetchedNames = <String, String>{};

    for (final email in emails.toSet()) {
      final query =
          await FirebaseFirestore.instance
              .collection('users')
              .where('email', isEqualTo: email)
              .limit(1)
              .get();

      if (query.docs.isNotEmpty) {
        fetchedNames[email] = query.docs.first['name'] ?? email;
      } else {
        fetchedNames[email] = email;
      }
    }

    setState(() {
      emailToName = fetchedNames;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUserEmail = FirebaseAuth.instance.currentUser?.email;

    return Scaffold(
      appBar: AppBar(
        title: const Text("🧾 Ausgabendetails"),
        backgroundColor: Colors.green,
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future:
            FirebaseFirestore.instance
                .collection('expenses')
                .doc(widget.expenseId)
                .get(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data == null) {
            return const Center(child: Text("Keine Daten gefunden."));
          }

          final payer = data['payer'];
          final splitWith = List<String>.from(data['splitWith'] ?? []);

          final allEmails = [payer.toString(), ...splitWith.cast<String>()];

          if (emailToName.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              loadUserNames(allEmails);
            });
          }

          final isPayer = payer == currentUserEmail;
          final payerName = emailToName[payer] ?? payer;
          final splitWithNames = splitWith
              .map((e) => emailToName[e] ?? e)
              .join(', ');

          final base64Img = data['imageUrl'];
          Widget? imageWidget;

          if (base64Img != null && base64Img.isNotEmpty) {
            try {
              final bytes = base64Decode(base64Img);
              imageWidget = ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(bytes, height: 200, fit: BoxFit.cover),
              );
            } catch (_) {
              imageWidget = const Text("Bild konnte nicht geladen werden.");
            }
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (imageWidget != null) ...[
                  imageWidget,
                  const SizedBox(height: 16),
                ],

                Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['title'] ?? 'Unbenannt',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),

                        Row(
                          children: [
                            const Icon(Icons.euro, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              "€${data['amount'].toStringAsFixed(2)}",
                              style: const TextStyle(fontSize: 16),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        Row(
                          children: [
                            const Icon(Icons.category, size: 20),
                            const SizedBox(width: 8),
                            Text(data['category'] ?? 'Keine Kategorie'),
                          ],
                        ),
                        if (data['customCategory'] != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.label, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                "Benutzerdefiniert: ${data['customCategory']}",
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),

                        Row(
                          children: [
                            const Icon(Icons.person, size: 20),
                            const SizedBox(width: 8),
                            Text("Bezahlt von: $payerName"),
                          ],
                        ),
                        const SizedBox(height: 8),

                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.group, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text("Geteilt mit: $splitWithNames"),
                            ),
                          ],
                        ),
                        if (data['timestamp'] != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 20),
                              const SizedBox(width: 8),
                              Text("Datum: ${formatDate(data['timestamp'])}"),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                if (isPayer) ...[
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.edit),
                    label: const Text("Bearbeiten"),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size.fromHeight(45),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => EditExpenseScreen(
                                expenseId: widget.expenseId,
                              ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.delete),
                    label: const Text("Löschen"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(45),
                    ),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder:
                            (_) => AlertDialog(
                              title: const Text("Löschen bestätigen"),
                              content: const Text(
                                "Willst du diese Ausgabe wirklich löschen?",
                              ),
                              actions: [
                                TextButton(
                                  onPressed:
                                      () => Navigator.pop(context, false),
                                  child: const Text("Abbrechen"),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text("Löschen"),
                                ),
                              ],
                            ),
                      );

                      if (confirm == true) {
                        await FirebaseFirestore.instance
                            .collection('expenses')
                            .doc(widget.expenseId)
                            .delete();
                        Navigator.pop(context);
                      }
                    },
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
