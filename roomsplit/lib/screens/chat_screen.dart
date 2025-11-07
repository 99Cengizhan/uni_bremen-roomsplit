import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class ChatScreen extends StatefulWidget {
  final String householdId;
  const ChatScreen({super.key, required this.householdId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final Map<String, String> _emailToName = {}; // Cache for email → name

  @override
  void initState() {
    super.initState();
    _preloadUserNames();
  }

  Future<void> _preloadUserNames() async {
    final householdDoc =
        await FirebaseFirestore.instance
            .collection('households')
            .doc(widget.householdId)
            .get();

    final members = List<String>.from(householdDoc.data()?['members'] ?? []);

    for (final email in members) {
      final userQuery =
          await FirebaseFirestore.instance
              .collection('users')
              .where('email', isEqualTo: email)
              .limit(1)
              .get();

      if (userQuery.docs.isNotEmpty) {
        final name = userQuery.docs.first.data()['name'] ?? email;
        _emailToName[email] = name;
      } else {
        _emailToName[email] = email;
      }
    }

    setState(() {});
  }

  void sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    await FirebaseFirestore.instance
        .collection('households')
        .doc(widget.householdId)
        .collection('messages')
        .add({
          'text': text,
          'sender': FirebaseAuth.instance.currentUser!.email,
          'timestamp': Timestamp.now(),
        });

    _messageController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserEmail = FirebaseAuth.instance.currentUser!.email!;

    return Scaffold(
      appBar: AppBar(
        title: const Text("💬 Gruppenchat"),
        backgroundColor: Colors.indigo,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder(
              stream:
                  FirebaseFirestore.instance
                      .collection('households')
                      .doc(widget.householdId)
                      .collection('messages')
                      .orderBy('timestamp')
                      .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final messages = snapshot.data?.docs ?? [];

                if (messages.isEmpty) {
                  return const Center(child: Text("Noch keine Nachrichten."));
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 12,
                  ),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final data = messages[index].data() as Map<String, dynamic>;
                    final senderEmail = data['sender'] ?? '';
                    final senderName = _emailToName[senderEmail] ?? senderEmail;
                    final isMe = senderEmail == currentUserEmail;
                    final text = data['text'] ?? '';
                    final timestamp = (data['timestamp'] as Timestamp).toDate();
                    final time = DateFormat('HH:mm').format(timestamp);

                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      alignment:
                          isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment:
                            isMe
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isMe ? Colors.indigo : Colors.grey[300],
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              text,
                              style: TextStyle(
                                color: isMe ? Colors.white : Colors.black87,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!isMe)
                                const Icon(
                                  Icons.person,
                                  size: 12,
                                  color: Colors.grey,
                                ),
                              if (!isMe) const SizedBox(width: 4),
                              Text(
                                isMe ? "Du, $time" : "$senderName, $time",
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const Divider(height: 1),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            color: Colors.grey[200],
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: "Nachricht schreiben...",
                      border: InputBorder.none,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.indigo),
                  onPressed: sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
