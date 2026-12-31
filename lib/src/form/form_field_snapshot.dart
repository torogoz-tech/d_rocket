/// Serializable restoration data for one form field.
class FormFieldSnapshot {
  const FormFieldSnapshot({
    required this.rawValue,
    required this.isTouched,
    required this.isEnabled,
  });

  final Object? rawValue;
  final bool isTouched;
  final bool isEnabled;

  Map<String, Object?> toJson() => <String, Object?>{
        'rawValue': rawValue,
        'isTouched': isTouched,
        'isEnabled': isEnabled,
      };

  factory FormFieldSnapshot.fromJson(Map<String, Object?> json) {
    return FormFieldSnapshot(
      rawValue: json['rawValue'],
      isTouched: json['isTouched'] as bool? ?? false,
      isEnabled: json['isEnabled'] as bool? ?? true,
    );
  }
}
