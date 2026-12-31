import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'transport_contract_kind.dart';

/// Versioned metadata for a REST, realtime or sync wire contract.
class TransportContract {
  /// Creates a transport contract with a JSON-compatible [schema].
  const TransportContract({
    required this.name,
    required this.kind,
    required this.version,
    required this.schema,
  });

  /// The stable logical name of the contract.
  final String name;

  /// The transport represented by this contract.
  final TransportContractKind kind;

  /// The consumer-owned wire-contract version.
  final String version;

  /// The JSON-compatible schema metadata.
  final Map<String, Object?> schema;

  /// Deterministic SHA-256 fingerprint of the versioned schema.
  String get fingerprint {
    final String canonical = _canonicalize(<String, Object?>{
      'name': name,
      'kind': kind.name,
      'version': version,
      'schema': schema,
    });
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  /// The standard sync envelope contract.
  factory TransportContract.sync({required String version}) {
    return TransportContract(
      name: 'SyncEnvelope',
      kind: TransportContractKind.sync,
      version: version,
      schema: const <String, Object?>{
        'clientId': 'string',
        'since': 'integer',
        'changes': 'array',
      },
    );
  }

  /// Converts this contract to a JSON-compatible map.
  Map<String, Object?> toJson() => <String, Object?>{
        'name': name,
        'kind': kind.name,
        'version': version,
        'fingerprint': fingerprint,
        'schema': schema,
      };

  /// Restores a contract from [json].
  factory TransportContract.fromJson(Map<String, Object?> json) {
    final Object? rawSchema = json['schema'];
    if (rawSchema is! Map) {
      throw const FormatException(
          'Transport contract schema must be an object.');
    }
    return TransportContract(
      name: json['name']! as String,
      kind: TransportContractKind.values.byName(json['kind']! as String),
      version: json['version']! as String,
      schema: rawSchema.map(
        (Object? key, Object? value) => MapEntry(key.toString(), value),
      ),
    );
  }
}

String _canonicalize(Object? value) {
  if (value is Map<Object?, Object?>) {
    final List<String> keys =
        value.keys.map((Object? key) => key.toString()).toList()..sort();
    return '{${keys.map((String key) => '${jsonEncode(key)}:${_canonicalize(value[key])}').join(',')}}';
  }
  if (value is List<Object?>) {
    return '[${value.map(_canonicalize).join(',')}]';
  }
  return jsonEncode(value);
}
