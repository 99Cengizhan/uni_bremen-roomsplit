class Household {
  final String id;
  final String name;
  final List<String> members;

  Household({required this.id, required this.name, required this.members});

  Map<String, dynamic> toMap() {
    return {'id': id, 'name': name, 'members': members};
  }

  factory Household.fromMap(Map<String, dynamic> map, String documentId) {
    return Household(
      id: documentId,
      name: map['name'] ?? '',
      members: List<String>.from(map['members'] ?? []),
    );
  }
}
