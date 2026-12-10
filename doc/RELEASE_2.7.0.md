# d_rocket 2.7.0

## REST and HTTP

- RFC 9457 is the canonical typed problem-details contract while RFC 7807
  callers remain compatible.
- `RestHttpException` exposes multiple problem objects, malformed-payload
  diagnostics and `Retry-After` parsing.
- Multipart upload, streaming upload progress and streaming/binary download
  boundaries are documented and regression-tested.
- Buffered `multipart/*` responses are parsed into binary-safe parts by
  `HttpPackageClient`.
- `RetryingHttpClient` respects server `Retry-After` values with an opt-out
  switch and maximum delay.
- `TransportStreamingClient.download` supports progress, cancellation and
  `Range`/`If-Range` resumption.

## Release hardening

- Package constraints and generated fixtures are aligned with the 2.7.0 family.
- Compatibility validation covers the supported Dart/Flutter package matrix.
- DevTools event protocol, live subscription and detail views are validated as
  an independent extension package.

## Diagnostics and developer experience

- Form submission exposes `idle`, `submitting`, `success` and `failure` through
  `FormState.submitState`, `submitStates` and `submitError`.
- Realtime reconnectors expose transport-neutral `RealtimeEnvelope` values and
  optional connection/message metrics.
- Code-generation failures include annotation, symbol and source location
  context when the analyzer can provide it.
- Diagnostics redact credential-like query parameters and nested metadata
  before VM Service/DevTools publication.

## SQLite query review

- `SqliteQueryProvider.explainQuery` exposes parameterized `EXPLAIN QUERY PLAN`.
- The SQLite CLI adds `migration explain --db <path> --sql <SELECT>` with
  repeatable `--bind` values and an explicit manual-review warning.

## Explicit boundaries

XML problem details and full Postgres/Web parity remain separately tracked until
their contracts and platform tests are complete.
