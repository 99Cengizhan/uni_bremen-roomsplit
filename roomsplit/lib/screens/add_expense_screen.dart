import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:convert';
import 'package:image/image.dart' as img;

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final TextEditingController titleController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  final TextEditingController customCategoryController =
      TextEditingController();

  List<String> members = [];
  String? payer;
  List<String> selectedMembers = [];

  List<String> categories = [];
  String? selectedCategory;

  XFile? _pickedImage;
  String? _base64Image;
  Map<String, String> _emailToName = {};
  bool selectAllMembers = false;

  @override
  void initState() {
    super.initState();
    loadHouseholdData();
  }

  Future<void> pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.camera);

    if (pickedFile != null) {
      final originalBytes = await File(pickedFile.path).readAsBytes();
      final decodedImage = img.decodeImage(originalBytes);

      if (decodedImage != null) {
        final resizedImage = img.copyResize(decodedImage, width: 400);
        final resizedBytes = img.encodeJpg(resizedImage, quality: 70);
        final base64String = base64Encode(resizedBytes);

        setState(() {
          _pickedImage = pickedFile;
          _base64Image = base64String;
        });
      }
    }
  }

  Future<void> addCustomCategoryToFirestore(String newCategory) async {
    final householdId = await getHouseholdIdForUser();
    if (householdId == null) return;

    await FirebaseFirestore.instance
        .collection('households')
        .doc(householdId)
        .update({
          'categories': FieldValue.arrayUnion([newCategory]),
        });
  }

  Future<void> loadHouseholdData() async {
    final userEmail = FirebaseAuth.instance.currentUser!.email;
    final query =
        await FirebaseFirestore.instance
            .collection('households')
            .where('members', arrayContains: userEmail)
            .limit(1)
            .get();

    if (query.docs.isNotEmpty) {
      final data = query.docs.first.data();
      final loadedMembers = List<String>.from(data['members']);
      final loadedCategories = List<String>.from(data['categories'] ?? []);

      // 🔄 Fetch names for all members
      final emailToNameMap = <String, String>{};
      for (final email in loadedMembers) {
        final userQuery =
            await FirebaseFirestore.instance
                .collection('users')
                .where('email', isEqualTo: email)
                .limit(1)
                .get();

        if (userQuery.docs.isNotEmpty) {
          emailToNameMap[email] = userQuery.docs.first['name'] ?? email;
        } else {
          emailToNameMap[email] = email;
        }
      }

      setState(() {
        members = loadedMembers;
        categories = loadedCategories;
        _emailToName = emailToNameMap;
      });
    }
  }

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

  void saveExpense() async {
    final title = titleController.text.trim();
    final amount = double.tryParse(amountController.text.trim());

    if (title.isEmpty ||
        amount == null ||
        payer == null ||
        selectedMembers.isEmpty ||
        selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Bitte alle Felder ausfüllen")),
      );
      return;
    }

    final householdId = await getHouseholdIdForUser();
    if (householdId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Kein Haushalt gefunden!")));
      return;
    }

    await FirebaseFirestore.instance.collection('expenses').add({
      'title': title,
      'amount': amount,
      'payer': payer,
      'splitWith': selectedMembers,
      'category': selectedCategory,
      'customCategory':
          customCategoryController.text.trim().isNotEmpty
              ? customCategoryController.text.trim()
              : null,
      'timestamp': Timestamp.now(),
      'householdId': householdId,
      'imageUrl': _base64Image,
    });

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("➕ Neue Ausgabe"),
        backgroundColor: Colors.green,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child:
            members.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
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
                      _buildDropdown(
                        payer,
                        "Wer hat bezahlt?",
                        members,
                        (val) => setState(() => payer = val),
                        labelBuilder: (email) => _emailToName[email] ?? email,
                      ),

                      _spacer(big: true),
                      _buildSectionTitle("Mitglieder, die mitzahlen"),
                      _spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment:
                                  Alignment
                                      .centerRight, // Aligns the text to the right
                              child: const Text("Alle auswählen"),
                            ),
                          ),
                          Checkbox(
                            value: selectAllMembers,
                            onChanged: (val) {
                              setState(() {
                                selectAllMembers = val!;
                                if (selectAllMembers) {
                                  selectedMembers = List.from(
                                    members,
                                  ); // Select all members
                                } else {
                                  selectedMembers
                                      .clear(); // Deselect all members
                                }
                              });
                            },
                          ),
                        ],
                      ),
                      ...members.map(
                        (m) => CheckboxListTile(
                          value: selectedMembers.contains(m),
                          onChanged: (val) {
                            setState(() {
                              if (val!) {
                                selectedMembers.add(m);
                              } else {
                                selectedMembers.remove(m);
                              }

                              // Update the "select all" checkbox state based on selected members
                              selectAllMembers =
                                  selectedMembers.length == members.length;
                            });
                          },
                          title: Text(_emailToName[m] ?? m),
                        ),
                      ),

                      _spacer(big: true),
                      _buildSectionTitle("Foto hinzufügen"),
                      _spacer(),
                      if (_pickedImage != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            File(_pickedImage!.path),
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        )
                      else
                        const Text("📷 Kein Bild ausgewählt"),
                      _spacer(),
                      ElevatedButton.icon(
                        onPressed: pickImage,
                        icon: const Icon(Icons.camera_alt),
                        label: const Text("Foto aufnehmen"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                      _spacer(big: true),
                      ElevatedButton.icon(
                        onPressed: saveExpense,
                        icon: const Icon(Icons.check),
                        label: const Text("Speichern"),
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
    void Function(String?) onChanged, {
    String Function(String)? labelBuilder,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      hint: Text(hint),
      items:
          items
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(labelBuilder?.call(item) ?? item),
                ),
              )
              .toList(),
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
                onPressed: () async {
                  final newCat = customCategoryController.text.trim();
                  if (newCat.isNotEmpty && !categories.contains(newCat)) {
                    await addCustomCategoryToFirestore(newCat);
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
