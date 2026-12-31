# d_rocket 3.0.0 Platform Parity Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Complete d_rocket's ten-layer data platform by approaching the individual capabilities of Drift, Dio, Freezed, reactive_forms and PowerSync while preserving one coherent contract, removing application boilerplate and demonstrating measurable integration and resource-efficiency benefits.

**Architecture:** Keep the existing repository and package topology. The `d_rocket` package remains the home of serialization, REST, LINQ, ORM contracts, sync, realtime, model-driven forms, Trust/Security/Operations and the framework-owned state machine. `d_rocket_builder`, the database engines, `d_rocket_flutter`, `d_rocket_lints` and `d_rocket_devtools_extension` evolve in their existing repositories; no `d_rocket_sync` package and no compatibility adapters for competing model libraries are introduced. Layer 10 owns framework-neutral state guarantees and offers optional Flutter bindings, but never depends on Bloc, Riverpod or Provider.

**Tech Stack:** Dart 3.11–3.13 compatibility, Flutter stable, `build_runner`, existing d_rocket codegen, SQLite as the authoritative LINQ push-down engine, existing Postgres/Web engines, Flutter DevTools extension, and the current package CI matrix.

**Spec:** This plan is the approved scope derived from the 3.0.0 parity discussion. It supersedes the earlier hypothetical package split and excludes Freezed/json_serializable/dart_mappable interoperability. Layer 10 is the final planned core layer for state orchestration.

## Global Constraints

- Keep the current package and repository set; do not create `d_rocket_sync`.
- Keep synchronization in Layer 5 of `d_rocket`.
- Keep the core data-layer independent from Flutter widgets and state-management packages.
- Layer 10 must be usable without Flutter and without Bloc, Riverpod or Provider.
- State transitions must be deterministic, observable and lifecycle-safe; a stale request or stream may never overwrite newer state.
- State managers are optional consumers through adapters or callbacks, never required dependencies of `d_rocket`.
- Preserve the simple path: one domain model, one annotation, one generated registry, one documented setup.
- Advanced behavior must be opt-in and have safe defaults.
- SQLite remains the reference engine for LINQ push-down; do not claim unsupported Postgres/Web parity.
- Do not require manual adapters for normal d_rocket models, forms, sync or realtime use.
- Respect the one-class/one-enum/one-explicit-functionality file convention.
- Every public API change requires focused tests, API documentation and an English changelog entry.
- Version 3.0.0 may contain deliberate breaking changes, but every one requires a migration note and a generated-fixture check.
- The release must prove its simplicity with measurable end-to-end examples, not only isolated unit tests or generated API snapshots.
- Any claim that d_rocket produces lighter apps or lower battery usage must be backed by reproducible workload, size, memory, CPU, network and lifecycle measurements.

## Review Focus

- A model with nested nullable, generic, enum, UUID, decimal and DateTime fields must preserve its declared type through JSON, REST, Forms and SQLite.
- A failed or cancelled request must not be retried, replayed or left in an auth-refresh queue after the caller disposes it.
- An offline mutation must survive process restart, preserve ordering/idempotency and expose a deterministic conflict result.
- A realtime connection must not emit stale events after stop/restart, background/foreground transitions or cursor recovery.
- A generated query, migration, form or registry must compile from a clean external consumer using published packages rather than path overrides.

## Scope by Existing Package

| Package | 3.0.0 responsibility |
|---|---|
| `d_rocket` | Core contracts and runtime for serialization, REST, LINQ, ORM, sync, realtime, Forms, Trust/Security/Operations, Data Contracts & Interoperability and State & Presentation; shared diagnostics and transport policies. |
| `d_rocket_builder` | Generated immutable/value helpers, typed SQL/query contracts, richer form/sync/realtime metadata, observability metadata, contract schemas and stronger diagnostics. |
| `d_rocket_engine_sqlite` | Typed raw SQL boundary, SQL validation hooks, query plan inspection, database inspection APIs, isolate/read-pool improvements and advanced SQLite features. |
| `d_rocket_engine_postgres` | Explicit async provider boundaries, typed raw SQL and compatibility tests against shared contracts; no unsupported LINQ parity claim. |
| `d_rocket_engine_web` | IndexedDB-specific query/migration behavior and compatibility tests; no unsupported SQLite SQL claim. |
| `d_rocket_engine_mobile` | Connectivity, lifecycle and platform security signals needed by sync and Trust/Security/Operations. |
| `d_rocket_flutter` | Optional bindings for native Flutter controls, focus/error presentation, lifecycle integration and framework-neutral state projections without owning controls or requiring a state-management package. |
| `d_rocket_lints` | New diagnostics for unsafe query composition, sync contracts, generated-code misuse and expensive runtime patterns. |
| `d_rocket_devtools_extension` | REST/realtime/sync/security/observability timeline, database/query inspection, slow-query diagnostics, redaction review and exportable runtime evidence. |

