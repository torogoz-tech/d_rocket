/// Provider-neutral credentials and identity metadata for one session.
class IdentitySession {
  const IdentitySession({
    required this.accessToken,
    required this.expiresAt,
    this.subject,
    this.tenantId,
    this.tokenType = 'Bearer',
    this.scopes = const <String>{},
    this.metadata = const <String, Object?>{},
  });

  final String accessToken;
  final DateTime expiresAt;
  final String? subject;
  final String? tenantId;
  final String tokenType;
  final Set<String> scopes;
  final Map<String, Object?> metadata;

  String get authorizationHeader => '$tokenType $accessToken';

  bool isExpired({Duration buffer = const Duration(seconds: 30)}) =>
      DateTime.now().toUtc().add(buffer).isAfter(expiresAt);
}
