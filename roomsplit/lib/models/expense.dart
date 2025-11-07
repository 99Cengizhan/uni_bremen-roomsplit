import 'package:cloud_firestore/cloud_firestore.dart';

class Expense {
  final String id;
  final String title;
  final String payer;
  final List<String> splitWith;
  final double amount;
  final DateTime timestamp;
  final Map<String, bool> paidStatus;

  Expense({
    required this.id,
    required this.title,
    required this.payer,
    required this.splitWith,
    required this.amount,
    required this.timestamp,
    required this.paidStatus,
  });

  factory Expense.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    return Expense(
      id: doc.id,
      title: data['title'] ?? '',
      payer: data['payer'],
      splitWith: List<String>.from(data['splitWith']),
      amount: (data['amount'] as num).toDouble(),
      timestamp: (data['timestamp'] as Timestamp).toDate(),
      paidStatus: _parsePaidStatus(data),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'payer': payer,
      'splitWith': splitWith,
      'amount': amount,
      'timestamp': Timestamp.fromDate(timestamp),
      'paidStatus': paidStatus,
    };
  }

  bool involvesUser(String userEmail) {
    return payer == userEmail || splitWith.contains(userEmail);
  }

  double debtForUser(String userEmail) {
    if (payer == userEmail) return 0;
    if (!splitWith.contains(userEmail)) return 0;

    return amount / splitWith.length;
  }

  double creditForUser(String userEmail) {
    if (payer != userEmail) return 0;

    double owed = 0;
    for (final member in splitWith) {
      if (member != userEmail) {
        owed += amount / splitWith.length;
      }
    }
    return owed;
  }

  static Future<List<Expense>> getExpensesForMonth({
    required String householdId,
    required int year,
    required int month,
  }) async {
    final start = DateTime(year, month, 1);
    final end = DateTime(year, month + 1, 1);

    final querySnapshot =
        await FirebaseFirestore.instance
            .collection('expenses')
            .where('householdId', isEqualTo: householdId)
            .where(
              'timestamp',
              isGreaterThanOrEqualTo: Timestamp.fromDate(start),
            )
            .where('timestamp', isLessThan: Timestamp.fromDate(end))
            .orderBy('timestamp', descending: true)
            .get();

    return querySnapshot.docs
        .map((doc) => Expense.fromFirestore(doc))
        .where((expense) => !expense.isFullyPaid())
        .toList();
  }

  bool isPaid(String userEmail) {
    return paidStatus[userEmail] == true;
  }

  bool isFullyPaid() {
    for (final user in splitWith) {
      if (paidStatus[user] != true) {
        return false;
      }
    }
    return true;
  }

  static Map<String, bool> _parsePaidStatus(Map<String, dynamic> data) {
    final splitWith = List<String>.from(data['splitWith'] ?? []);
    final rawStatus = data['paidStatus'];

    if (rawStatus is Map<String, dynamic>) {
      final parsed = <String, bool>{};
      for (final user in splitWith) {
        parsed[user] = rawStatus[user] == true;
      }
      return parsed;
    }

    return {for (var user in splitWith) user: false};
  }
}