## Workstreams

### Workstream 1: Models and serialization

- Extend the existing `@Serializable` flags for generated immutable/value models without introducing another model system.
- Add safe nullable-aware `copyWith`, deep-copy support for generated nested values and predictable equality/hash behavior.
- [x] Add generated union pattern helpers where Dart sealed-class pattern matching is insufficient for ergonomic JSON dispatch.
- Add field-level conversion hooks and structured path-aware errors.
- Add regression coverage for generics, nested nullability, defaults, unknown keys, enums, UUIDs, decimals and DateTime.
- Document the migration from mutable models and the opt-in behavior.

**Acceptance:** a single annotated d_rocket model can opt into value semantics, serialize nested generic data and report the exact failing field without manual converters.

### Workstream 2: REST and transfer contracts

- Add an auth-refresh coordinator that queues compatible concurrent requests behind one refresh operation.
- Make retry idempotency, cancellation, timeout and `Retry-After` behavior explicit in one transport policy.
- Add typed result/error helpers while preserving exception-based APIs.
- Add pagination abstractions for page, cursor and link-header contracts.
- Add resumable upload primitives and progress/cancellation parity with downloads.
- Add cookie, proxy, adapter and certificate-policy extension points without forcing platform dependencies into core.
- Add multipart, streaming, binary and RFC 9457 regression fixtures.

**Acceptance:** a REST client can use one generated contract for JSON, multipart, paginated, streamed and resumable operations with no per-endpoint transport boilerplate.

### Workstream 3: LINQ and SQL depth

- Define the supported SQL subset and expose typed raw SQL for operations outside the LINQ translator.
- Add SQLite support for CTEs, window functions, full-text search, views and named queries where the provider can guarantee correctness.
- Add typed projections for raw SQL results and a query composition boundary between `Expr` and SQL fragments.
- Add query batching and explicit transaction integration.
- Add compile-time or build-time diagnostics for unsupported expressions, not only runtime failures.
- Keep Postgres/Web support honest and test the shared contract independently.

**Acceptance:** SQLite consumers can use LINQ for common queries and typed SQL for advanced queries without dropping to untyped maps or duplicating model mapping.

**Local implementation evidence:** `EnumerableQueryProvider` evaluates scalar
expressions and source-bound predicate expressions without an unimplemented
runtime path. `Expr.nullSafe(...)` shares the `RecordLike`/map member dispatcher
used by normal member access, so nullable nested models are safe in memory.
Focused LINQ tests cover both contracts; SQLite remains the authoritative
push-down engine.

### Workstream 4: ORM and SQLite operations

- Add database inspection APIs for tables, indexes, columns, migrations and relationships.
- Add a read/write isolation strategy and document when to use pools or isolates.
- Add first-class views, triggers, custom functions and prepared/batched operations where supported.
- Add migration preview, rollback diagnostics and data-integrity checks.
- Expose query-plan metadata through a stable diagnostic contract consumed by DevTools.
- Define the encryption boundary and platform setup for SQLCipher without hiding native requirements.

**Acceptance:** a developer can inspect, explain, migrate and troubleshoot a SQLite database from d_rocket tooling without writing a separate diagnostic utility.

### Workstream 5: Layer 5 synchronization

