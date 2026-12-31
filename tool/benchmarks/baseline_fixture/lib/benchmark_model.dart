class BenchmarkModel {
  const BenchmarkModel({
    required this.id,
    required this.name,
    required this.timestamp,
  });

  final String id;
  final String name;
  final DateTime timestamp;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'timestamp': timestamp.toIso8601String(),
      };

  static BenchmarkModel fromJson(Map<String, Object?> json) => BenchmarkModel(
        id: json['id']! as String,
        name: json['name']! as String,
        timestamp: DateTime.parse(json['timestamp']! as String),
      );
}
