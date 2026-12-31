import 'diagnostic_event.dart';

/// Portable diagnostic session that can be exported, stored and replayed.
class DiagnosticSnapshot {
  const DiagnosticSnapshot({
    required this.events,
    required this.enabled,
    required this.includeSensitiveData,
  });

  final List<DiagnosticEvent> events;
  final bool enabled;
  final bool includeSensitiveData;

  Map<String, Object?> toJson() => <String, Object?>{
        'events':
            events.map((DiagnosticEvent event) => event.toJson()).toList(),
        'enabled': enabled,
        'includeSensitiveData': includeSensitiveData,
      };

  factory DiagnosticSnapshot.fromJson(Map<String, Object?> json) {
    final Object? rawEvents = json['events'];
    final List<DiagnosticEvent> events = rawEvents is List
        ? rawEvents
            .whereType<Map<Object?, Object?>>()
            .map<DiagnosticEvent>(
              (Map<Object?, Object?> event) => DiagnosticEvent.fromJson(
                <String, Object?>{
                  for (final MapEntry<Object?, Object?> entry in event.entries)
                    entry.key.toString(): entry.value,
                },
              ),
            )
            .toList(growable: false)
        : const <DiagnosticEvent>[];
    return DiagnosticSnapshot(
      events: events,
      enabled: json['enabled'] == true,
      includeSensitiveData: json['includeSensitiveData'] == true,
    );
  }
}