- Evolve the existing `SyncProvider`, `RestSyncProvider`, queue and conflict contracts; do not create a new package.
- Add durable offline mutation replay with ordering, idempotency keys, priorities and cancellation.
- Add process-restart recovery and explicit auth/logout behavior for queued work.
- Add partial replication filters and tenant/user scopes as runtime contracts.
- Add conflict results for field-level merge, last-write-wins and custom resolvers.
- Add optional vector/causal metadata where it improves deterministic conflict handling, without claiming a general CRDT implementation.
- Add mobile lifecycle triggers through `d_rocket_engine_mobile`; keep OS schedulers optional and explicit.

**Acceptance:** a mutation created offline can be persisted, replayed after restart, observed, retried safely and resolved deterministically without application-specific queue code.

**Local implementation evidence:** the web engine now exposes
`IndexedDbSyncStateStore`, a browser-native `SyncStateStore` implementation.
It transactionally persists client identity and watermark, survives close and
reopen, registers logout cleanup and passes both in-memory and real Chrome
IndexedDB tests. The core `FileSyncStateStore` remains a VM/server
implementation because it cannot depend on `dart:io` in browser builds.

### Workstream 6: Realtime transports

- Keep the existing WebSocket/SSE reconnection contracts and add lifecycle-safe background/foreground transitions.
- Add typed channel/room abstractions, authorization hooks, presence and acknowledgement metadata where the transport supports them.
- Add duplicate detection, ordering, cursor replay and durable outbound queue contracts.
- Add transport adapters only in existing packages or as extensions of the current realtime API; do not add a new repository for every protocol.
- Document explicit boundaries for Socket.IO, MQTT, Phoenix and GraphQL subscriptions if they are not implemented in 3.0.0.

**Acceptance:** a realtime consumer can reconnect, resume, acknowledge and observe a typed stream without stale events or duplicated delivery after lifecycle changes.

**Local implementation evidence:** `RealtimeChannel<T>` now provides bounded
typed delivery, per-operation authorization, duplicate-ID rejection and manual
acknowledgement. `RealtimePresenceTracker` provides immutable room snapshots.
These contracts are protocol-neutral; Socket.IO, MQTT, Phoenix and GraphQL
Subscriptions remain explicit adapter boundaries.


### Workstream 7: Model-driven Forms and Flutter bindings

- Keep validation, parsing and form state in `d_rocket`.
- Extend `d_rocket_flutter` with optional bindings for native text, select, checkbox, date, numeric and file controls.
- Add focus management, first-error navigation and configurable error-display policies without owning widgets.
- Standardize `idle`, `dirty`, `touched`, `validating`, `valid`, `invalid`, `submitting`, `submitted` and `failed` semantics.
- Add localized/parameterized error message contracts while leaving translations to the application.
- Add multi-step form and restoration contracts only if they remain UI-framework-neutral in the core.

**Acceptance:** the developer can bind ordinary Flutter controls to a generated form, submit it, display field/server errors and navigate to the first invalid field without creating one controller per input.

**Local implementation evidence:** `FormStateSnapshot` and
`FormFieldSnapshot` provide JSON-safe restoration, while `FormWizard` and
`FormStep<T>` coordinate asynchronous validation and multi-step navigation
without owning controls or requiring Flutter. Snapshots intentionally exclude
stale validation errors.

### Workstream 8: Diagnostics and DevTools

- Extend the existing diagnostics bridge with correlated REST, ORM, sync and realtime spans.
- Add redaction policies by field, header, query parameter and payload path.
- Add SQLite table/index/migration/query-plan inspection to the existing DevTools extension.
- Add slow-query and retry/auth-refresh visualizations.
- Add export/import of diagnostic sessions for reproducible support cases.
- Add a stable event schema and version it independently from screen layout.
- Add optional OpenTelemetry export hooks without making an observability vendor a core dependency.

**Acceptance:** a developer can trace one logical operation across REST, sync, SQLite and realtime, inspect the relevant payload metadata safely and export the evidence.

### Workstream 9: Codegen, lints and compatibility

- Add generated-contract checks for every new feature and every supported nullability/generic shape.
- Improve source-location diagnostics for invalid annotations and unsupported expressions.
- Add lints for unbounded sync retries, unsafe raw SQL, missing idempotency and
  unhandled server errors, unawaited resource mutations and controllers used
  after disposal, and ignored state errors; enforce stale or missing generated files with the
  generated-output validator in the build gate.
