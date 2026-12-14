class InterestModel {
  final int id;
  final String name;
  final String? icon;

  InterestModel({required this.id, required this.name, this.icon});

  factory InterestModel.fromJson(Map<String, dynamic> json) {
    return InterestModel(
      id: (json['id'] ?? json['interest_id'] ?? 0) as int,
      name: (json['name'] ?? '').toString(),
      icon: json['icon']?.toString(),
    );
  }
}
