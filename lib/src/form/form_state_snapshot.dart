import 'form_field_snapshot.dart';

/// Immutable, JSON-safe restoration data for a form.
class FormStateSnapshot {
  const FormStateSnapshot({required this.fields});

  final Map<String, FormFieldSnapshot> fields;

  Map<String, Object?> toJson() => <String, Object?>{
        'fields': <String, Object?>{
          for (final MapEntry<String, FormFieldSnapshot> entry
              in fields.entries)
            entry.key: entry.value.toJson(),
        },
      };

  factory FormStateSnapshot.fromJson(Map<String, Object?> json) {
    final Object? rawFields = json['fields'];
    if (rawFields is! Map) {
      throw const FormatException('Form snapshot fields must be an object.');
    }
    return FormStateSnapshot(
      fields: <String, FormFieldSnapshot>{
        for (final MapEntry<Object?, Object?> entry in rawFields.entries)
          entry.key.toString(): FormFieldSnapshot.fromJson(
            Map<String, Object?>.from(entry.value as Map),
          ),
      },
    );
  }
}