- Add clean external-consumer fixtures that resolve all packages from pub.dev.
- Keep `build_runner` as the supported generator for 3.0.0; evaluate macros separately after the Dart compatibility matrix supports them.
- Verify Dart 3.11, 3.12 and 3.13 plus Flutter stable across the existing CI workflows.

**Acceptance:** a clean consumer can generate, analyze, test and run the framework using published packages without path overrides or manual generated-file edits.

**Local implementation evidence:** `CodegenDiagnostic` now resolves the
declaration source and symbol position from Analyzer fragments. REST, ORM and
serializer diagnostics, plus form and realtime validation errors, use the same
file/line/column format. Builder regression tests verify the resolved source
location and the full builder test suite passes locally.

### Workstream 10: Product surface and release confidence

- Rewrite the primary README around the simple promise: one model, one contract, fewer packages in application code.
- Add complete examples for REST-only, SQLite offline-first, REST + sync, realtime, Forms and a combined production app.
- Add feature comparison tables that state where d_rocket is stronger, equal, partial or intentionally out of scope.
- Add benchmarks against Drift, Dio and Freezed only for comparable operations; never use synthetic benchmarks as a universal claim.
- Add five complete, runnable proof scenarios built from the same annotated domain model: a REST screen, an offline-first SQLite screen, a form that displays backend field errors, a realtime connection and a stateful operation with loading/refresh/error/cancellation semantics.
- Measure each proof scenario against an equivalent conventional stack for generated application code, binary size, startup time, peak memory, CPU time, network requests, background wakeups and battery impact under a documented workload.
- Measure binary impact at three levels: minimal `d_rocket` serialization/REST usage, SQLite/offline-first usage and the complete stack including sync, realtime, Forms, Flutter bindings and DevTools integration.
- Produce Android release APK/AAB size reports with `flutter build appbundle --analyze-size` or the equivalent ABI-specific release build, and inspect package attribution with the Flutter DevTools App Size tool.
- Produce iOS release/App Thinning size reports from the Xcode archive and separate compressed download size from installed size; never compare a debug build or an unsplit multi-ABI APK with a store-delivered artifact.
- Compare each layer against an equivalent conventional implementation with the same assets, Flutter engine, architectures, optimization flags and generated application behavior; report both absolute size and incremental size attributable to d_rocket.
- Publish the benchmark methodology, device/OS/Flutter/Dart versions, build mode, workload, sample size and raw results; report neutral, equal and unfavorable results instead of selecting only favorable measurements.
- Distinguish framework overhead from application code and from engine/runtime costs; do not attribute an improvement to d_rocket without an equivalent baseline.
- Add a battery-efficiency guide covering polling versus event-driven realtime, sync scheduling, retry backoff, SQLite batching, lifecycle cancellation and diagnostic redaction.
- Add a release checklist that removes stale `Unreleased`, `not published`, `not pushed` and `release candidate` claims after publication.
- Require English documentation, synchronized changelogs, package metadata checks and pub.dev/GitHub verification before release.

**Acceptance:** a new developer understands the value proposition, installs only the existing packages needed for the selected layers and can complete a supported scenario from the README without hidden setup. The release also contains the five measurable proof scenarios and a reproducible efficiency report; any claim of lower battery use or smaller applications is explicitly tied to observed measurements and workload limits.

### Workstream 11: Layer 8 — Trust, Security & Operations

