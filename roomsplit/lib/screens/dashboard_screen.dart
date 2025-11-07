import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import '../models/monthly_graph.dart';
import '../models/expense.dart';
import 'AllExpensesScreen.dart';

enum TimeFilter { last7Days, last28Days, currentMonth, all }

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  TimeFilter selectedFilter = TimeFilter.currentMonth;
  Map<String, String> _userNames = {};
  bool _namesLoaded = false;

  Future<void> _loadUserNames(List<String> emails) async {
    final snapshot =
        await FirebaseFirestore.instance
            .collection('users')
            .where('email', whereIn: emails)
            .get();

    for (var doc in snapshot.docs) {
      _userNames[doc['email']] =
          doc['name']; // assumes user doc has a "name" field
    }
  }

  void logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    Navigator.pushReplacementNamed(context, '/');
  }

  Future<String?> getHouseholdIdForUser() async {
    final userEmail = FirebaseAuth.instance.currentUser!.email;
    final query =
        await FirebaseFirestore.instance
            .collection('households')
            .where('members', arrayContains: userEmail)
            .limit(1)
            .get();

    if (query.docs.isNotEmpty) return query.docs.first.id;
    return null;
  }

  Future<List<double>> _getLast4MonthsTotals(String householdId) async {
    final now = DateTime.now();
    List<double> monthlySums = [];

    for (int i = 3; i >= 0; i--) {
      final targetDate = DateTime(now.year, now.month - i, 1);
      final expenses = await Expense.getExpensesForMonth(
        householdId: householdId,
        year: targetDate.year,
        month: targetDate.month,
      );
      final total = expenses.fold<double>(0.0, (sum, e) => sum + e.amount);
      monthlySums.add(total);
    }

    return monthlySums;
  }

  List<Expense> filterExpenses(List<Expense> all, TimeFilter filter) {
    if (filter == TimeFilter.all) return all;

    final now = DateTime.now();
    final start = switch (filter) {
      TimeFilter.last7Days => now.subtract(const Duration(days: 7)),
      TimeFilter.last28Days => now.subtract(const Duration(days: 28)),
      TimeFilter.currentMonth => DateTime(now.year, now.month, 1),
      _ => now,
    };
    return all.where((e) => e.timestamp.isAfter(start)).toList();
  }

  int _selectedTabIndex = 0;

  final List<Widget> _mainViews = [];

  @override
  Widget build(BuildContext context) {
    final userEmail = FirebaseAuth.instance.currentUser!.email;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "RoomSplit Dashboard",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.indigo,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => logout(context),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTabIndex,
        selectedItemColor: Colors.indigo,
        unselectedItemColor: Colors.grey,
        onTap: (index) {
          if (index == 1) {
            Navigator.pushNamed(context, '/add-expense');
            return;
          }
          if (index == 2) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AllExpensesScreen()),
            );
            return;
          }
          setState(() {
            _selectedTabIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Übersicht'),
          BottomNavigationBarItem(icon: Icon(Icons.add), label: 'Ausgabe'),
          BottomNavigationBarItem(icon: Icon(Icons.list), label: 'Alle'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.indigo,
        onPressed: () {
          showModalBottomSheet(
            context: context,
            builder: (_) => _buildMoreOptions(context),
          );
        },
        child: const Icon(Icons.menu),
      ),
      body: FutureBuilder<String?>(
        future: getHouseholdIdForUser(),
        builder: (context, householdSnapshot) {
          if (!householdSnapshot.hasData)
            return const Center(child: CircularProgressIndicator());
          final householdId = householdSnapshot.data!;
          final expensesStream =
              FirebaseFirestore.instance
                  .collection('expenses')
                  .where('householdId', isEqualTo: householdId)
                  .orderBy('timestamp', descending: true)
                  .snapshots();

          return FutureBuilder<List<double>>(
            future: _getLast4MonthsTotals(householdId),
            builder: (context, totalsSnapshot) {
              if (!totalsSnapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              final monthlyValues = totalsSnapshot.data!;
              final currentMonthTotal = monthlyValues[3];
              final lastMonthTotal = monthlyValues[2];

              return StreamBuilder(
                stream: expensesStream,
                builder: (context, expenseSnapshot) {
                  if (!expenseSnapshot.hasData)
                    return const Center(child: CircularProgressIndicator());
                  final expenses =
                      expenseSnapshot.data!.docs
                          .map((doc) => Expense.fromFirestore(doc))
                          .toList();

                  // Load names once after data arrives
                  if (!_namesLoaded) {
                    final Set<String> allEmails = {
                      for (var e in expenses) e.payer,
                      // for (var e in expenses) ...e.debts.keys,
                    };

                    _loadUserNames(allEmails.toList()).then((_) {
                      setState(() {
                        _namesLoaded = true;
                      });
                    });
                  }

                  final filteredExpenses = filterExpenses(
                    expenses,
                    selectedFilter,
                  );

                  double youOwe = 0;
                  double owedToYou = 0;

                  for (var expense in filteredExpenses) {
                    youOwe +=
                        !expense.isPaid(userEmail!)
                            ? expense.debtForUser(userEmail!)
                            : 0;
                    owedToYou +=
                        !expense.isFullyPaid()
                            ? expense.creditForUser(userEmail!)
                            : 0;
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Monatsübersicht',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        MonthlyOverviewChart(monthlyValues: monthlyValues),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _buildInfoCard(
                              "Dieser Monat",
                              currentMonthTotal,
                              Colors.indigo,
                            ),
                            const SizedBox(width: 8),
                            _buildInfoCard(
                              "Letzter Monat",
                              lastMonthTotal,
                              Colors.orange,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Text(
                              "Zeitraum:",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 8),
                            DropdownButton<TimeFilter>(
                              value: selectedFilter,
                              onChanged: (newFilter) {
                                if (newFilter != null) {
                                  setState(() => selectedFilter = newFilter);
                                }
                              },
                              items: const [
                                DropdownMenuItem(
                                  value: TimeFilter.currentMonth,
                                  child: Text("Dieser Monat"),
                                ),
                                DropdownMenuItem(
                                  value: TimeFilter.last7Days,
                                  child: Text("Letzte 7 Tage"),
                                ),
                                DropdownMenuItem(
                                  value: TimeFilter.last28Days,
                                  child: Text("Letzte 28 Tage"),
                                ),
                                DropdownMenuItem(
                                  value: TimeFilter.all,
                                  child: Text("Alle"),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Card(
                          color: Colors.indigo[50],
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            leading: const Icon(
                              Icons.account_balance_wallet,
                              color: Colors.indigo,
                            ),
                            title: const Text(
                              "Deine Bilanz",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Du schuldest: -${youOwe.toStringAsFixed(2)} €",
                                  style: const TextStyle(color: Colors.red),
                                ),
                                Text(
                                  "Dir wird geschuldet: +${owedToYou.toStringAsFixed(2)} €",
                                  style: const TextStyle(color: Colors.green),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (filteredExpenses.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(8),
                            child: Text(
                              "Keine Ausgaben im gewählten Zeitraum.",
                            ),
                          )
                        else
                          ...filteredExpenses.map((expense) {
                            final formattedDate = DateFormat(
                              'dd.MM.yyyy',
                            ).format(expense.timestamp);
                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              child: ListTile(
                                leading: const Icon(
                                  Icons.receipt_long,
                                  color: Colors.indigo,
                                ),
                                title: Text(
                                  expense.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  "Bezahlt von ${_userNames[expense.payer] ?? expense.payer} am $formattedDate",
                                ),
                                trailing: Text(
                                  "${expense.amount.toStringAsFixed(2)} €",
                                ),
                              ),
                            );
                          }).toList(),
                      ],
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

  Widget _buildInfoCard(String title, double amount, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          border: Border.all(color: color.withOpacity(0.5)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              "€${amount.toStringAsFixed(2)}",
              style: TextStyle(
                fontSize: 16,
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoreOptions(BuildContext context) {
    return Wrap(
      children: [
        _buildSheetItem(Icons.bar_chart, "Statistiken", '/statistics'),
        _buildSheetItem(Icons.person, "Profil", '/profile'),
        _buildSheetItem(Icons.checklist, "To-dos", '/todo'),
        _buildSheetItem(Icons.group, "Mitglieder", '/manage-household'),
        _buildSheetItem(Icons.info, "Details", '/debt-details'),
        _buildSheetItem(Icons.chat, "Gruppenchat", '/chat'),
      ],
    );
  }

  Widget _buildSheetItem(IconData icon, String label, String route) {
    return ListTile(
      leading: Icon(icon, color: Colors.indigo),
      title: Text(label),
      onTap: () async {
        final householdId = await getHouseholdIdForUser();
        if ([
          '/todo',
          '/chat',
          '/manage-household',
          '/debt-details',
        ].contains(route)) {
          if (householdId != null) {
            Navigator.pop(context);
            Navigator.pushNamed(context, route, arguments: householdId);
          }
        } else {
          Navigator.pop(context);
          Navigator.pushNamed(context, route);
        }
      },
    );
  }
}
