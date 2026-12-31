class PlatformWebModel {
  const PlatformWebModel({required this.id, required this.name});

  final String id;
  final String name;

  factory PlatformWebModel.fromJson(Map<String, Object?> json) {
    return PlatformWebModel(
      id: json['id']! as String,
      name: json['name']! as String,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{'id': id, 'name': name};
}
