# Changelog

All notable changes to `d_rocket` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [3.0.3]

### Fixed

* Track distinct pending entities independently even when their identity hashes match. Preserve identity across rekeying and removal.
* Apply the configured REST deadline from connection setup through the final response byte. Cancel stalled transfers and release owned transports without interrupting concurrent requests.
* Decode root lists of registered models while giving explicit list converters priority.
* Upgrade `d_rocket_builder` to 3.0.3 and regenerate for nullable queries, SQLite booleans and nested list encoding. See the [upgrade guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/RELEASE_3.0.3.md).

## [3.0.2]

### Fixed

* Keep pending operations across restarts beyond 10,000 entries. Explicit queue limits now reject incoming writes instead of evicting older entries.
* Assign the UUID of a new row as its initial change ID and persist distinct IDs for subsequent operations. Restore replay priority after reopening.
* Support optional per-change acknowledgements and `maxBatchSize`. Failed inbound writes now surface the error and preserve the previous checkpoint for replay.
* Apply LINQ closure filters and ordering before paging and counting. Resolve Dart members through ORM column metadata.
* Add `Serializer.decodeInt` for exact integer decoding. Upgrade the builder and SQLite engine together and regenerate application code.

See the [upgrade and wire protocol notes](https://github.com/torogoz-tech/d_rocket/blob/main/doc/RELEASE_3.0.2.md) for logout behavior and compatibility.

## [3.0.1]

### Fixed

* Fixed underscored table names in incremental index generation, repeated safe
  `ADD COLUMN` operations while an unsafe migration is pending, and preserved
  foreign-key `ON DELETE` actions in auto-migration DDL.
* ORM mutations now return the provider's affected-row count, update only the
  changed columns when an original snapshot is available, remove deleted
  entries from the tracker, serialize saves and sync rounds per context, and
  keep committed data committed when a post-commit interceptor fails.
* `DbSet.watch()` now refreshes after a committed save instead of publishing a
  stale query between staging and persistence.
* Hardened SSE retry limits, capped backoff, restart semantics, late-listener
  buffering, cursor callbacks and stale-connection cancellation.
* Form conversion failures and asynchronous validation now expose the correct
  invalid/validating state, while duplicate form submissions are ignored.
* Normalized dynamic `DateTime` JSON to UTC, rejected impossible calendar dates,
  and encoded enum map keys using their wire names.
* Hardened sync application with serialized execution, validated identifiers and
  payload columns, invalid-change diagnostics and transactional queue removal.

### Tests

* Added focused regressions for migration DDL, date parsing, enum map keys,
  form validation, SSE restart/buffering and asynchronous ORM row counts.

## [3.0.0]

* Reworked the package README for public adoption with a commercial overview,
  capability matrix, package ecosystem guide and concise examples for every
  framework layer.
* Added the Torogoz Tech website and clarified the recommended adoption path
  for REST-only, offline-first, realtime and model-driven form applications.

* Completed the in-memory `EnumerableQueryProvider` contract for scalar
  expression execution and source-bound predicate query creation. The provider
  now fails only when a sequence is required but no source was supplied,
  instead of exposing an unimplemented runtime path.

* Fixed in-memory `Expr.nullSafe(...)` evaluation for `RecordLike` models by
  sharing the normal member dispatcher. Nullable nested models now return
  `null` consistently with map-backed rows.

* Added the opt-in `RestResult<T>` outcome wrapper for typed success/failure
  handling. It preserves RFC 9457 details and leaves the existing
  exception-based REST API unchanged.

* `d_rocket:migration add` without schema metadata now emits a valid reversible
  no-op migration scaffold instead of generating methods that throw at runtime.
  Pass `--db` and `--entities` to generate executable schema operations.

* Removed the unnecessary direct Flutter SDK dependency from the core runtime;
  Dart-only consumers now resolve the minimal runtime graph while Flutter
  bindings remain available through `d_rocket_flutter`.

### Added

* Added transport-neutral typed realtime channels with per-operation
  authorization, bounded at-least-once delivery and explicit consumer
  acknowledgements. Added room presence tracking with immutable snapshots;
  protocol adapters can map these contracts to the capabilities they support.
* `SyncResourceController` now propagates resource cancellation and disposal to
  the provider's `CancelToken`, preventing an abandoned synchronization from
  continuing after its state consumer has stopped it.
* Added framework-neutral `FormStateSnapshot` and `FormFieldSnapshot` APIs for
  JSON-safe form restoration across navigation or process recreation. Stale
  validation errors are deliberately not restored.
* Added framework-neutral `FormWizard` and `FormStep` contracts for multi-step
  forms with async validation, first-invalid-step selection and explicit
  lifecycle status.

* Diagnostics now support explicit slow-request, slow-query, stalled-sync and
  reconnect-loop thresholds. Classified events are serialized with their
  classification and remain safe for the existing redaction pipeline.
* Added vendor-neutral `DiagnosticSpan` and `DiagnosticSpanExporter` hooks for
  OpenTelemetry-style integrations without adding an observability SDK to the
  core dependency graph.
* `ResourceState<T>` now preserves RFC 9457 problem details and field-level
  validation errors for REST failures, allowing presentation adapters and
  forms to consume the same typed error contract.
* Added `HealthRegistry` for ordered, named readiness probes with replacement,
  per-probe timeouts and optional diagnostics events.

* Sync operations now accept a `CancelToken`. Cancellation propagates through
  REST, WebSocket, in-memory and multi-transport providers, interrupts retry
  backoff, and prevents remote changes or durable queue state from being
  committed after the consumer has stopped the operation.

* Sync replication filters now apply to the actual outbound envelope, not only
  progress reporting. A successful scoped sync acknowledges only transmitted
  changes; excluded durable queue entries remain available for a later sync.
* Durable sync mutations now carry an opt-in `SyncPriority`; replay orders
  higher priorities first while preserving FIFO order within each priority.
* SSE manual acknowledgement now provides at-least-once delivery until the
  consumer acknowledges the event; an unacknowledged replay is no longer
  discarded by duplicate suppression.

* Serializable unions now generate typed `match<Union>` helpers in the central
  registry. Each helper dispatches to a concrete subtype callback without
  casts, while subtype serializers register under the union root so JSON
  decoding and matching use the same discriminator registry.

* `@ForeignKey` now exposes `onDelete: OnDeleteAction` and the ORM builder
  propagates it into generated metadata and SQLite DDL.
* ORM DDL generation keeps the existing foreign-key SQL format while applying
  the selected delete action consistently.

* Expanded the natural LINQ closure API across filtering,
  `and_`/`or_` composition, projection, ordering, grouping,
  joins, flattening, aggregates, quantifiers, element operators,
  and map conversion. `Expr` remains available as the advanced
  internal/compatibility representation.
  Projected closure values now remain usable by subsequent grouping,
  joins and flattening operations, and `aggregate_` supports both
  closure folds and `Expr` folds over materialized query results.
  In-memory expression evaluation now supports every parameter in a
  multi-parameter lambda, keeping `join_`, `groupJoin_` and `aggregate_`
  consistent with their documented expression contracts.

* Added a centralized SQL identifier security boundary for the LINQ providers.
  Generated table names, columns and aliases are validated, while runtime
  filter values remain bound parameters. Injection-like identifiers are
  rejected before SQL generation.

* `@WebSocketClient` and `@SseClient` now generate typed realtime event
  methods and extensions from `sendEventNames` / `receiveEventNames`. Event
  payloads are serialized and decoded through the `Serializer` registry, and
  imported event models are supported without repeating transport methods in
  the abstract client contract.
* Added `ResumableDownloadClient`, with range resumption, confirmed chunks,
  cancellation, progress and application-owned checkpoint callbacks. Its
  checkpoint now carries the `ETag`/`Last-Modified` validator and can be passed
  directly into the next download.
* Added an optional platform-neutral `CookieJar` to `HttpPackageClient` for
  scoped request cookies and `Set-Cookie` capture. Caller-owned HTTP transports
  are no longer closed by `HttpPackageClient`.
* Canceling an in-flight REST response now cancels its body subscription and
  releases the response transport.
* Streaming request bodies now observe all `CancelToken` listeners and stop
  their source stream when an upload is canceled.
* Added `@Cancel()` for generated REST methods so cancellation can be passed
  through the annotated contract without manually constructing `RestRequest`.
* Added `@Progress()` for generated REST methods to expose the shared transfer
  progress callback without custom transport plumbing.
* Normal `String` and `List<int>` request bodies now report completed upload
  progress through the same callback.
* `ResumableUploadClient` can now use the configured d_rocket `HttpClient`, so
  resumable chunks participate in the REST interceptor and diagnostics
  pipeline instead of requiring a separate `package:http` transport.

* `@Serializable(deepCopy: true)` now generates a typed `deepCopy()` helper
  that recursively copies lists, sets, maps and registered nested serializable
  models while preserving the opt-in behavior of existing value helpers.
* Added response-aware `RestPage<T>` decoding with RFC 8288 `Link` header
  navigation (`first`, `prev`/`previous`, `next` and `last`). Generated page
  clients now preserve pagination links while retaining cursor metadata.
* Added the framework-neutral `ResourceStateController<T>` contract shared by
  finite resource controllers and stream controllers, so Flutter bindings and
  other presentation adapters can consume REST, ORM and realtime resources
  through one state surface.
* `ResourceState<T>` now exposes `previousValue` and `hasPreviousValue`, making
  refresh and optimistic rollback transitions explicit without null checks.
* Resource controllers accept `hasInitialValue` so a nullable initial `null` is
  represented as data instead of being confused with an idle resource.
* REST, Forms, Sync, ORM, realtime and query-cache resource adapters now expose
  the same initial-state and diagnostics options as their base controllers.
* `ResourceController.invalidate()` now emits an observable stale transition
  even when the resource has not loaded a value yet.

* Added coordinated `IdentitySessionManager` integration for REST, REST sync,
  WebSocket sync, SSE and WebSocket reconnectors. Fresh identity headers are
  resolved before each operation or connection, and logout cancels owned REST
  and sync work or stops active realtime connections.
* Added awaited multi-participant logout registrations for application-owned
  queues, caches and transports. In-flight identity refreshes are invalidated
  on logout so stale credentials cannot be restored.
* Added identity-aware REST query caches and realtime delivery/outbound queues,
  plus coordinated `dRest.useDefaults(identity: ...)` setup.
* Added explicit identity cleanup registration for built-in sync state stores;
  registered file or in-memory stores clear their client identifier and
  watermark during logout.
* Added identity-aware cleanup for `MultiTenantSyncStateStore`; logout now
  clears all tenant-scoped in-memory state and `dispose()` unregisters it
  safely.
* Added `ResumableUploadClient` for chunked binary uploads with
  `Content-Range`, server-acknowledged offsets, progress callbacks and
  `CancelToken` support.
* Made the low-level `HttpCache` and `EtagCacheHttpClient` optionally
  identity-aware so logout clears user-scoped HTTP data deterministically;
  their lifecycle methods unregister cleanup callbacks safely.
* Added `IdentityHttpClient` request ownership and regression coverage for
  logout cancellation, caller cancellation and authentication refresh.
* Added framework-neutral resource state contracts and source adapters for
  REST, ORM, sync, realtime and forms, with stale-result rejection,
  cancellation and optimistic rollback.
* Added bounded diagnostics snapshots, correlation, redaction, exporter hooks,
  health reports and generated contract compatibility checks.
* Added bounded duplicate-delivery protection for SSE event IDs and opt-in
  WebSocket message-ID deduplication, with explicit history reset APIs.
* Added lifecycle-oriented `pause()`/`resume()` operations to both realtime
  reconnectors while preserving resumable delivery state.
* Added generated `TransportContract` manifests for REST, SSE, WebSocket and
  Sync metadata, exposed through the central registry for compatibility and
  diagnostic tooling.
* Added `DbContext.lastSyncConflicts` and `SyncConflict` snapshots so conflict
  outcomes are deterministic and inspectable without changing the existing
  `syncAsync` return type.
* Added the 2.x to 3.0 migration guide covering identity lifecycle, state,
  SQLite boundaries, generated-code validation and realtime replay behavior.

### Verification scope

* The complete Dart/Flutter/platform matrix, published-package CI gate,
  release-size measurements and physical battery workload are maintained as
  separate release evidence. No efficiency claim is made by this entry alone.

### Tooling

* Corrected the workspace runner to use Flutter's test/analyze commands for
  Flutter-dependent packages and added a web-safe Chrome platform smoke that
  excludes FFI-backed SQLite tests.
* Added a strict paired-efficiency report schema requiring minimal,
  offline-first and full-stack Android/iOS profiles with release artifacts and
  resource measurements before efficiency claims can be accepted.

## [2.7.0] — 2026-12-09

### Added

* Added RFC 9457-first typed REST problem details while preserving RFC 7807
  compatibility and the raw `problemDetails` API.
* Added access to multiple problem objects, malformed-payload diagnostics and
  `Retry-After` delta-seconds/HTTP-date parsing on `RestHttpException`.
* Clarified multipart upload, streaming upload and binary/streaming download
  boundaries in the REST documentation.
* Added buffered multipart response parsing that preserves binary part bytes,
  supports quoted boundaries and exposes part headers, names and filenames.
* Integrated server `Retry-After` delays into `RetryingHttpClient` with an
  opt-out switch and configurable maximum delay.
* Added `TransportStreamingClient.download` with progress callbacks,
  `CancelToken` cancellation and `Range`/`If-Range` resumable downloads.
* Added observable `FormState.submitState`/`submitStates` with
  validation-before-submit handling and captured `submitError`.
* Added transport-neutral realtime envelopes and optional reconnector metrics
  for attempts, reconnects, received messages and acknowledgements.
* Diagnostics now redact credential-like URL query parameters and nested
  metadata before VM Service/DevTools publication.

### Developer tooling

* Code-generation errors now include source path, line, column, annotation and
  symbol context when generated from an annotated element.
* Added SQLite query-plan review documentation in the paired engine package.

### Compatibility and tooling

* Added the 2.7.0 compatibility matrix and release-hardening documentation for
  Dart, Flutter, SQLite, Web, Postgres, mobile bindings and DevTools.
* Kept XML problem details and full cross-engine parity outside this release
  until their dedicated contracts are complete.

## [2.6.1] — 2026-11-22

### Documentation

* Translated the public README and extended documentation to English.
* Added the English use-case guide with REST cache, SQLite, forms, realtime
  and synchronization examples.
* Renamed the model-driven forms and use-case documentation to English
  filenames and updated all internal links.
* Corrected release-status and changelog metadata after the 2.6.0 publication.

## [2.6.0] — 2026-11-22

### Added

* Added an instance-scoped reactive REST query cache with concurrent request
  deduplication, tag invalidation, stale/cache lifetimes and generation-safe
  clearing through `dRest.queryCache` and `dRest.clearQueryCache()`.
* Added `@QueryCache` and `@Invalidates` contracts for generated REST clients.
* Generated REST clients can now receive an isolated `RestQueryCache` through
  `RestClientConfig`; existing clients continue using the global fallback.
* Added opt-in generated `copyWith`, deep value equality and JSON Schema
  metadata through `@Serializable(copyWith: true, equality: true)`.
* Added `ValueEquality`, explicit `JsonConverter` registration and
  `@JsonKey(readValue: ...)` support.
* Added `@JsonConverterBinding` for generated class-level converter
  registration, including scalar types such as `DateTime` and decimal values.
* Added runtime multipart body/part encoding for generated `@Part` REST
  parameters.
* Added a reproducible benchmark command for reactive cache and JSON
  serialization paths.
* Added `RestStreamingBody` with chunked uploads, optional content length and
  upload progress callbacks.
* Added dynamic `FormGroup` and `FormArray` controls with nested validation,
  dirty/pristine state and runtime registration.
* Added typed `RestPage`, `RestTransferProgress` and field-level `DeltaSync`
  contracts.
* `RestPage<T>` now provides typed JSON round-tripping for items and cursor
  metadata.
* Added generated REST cache and `JsonKey.readValue` integration fixtures.
* Added bounded realtime delivery acknowledgements and resumable attachment
  checkpoints for data-layer adapters.
* Form fields now support explicit enabled/disabled state, nested propagation,
  reusable cross-field validators and robust dotted/bracket REST error paths.
  `FormBinding` metadata now describes composite controls and rejects
  ambiguous mappings during generation.
* Added a SQLite migration-review summary that highlights destructive changes
  before a manual `ALTER TABLE` migration is applied.
* Added named realtime multiplexing and bounded outbound queues with explicit
  acknowledgement and retry limits.
* Removed the checked-in DevTools web build from the core package; DevTools is
  distributed independently through `d_rocket_devtools_extension`.

### SQLite scope

* Added validated parameterized `SqliteQuery.select` and
  `SqliteQuery.execute` contracts. LINQ/ORM work remains SQLite-focused for
  this program.

## [2.5.0] — 2026-11-21

### Added

* Added the model-driven `@Uuid()` validator for canonical UUID values.
* Added `UuidVersion.v1` through `UuidVersion.v8` for optional version-specific
  validation, including custom messages and stable validation codes.
* Added asynchronous form validators with debounce, observable validation
  states and generated `validateAsync()` / `buildAsync()` adapters.
* Added direct REST validation error binding through `applyRestError()` on
  generated forms.
* Added `SerializationException` with model field, expected type, raw value
  and original cause context for generated conversion failures.
* Hardened `WebSocketReconnector` with asynchronous headers, lifecycle states,
  bounded reconnects, authentication recovery and heartbeat-aware inactivity
  detection.
* Added typed RFC 7807 access through `RestHttpException.problem`, including
  field validation messages, business codes, trace/request IDs and response
  headers, while preserving the raw `problemDetails` API.
* Realtime diagnostics now publish correlated `websocket.state` events with
  state, attempt, status and optional close context under the existing
  redaction policy.

### Quality

* Added generated-output sanity validation for known invalid tokens and
  nullable type regressions.
* CI now regenerates source files and validates generated Dart before analysis.
* Added compatibility workflow coverage for Dart 3.11.5, 3.12.0 and 3.13.0,
  Flutter stable, and an opt-in pub.dev-only dependency graph check.

### Forms

* Documented model-level cross-field validation and composite bindings as the
  supported way to validate related fields without adding input controllers.

### Compatibility

* Existing `@Pattern` declarations and UUID generation through
  `generateUuidV4()` remain unchanged.

## [2.3.0] — 2026-11-21

### Added

* Documented the complete enum contract across JSON, model-driven forms and
  SQLite ORM persistence. Enums use their Dart `.name` on the wire and in
  SQLite `TEXT` columns.
* `@JsonKey(unknownEnumValue: ...)` is the explicit fallback policy for
  unknown enum values; without a fallback, unknown values are rejected.
* Added guidance for replacing fixed-value `String` fields and `@Pattern`
  expressions with strongly typed enums.

## [2.4.0] — 2026-11-21

### Added

* Added shared transport policies for REST and SSE, including per-attempt
  headers, bounded response decisions and explicit redirect-context handling.
* Added `TransportStreamingClient` for downloads, including policy hooks,
  bounded repeats and credential-safe cross-origin redirects.
* Added contextual retry decisions with request metadata and cancellation-aware
  backoff; ambiguous non-idempotent requests are not retried by default.
* Added configurable diagnostic redaction for sensitive headers and nested JSON
  payloads.
* Added explicit `HttpSseClient.ownsHttpClient` ownership semantics. Injected
  transports are shared by default and owned transports are closed idempotently.
* Added observable `FormFieldState.changes` events and deterministic disposal.
  The optional `d_rocket_flutter` package binds any existing Flutter control
  without introducing framework-specific input widgets.
* The generated application registry now registers concrete generic response
  shapes discovered from REST contracts without manual registration code.

### Tests

* Added regression coverage for owned/shared SSE transports, pending SSE
  closure, observable form changes and generic Flutter control binding.

## [2.2.4] — 2026-11-20

### Added

* `HttpSseClient` now exposes SSE configuration directly through default
  headers, request/response/error interceptors, connection timeout,
  redirect policy and content-type validation.
* Added the public `SseInterceptor` and `CompositeSseInterceptor` APIs so
  applications can customize SSE requests without creating a custom HTTP
  transport or subclassing `HttpSseClient`.

### Fixed

* Persistent SQLite sync queues now retain `SyncChange.changeId` across a
  process restart, preserving server-side idempotency for replayed mutations.
  Existing queue tables are upgraded lazily with the nullable `change_id`
  column.
* Generated-output validation now detects missing or older `.g.dart` parts in
  addition to invalid nullability, template and default-value output.

* Successful SSE responses are validated as `text/event-stream` while HTTP
  error statuses remain available to `SseReconnector`.
* Owned transports are released when the initial connection timeout expires.
* `HttpSseClient.close()` no longer waits for an unused single-subscription
  stream to acquire a listener, so pending connections can be stopped safely.

### Tests

* Added regression coverage for SSE configuration, interceptor execution,
  content-type validation and closing before the stream is listened to.

## [2.2.3] — 2026-11-20

### Fixed

* `HttpSseClient` now completes its readiness future with the transport error
  when the request fails before receiving an HTTP response. `SseReconnector`
  therefore preserves the configured retry budget instead of treating the
  failed stream as a successful connection and resetting its attempt counter.

### Tests

* Added a regression test proving that `maxAttempts: 1` produces exactly two
  connection attempts for a pre-response network failure.

## [2.2.2] — 2026-11-20

### Fixed

* `SseReconnector` now resolves asynchronous headers before every connection
  and reconnection, including refreshed authentication headers after HTTP 401.
* SSE shutdown now cancels retry timers, subscriptions, pending connections and
  the active transport; `start()` can safely begin a new lifecycle.
* Reconnect attempts use bounded exponential backoff and reset only after the
  transport reports a successful connection.
* HTTP status, authentication recovery, 403 terminal failures, observable
  lifecycle states and stale-connection cancellation are now exposed by the
  SSE runtime.
* SSE resume cursors can be cleared or acknowledged manually after successful
  event processing, and inactivity timers count protocol heartbeats.
* `HttpSseClient.close()` now cancels the response stream and closes an owned
  `http.Client`, while injected clients remain caller-owned.
* Form adapters now support model-level cross-field validators and composite
  bindings for controls that update several properties at once.
* Serializer codegen safely handles nullable nested models, and form codegen
  escapes `$` in `@Pattern` expressions.
* Generated REST clients accept a per-instance runtime base URL override.
* Updated the development test constraint to `^1.31.2` for compatibility
  with the Analyzer 13 code-generation toolchain.
* Removed the unused `flutter_test` development dependency; the runtime test
  suite uses `package:test`, avoiding SDK-pinned `test_api` conflicts.

### Tests

* Added regression coverage for dynamic headers, 401/403 handling, manual
  cursor acknowledgement, heartbeat inactivity, lifecycle restart and stream
  disposal.

## [2.2.1] — 2026-11-18

### Fixed

* Shortened the package description to satisfy pub.dev's 60–180 character
  search-description requirement.
* Corrected README links to the repository's top-level `doc/` directory.

### Documentation

* Added Forms as the seventh documented framework layer.
* Added the complete 2.2.0 Forms release guide and usage references.

## [2.2.0] — 2026-11-18

### Added

* Model-driven form capture, validation, typed conversion and construction,
  generic binding to existing controls, field errors with stable codes, and
  integration with the existing serializer and REST annotations. Numeric,
  boolean, date and enum inputs support raw-value parsing through `bindRaw()`;
  existing string/date formatters are applied during capture. See
  `doc/2.2-model-driven-forms.md`.

## [2.1.0]

### Added

* Runtime diagnostics with bounded buffering, timestamps, completion metadata,
  correlation IDs and VM Service events.
* Structured REST request/response diagnostics with payload limits and default
  redaction of authorization headers, cookies and API keys.
* SQLite and LINQ diagnostics with SQL classification, safe bind metadata,
  row counts, null values and database errors.
* Manual and auto-migration diagnostics, including step counts, versions,
  unsafe-operation warnings and rollback failures.
* `d_rocket:migration check --diagnostics-file` for NDJSON output from the
  separate CLI process.
* Structured Flutter DevTools integration. See
  `doc/diagnostics-devtools.md` and the `d_rocket_devtools_extension` package.
* Sync application diagnostics with uploaded/downloaded/applied counts and
  conflict counts.
* `d_rocket_engine_mobile` with a `connectivity_plus` adapter for the core
  `ConnectivityProvider` contract. OS-specific background scheduling remains
  the responsibility of the host Flutter application.
* Functional WebSocket sync round-trips, server-pushed changes, watermark
  requests, refreshed auth headers and bounded reconnects.
* `SseReconnector` with server retry hints and `Last-Event-ID` resume support.
* Generic `WebSocketReconnector` now reconnects after mid-session disconnects
  and supports configurable application-level heartbeats that are cancelled
  cleanly during disconnect and shutdown.
* Optional `SyncChange.changeId` keys and reference-provider deduplication for
  safe retries after network timeouts.

### Fixed

* ORM code generation preserves declared nullability and does not emit
  `String??` or `null as DateTime`.
* Generated DateTime values round-trip between JSON and SQLite as ISO-8601
  text; nullable numeric fields are guarded before conversion.
* Code generation now rejects exact `Decimal`/`BigDecimal` value objects
  without an explicit conversion contract instead of guessing a lossy storage
  representation.

### Security

Sensitive REST bodies and headers remain hidden or redacted unless explicitly
enabled for local development. SQL bind values are also hidden by default.

## [2.0.0] — 2026-06-22

**BREAKING — engine split.** The SQLite engine
that shipped inside `d_rocket` from 0.9.0 to
1.2.x is now a separate package,
[`d_rocket_engine_sqlite`](https://pub.dev/packages/d_rocket_engine_sqlite).
`d_rocket` core is now engine-agnostic. See
`doc/11-migration-1-x-to-2-0.md` for the upgrade
guide.

**New: a second engine ships in 2.0.0.** The
[`d_rocket_engine_postgres`](https://pub.dev/packages/d_rocket_engine_postgres)
package is the Postgres implementation of the
`DbEngine` contract. It is the **second
engine** in the d_rocket 2.0 multi-engine
architecture. The Postgres engine is
raw-SQL-only in 2.0.0 — SQL LINQ remains
SQLite-only in 2.1.0. For 2.0.0 the user
opens a `PgDb` and uses `db.provider.selectAsync`
/ `executeAsync` directly.

* **The ORM engine is a separate package.**
  Consumers who use `Db` / `DbContext` / `DbSet` /
  `@Table` / auto-migrations must add
  `d_rocket_engine_sqlite: ^2.0.0` to their
  `pubspec.yaml` and call `dRocketSqlite()` once
  at app startup before any `Db.open` /
  `Db.inMemory` call. Without it, the ORM
  throws a clear "no engine registered" error.

* **The `package:sqlite3` dep is gone from
  `d_rocket`.** It now lives in
  `d_rocket_engine_sqlite`. Consumers who only
  need `@Serializable`, `@RestClient`,
  `IQueryable<T>`, `SyncProvider`, or
  `WebSocketClient` no longer download
  `libsqlite3` (the savings are ~500KB on
  Android, ~700KB on iOS, ~1MB on desktop).

* **Engine-agnostic DbEngine interface.**
  `d_rocket` now exports a `DbEngine` contract
  and an `EngineRegistry` slot. Each engine
  package (`d_rocket_engine_sqlite`,
  `d_rocket_engine_postgres`,
  `d_rocket_engine_libsql_wasm`) registers
  itself. `Db.open` / `Db.inMemory` are now
  thin facades that look up the registered
  engine and call its `open()` method.

* **`redactPragmaKey` lives in d_rocket core.**
  The function is a pure string transformation
  and is used by `LoggingInterceptor` in the
  REST layer. It is engine-agnostic even though
  `PRAGMA key` is a SQLCipher statement.

* **Migration CLI architecture.** The 2.0 runtime commands were moved to
  `d_rocket_engine_sqlite:migration` so core remains engine-agnostic. The
  2.1 CLI loads application migration classes through `--migrations` and
  executes them transactionally; `add`, `list`, `doctor` and `check` remain
  available from the core CLI.

* **Phase 1 (this release): AsyncQueryProvider
  refactor + DbEngine contract + EngineRegistry.**
  The five LINQ operators that were missing in
  1.x (`toLookup_`, `reverse_`,
  `defaultIfEmpty_`, `zip_`, `sequenceEqual_`)
  are added in this release.

* **PHASE 2 (this release): d_rocket_engine_sqlite
  package.** All SQLite-specific code moved
  from `d_rocket/lib/src/sqlite/` to
  `d_rocket_engine_sqlite/lib/src/`. The
  `lib/src/orm/sqlite_engine.dart` shim from
  1.2.x is gone; the real `SqliteEngine` lives
  in the new package.

* **`DatabaseException` lives in d_rocket core.**
  It is the engine-agnostic exception type
  raised by the ORM when a `Db.open` /
  `Db.inMemory` fails.

* **25 test files moved.** All 25 sqlite tests
  that previously lived in `d_rocket/test/sqlite/`
  moved to `d_rocket_engine_sqlite/test/`.
  The 5 ORM tests that use a real engine
  (`test/orm/db_set_async_test.dart`,
  `save_changes_async_test.dart`, etc.) stay
  in `d_rocket/test/orm/` and use the new
  `test/_helpers.dart` shared helper that
  calls `setUp(dRocketSqlite)` and
  `tearDown(EngineRegistry.resetForTest)`.

* **Breaking: `Db.open` /
  `Db.inMemory` no longer auto-create a
  SqliteQueryProvider.** In 1.x, calling
  `Db.open` "just worked" because the SQLite
  engine was bundled. In 2.0, the call
  throws a `StateError` if no
  `d_rocket_engine_*` package is registered.
  Add `dRocketSqlite()` (or the equivalent
  for the engine you chose) to your
  `main()` before the first `Db.open`.

* **Breaking: `redactPragmaKey` is a pure
  string transformation in d_rocket core.**
  In 1.x it was in `d_rocket/src/sqlite/`;
  the import path is now
  `package:d_rocket/d_rocket.dart` (the
  function is in the d_rocket barrel).

### Phase 1a — 5 missing LINQ operators

* **`reverse_()` — now portable (BREAKING for
  users who relied on the SQLite-only
  `ORDER BY rowid DESC` 1.x contract).**
  The 2.0.0 implementation flips the ASC/DESC
  on each existing `ORDER BY` key at the SQL
  level. **Requires a preceding `orderBy_()` or
  `orderByDescending_()`** — throws `StateError`
  at `toListAsync_()` time otherwise. Works on
  every engine (SQLite, Postgres, and the
  upcoming libSQL/WASM).
* **`defaultIfEmpty_(T defaultValue)` — new.**
  Returns a singleton list containing
  `[defaultValue]` if the source is empty;
  otherwise returns the source unchanged.
  Implemented as a `Queryable<T>` subclass that
  delegates the SQL emission to the source
  and applies the default-if-empty logic in
  `toListAsync_` (and via the iterator for the
  sync path). EF-Core-style `LEFT OUTER JOIN`
  translation is a 2.1.0 candidate if profiling
  shows the in-memory check is a bottleneck.
* **`toLookupAsync_<TKey>(...)` — new async
  variant of the existing `toLookup_<TKey>(...)`.**
  Materializes the source via the async path
  and groups by the key selector in memory.
  The async idiom for any queryable that runs
  SQL.
* **`zipAsync_<TInner, R>(other, combiner)` —
  new async variant of the existing
  `zip_<TInner>(other)`.** Materializes both
  sides via the async path and combines them
  element-wise with the `combiner` function.
  Stops at the shorter of the two sides
  (matching C#'s `Enumerable.Zip`).
* **`sequenceEqual_<TInner>(other, {equals})` and
  `sequenceEqualAsync_<TInner>(other, {equals})` —
  new in 2.0.0.** Returns `true` if the source
  and `other` have the same length and all
  corresponding elements are equal (per the
  optional `equals` comparator; defaults to
  `==`). Both sync and async variants.

Total LINQ operator count: **35** (was 30 in 1.x).

### Phase 3.5.4d — cross-engine parity tests

* **25 SQL parity tests** (`test/linq/sql_parity_test.dart`):
  the same `Expr` tree produces the same SQL
  on `DefaultDialect` and `PostgresLikeDialect`,
  modulo the 3 documented differences
  (`INSTR` vs `STRPOS`, `json_object` vs
  `jsonb_build_object`, and the `?` → `$1, $2, ...`
  placeholder rewriting that the engine does
  at the wire).
* **6 SQLite runtime parity tests**
  (`d_rocket_engine_sqlite/test/runtime_parity_test.dart`):
  the same queries return the same results on
  SQLite in-memory. Always runs.
* **18 Postgres parity tests**
  (`d_rocket_engine_postgres/test/`):
  5 placeholder-rewrite tests + 6 runtime
  parity tests + 7 LINQ parity tests, against
  a real Postgres connection. Gated on
  `TEST_PG_URL`.

Total test count: **~1,184 pass** (across the
6 packages: d_rocket, d_rocket_builder,
d_rocket_lints, d_rocket_engine_sqlite,
d_rocket_engine_postgres, d_rocket_engine_web).
Some Postgres tests are `skip`-gated when no
Postgres server is reachable.

## [1.2.2] — 2026-06-15

Patch release. A documentation-parity pass
across the d_rocket docs (14 layer docs +
shared `STATUS.md`, `ROADMAP.md`, `BUG_REVIEW.md`,
`MIGRATION_LEGACY.md`, `DAILY_EXECUTION.md`),
plus the monorepo README. No code changes
beyond what was already in 1.2.1.

* **Doc moves.** The shared `doc/` folder
  (which was unversioned at the monorepo root)
  is now in `packages/d_rocket/doc/`. Files
  moved: `STATUS.md`, `ROADMAP.md` (renamed
  from `ROADMAP_d_rocket.md`), `BUG_REVIEW.md`
  (renamed from `BUG_REVIEW_d_rocket.md`),
  `MIGRATION_LEGACY.md` (renamed from
  `MIGRATION_LEGACY_TO_d_rocket.md`),
  `DAILY_EXECUTION.md`, `RELEASE_1.0.0.md`. The
  obsolete `FRAMEWORK_VISION.md` and
  `NEXT_FEATURES.md` (both about d_serializer)
  are not moved; they were already redirecting
  to the live docs.

* **Doc accuracy fixes.**
  * `01-overview.md` — the layer table now
    lists the actual ORM annotations
    (`@ForeignKey`, `@Embedded`, `@Index`)
    instead of the never-shipped `@BelongsTo` /
    `@HasMany`. The "one generator" bullet
    describes the `EntityMeta`-driven
    auto-migrator (1.2.0), not the old
    `fromRow` / `setId` closures. A
    "Key 1.2.0 feature — auto-migrations"
    block is added.
  * `02-quickstart.md` — the `Db.open(...)`
    example now uses `entityMetas: [...]`
    and `autoMigrate: true` (1.2.0+)
    instead of the old `onCreate` callback.
    A second example shows how to combine
    hand-written `MigrationBase`s with the
    auto-migrator.
  * `06-layer-3-linq.md` — the
    "Two forms: closure vs explicit AST"
    section is rewritten. The runtime is
    AST-only (`Expr.lambda(...)`); the
    closure form is aspirational, not
    implemented. The doc was misleading
    users into thinking both forms work.
  * `07-layer-4-orm.md` — the `@Index` DDL
    section now reflects 1.1.1: the codegen
    emits `CREATE [UNIQUE] INDEX IF NOT
    EXISTS` as part of the auto-migrator's
    CREATE TABLE output. The MVP-doesn't-
    emit-this note is gone.
  * `08-layer-5-sync.md` — the
    `pendingSyncChanges` queue is no longer
    in-memory. Since 1.1.1, it is persisted
    to a `d_rocket_sync_queue` table in the
    same transaction as the data write. The
    "queue grows without bound" section
    points to `SyncQueueStore`'s
    `maxQueueSize` (default 10,000).
  * `10-migrations.md` — the base class is
    `MigrationBase` (not `Migration`). A
    new "Auto-migrations (1.2.0+)" section
    documents the safe / unsafe split with
    a per-operation table. The CLI
    scaffolder section is honest about its
    current minimal state (skeleton with
    `// TODO` bodies; the EF Core parity is
    a 1.3.0 candidate documented in
    `ROADMAP.md`).

* **No codegen changes.** `d_rocket_builder`
  ships 1.2.2 in lockstep (no code changes;
  the bump keeps the convention).

## [1.2.1] — 2026-06-15

Patch release. A documentation-parity pass +
the closing of the B-09 bug + a new LINQ
operator.

* **Fix (B-09).** The `_requireResult` helper
  in `lib/src/linq/operators/join.dart` now
  takes an explicit `expected` arity. `join_`
  requires 2 params (outer, inner);
  `groupJoin_` requires 3 (outer, inners,
  key). A wrong arity throws `ArgumentError`
  at the call site instead of silently
  producing incorrect results. Two new tests
  in `test/linq/join_test.dart` cover the
  bad-arity case for both operators.

* **New LINQ operator: `selectMany_`.** The
  LINQ equivalent of `flatMap`. Takes a
  single-parameter selector that returns an
  `Iterable`, projects each element to its
  inner collection, and flattens the result.
  An optional `resultSelector` combines each
  `(outer, inner)` pair into the final
  result. Lazy evaluation. 9 new tests in
  `test/linq/select_many_test.dart`. SQL
  push-down is a 1.3.0 candidate.

* **Doc parity.** The `README.md` and the
  shared `doc/` (STATUS, ROADMAP, BUG_REVIEW,
  monorepo README) are rewritten to reflect
  the post-1.2.0 state. The v1.0 rename
  history section is removed from the
  README; readers arriving at 1.2.0 have
  never seen the old names. The "missing
  LINQ operators" gap in the LINQ surface
  drops to five (`toLookup_`, `reverse_`,
  `defaultIfEmpty_`, `zip_`, `sequenceEqual_`).

* **No codegen changes.** `d_rocket_builder`
  ships 1.2.1 in lockstep (no code changes;
  the bump keeps the convention).

## [1.2.0] — 2026-06-15

Minor release. Adds the auto-migration system
(opt-in): the framework detects diffs between
the schema declared by the codegen-emitted
entity list and the last applied schema on
disk, applies the safe changes in a single
transaction, and reports the unsafe changes
for the user to handle manually.

* **New `autoMigrate` flag on `Db.open` and
  `Db.inMemory`.** When set, `Db.open` (and
  `Db.inMemory`) run the auto-migrator after
  any hand-written `MigrationStrategy`. The
  flag is opt-in: existing callers that do
  not pass `entityMetas:` see no change in
  behaviour (no `d_rocket_schema_state`
  table is created, no auto-migration runs).
  The migration system still applies
  hand-written `MigrationBase`s first, so
  projects that mix hand-written and
  auto-migrations can do so without conflict.

* **Safe operations applied automatically.**
  CREATE TABLE, CREATE INDEX, and ADD COLUMN
  (nullable or with a default literal) are
  safe and are applied in a single
  transaction. The new schema snapshot is
  written in the same transaction, so the
  snapshot is never ahead of the actual
  schema.

* **Unsafe operations reported, never
  applied.** DROP TABLE, DROP COLUMN,
  DROP INDEX, MODIFY COLUMN (type /
  nullability / default / FK change), and
  the rename heuristic are unsafe. They are
  returned in `Db.pendingSchemaDiff()` and
  in the `AutoMigrationResult.unsafe` list
  from `Db.runAutoMigrations()`. The user
  is expected to handle them explicitly
  (typically by writing a hand-rolled
  migration that performs the unsafe
  change). The auto-migrator never destroys
  data silently.

* **New public API.** `Db.runAutoMigrations()`
  drives the auto-migration on demand
  (returns the `AutoMigrationResult` with
  the safe diffs that were applied, the
  unsafe diffs that were reported, and the
  new `SchemaSnapshot`). `Db.pendingSchemaDiff()`
  returns the pending diff without applying
  anything (useful for logging, dry-runs,
  and CI checks). The `SchemaSnapshot` /
  `SchemaTable` / `SchemaColumn` /
  `SchemaIndex` / `SchemaForeignKey` /
  `SchemaDiff` / `DiffSeverity` /
  `SchemaOperationType` / `AutoMigrationResult`
  types are exposed in the package barrel
  for advanced users (custom diff tooling,
  alternative orchestrators).

* **New internal table
  `d_rocket_schema_state`.** A single-row
  key-value table that stores the last
  applied `SchemaSnapshot` as JSON. The
  table is intentionally separate from the
  existing `_d_rocket_migrations` (which
  tracks hand-written `MigrationBase` runs);
  the two coexist without sharing data. The
  `CHECK (id = 1)` constraint guards against
  accidental multi-row inserts. The
  snapshot's `version` field lets a 1.1.x
  runtime detect a snapshot from a newer
  d_rocket and refuse to migrate it (so a
  downgrade does not silently corrupt the
  schema).

* **Snapshot persistence contract.** When
  the auto-migrator runs and finds unsafe
  diffs, the safe diffs are applied but the
  new snapshot is NOT written to
  `d_rocket_schema_state`. The unsafe diffs
  keep showing up in
  `Db.pendingSchemaDiff()` on every reopen
  until the user handles them (typically by
  writing a hand-rolled migration that
  performs the unsafe change explicitly,
  then re-opening). This is intentional: a
  pending unsafe diff is a louder signal
  than a pending safe change, and we want
  the user to handle the unsafe first.

* **Tests.** 27 new cases in
  `test/orm/auto_migration/`. Covers the
  snapshot round-trip, every diff type
  (safe and unsafe), the round-trip via
  `Db.open` / `Db.inMemory`, the drop
  report (not applied) path, the file-
  backed DB round-trip, the back-compat
  `autoMigrate: false` default, and the
  empty-`entityMetas` no-op. Full suite:
  855 pass + 1 skip.

* **No codegen changes.** The snapshot is
  computed at runtime from the existing
  `EntityMeta` list. The codegen did not
  need to be touched. The
  `d_rocket_builder` 1.2.0 release is a
  no-op version bump (per the lockstep
  convention established in 1.1.1).

## [1.1.1] — 2026-06-15

Patch release. Three production-readiness fixes
that close the data-loss and data-integrity risks
flagged by an external review of d_rocket for a
clinical-scenario use case.

* **Sync queue is now persisted.** Before
  1.1.1, the pending sync queue was a
  `List<SyncChange>` in memory inside
  `DbContext`. A crash between
  `saveChangesAsync()` and `syncAsync()` lost
  every queued change. Fix: a new internal
  `SyncQueueStore` backs the queue with a
  `d_rocket_sync_queue` table in the same
  database as the user data (so it picks up
  SQLCipher encryption for free when the main
  DB is encrypted). `saveChangesAsync` inserts
  the queued change inside the same
  transaction as the data write; on
  `syncAsync` success the rows are deleted in
  a transaction; a failed sync leaves the
  rows for the next call to retry. A
  `maxQueueSize` cap (default 10,000 rows)
  drops the oldest rows when the cap is
  exceeded and logs a warning. No new
  parameters on `Db.open` / `Db.inMemory` /
  `Db.saveChangesAsync` / `Db.syncAsync` —
  the persistence is fully transparent.
  Existing callers get it for free. New
  public API: `Db.pendingSyncChanges()` is
  now an async getter that hydrates from the
  persistent store on first call.

* **FK enforcement is now on by default.**
  `PRAGMA foreign_keys = ON` is emitted on
  every `Db.open()` (in `SqliteQueryProvider`
  in both the `inMemory` and `file`
  factories). SQLite ships with FK
  enforcement off for backwards
  compatibility; without the PRAGMA,
  `FOREIGN KEY (col) REFERENCES table(col)`
  clauses in `CREATE TABLE` are parsed and
  stored but never enforced at runtime.
  This was a silent data-integrity risk: a
  row could be inserted with a dangling
  reference and the constraint violation
  would only surface if a tool happened to
  re-enable FKs. The codegen has been
  emitting `REFERENCES` clauses correctly
  for `@ForeignKey` since 1.0; the bug was
  that the engine was not enforcing them by
  default. The PRAGMA is a no-op when the
  schema has no FK clauses.

* **Two existing tests updated.** The
  `relations_test.dart` and `include_test.dart`
  cases were inserting rows with dangling
  FKs (e.g. a sale with `book_id = 999` when
  no such book existed), relying on the
  broken default. The inserts are updated to
  reference real rows, with a comment
  explaining why.

* **Tests added.** 4 new cases in
  `test/sqlite/foreign_keys_enforcement_test.dart`
  (the PRAGMA is set after every open, on
  both factories, and an INSERT with a
  dangling FK raises `SqliteException` —
  the load-bearing test that would silently
  pass if the PRAGMA were missing).
  2 new cases in
  `test/sync/persistent_sync_queue_test.dart`
  (the file-backed round-trip and the
  schema shape). 6 new cases in
  `test/orm/migration_ddl_includes_indexes_test.dart`
  (in `d_rocket_builder`, the codegen side
  of the fix). Total: 12 new cases across
  the two packages. 828 + 1 skipped.

## [1.1.0] — 2026-06-15

Minor release. Expands the SQLCipher password
support landed in 1.0.5 with the four pieces the
ecosystem needs to make encryption actually
deployable: typed tunables, an async key source,
a key-rotation helper, and a redactor for
accidental log leaks.

* **`EncryptionConfig` — typed SQLCipher
  tunables.** A new `EncryptionConfig` class is
  passed via `encryptionConfig:` on `Db.open` and
  `Db.inMemory`. It wraps the four SQLCipher
  PRAGMAs a security-conscious app most commonly
  tunes: `kdfIterations` (default 256,000 →
  `PRAGMA cipher_default_kdf_iter`), `pageSize`
  (default 4096 → `PRAGMA cipher_page_size`),
  `hmacUse` (default `true` → `PRAGMA
  cipher_use_hmac`), and `memorySecurity`
  (default `true` → `PRAGMA cipher_memory_security`).
  The four PRAGMAs are applied right after
  `PRAGMA key` in the order SQLCipher requires,
  and the config is validated at construction:
  a bad `kdfIterations` or `pageSize` raises
  `ArgumentError` before the engine is touched.
  The default config matches SQLCipher 4.x
  defaults, so callers that pass the config
  without tuning any value get the same behavior
  as 1.0.5.

* **`KeyProvider` — async password source.** A
  new `KeyProvider` abstraction lets the encryption
  password come from any async store (typically
  the platform secure storage) instead of being
  passed as a literal `String`. `Db.open` and
  `Db.inMemory` accept `keyProvider:` (mutually
  exclusive with `password:`); the value is awaited
  once per open and held in memory for the lifetime
  of the connection. `d_rocket` does not cache
  across opens, so rotating the key in the keychain
  takes effect on the next `Db.open`. Two built-in
  providers ship: `StaticKeyProvider` (literal in
  memory; for tests) and `CallbackKeyProvider`
  (wraps an async function; for instrumentation
  or non-`String` sources). Consumers integrating
  with `flutter_secure_storage` (or any other
  vault) implement the `KeyProvider` interface in
  five lines on the application side, so the
  production code can declare the dependency
  without taking a Flutter-specific dep.

* **`Db.changePassword()` — key rotation.** A new
  `db.changePassword(newPassword: …)` method wraps
  `PRAGMA rekey` with the same single-quote escape
  used by the open path. The new key can also be
  supplied via `newKeyProvider: …`; the two are
  mutually exclusive. The current connection stays
  open across the rekey (the engine re-encrypts
  the page cache on the next write). The rekey
  is applied to every page, so for a multi-megabyte
  database it can take a few hundred milliseconds.
  Replaces the "call `PRAGMA rekey` through the
  provider" workaround documented in the 1.0.5
  FAQ.

* **`redactPragmaKey()` — safe SQL logging.** A
  new top-level `redactPragmaKey(String sql)`
  function replaces the literal value of any
  `PRAGMA key = '...'` or `PRAGMA rekey = '...'`
  in the input with `'***'`. Case-insensitive,
  whitespace-tolerant, and correctly handles the
  single-quote escape d_rocket uses internally.
  Useful for application-level SQL traces when
  the database is encrypted and the password
  must not appear in logs, crash reports, or
  any other observer.

* **FAQ expanded.** The "Security" section in
  `doc/13-faq.md` now also covers `KeyProvider`
  with a `flutter_secure_storage` example,
  `EncryptionConfig` with the four PRAGMAs and
  the `pageSize` migration caveat, the new
  `changePassword` flow (replacing the
  "do-it-yourself through the provider" recipe
  from 1.0.5), and `redactPragmaKey` for log
  sanitization. The threat model entry from
  1.0.5 is unchanged.

* **New tests** in
  `test/sqlite/encryption_ecosystem_test.dart`
  (29 cases): EncryptionConfig validation
  (defaults, tuned values, bad inputs, every
  documented power-of-two pageSize), built-in
  KeyProviders, mutual exclusion and empty-key
  rejection on `Db.open`, `Db.changePassword`
  argument validation, and the full
  `redactPragmaKey` redaction matrix
  (simple, escaped quote, case, whitespace,
  multi-statement, unrelated SQL, empty
  string). All tests run on the dev machine
  with no `libsqlcipher` installed.

* **Boxed `LoggingInterceptor`.** A new
  `LoggingInterceptor` in `lib/src/rest/`
  implements `RestInterceptor` and writes one
  line per request, response, and error to a
  caller-supplied sink (e.g. `print`,
  `developer.log`). The default configuration
  is conservative (method, URL, status — no
  headers, no bodies) so it is safe to drop in
  production without exposing secrets. Headers
  and bodies are opt-in via `includeHeaders: true`
  and `includeBodies: true`. When bodies are
  included, the body text is passed through
  `redactPragmaKey` by default — a SQLCipher
  database password that ends up in a request
  body is never written to the log even when
  body logging is enabled. To disable
  redaction, pass `redactBody: (s) => s`.
  Pairs naturally with the 1.0.5
  `redactPragmaKey` utility to keep REST
  tracing safe by default.

* **Typed `ConflictPolicy` hierarchy.** A new
  sealed `ConflictPolicy` class in
  `lib/src/sync/` is the preferred API over the
  bare `ConflictResolver` typedef. Four
  built-in constants are exposed: `lww`
  (alias `serverWins`, remote value wins on
  collisions — the previous default), the
  inverse `clientWins` (local value wins), and
  `custom(resolver)` for user-provided merge
  logic. The factory pairs naturally with the
  existing `MergeStrategies` helpers
  (`preferLocalColumns`, `preferRemoteColumns`,
  `maxOf`). The old `LwwConflictResolver.instance`
  and `CustomConflictResolver.wrap` shims are
  retained for back-compat and behave
  identically to the new `ConflictPolicy.lww`
  and `ConflictPolicy.custom` equivalents.

* **REST and sync docs updated.** The
  Interceptors section in
  `doc/05-layer-2-rest.md` now uses the
  real `LoggingInterceptor(log: ...)` API in
  its example (the old `LoggingInterceptor()`
  no-arg call would not compile against the
  1.1.0 signature) and documents the
  `includeHeaders` / `includeBodies` /
  `redactPragmaKey` opt-in. The conflict
  resolution section in
  `doc/08-layer-5-sync.md` adds a `ConflictPolicy`
  walkthrough alongside the existing
  `ConflictResolver` typedef.

* **New tests** in
  `test/rest/logging_interceptor_test.dart`
  (11 cases): default line shape, opt-in
  headers, opt-in bodies, `redactPragmaKey`
  default, identity-function override, custom
  redactor, and pass-through semantics for
  `onRequest` / `onResponse` / `onError`. In
  `test/sync/conflict_policy_test.dart` (16
  cases): the constant identity (lww ==
  serverWins, lww != clientWins), the merge
  semantics of `lww` and `clientWins` (with
  the empty-payload edge cases), the
  `custom(resolver)` factory (including the
  `MergeStrategies` helpers), and the
  back-compat shims.

* **Runtime observability helpers.** Four
  additive, observability-focused public
  additions that hang off the same "tell me
  the state of this DB" question:

    * `EncryptionStatus` enum in
      `lib/src/sqlite/encryption_status.dart`
      with three values: `plain` (no password
      used), `encrypted` (password used AND
      engine confirmed SQLCipher), and
      `unknown` (password used but the probe
      could not confirm the engine — most
      commonly because the consumer forgot to
      bundle `sqlcipher_flutter_libs` on
      Flutter or `libsqlcipher` on desktop).

    * `isSqlCipherAvailable()` top-level
      function in
      `lib/src/sqlite/sqlcipher_probe.dart`.
      The probe was previously a private
      helper inside
      `test/sqlite/encrypted_db_test.dart`;
      it is now part of the public API. The
      result is cached at the isolate level
      (the cost is paid at most once per
      process). A test-only
      `debugResetSqlCipherProbeCache()` clears
      the cache.

    * `Db.isOpen` getter on `Db`. Thin
      wrapper over
      `SqliteQueryProvider.isOpen` (which
      tracks a `_disposed` flag set by
      `disposeAsync`).

    * `Db.diagnostics()` method on `Db`.
      Returns a `Map<String, Object?>` with
      `isOpen`, `encrypted`, `encryptionStatus`,
      `keySource` (`'password' | 'keyProvider'
      | 'none'`), and `encryptionConfig` (the
      four SQLCipher tunables as a map, or
      `null`). The map is easy to log to JSON,
      post to a debug endpoint, or print. The
      map never contains the resolved password
      — only the key source — so it is safe
      to forward to a server-side audit log.

  `Db` is now constructed with the original
  `password` / `keyProvider` /
  `encryptionConfig` arguments tracked
  (previously it discarded them after
  resolving the key). The tracking is what
  `diagnostics()` needs; the resolved
  password itself is not stored, to keep the
  key out of long-lived memory.

* **Doc cleanups.** Two small, hygiene-only
  changes bundled with the rest of the
  polish: the Spanish doc comments in
  `lib/src/rest/interceptor.dart` and
  `lib/src/rest/error.dart` are translated to
  English (the rest of the codebase is in
  English; these two files were the only
  outliers), and the README bullet that said
  "989 unit and integration tests" is updated
  to the actual current count. The FAQ gains
  two new entries under the Security section:
  "How do I check whether the engine is
  actually SQLCipher?" (about
  `isSqlCipherAvailable`) and "How do I tell,
  at runtime, whether my DB is encrypted?"
  (about `Db.diagnostics` and
  `EncryptionStatus`).

* **New tests** in
  `test/sqlite/encryption_ecosystem_test.dart`
  (10 new cases): `Db.isOpen` (open + closed),
  `Db.diagnostics` (plain, password,
  keyProvider, config, closed, status with
  or without SQLCipher), and
  `isSqlCipherAvailable` (cached value, debug
  reset). The full
  `encryption_ecosystem_test.dart` file goes
  from 29 to 39 cases.

No breaking changes; the `password:` parameter
from 1.0.5 is unchanged. `keyProvider:`
is mutually exclusive with `password:` (passing
both raises `ArgumentError`). The full 1.0.5
test suite (756 tests) still passes, plus the
29 new ones, plus the 1 libsqlcipher round-trip
test that is skipped without the engine.

## [1.0.5] — 2026-06-15

Patch release. Adds optional, end-to-end encryption
of the local SQLite database via SQLCipher. Existing
callers that do not opt in are unaffected.

* **Encrypted database support.**
  `Db.open` and `Db.inMemory` now accept an optional
  `password` parameter that is forwarded to the
  underlying SQLite engine as `PRAGMA key` after
  open. The same parameter is exposed on
  `SqliteQueryProvider.file` and
  `SqliteQueryProvider.inMemory` for advanced users.
  The default (`password: null`) preserves the
  1.0.x behavior — plain SQLite, no key — so this
  change is fully backward compatible.

* **Single-quote escaping.** Passwords that contain
  `'` characters are escaped by doubling
  (`O'Brien` → `O''Brien`) before being interpolated
  into the `PRAGMA key = '...'` literal. The escape
  is applied by a single private helper,
  `SqliteQueryProvider._applyPragmaKey`.

* **Open-time wrong-password detection.** After
  running `PRAGMA key`, the provider issues a
  verification query
  (`SELECT count(*) FROM sqlite_master`) and closes
  the connection with a `DatabaseException` if the
  first encrypted page cannot be decrypted. The
  exception message is explicit about the three
  possible causes (wrong password, non-SQLCipher
  file, engine is not SQLCipher) and links to
  `doc/13-faq.md` for the engine setup. This avoids
  the alternative failure mode where the database
  appears to open successfully and then returns
  garbage on the first read.

* **Engine responsibility is the consumer's.**
  `d_rocket` does not bundle a SQLCipher build.
  The consumer installs `sqlcipher_flutter_libs`
  on Flutter, or `libsqlcipher` system-wide on
  desktop, and the `PRAGMA key` is then effective.
  A vanilla SQLite engine silently ignores
  `PRAGMA key`, so the parameter is a no-op
  without a SQLCipher native library. The
  documentation in `doc/13-faq.md` (new "Security"
  section) covers the platform setup in detail.

* **New tests** in
  `test/sqlite/encrypted_db_test.dart`:
    * The `password` parameter is accepted on
      `Db.open`, `Db.inMemory`,
      `SqliteQueryProvider.file`, and
      `SqliteQueryProvider.inMemory`
      (compile checks).
    * A password containing a single quote is
      escaped and does not produce a syntax error.
    * Opening without a `password` continues to
      work (back-compat, no behavior change).
    * An end-to-end round-trip
      (open → `CREATE TABLE` → `INSERT` → close →
      reopen → read) and a wrong-password
      rejection are gated on a runtime probe for
      `libsqlcipher`; on hosts without the engine
      they are skipped with an explanatory message.

* **Cookbook recipe rewritten.** The "Database
  encryption (SQLCipher)" entry in
  `doc/12-cookbook.md` previously documented an
  `SqliteEncryption(...)` API that does not exist
  in the package; the recipe has been rewritten
  to use the actual `password:` parameter on
  `Db.open`, and now links to the Security
  section of the FAQ for the engine setup and
  the `PRAGMA rekey` recipe.

* **Threat-model section added to the FAQ.**
  `doc/13-faq.md` now has a "What does SQLCipher
  protect against — and what doesn't it?" entry
  that enumerates the realistic protection
  boundary (file at rest, backups, page HMAC,
  weak-password brute force) and the realistic
  non-protection boundary (root on a running
  device, the keychain itself, data in transit,
  the application process, side channels, a
  stolen unlocked device). The short mental
  model at the end ("SQLCipher makes a copied
  file unreadable without the key") is the line
  the docs want a security reviewer to walk away
  with.

## [1.0.4] — 2026-06-14

Patch release. Lifts the restriction
that primary keys in `@Table` entities had
to be `int`. UUID (and other non-`int`)
primary keys are now supported, and
auto-incrementing `String` PKs are filled
with a UUID v4 at INSERT time.

* **Non-`int` primary keys (DDL).**
  `EntityMeta._columnDdl` in
  `lib/src/orm/entity_meta.dart` previously
  emitted `INTEGER PRIMARY KEY` for every
  primary key, regardless of the field's
  Dart type. A
  `@PrimaryKey(autoIncrement: false) String id`
  field — the typical UUID pattern —
  therefore generated `id INTEGER PRIMARY
  KEY` in the `CREATE TABLE` DDL, which
  then failed at insert time when a UUID
  string was passed. The DDL now uses the
  field's actual SQLite type for
  non-auto-incrementing PKs, so a `String`
  PK produces `id TEXT PRIMARY KEY`, a
  `DateTime` PK produces
  `started_at TEXT PRIMARY KEY`, and so
  on. `int` PKs with `autoIncrement: true`
  still emit
  `INTEGER PRIMARY KEY AUTOINCREMENT`
  (SQLite's `AUTOINCREMENT` is restricted
  to `INTEGER PRIMARY KEY`, so that branch
  is unchanged). For `isAutoIncrement: true`
  on a non-`int` type, the column is
  `<type> PRIMARY KEY` (no `AUTOINCREMENT`
  keyword) and the runtime fills the value.

* **Auto-incrementing `String` PKs are
  filled with a UUID v4.** When a
  `@PrimaryKey()` (default
  `autoIncrement: true`) is on a `String`
  field and the entity is inserted without
  a value set for that field, `DbSet.insertOne`
  in `lib/src/orm/db_set.dart` now
  generates a UUID v4 via the new
  `generateUuidV4()` helper (also exported
  from the package) and writes it back
  through the codegen-supplied `meta.setId`
  closure. The column DDL is
  `id TEXT PRIMARY KEY` (see above). The
  new helper is backed by `Random.secure()`
  and produces RFC 4122 v4 UUIDs
  (`xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx`
  with `y` in `8`/`9`/`a`/`b`).

* **`@PrimaryKey` docstring updated** in
  `lib/src/orm/primary_key.dart` to
  document the supported field types and
  the `autoIncrement` semantics, including
  the "runtime fills the value for non-`int`
  PKs" behavior.

* **New unit tests** in
  `test/orm_runtime_test.dart`:
    * `String` PK with
      `autoIncrement: true` emits
      `id TEXT PRIMARY KEY` and does not
      emit `AUTOINCREMENT`.
    * `String` PK with
      `autoIncrement: false` (the previous
      patch) still emits
      `id TEXT PRIMARY KEY`.
    * `DateTime` PK emits
      `started_at TEXT PRIMARY KEY`.
    * `generateUuidV4()` returns a valid
      RFC 4122 v4 UUID and consecutive
      calls do not collide.

No behavior change for existing `int` PKs.
For non-`int` PKs the generated
`CREATE TABLE` DDL is now correct instead
of broken, and for
`autoIncrement: true` `String` PKs the
runtime generates a UUID v4 so callers
no longer need to set a value before
`saveChanges`.

## [1.0.3] — 2026-06-14

Patch release. Lifts the restriction that
primary keys in `@Table` entities had to be
`int`. UUID (and other non-`int`) primary
keys are now supported.

* **Non-`int` primary keys.** `EntityMeta._columnDdl`
  in `lib/src/orm/entity_meta.dart` previously
  emitted `INTEGER PRIMARY KEY` for every
  primary key, regardless of the field's
  Dart type. A `@PrimaryKey(autoIncrement: false)
  String id` field — the typical UUID pattern
  — therefore generated `id INTEGER PRIMARY KEY`
  in the `CREATE TABLE` DDL, which then failed
  at insert time when a UUID string was passed.
  The DDL now uses the field's actual SQLite
  type for non-auto-incrementing PKs, so a
  `String` PK produces `id TEXT PRIMARY KEY`,
  a `DateTime` PK produces `created_at TEXT
  PRIMARY KEY`, and so on. `int` PKs with
  `autoIncrement: true` still emit
  `INTEGER PRIMARY KEY AUTOINCREMENT` (SQLite's
  `AUTOINCREMENT` is restricted to `INTEGER
  PRIMARY KEY`, so this branch is unchanged).

* **`@PrimaryKey` docstring updated** in
  `lib/src/orm/primary_key.dart` to document
  the supported field types and the
  `autoIncrement` semantics.

* **New unit test** in
  `test/orm_runtime_test.dart` covering
  `String` and `DateTime` primary keys.
  Existing `int` PK tests are unchanged and
  still pass.

No runtime behavior changes for `int` PKs.
For non-`int` PKs the generated `CREATE TABLE`
DDL is now correct instead of broken.

## [1.0.3] — 2026-06-14

Patch release. Two changes:

* **`CREATE TABLE` now uses `IF NOT EXISTS`.**
  `EntityMeta.createTableDdl()` in
  `lib/src/orm/entity_meta.dart` previously
  emitted `CREATE TABLE $tableName (`
  unconditionally. On a fresh database this is
  fine, but any re-run of the migration on an
  existing database (e.g. a development
  reset that left tables behind, or a hot-reload
  in Flutter) threw `SqliteException(1):
  table X already exists`. The 3 unit tests
  that asserted the old `CREATE TABLE X` prefix
  were updated to assert the new
  `CREATE TABLE IF NOT EXISTS X` prefix. The
  behavior change is purely additive — the
  fresh-install path is unchanged (SQLite
  creates the table), and the re-run path is
  now a no-op (SQLite sees the table and
  skips).
* **README doc links dropped the
  `packages/d_rocket/` prefix.** The 14 doc
  links in the README's "Docs" section (and
  the 3 inline cross-references) pointed to
  `packages/d_rocket/doc/` in the monorepo.
  They now point to `doc/` at the repo root
  (e.g.
  `https://github.com/torogoz-tech/d_rocket/blob/main/doc/01-overview.md`).
  This is the URL shape the project README
  ships with on pub.dev.

No API or behavior changes.

## [1.0.2] — 2026-06-13

Patch release. Fixes the README's doc-link index
on the **published package** (the pub.dev tarball
includes the README, so the 1.0.1 fix only landed
on GitHub). The 1.0.2 tarball carries the same
README fix as GitHub commit `c716699`.

* **14 doc links in README** pointed to
  `blob/main/doc/0X-...` at the repo root, but
  the docs actually live under
  `packages/d_rocket/doc/0X-...` (the repo is a
  monorepo with the d_rocket package under
  `packages/`). All 14 now have the correct
  `packages/d_rocket/` prefix.
* **2 stale names** in the "Docs" section survived
  the v1.0.0 rename: `@RocketTable` → `@Table`
  in the Layer 4 bullet, and the CLI tools
  `d_rocket:rocket_migration` / `d_rocket:rocket_closure`
  → `d_rocket:migration` / `d_rocket:closure`.

The 17 remaining `@Rocket*` / `d_rocket:rocket_*`
references in the README are the rename-mapping
table (lines 79-86) and the CHANGELOG entries —
intentional historical record.

## [1.0.1] — 2026-06-13

Patch release. No API changes. Fixes the
pub.dev scoring report and the doc link index.

* **Moved `lib/example/bookstore.dart` and
  `lib/example/quickstart.dart` to `example/`.**
  Both files require the codegen output to compile
  (they import `d_rocket_registry.g.dart` and
  `bookstore.g.dart`), which made pana fail the
  static-analysis check on the published tarball
  (5 errors, all `URI_HAS_NOT_BEEN_GENERATED` /
  `UNDEFINED_FUNCTION`). Files in `example/` are
  not analyzed by pana, so the score recovers.
  The codegen-emitted central registry
  (`lib/d_rocket_registry.g.dart`) was patched
  to import the example from its new location.
  The two test files that imported the example
  via `package:d_rocket/example/bookstore.dart`
  were updated to use a relative import.
* **README doc-index fixes.** The 14 links in
  the doc index pointed to `/docs/` (with 's');
  the actual folder is `/doc/`. The 3 inline
  doc references pointed to short file names
  (`serialization.md`, `rest.md`, `linq.md`)
  that no longer exist (renamed to
  `04-layer-1-serialization.md`,
  `05-layer-2-rest.md`, `06-layer-3-linq.md` in
  the v0.4 doc reorganization). Also two stale
  identifiers in the overview table and the top
  code sample (`RocketDbContext` → `DbContext`,
  `RocketDb.open` → `Db.open`).
* **CHANGELOG header cleanup.** Removed the
  "— First stable release" subtitle from the
  1.0.0 header to match the version-only
  convention used elsewhere.

## [1.0.0] — 2026-06-12

The first stable, production-ready release of `d_rocket`. The
public API is now frozen within the `1.x` series: minor
versions may add features, patch versions fix bugs, and
breaking changes will trigger a `2.0` bump.

This release consolidates four prior pre-releases (`0.1.0-dev`, `0.3.0-dev`,
`0.4.0-dev`, `0.5.0-dev`) into a single, cohesive
1.0. The SQLite storage engine is now bundled directly in
this package; the `d_rocket_provider_sqlite` companion
package is kept as a thin compatibility shim for projects
that have not yet migrated.

### Breaking changes

* **The `Rocket` prefix is gone from the public
  API.** Every public type and every CLI command
  has been renamed. The old `RocketTable` is now
  `Table`; `RocketDbContext` is `DbContext`; the
  CLI command `d_rocket:rocket_migration` is now
  `d_rocket:migration`; etc. The full mapping is
  in the README's "Breaking changes in v1.0 — the
  rename" section. The annotation `@RocketMigration`
  is now `@Migration`; the abstract base class that
  the codegen-emitted migration subclass extends
  is `MigrationBase` (the two names are deliberately
  distinct to avoid a same-library collision with
  the annotation). Codegen output is regenerated
  from scratch on every build, so users that ran
  `build_runner` on the pre-release will need a
  one-time `dart run build_runner build
  --delete-conflicting-outputs` after upgrading.

### Highlights

- **One package, one mental model, one generator.** Annotation-
  driven serialization, REST, LINQ, and ORM share the same
  design vocabulary, error model, and `initializeD()` wiring.
- **Async-first throughout.** Every terminal query operator
  has an `*Async_` sibling that returns a `Future`. No
  callback chains.
- **SQLite-bundled.** `RocketDb.open(path: ...)` returns a
  fully-wired database. `package:sqlite3` is the only
  engine shipped out of the box.
- **Offline-first sync & realtime.** `SyncProvider` for
  push/pull pipelines, `WebSocketClient` and
  `ServerSentEventsClient` for typed realtime streams.
- **989 tests across the runtime, the codegen, and the
  SQLite engine** — all passing.

### Added (since 0.4.0-dev)

#### Layer 1 — Serialization

- `@Serializable` with `fromJson` / `toJson` codegen.
- `JsonNaming` policy: `none`, `snakeCase`, `camelCase`,
  `kebabCase`, `pascalCase`.
- `UnknownKeyPolicy`: `ignore` (default, drop unknown keys),
  `strict` (throw), `capture` (route extras to an
  `extra: Map<String, Object?>` field — the class must
  declare one).
- `@JsonKey(name: ..., ignore: ..., requiredKey: ...,
  defaultValue: ..., converter: ..., useEnumIndex: ...,
  unknownEnumValue: ...)` for per-field overrides.
- `Format` (class, not enum): `Format.trim()`,
  `Format.uppercase()`, `Format.lowercase()`,
  `Format.date('yyyy-MM-dd' | 'iso8601')`,
  `Format.custom(name)`, `Format.customWith(type)`.
- `@SerializableUnion` for sealed sum types with
  discriminator dispatch.

#### Layer 2 — REST

- `@RestClient` with `@HttpGet` / `@HttpPost` / `@HttpPut` /
  `@HttpPatch` / `@HttpDelete` / `@HttpHead`.
- Parameter binding: `@Path`, `@Query`, `@Header`, `@Body`,
  `@Field`, `@Part`, `@RawBody`.
- `RestConfig` for one-place resilience configuration.
- `RetryPolicy` with `Backoff.exponential` / `Backoff.fixed`
  / `Backoff.linear`.
- `RateLimit(requestsPerSecond: ...)` token-bucket throttle.
- `CircuitBreaker` state machine (`closed` → `open` →
  `halfOpen` → `closed`) with `dRest.circuitState<T>()`.
- `RestInterceptor` interface and `dRest.use(...)` chain
  (auth, logging, tracing, metrics).
- Typed exception hierarchy: `RestHttpException`,
  `NetworkException`, `RestConfigException`.
- `CancelToken` for cancellable requests.
- `Stream<T>` return types for streaming endpoints.

#### Layer 3 — LINQ

- `IQueryable<T>` with deferred execution.
- Operators: `where_`, `ofType_`, `select_`, `take_`, `skip_`,
  `takeWhile_`, `skipWhile_`, `orderBy_`, `orderByDescending_`,
  `thenBy_`, `thenByDescending_`, `distinct_`, `concat_`,
  `union_`, `intersect_`, `except_`, `any_`, `all_`,
  `contains_`, `count_`, `longCount_`, `sum_`, `average_`,
  `min_`, `max_`, `aggregate_`, `first_`, `firstOrDefault_`,
  `single_`, `singleOrDefault_`, `elementAt_`,
  `elementAtOrDefault_`, `toList_`, `toSet_`, `toMap_`,
  `asEnumerable_`, `cast_`, `join_`, `groupJoin_`, `groupBy_`.
- Async terminal operators: `toListAsync_`, `toSetAsync_`,
  `firstAsync_`, `firstOrDefaultAsync_`, `countAsync_`,
  `sumAsync_`, `averageAsync_`, `minAsync_`, `maxAsync_`,
  `anyAsync_`, `allAsync_`.
- `Expr` DSL for expression-tree portability (the same
  `where_(...)` predicate is evaluated in-memory by the
  LINQ provider or pushed down to SQL by the ORM).
- Closure-sugar extensions for prototyping over
  `Iterable<T>`.
- Reactive `watch()` returning a `Stream` for live data.

#### Layer 4 — ORM (SQLite-bundled)

- `@RocketTable('table_name')` for entity declaration.
- `@PrimaryKey(autoIncrement: true)`, `@Column(name: ...,
  nullable: true, unique: true)`.
- Type mapping: `int`, `double`, `String`, `bool`,
  `DateTime` (ISO-8601), `Uint8List` (BLOB).
- `@BelongsTo` and `@HasMany` for navigation properties.
- `RocketDb.open(path: ..., strategy: ...)` /
  `RocketDb.inMemory()`.
- Change-tracked `DbSet<T>`: `add` / `addAsync`,
  `updateWhere` / `updateWhereAsync`, `removeWhere` /
  `removeWhereAsync`.
- `saveChanges()` / `saveChangesAsync()` flushes the change
  set in a single transaction.
- `include_<T>()` codegen for eager-loading related
  entities in one round-trip.
- `asLinqQueryable()` bridge to the SQL LINQ provider.
- Bulk operations: `addAll`, `updateAll`, `removeAll`.
- Reactive queries: `watch()` returns a `Stream`.

#### Migrations

- `Migration` base class with `id`, `version`, `name`,
  `up(exec)`, `down(exec)`.
- `MigrationRunner` for direct execution.
- `MigrationStrategy` with declarative `migrations` list
  AND imperative `onCreate` / `onUpgrade` / `onDowngrade`
  callbacks.
- Automatic upgrade / downgrade detection based on
  `currentVersion()` vs. `targetVersion`.
- `_d_rocket_migrations` table for persisted migration
  history.
- `dart run d_rocket:rocket_migration add <name>` CLI
  scaffolder.
- `dart run d_rocket:rocket_migration doctor` validator.

#### Sync (offline-first)

- `SyncProvider` interface for push / pull pipelines.
- `SyncOp` queue with persistence to SQLite.
- Background flush on table-change watch streams.
- Conflict-resolution policies: `lastWriterWins` (default)
  + `serverWins` + `clientWins` + custom callback.
- Identity persistence for re-attach after process restart.
- Exponential-backoff retry on `NetworkException`.

#### Realtime

- `@WebSocketRoute` for typed WebSocket methods returning
  `Stream<T>`.
- `@SseRoute` for typed Server-Sent Events methods
  returning `Stream<T>`.
- Reconnect with exponential backoff.
- Heartbeat / ping support.

#### Codegen (`d_rocket_builder`)

- `d_rocket:rocket_serializer` builder — emits per-class
  `fromJson` / `toJson` and central `register<X>Serializer`.
- `d_rocket:rocket_rest_client` builder — emits per-interface
  `RestClient` implementations with interceptors, retry, and
  serialization wired in.
- `d_rocket:rocket_table` builder — emits per-class
  `fromRow` and `setId` closures for the ORM.
- Single generated `d_rocket_registry.g.dart` with
  `initializeD()` that registers every annotated class in
  the project.

### Migration from `d_serializer` / `d_rest` 0.x

- `d_serializer` 1.3.0 was absorbed into `d_rocket 1.0`.
  Replace `package:d_serializer/d_serializer.dart` with
  `package:d_rocket/d_rocket.dart`. The annotation API is
  unchanged; the only API renames are `Serializer.fromJson`
  → `Serializer.fromJson<T>` and `Format` import path.
- `d_rest` 0.1.0 was absorbed into `d_rocket 1.0`. Replace
  `package:d_rest/d_rest.dart` with
  `package:d_rocket/d_rocket.dart`. The `@RestClient`
  API is unchanged; resilience config moved from
  `RestClientBuilder` to `RestConfig` and the
  `circuitState<T>()` extension moved to `dRest.circuitState<T>()`.

### Acknowledgements

The API design draws on patterns from several well-known
frameworks: Entity Framework Core (DbContext, change
tracking, Migrations), .NET LINQ (deferred execution,
operator matrix), Retrofit (annotated interfaces), Moshi
and kotlinx.serialization (annotation-driven serialization),
and sqflite (SQLite migration runner).

### License

© Torogoz Tech. Released under the MIT License.