- Define the core `IdentitySession`, credential and authentication-state contracts without depending on a specific identity provider.
- Add a coordinated credential provider used by REST, SSE, WebSocket and sync transports.
- Add single-flight token refresh, request queuing and deterministic failure behavior for concurrent `401` responses.
- Add explicit logout semantics that cancel pending requests, stop realtime connections, clear sync queues when configured and remove sensitive in-memory state.
- Add secure-storage capabilities through the existing platform package boundary; the core must remain usable in pure Dart and test environments.
- Add credential rotation, expiry inspection, tenant/user scope and authorization metadata contracts.
- Add optional request signing/DPoP and certificate policy hooks without forcing cryptography or platform APIs into every consumer.
- Add encryption/redaction policies for persisted sync state, diagnostic events, cache entries and DevTools payloads.
- Define a shared event, metric, span and correlation contract in `d_rocket` for REST, ORM, sync, realtime, Forms and identity operations.
- Add structured lifecycle events for requests, retries, circuit breakers, migrations, queries, queue operations, authentication refresh and realtime connections.
- Add duration, payload-size, retry-count, queue-depth and failure metrics without retaining sensitive payloads by default.
- Add configurable exporters for logs and OpenTelemetry while keeping vendor SDKs outside the core dependency graph.
- Add health/readiness contracts for engines, sync providers, identity sessions and realtime connections.
- Add diagnostic snapshots that can be exported, replayed in tests and imported into DevTools.
- Add slow-request, slow-query, stalled-sync and reconnect-loop thresholds with deterministic event classification.
- Add generated operation names and source locations where codegen can identify the originating model, client or query.
- Extend `d_rocket_devtools_extension` with a unified timeline, filters, correlation navigation, health status and snapshot import/export.
- Add security diagnostics that report category and outcome without exposing tokens, secrets or sensitive payloads.
- Add lints and validation for missing correlation context, unbounded diagnostic payloads and accidental secret logging.
- Add threat-focused tests for token leakage, refresh races, logout races, stale credentials, replayed requests and cross-tenant data access.
- Add observability tests for correlation, redaction, sampling, snapshot replay and exporter failure.

**Acceptance:** one Trust/Security/Operations contract can protect REST, sync and realtime, recover from expired credentials, perform a complete logout, correlate a logical operation across the data layer and avoid leaking secrets in memory, persistence, logs or DevTools.

### Workstream 12: Layer 9 — Data Contracts & Interoperability

- Make the annotated d_rocket model the canonical source for JSON Schema, OpenAPI metadata, REST contracts, sync envelopes and realtime event contracts.
- Generate versioned schemas and compatibility fingerprints from the existing builder without introducing a second model language.
- Add contract validation for requests, responses, pagination, multipart metadata, enums, UUIDs, DateTime, Decimal and nullable fields.
- Add breaking-change detection for removed fields, changed nullability, enum changes, incompatible type changes and endpoint contract changes.
- Add import/export for OpenAPI and JSON Schema while preserving d_rocket annotations as the source of truth after import.
- Add consumer/provider contract-test fixtures that run without network calls and can be executed from published packages.
- Add migration guidance for contract versions and deprecation windows.
- Map RFC 9457 problem details and validation errors back to generated model and field paths.
- Add contract reports to DevTools and CI, including machine-readable output for release gates.
- Document the boundary: this layer validates application contracts; it does not generate or own backend implementations.

**Acceptance:** one d_rocket model can produce a versioned, validated and testable contract for REST, sync, realtime and documentation without manually maintaining duplicate schemas or DTO definitions.

### Workstream 13: Layer 10 — State & Presentation

Layer 10 is a framework capability, not a dependency on a particular state-management ecosystem. Its purpose is to make the state of a data operation safe and complete before it reaches a screen, controller or external state manager.

- Define a framework-neutral `ResourceStatus` with at least `idle`, `loading`, `refreshing`, `data`, `stale`, `error`, `submitting` and `disposed` states.
- Define an immutable `ResourceState<T>` that carries the value, previous value when available, error/problem details, timestamps, operation identity, retry metadata and whether the value is stale.
- Define a lifecycle-safe `ResourceController<T>` in `d_rocket` with explicit `load`, `refresh`, `retry`, `invalidate`, `setOptimistic` and `dispose` operations; every operation must return a completion result or an observable state transition without requiring a UI package.
- Guarantee last-operation-wins ordering, cancellation propagation, stale-event rejection, single-flight loading where configured and no emissions after disposal.
- Project REST query cache, ORM `watch()`, sync queues, SSE/WebSocket streams and Form submission into the same state contract without duplicating loading/error/refresh wiring in application code.
- Define optimistic-update and rollback semantics with an operation token, previous-value snapshot and deterministic failure result; do not silently discard a failed optimistic mutation.
- Map RFC 9457 problems and field validation errors to stable state error paths while preserving the original typed error for logging and recovery.
- Add `d_rocket_flutter` bindings for Flutter lifecycle, rebuild notifications, focus/error presentation and restoration, but do not create framework-owned widgets or require Bloc, Riverpod or Provider.
- Add optional, dependency-free bridge contracts so an application can expose `ResourceState<T>` to Bloc, Riverpod, Provider or another manager with a small adapter; the core must remain independent from all of them.
- Add DevTools timeline events for state transitions, cancellations, stale drops, retries, optimistic commits and rollbacks, with payload redaction inherited from Layer 8.
- Add lints for ignored state errors, unawaited mutations, controllers used after disposal and manual loading/error flags that duplicate a generated state contract.
- Document the simple path: annotate the model, obtain a controller, bind an existing Flutter control or consumer, and let the layer own lifecycle and state guarantees.

