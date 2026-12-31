# d_rocket — Status

> One-page snapshot of where the framework is today. If you are
> evaluating d_rocket, this is the page to read.

## Where we are

| Metric | Value |
|---|---|
| Current line | **3.0.0** (platform parity implementation) |
| Previous release | 2.7.0 |
| Test suite | Workspace CI passes across the nine active packages; one VM Service test is skipped in a normal test process |
| Analyzer result | Core package analyzers report no issues; `d_rocket_lints` retains informational diagnostics in its analyzer-plugin tests |
| Package versions | 3.0.0 source manifests are coordinated across core, builder, engines, Flutter bindings and lints; DevTools keeps its independent 0.3.0 line |
| Release policy | core and builder are coordinated; bindings, lints and engines advance independently when their APIs require it |
| Source | `github.com/torogoz-tech/d_rocket` |
| pub.dev | Publication is a release gate; this source checkout does not claim that the 3.0.0 family is available until the coordinated upload is verified |

## What d_rocket is (one-liner per layer)

1. **Serialization** — `@Serializable` with `fromJson` / `toJson`, `JsonNaming`, sealed unions via `@SerializableUnion`, per-property formatters, three `unknownKeyPolicy` modes.
2. **REST** — `@RestClient` with retry, rate limit, circuit breaker, response cache, interceptor chain.
3. **LINQ** — deferred `IQueryable<T>` with 35+ operators, push-down to SQL on `DbSet<T>` (sync on SQLite, async everywhere).
4. **ORM (engine-agnostic)** — `DbContext` + `DbSet<T>` with change tracking, code-first `@Migration`, auto-migrator with `pendingSchemaDiff()`, eager-loading `include_<TNav>()`, reactive `watch()`, `DbInterceptor` chain, `redactPragmaKey`.
5. **Sync** — `SyncProvider` + `RestSyncProvider` + persistent identity + push / pull + pluggable conflict resolution.
6. **Realtime** — `@WebSocketClient` + `@SseClient` codegen → typed `Stream<T>` with reconnect + backoff + heartbeat.
7. **Forms** — `@Form` model adapters with typed bindings, synchronous/asynchronous validation, debounce, composite values, REST field errors and submission state.
8. **Trust, Security & Operations** — identity lifecycle, credential refresh, logout cancellation, redaction, health and correlated diagnostics.
9. **Data Contracts & Interoperability** — generated JSON Schema/OpenAPI metadata, deterministic fingerprints and compatibility reports.
10. **State & Presentation** — framework-neutral resource state and lifecycle-safe adapters for REST, ORM, sync, realtime and forms.

## 3.0.0 platform-parity scope

- Framework-neutral resource state and source adapters across REST, ORM, sync,
  realtime and forms.
- Coordinated identity headers, refresh and logout cancellation across REST,
  sync and realtime transports.
- Diagnostics correlation, redaction, snapshots, exporters and health checks.
- Contract fingerprints, compatibility reports, migration guidance and clean
  published-consumer fixtures.
- Five end-to-end proof scenarios built from one annotated model.
- Release-size, startup, memory, CPU, network, wakeup and battery gates remain
  measurement work; no numeric efficiency claim is made here.

## Releases at a glance

### 2.6.0 — reactive REST data and generated value models

- Reactive in-memory REST queries with in-flight deduplication, tag
  invalidation and instance-scoped cache ownership.
- Opt-in generated `copyWith`, equality and JSON Schema metadata.
- Explicit serializer converters and `@JsonKey(readValue: ...)` support.
- Nested form groups, field arrays, composite bindings and REST validation
  diagnostics.
- Realtime delivery queues, channel multiplexing, attachment checkpoints,
  pagination, multipart and OpenAPI metadata improvements.

This version is published and available from pub.dev.

### 2.5.0 — forms, serialization and realtime hardening (historical)

- Asynchronous form validators, validation states, debounce and direct REST
  validation error mapping.
- Detailed generated serialization failures through `SerializationException`.
- UUID validation with optional version restrictions from v1 through v8.
- Dynamic WebSocket authentication headers, bounded reconnection, lifecycle
  states, heartbeat-aware inactivity detection and correlated diagnostics.
- Compatibility workflow for Dart 3.11.5, 3.12.0 and 3.13.0, plus manual
  validation on Web, Android, iOS, macOS and Linux.

This is a historical release note. Current release status is tracked by the
3.0.0 release metadata and the package changelog above.

### 2.4.0–2.4.2 — transport and generic codegen hardening

- Shared transport policies, owned SSE transport shutdown and generic registry
  fixes for external models and opaque `Object?` payloads.

### 2.2.0–2.3.0 — forms and enum contracts

- Model-driven forms, generic/composite bindings and field validation shipped
  in 2.2.0.
