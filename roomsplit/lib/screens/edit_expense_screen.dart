import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EditExpenseScreen extends StatefulWidget {
  final String expenseId;

  const EditExpenseScreen({super.key, required this.expenseId});

  @override
  State<EditExpenseScreen> createState() => _EditExpenseScreenState();
}

class _EditExpenseScreenState extends State<EditExpenseScreen> {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  final TextEditingController customCategoryController =
      TextEditingController();

  List<String> members = [];
  List<String> categories = [];
  List<String> selectedMembers = [];

  String? selectedCategory;
  String? payer;
  bool isLoading = true;

  Map<String, String> emailToName = {};

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    final expenseDoc =
        await FirebaseFirestore.instance
            .collection('expenses')
            .doc(widget.expenseId)
            .get();
    final expenseData = expenseDoc.data();
    if (expenseData == null) return;

    final householdDoc =
        await FirebaseFirestore.instance
            .collection('households')
            .doc(expenseData['householdId'])
            .get();
    final householdData = householdDoc.data();

    final memberEmails = List<String>.from(householdData?['members'] ?? []);

    // Load user names
    final fetchedNames = <String, String>{};
    for (final email in memberEmails) {
      final userSnap =
          await FirebaseFirestore.instance
              .collection('users')
              .where('email', isEqualTo: email)
              .limit(1)
              .get();
      if (userSnap.docs.isNotEmpty) {
        fetchedNames[email] = userSnap.docs.first['name'] ?? email;
      } else {
        fetchedNames[email] = email;
      }
    }

    setState(() {
      titleController.text = expenseData['title'];
      amountController.text = expenseData['amount'].toString();
      selectedCategory = expenseData['category'];
      payer = expenseData['payer'];
      selectedMembers = List<String>.from(expenseData['splitWith']);
      members = memberEmails;
      categories = List<String>.from(householdData?['categories'] ?? []);
      emailToName = fetchedNames;
      isLoading = false;
    });
  }

  Future<void> saveChanges() async {
    final title = titleController.text.trim();
    final amount = double.tryParse(amountController.text.trim());

    if (title.isEmpty ||
        amount == null ||
        payer == null ||
        selectedCategory == null ||
        selectedMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Bitte alle Felder ausfüllen")),
      );
      return;
    }

    await FirebaseFirestore.instance
        .collection('expenses')
        .doc(widget.expenseId)
        .update({
          'title': title,
          'amount': amount,
          'payer': payer,
          'category': selectedCategory,
          'splitWith': selectedMembers,
          'customCategory':
              customCategoryController.text.trim().isNotEmpty
                  ? customCategoryController.text.trim()
                  : null,
        });

    Navigator.pop(context);
  }

  void _showCustomCategoryDialog() {
    showDialog(
      context: context,
      builder:
          (_) => AlertDialog(
            title: const Text("Eigene Kategorie hinzufügen"),
            content: TextField(
              controller: customCategoryController,
              decoration: const InputDecoration(labelText: "Kategorie"),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  final newCat = customCategoryController.text.trim();
                  if (newCat.isNotEmpty && !categories.contains(newCat)) {
                    setState(() {
                      categories.add(newCat);
                      selectedCategory = newCat;
                    });
                  }
                  customCategoryController.clear();
                  Navigator.of(context).pop();
                },
                child: const Text("Hinzufügen"),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text("Abbrechen"),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("✏️ Ausgabe bearbeiten"),
        backgroundColor: Colors.green,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle("Titel & Betrag"),
              _spacer(),
              _buildTextField(titleController, "Titel"),
              _spacer(),
              _buildTextField(
                amountController,
                "Betrag (€)",
                keyboardType: TextInputType.number,
              ),
              _spacer(big: true),
              _buildSectionTitle("Kategorie"),
              _spacer(),
              _buildCategoryDropdown(),
              _spacer(big: true),
              _buildSectionTitle("Zahlende Person"),
              _spacer(),
              _buildDropdown(payer, "Wer hat bezahlt?", members, (val) {
                setState(() => payer = val);
              }),

              _spacer(big: true),
              _buildSectionTitle("Wer soll mitzahlen?"),
              _spacer(),
              ...members.map(
                (m) => CheckboxListTile(
                  value: selectedMembers.contains(m),
                  onChanged: (val) {
                    setState(() {
                      val! ? selectedMembers.add(m) : selectedMembers.remove(m);
                    });
                  },
                  title: Text(emailToName[m] ?? m),
                ),
              ),
              _spacer(big: true),
              ElevatedButton.icon(
                onPressed: saveChanges,
                icon: const Icon(Icons.save),
                label: const Text("Änderungen speichern"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildDropdown(
    String? value,
    String hint,
    List<String> items,
    void Function(String?) onChanged,
  ) {
    return DropdownButtonFormField<String>(
      value: value,
      hint: Text(hint),
      items:
          items.map((email) {
            final displayName = emailToName[email] ?? email;
            return DropdownMenuItem(value: email, child: Text(displayName));
          }).toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return DropdownButtonFormField<String>(
      value: selectedCategory,
      hint: const Text("Kategorie wählen"),
      items: [
        ...categories.map((c) => DropdownMenuItem(value: c, child: Text(c))),
        const DropdownMenuItem(
          value: 'custom',
          child: Text("➕ Eigene Kategorie hinzufügen"),
        ),
      ],
      onChanged: (val) {
        if (val == 'custom') {
          _showCustomCategoryDialog();
        } else {
          setState(() => selectedCategory = val);
        }
      },
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
      ),
    );
  }

  Widget _spacer({bool big = false}) => SizedBox(height: big ? 20 : 10);
}
