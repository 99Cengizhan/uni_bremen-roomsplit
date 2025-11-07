import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class TodoListScreen extends StatefulWidget {
  final String householdId;
  const TodoListScreen({super.key, required this.householdId});

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  final TextEditingController _controller = TextEditingController();
  String? _assignedPerson;
  DateTime? _dueDate;

  List<String> householdMembers = [];
  bool isLoadingMembers = true;

  Map<String, String> userNameMap = {};
  bool isLoadingUserNames = true;

  @override
  void initState() {
    super.initState();
    fetchHouseholdMembers();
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

  Future<void> fetchHouseholdMembers() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('households')
              .doc(widget.householdId)
              .get();

      final data = doc.data();
      if (data != null && data.containsKey('members')) {
        final List<dynamic> members = data['members'];
        setState(() {
          householdMembers = members.cast<String>().toList();
          isLoadingMembers = false;
        });
      } else {
        setState(() {
          isLoadingMembers = false;
        });
      }
    } catch (e) {
      print('Fehler beim Laden der Mitglieder: $e');
      setState(() {
        isLoadingMembers = false;
      });
    }
  }

  void addTodo() async {
    final title = _controller.text.trim();
    if (title.isEmpty) return;

    await FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .collection('todos')
        .add({
          'title': title,
          'done': false,
          'createdBy': FirebaseAuth.instance.currentUser!.email,
          'createdAt': Timestamp.now(),
          'assignedTo': _assignedPerson,
          'dueDate': _dueDate != null ? Timestamp.fromDate(_dueDate!) : null,
        });

    _controller.clear();
    setState(() {
      _assignedPerson = null;
      _dueDate = null;
    });
  }

  void toggleDone(String docId, bool currentState) async {
    final isNowDone = !currentState;

    await FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .collection('todos')
        .doc(docId)
        .update({
          'done': isNowDone,
          'doneBy': isNowDone ? FirebaseAuth.instance.currentUser!.email : null,
          'doneAt': isNowDone ? Timestamp.now() : null,
        });
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _dueDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("📝 To-do Liste")),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream:
                  FirebaseFirestore.instance
                      .collection('households')
                      .doc(widget.householdId)
                      .collection('todos')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("Noch keine Aufgaben."));
                }

                final todos = snapshot.data!.docs;

                return ListView.builder(
                  itemCount: todos.length,
                  itemBuilder: (context, index) {
                    final data = todos[index].data() as Map<String, dynamic>;
                    final docId = todos[index].id;
                    final title = data['title'] ?? '';
                    final done = data['done'] ?? false;
                    final createdByEmail = data['createdBy'] ?? 'Unbekannt';
                    final createdBy =
                        userNameMap[createdByEmail] ?? createdByEmail;

                    final doneByEmail = data['doneBy'];
                    final doneBy =
                        doneByEmail != null
                            ? (userNameMap[doneByEmail] ?? doneByEmail)
                            : null;

                    final createdAt =
                        data['createdAt'] != null
                            ? DateFormat(
                              'dd.MM.yyyy – HH:mm',
                            ).format((data['createdAt'] as Timestamp).toDate())
                            : 'Unbekannt';
                    final doneAt =
                        data['doneAt'] != null
                            ? DateFormat(
                              'dd.MM.yyyy – HH:mm',
                            ).format((data['doneAt'] as Timestamp).toDate())
                            : null;
                    final assignedTo = data['assignedTo'];
                    final dueDate =
                        data['dueDate'] != null
                            ? DateFormat(
                              'dd.MM.yyyy',
                            ).format((data['dueDate'] as Timestamp).toDate())
                            : null;

                    return Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                      color: done ? Colors.green[50] : Colors.white,
                      margin: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 12,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      decoration:
                                          done
                                              ? TextDecoration.lineThrough
                                              : null,
                                    ),
                                  ),
                                ),
                                Checkbox(
                                  value: done,
                                  onChanged: (_) => toggleDone(docId, done),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Erstellt von: $createdBy am $createdAt",
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.black54,
                              ),
                            ),
                            if (assignedTo != null)
                              Text(
                                "Zugewiesen an: ${userNameMap[assignedTo] ?? assignedTo}",
                              ),

                            if (dueDate != null)
                              Text(
                                "Fällig am: $dueDate",
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      DateTime.parse(
                                            DateFormat(
                                              'yyyy-MM-dd',
                                            ).format(DateTime.now()),
                                          ).isAfter(
                                            (data['dueDate'] as Timestamp)
                                                .toDate(),
                                          )
                                          ? Colors.red
                                          : Colors.orange,
                                ),
                              ),
                            if (done && doneBy != null && doneAt != null)
                              Text(
                                "✅ Erledigt von: $doneBy am $doneAt",
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.green,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: "Neue Aufgabe...",
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child:
                          isLoadingMembers
                              ? const Center(child: CircularProgressIndicator())
                              : DropdownButtonFormField<String>(
                                value: _assignedPerson,
                                hint: const Text('Person zuweisen'),
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                items:
                                    householdMembers
                                        .map(
                                          (member) => DropdownMenuItem(
                                            value: member,
                                            child: Text(
                                              userNameMap[member] ?? member,
                                            ), // Use name from userNameMap
                                          ),
                                        )
                                        .toList(),
                                onChanged: (value) {
                                  setState(() {
                                    _assignedPerson = value;
                                  });
                                },
                                isExpanded: true,
                              ),
                    ),

                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _pickDueDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        _dueDate == null
                            ? 'Fällig'
                            : DateFormat('dd.MM.yyyy').format(_dueDate!),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: addTodo,
                      icon: const Icon(Icons.add),
                      label: const Text('Hinzufügen'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
