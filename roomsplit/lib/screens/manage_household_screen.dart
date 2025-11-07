import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ManageHouseholdScreen extends StatefulWidget {
  final String householdId;

  const ManageHouseholdScreen({super.key, required this.householdId});

  @override
  State<ManageHouseholdScreen> createState() => _ManageHouseholdScreenState();
}

class _ManageHouseholdScreenState extends State<ManageHouseholdScreen> {
  List<String> members = [];
  List<String> categories = [];
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();

  final List<String> defaultCategories = const [
    "Essen & Trinken",
    "Miete & Nebenkosten",
    "Freizeit & Unterhaltung",
    "Transport & Mobilität",
    "Gesundheit & Fitness",
    "Sonstiges",
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final doc =
        await FirebaseFirestore.instance
            .collection('households')
            .doc(widget.householdId)
            .get();

    if (!doc.exists) return;

    final data = doc.data()!;
    setState(() {
      members = List<String>.from(data['members'] ?? []);
      categories = List<String>.from(data['categories'] ?? []);
    });
  }

  Future<void> _addMember() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) return;

    await FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .update({
          'members': FieldValue.arrayUnion([email]),
        });

    _emailController.clear();
    await _loadData();
  }

  Future<void> _removeMember(String email) async {
    await FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .update({
          'members': FieldValue.arrayRemove([email]),
        });

    await _loadData();
  }

  Future<void> _addCategory() async {
    final newCategory = _categoryController.text.trim();
    if (newCategory.isEmpty) return;

    await FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .update({
          'categories': FieldValue.arrayUnion([newCategory]),
        });

    _categoryController.clear();
    await _loadData();
  }

  Future<void> _removeCategory(String category) async {
    if (defaultCategories.contains(category)) return;

    await FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .update({
          'categories': FieldValue.arrayRemove([category]),
        });

    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("🏠 Haushalt verwalten"),
        backgroundColor: Colors.green,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _buildSectionTitle("👥 Mitglieder"),
            _spacer(),
            ...members.map(
              (m) => ListTile(
                title: Text(m),
                trailing: IconButton(
                  icon: const Icon(Icons.remove_circle, color: Colors.red),
                  onPressed: () => _removeMember(m),
                ),
              ),
            ),
            _spacer(),
            _buildTextField(_emailController, "E-Mail hinzufügen"),
            _spacer(),
            ElevatedButton.icon(
              onPressed: _addMember,
              icon: const Icon(Icons.person_add),
              label: const Text("Mitglied hinzufügen"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const Divider(height: 40),
            _buildSectionTitle("📂 Kategorien"),
            _spacer(),
            ...categories.map(
              (cat) => ListTile(
                title: Text(cat),
                trailing:
                    defaultCategories.contains(cat)
                        ? null
                        : IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _removeCategory(cat),
                        ),
              ),
            ),
            _spacer(),
            _buildTextField(_categoryController, "Kategorie hinzufügen"),
            _spacer(),
            ElevatedButton.icon(
              onPressed: _addCategory,
              icon: const Icon(Icons.add),
              label: const Text("Kategorie hinzufügen"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        color: Colors.black87,
      ),
    );
  }

  Widget _spacer({bool big = false}) => SizedBox(height: big ? 20 : 12);
}