**Acceptance:** a consumer can load, refresh, invalidate, optimistically mutate and dispose a REST/ORM/sync/realtime/form resource through one deterministic state contract, without writing manual loading/error/cancellation plumbing and without importing Bloc, Riverpod or Provider. A separate adapter can project the same contract into any of those ecosystems without changing the core behavior.

## Release Phases

### Phase 0 — Contract and migration freeze

- [x] Inventory every current public API and generated output.
- [x] Mark breaking changes and define the 2.x → 3.0 migration guide.
- [x] Freeze package names, repository names and dependency ownership; Layer 5
  and competitor interoperability remain inside the existing package topology.
- [x] Add compatibility fixtures before changing implementation.

### Phase 1 — Foundation

- [x] Implement the first framework-neutral state, cancellation and lifecycle contracts in `d_rocket` (`ResourceController`, `ResourceStreamController`, `RestResourceController`, `ResourceState` and `ResourceCancellation`).
- [x] Publish state transitions through the existing diagnostics bridge with redaction inherited from the diagnostics policy.
- [x] Implement the shared lifecycle, correlation, diagnostics snapshot, REST query, ORM, realtime, sync and form state contracts in `d_rocket`.
- [x] Add builder contract fingerprints and compatibility reports for generated metadata.
- [x] Add common published-consumer fixture used by the package compatibility gate.

### Phase 2 — Serialization, REST and Forms

- [x] Deliver the implemented portions of Workstreams 1, 2 and 7 with generated code and Flutter binding tests.
- [x] Validate generated APIs from a clean external package fixture; the pub.dev workflow runs generation, analysis and tests.

### Phase 3 — SQLite, LINQ and ORM

- [x] Deliver the verified SQLite integration, query-plan, migration, schema inspection and advanced CTE/window/full-text/view/trigger coverage.
- [x] Add DevTools database inspection contracts for SQL, table, row count and query plans.

### Phase 4 — Sync and realtime

- [x] Deliver the implemented portions of Workstreams 5 and 6 inside the existing core and engine packages.
- [x] Validate the complete restart, cancellation, background/foreground and duplicate-delivery matrix in the available runtime; the consolidated SSE/WebSocket lifecycle test covers pause/resume, bounded deduplication, logout cancellation and stale-generation rejection. Native OS lifecycle scheduling remains platform-owned.

### Phase 5 — Trust, contracts, tooling and release hardening

