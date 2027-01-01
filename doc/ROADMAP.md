# d_rocket — Roadmap

> What shipped in 1.x through 2.7.0, and what is included in the
> 3.0.x platform-parity implementation. The 3.x line is the current line; the
> 1.x line is in maintenance mode.

---

## Where we are

| | |
|---|---|
| Current line | [**3.0.3**](RELEASE_3.0.3.md) |
| Previous release | 3.0.2 |
| Test suite | Run `dart test` and enable VM Service separately for the diagnostics test |
| Analyzer warnings | 0 errors; package-specific informational diagnostics are retained in lint fixtures |
| Package versions | Core and builder 3.0.3, SQLite 3.0.2, other engines, bindings and lints 3.0.1 |
| Source | `github.com/torogoz-tech/d_rocket` |
| pub.dev | Verify the package page and coordinated consumer install as part of every release audit |

The five legacy packages (`d_serializer`,
`d_serializer_builder`, `d_rest`, `d_rest_build`, `d_builder`)
are absorbed. They are no longer published; `d_rocket 2.0.0`
is the single source of truth for the data layer. Core and builder are
coordinated; optional bindings, lints and engines have compatible but
independent version lines.

---

## Shipped versions

### 2.7.0 — release hardening

RFC 9457-first problem details, `Retry-After` parsing, transfer-contract
clarification, coordinated package metadata, generated-fixture validation and
an explicit engine compatibility matrix. The candidate also covers form
submission state, realtime envelopes and metrics, generated codegen
diagnostics, payload redaction, SQLite query-plan review and DevTools filters.
This is the previous release baseline for the 3.0.0 platform work.

### 2.6.1 — documentation and release metadata

This patch release translates the public documentation to English, corrects
internal documentation links and aligns package metadata after the 2.6.0
publication. No runtime or code-generation behavior changes.

### 2.6.0 — reactive REST data and generated value models

Reactive REST queries, tag invalidation, generated value helpers, nested form
composition, OpenAPI metadata, realtime delivery queues, attachment
checkpoints and SQLite companion/read-ordering contracts.

### 2.5.0 — forms, serialization and realtime hardening

The 2.5.0 release added async form validation with debounce and
REST error mapping, detailed serializer diagnostics, UUID validation and
robust WebSocket lifecycle/authentication handling. Dart 3.11.5, 3.12.0 and
3.13.0 are covered by CI; Web, Android, iOS, macOS and Linux were validated
manually. The release is published and remains the compatibility baseline.

### 2.4.0–2.4.2 — transport and generic codegen hardening

Shared transport policies, owned SSE lifecycle handling and generic registry
and opaque-payload fixes.

### 2.2.0–2.3.0 — forms and enum contracts

Model-driven forms, generic/composite bindings, field validation and the
cross-layer enum contract shipped in these releases.

### 2.1.0 — production-readiness consolidation

The 2.1.0 line consolidated nullable/date/numeric codegen, SQLite LINQ and
migrations, real migration CLI execution, sync idempotency keys, WebSocket/SSE
reconnection, mobile connectivity integration and DevTools diagnostics. This
section is retained as historical release context; current publication status
is tracked by each package changelog and pub.dev page.

### 1.0.0 — The unified rename (June 2026)

The five legacy packages were absorbed into a single `d_rocket`
package. The `Rocket` prefix was dropped from every public
type and CLI command name (`RocketDb` → `Db`, `RocketTable` →
`@Table`, `d_rocket:rocket_migration` → `d_rocket:migration`,
etc.). The four legacy packages were marked deprecated and
lockstep versioning was introduced (every `d_rocket` release
pairs with a same-number `d_rocket_builder` release).

See [`RELEASE_1.0.0.md`](RELEASE_1.0.0.md) for the full
release notes.

### 1.1.0 — Reactive queries + bulk operations

`watch()` returns a `Stream` that re-emits on every
`saveChanges()`. `executeUpdateAsync` / `executeDeleteAsync`
for bulk operations that do not need entity hydration.

### 1.1.1 — Production-readiness

Three production-readiness fixes:

- **Sync queue persistence.** `SyncQueueStore` writes the
  pending sync ops to a `d_rocket_sync_queue` table in the
  same DB, inside the same transaction as the data write. A
  crash between `saveChanges()` and `sync()` no longer loses
  queued changes.
- **`PRAGMA foreign_keys = ON` on every `Db.open()`.** The
  `REFERENCES` clauses in the DDL are now enforced at
  runtime.
- **Codegen emits `CREATE INDEX` and `REFERENCES`.**

### 1.2.0 — Auto-migrations

Adds the auto-migration system. `Db.open(entityMetas: [...],
autoMigrate: true)` computes the diff between the
codegen-emitted schema and the last applied snapshot, applies
the safe changes (CREATE TABLE / CREATE INDEX / ADD COLUMN
nullable or with default) in a single transaction, and reports
the unsafe changes (DROP / MODIFY) via
`db.pendingSchemaDiff()`. A new `d_rocket_schema_state` table
tracks the last applied snapshot. The conservative default:
nothing is destroyed silently.