- Enum contracts were aligned across JSON, forms, REST and SQLite persistence
  in 2.3.0, including explicit unknown-value policies.

### 2.1.0 — production-readiness consolidation

- Codegen preserves nullability and rejects implicit exact-decimal storage.
- SQLite LINQ, migrations and the migration CLI have regression and smoke
  coverage.
- Sync has explicit retry/idempotency documentation and stable change keys.
- WebSocket/SSE reconnect behavior and the Flutter DevTools diagnostics flow
  are documented and covered by tests.
- `d_rocket_engine_mobile` provides the `connectivity_plus` adapter for
  Flutter applications.

### 2.0.0 — engine-agnostic multi-engine

- **Engine split.** The ORM core is engine-agnostic. The DB facade
  moved to separate packages:
  - `d_rocket_engine_sqlite` — `package:sqlite3` (file + `sqlite::memory:`)
  - `d_rocket_engine_postgres` — `package:postgres` (wire protocol; pure Dart, no FFI)
  - `d_rocket_engine_web` — IndexedDB via `idb_shim` (browser)
- **`EngineRegistry`** holds the active `DbEngine`. Call
  `dRocketSqlite()` / `dRocketPostgres()` / `dRocketWeb()` once at
  app startup; then `Db.open(...)`, `PgDb.open(...)`, or
  `WebDb.open(...)` respectively.
- **`@LintsPlugin` split.** `d_rocket_lints` is a standalone
  package using `analysis_server_plugin` (the new `custom_lint`
  predecessor). Rule codes: `d_rocket_untranslated_closure_linq`,
  `d_rocket_n_plus_one`.
- **Auto-migrator rewrite.** The 1.2.0 `Db.open(entityMetas: [...],
  autoMigrate: true)` flow is gone. The 2.0.0 flow:
  `db.pendingSchemaDiff()` returns the diff; safe changes (CREATE
  TABLE, ADD COLUMN) apply via `db.runAutoMigrations()`; unsafe
  changes (DROP, MODIFY) require a hand-written `@Migration`.
- **Realtime rename.** `@WebSocketRoute` / `@SseRoute` → `@WebSocketClient` /
  `@SseClient` (matches EF Core / Spring style; the previous names
  were kept as typedefs for 1.x source compatibility).

### 1.2.2 — last 1.x release

- Codegen: fixed `analyzer` constraint so consumers can bump.
- Doc: 1.x → 2.0 migration guide published.

### 1.2.0 — auto-migrations (deprecated by 2.0.0)

- The 1.2.0 `Db.open(entityMetas: [...], autoMigrate: true)` API
  was removed in 2.0.0 (replaced by `db.runAutoMigrations()`).

### 1.1.0 (and earlier)

- The 1.0 rename (drop `Rocket` prefix from every public type and
  CLI command name).
- The four legacy packages (`d_serializer`, `d_rest`,
  `d_serializer_builder`, `d_rest_build`) marked deprecated and
  the migration path documented.

## Roadmap (post-2.7.0 candidates)

| Feature | Status | Notes |
|---|---|---|
| `d_rocket_engine_libsql_wasm` | not started | dropped in 2.0.0 (the web engine uses IndexedDB instead). |
| `d_rocket_admin` (DB console UI) | not started | Would be a Flutter web app on top of the engine. |
| Codegen using `package:macros` | not started | Deliberately deferred; `build_runner` remains the supported 3.0.0 codegen path. |
| Form binding | shipped | `@Form` shipped in 2.2.0; asynchronous validation, REST mapping and submission state are in 2.5.0–2.7.0. |
| Postgres/Web parity | partial | SQLite is the reference engine; 2.7.0 measures parity but does not claim full equivalence. |
| Benchmarks vs Drift / EF Core / Hibernate | partial | Cross-engine comparison is not built. |

## Where to read more

- [README](https://github.com/torogoz-tech/d_rocket/blob/main/README.md) — landing page, 10-layer overview.
- [CHANGELOG](https://github.com/torogoz-tech/d_rocket/blob/main/CHANGELOG.md) — every release.
- [ROADMAP](https://github.com/torogoz-tech/d_rocket/blob/main/doc/ROADMAP.md) — historical phases + post-2.0 candidates.
- [BUG_REVIEW](https://github.com/torogoz-tech/d_rocket/blob/main/doc/BUG_REVIEW.md) — bugs found and fixed (1 through B-09, all closed as of 1.2.1; B-21/22/23/24/25/27/28 fixed at 2.0.0).
- [FAQ](https://github.com/torogoz-tech/d_rocket/blob/main/doc/13-faq.md) — common questions.
- [doc/](https://github.com/torogoz-tech/d_rocket/tree/main/doc/) — the full reference (overview, quickstart, installation, ten layer guides, migrations, CLI, cookbook, FAQ, architecture).