- [x] Deliver the implemented portions of Workstreams 8, 9, 10, 11, 12 and 13: state adapters, diagnostics snapshots/correlation, auth refresh coordination, contract compatibility tooling, DevTools categories and English documentation.
- [ ] Complete the external consumer, platform matrix and resource-efficiency benchmark gates for Workstreams 8, 9, 10, 11, 12 and 13; focused security threat coverage is complete for the implemented persistence/cache boundaries. The clean consumer now has both a local temporary-directory gate and a pub.dev workflow with per-package availability diagnostics. PostgreSQL integration passes locally against the CI-equivalent service; remote matrix evidence remains open. The developer-experience benchmark fixtures now run generation, analysis and tests in CI.
- [x] Run focused security tests for credential refresh races, logout and diagnostic redaction; review the remaining threat boundaries for credentials, offline state and realtime.
- [x] Run focused Trust/Security/Operations tests for correlation, redaction, snapshot replay, exporter failure and credential leakage.
- [x] Run contract compatibility tests and breaking-change detection against versioned fixtures; the builder CLI exits non-zero for breaking changes. JSON Schema payload validation is also available as a machine-readable builder CLI gate with stable field paths.
- [ ] Run the complete Dart/Flutter/platform matrix. The workflow is configured for Dart 3.11.5/3.12.0/3.13.0 and Ubuntu/macOS/Windows Flutter smoke jobs. Local Web Chrome, PostgreSQL service, Flutter bindings and DevTools example gates pass. The latest remote runs are still for the independent repositories' 2.7.0 commits, so a 3.0.0 remote matrix result is intentionally not claimed until those changes are pushed.
- [x] Run the clean consumer fixture locally with temporary overrides for the
  coordinated 3.0.0 source line; CI is configured to repeat the same fixture
  against pub.dev after the coordinated upload.
- [ ] Audit all documentation and changelogs after publication.

## Definition of Done

- [x] All public APIs have English documentation and migration notes. The nine
  active package entrypoints pass `dart doc --validate-links`; the historical
  2.x surface is covered by `doc/2-x-api-compatibility.md` and the migration
  guide.
- [x] No new package repository was introduced for Layer 5 or competitor interoperability.
- [x] Core, builder, SQLite, Web, Flutter, mobile and DevTools tests pass in their available local environments; Postgres integration remains skip-gated without a local server.
- [x] Generated fixtures compile from clean sources after repository-wide
  build_runner regeneration and package analysis/test runs.
- [x] SQLite query-plan, migration, schema inspection and advanced CTE/window/full-text/view/trigger behavior is covered by integration tests.
- [x] Offline sync survives restart and exposes deterministic conflict outcomes;
  the persistent queue rehydrates after reopen and `lastSyncConflicts` records
  local, remote and applied rows for each resolved conflict.
- [x] Realtime reconnect and cursor behavior is lifecycle-safe across the available lifecycle matrix; consolidated SSE/WebSocket coverage verifies stale-connection rejection, pause/resume cursor preservation, deduplication and logout.
- [x] Trust/Security/Operations provides the coordinated `IdentitySessionManager` contract for REST, sync and realtime headers, refresh and logout, with correlated diagnostics foundations.
- [x] REST OAuth refresh is single-flight and logout clears the configured token store.
- [x] Logout cancels pending work in every implemented transport and clears configured sensitive state deterministically; REST, REST sync, WebSocket sync, both reconnectors, REST query cache, realtime delivery/outbound queues and application-owned participants now have direct identity integration and regression coverage. Native/platform-owned transports remain outside the core lifecycle contract.
- [x] Tokens, credentials and sensitive payloads are redacted from diagnostics and DevTools; persistence/cache boundaries have explicit logout regression coverage for REST cache, file-backed sync state, SQLite queue and tenant-scoped in-memory state. Encryption remains an application/platform storage responsibility.
- [x] Trust/Security/Operations correlates REST, identity, sync, ORM, realtime and Forms without requiring vendor SDKs; the cross-layer correlation and redaction matrix is covered by focused diagnostics tests, while platform/exporter failure gates remain release checks.
- [x] Diagnostics are bounded, redacted, exportable and replayable in tests and DevTools.
- [x] State & Presentation provides the initial deterministic lifecycle-safe state contract for asynchronous operations and REST without requiring Bloc, Riverpod or Provider.
- [x] State & Presentation is connected to REST query cache, ORM, sync, realtime and Forms with source-specific adapters and documented examples.
- [x] Realtime typed-channel, acknowledgement, authorization and presence
  contracts are covered by focused tests and Layer 6 documentation.
- [x] Form restoration and multi-step coordination are framework-neutral,
  support heterogeneous model types and are covered by focused tests and Layer
  10 documentation.
- [x] State transitions reject stale emissions, cancel correctly, preserve typed errors and never emit after disposal in the controller/adaptor suites.
- [x] Optimistic updates have explicit commit, rollback and failure semantics in `ResourceController` tests.
- [x] REST, sync and realtime generated registries expose versioned
  `TransportContract` manifests derived from the existing annotations; JSON
  Schema/OpenAPI model details remain the richer contract artifacts.
