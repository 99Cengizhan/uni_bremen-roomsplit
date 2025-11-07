import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CreateHouseholdScreen extends StatefulWidget {
  const CreateHouseholdScreen({super.key});

  @override
  State<CreateHouseholdScreen> createState() => _CreateHouseholdScreenState();
}

class _CreateHouseholdScreenState extends State<CreateHouseholdScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _memberController = TextEditingController();
  final List<String> _members = [];
  String? error;

  void addMember() {
    final member = _memberController.text.trim();
    if (member.isNotEmpty) {
      setState(() {
        _members.add(member);
        _memberController.clear();
      });
    }
  }

  Future<void> createHousehold() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _members.isEmpty) {
      setState(() => error = "Name und Mitglieder erforderlich");
      return;
    }

    await FirebaseFirestore.instance.collection('households').add({
      'name': name,
      'members': _members,
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Haushalt erstellt!")));
    Navigator.pushReplacementNamed(context, '/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Haushalt erstellen")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (error != null)
              Text(error!, style: const TextStyle(color: Colors.red)),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: "Haushaltsname"),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _memberController,
                    decoration: const InputDecoration(
                      labelText: "Mitglied hinzufügen",
                    ),
                  ),
                ),
                IconButton(icon: const Icon(Icons.add), onPressed: addMember),
              ],
            ),
            Wrap(
              spacing: 8,
              children: _members.map((m) => Chip(label: Text(m))).toList(),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: createHousehold,
              child: const Text("Haushalt speichern"),
            ),
          ],
        ),
      ),
    );
  }
}