### 1.2.1 — Doc parity

Doc audit pass. The shared docs (`ROADMAP`, `BUG_REVIEW`,
`STATUS`) and the `d_rocket` README are rewritten to reflect
1.2.0 state. The B-09 bug (validation gap in `join_` /
`groupJoin_` arity) is fixed.

### 1.2.2 — Last 1.x release

Constraint bump for downstream consumers. The 1.x line is
now in maintenance mode (bug fixes and security patches only,
no new features).

### 2.0.0 — Engine-agnostic multi-engine

The ORM is decoupled from the engine. Three engines ship as
separate packages (`d_rocket_engine_sqlite`,
`d_rocket_engine_postgres`, `d_rocket_engine_web`). The lints
move to a separate `d_rocket_lints` package. The realtime
annotations are renamed (`@WebSocketRoute` →
`@WebSocketClient`, `@SseRoute` → `@SseClient`). The
auto-migrator is rewritten on top of
`pendingSchemaDiff()` + `runAutoMigrations()`. The
`d_rocket_builder:rocket_migration` and
`d_rocket_builder:record` builders are new.

See [`RELEASE_2.0.0.md`](RELEASE_2.0.0.md) for the full
release notes and the breaking-change list.

---

## Historical post-2.7.0 candidates

Items that were discussed for the 2.x line after 2.7.0. They are retained as
historical context; shipped status is tracked in `STATUS.md` and the current
release notes. Listed in
priority order; the maintainer picks a subset for each
monthly release. Anything not picked in a given month rolls
to the next monthly release.

The core package remains pure Dart. Flutter widgets, Bloc/Riverpod adapters,
native background scheduling, conflict-resolution screens, Socket.IO, CRDTs
and testcontainers remain explicit adapter/extension candidates rather than
implicit core dependencies.

Historical implementation plans are kept under the repository's
`docs/superpowers/` records. Current release scope is summarized in
[`STATUS.md`](STATUS.md) and the package release notes.

### Tier 1 — engine parity (next 1-2 monthly releases)

- **Parity tests for Postgres + Web parity with the SQLite
  test suite.** The Postgres engine currently has 18
  dedicated tests; the Web engine has a smoke test. Closing
  this gap is the highest-priority post-2.0.0 work because
  it unblocks the engine as a first-class target.
- **Engine package scoring.** The same `DbSet<T>` LINQ
  chain should produce the same result on SQLite, Postgres,
  and Web for every test. The discrepancy matrix (engine ×
  test) is currently at SQLite: 100% / Postgres: 70% / Web:
  40%; the goal is 100% on all three.
- **Background execution policies.** OS-specific background scheduling is
  intentionally left to the host Flutter application; the mobile adapter
  reports connectivity and does not assume an Android/iOS scheduler.

### Tier 2 — observability + tooling (next 2-3 monthly releases)

- **`DbInterceptor` audit log example.** A reference
  interceptor that logs every `onEntitySaving` event with
  the user id, timestamp, and field-level diff. Currently the
  `DbInterceptor` chain is shipped but not the reference
  interceptor.
- **A bench directory.** Cross-engine benchmarks
  (insert / update / delete / select-by-pk / select-by-where /
  join / aggregate) for SQLite, Postgres, and Web, with a
  markdown report generated on every release.
- **OpenAPI reverse code generation.** OpenAPI 3.1 export and endpoint metadata
  import are shipped. Generating complete annotated Dart source from arbitrary
  OpenAPI documents remains a separate future feature because naming, schema
  and constructor policy cannot be inferred safely for every API.

### Tier 3 — community asks (next 3-6 monthly releases)

- **Advanced form structures.** Dynamic groups, arrays and richer control
  composition beyond the current `@Form` model adapter.
- **Benchmarks vs `drift`.** A "d_rocket vs drift"
  performance comparison across 10 common ORM operations.
- **Dart macros.** Eliminate `part '*.g.dart';` directives
  was an early proposal. The generator uses build_runner.
- **`d_rocket_admin`.** A batteries-included admin UI for
  browsing and editing a `DbContext` from a web browser. This
  is a separate package, not part of `d_rocket` itself.

### Out of scope (per project policy)

- **NoSQL support.** d_rocket is a SQL ORM. If you need a
  NoSQL store, look at `Isar` or `Hive` (both Flutter-first).
  d_rocket will not gain a document store, a graph store, or
  a key-value store.
- **Hand-written `MigrationBase` removed in favor of
  auto-migration.** Auto-migration handles the 80% case. The
  20% (drops, type changes, data migrations) is inherently
  app-specific and will never be safely auto-inferable. The
  hand-written system stays.
- **Auto-rename of columns without user confirmation.** The
  rename heuristic in 2.0.0 is a *suggestion*, not an
  auto-apply. The user has to confirm. This will not change.

---

## Release cadence

`d_rocket 3.0.x` is the current platform-parity implementation line. Bug fixes
can ship at any time as patch releases. See
[`RELEASE_CADENCE.md`](RELEASE_CADENCE.md) for the full
policy, the calendar of upcoming releases, and the criteria
for out-of-band patch releases.