- [x] Builder exposes deterministic contract fingerprints and compatibility reports for generated JSON/OpenAPI maps.
- [x] The lints package warns about closure LINQ, N+1 navigation, enum-like
  string patterns, discarded resource operations, dynamically composed SQL,
  unbounded retries, missing sync idempotency and empty REST error handlers;
  post-disposal resource use; generated output is checked by the framework's
  generated-output validator, discarded state errors and duplicated manual
  resource flags are reported. Direct d_rocket diagnostic calls are checked
  for missing correlation, sensitive metadata and unbounded payloads.
- [x] Breaking contract changes are detected by the builder CLI and have migration guidance; CI/publication enforcement remains a release configuration gate.
- [x] Native Flutter controls bind without d_rocket-owned widgets through the existing binding tests.
- [x] The five end-to-end proof scenarios use the same annotated model and avoid repeated manual DTO, mapper, controller and state-plumbing code.
- [x] A Dart-only benchmark harness emits reproducible JSON counters for the five proof scenarios; physical battery, binary-size and device resource measurements remain separate release gates.
- [ ] The release includes minimal, offline-first and full-stack binary-size measurements with Android and iOS store-relevant artifacts. Local Android release artifacts now have a paired conventional baseline; unsigned iOS archives exist, but App Thinning/store artifacts remain open.
- [ ] Binary-size reports distinguish Flutter engine baseline, native libraries, assets, application code and d_rocket packages. Android `--analyze-size` attribution exists locally; iOS attribution remains open until the Xcode Organizer report is available.
- [x] The reported d_rocket size impact is incremental and reproducible for the Android fixture; `tool/ci.sh benchmark-compare` records neutral/unfavorable deltas without making a universal claim. iOS remains a separate open gate until App Thinning artifacts exist.
- [ ] The release includes reproducible measurements for binary size, startup, memory, CPU, network activity, wakeups and battery impact against documented baselines.
- [x] Resource-efficiency documentation distinguishes measured results from architectural expectations and identifies the Android workloads where d_rocket is neutral or less efficient; no cross-platform or battery claim is made without physical evidence.
- [x] Pub.dev dry-runs complete without package-content validation errors. The
  release gate validates all eight archives from clean temporary copies; only
  the expected temporary dependency-override hint remains. Publication and
  post-publication verification are still separate external gates.
- [x] A clean consumer experience gate runs dependency resolution, generation,
  analysis, tests and dependency inspection in a temporary directory; generated
  REST and serializer output is warning-free. The published-consumer workflow
  remains the external pub.dev verification gate.
- [x] Every 3.0 family package has synchronized version, changelog, README and
  release notes; `d_rocket_devtools_extension` intentionally keeps independent
  DevTools versioning and is documented as a companion package.
- [ ] A post-publication audit confirms that no active document claims the release is unpublished.

## Explicit Non-Goals

- Compatibility layers for Freezed, `json_serializable` or `dart_mappable`.
- A hosted synchronization service inside the Dart package.
- A replacement UI widget library or a mandatory dependency on Bloc, Riverpod, Provider or another UI state manager; Layer 10 owns data-operation state and guarantees, while those ecosystems remain optional presentation consumers.
- A mandatory d_rocket widget library.
- Unverified claims of full Postgres/Web LINQ parity.
- Adding packages merely to mirror competitors' package boundaries.

## Architectural Closure

Layer 10 completes the primary d_rocket architecture by closing the remaining
gap between data operations and application state. Layer 8 deliberately
combines Trust, Security and Operations because protection, redaction,
correlation and diagnosis must be designed as one operational contract while
remaining separate internal modules. The architecture is therefore ten layers
with cross-cutting guarantees, not eleven independently numbered concerns.
Layer 10 is intentionally a framework-neutral state contract, not a UI
framework and not an ecosystem replacement. After 3.0.0, new major work
should normally be delivered as improvements, adapters, engine parity,
performance, security hardening, compatibility or tooling rather than as new
core layers. A proposed Layer 11 requires an explicit architectural review
because it would expand the framework's central contract again.
