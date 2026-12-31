# d_rocket 2.x API compatibility matrix

This document is the historical compatibility reference for the 3.0.0 line.
It records which 2.x surfaces remain source-compatible, which features are
opt-in additions, and which package or engine boundaries require review.

## Runtime and generated code

| 2.x surface | 3.0 status | Migration action |
| --- | --- | --- |
| `@Serializable`, `@JsonKey`, `JsonNaming`, `Serializer` | Preserved | Regenerate source files with the 3.0 builder. |
| Generated `*.d_rocket_*.g.dart` parts | Preserved format, regenerated output | Never edit generated files; run `build_runner` after upgrading. |
| `@RestClient` and HTTP parameter annotations | Preserved | Re-run generation and review generated transport contracts. |
| `@Table`, `DbContext`, `DbSet`, `watch()` and migrations | Preserved | Review SQLite migration diffs before applying destructive changes. |
| `SyncProvider`, REST/WebSocket sync and conflict policies | Preserved | Rehydrate persistent queues and test logout/restart behavior. |
| `@SseClient`, `@WebSocketClient` and reconnectors | Preserved | Review cursor deduplication, pause/resume and identity headers. |
| `@Form` and generated form adapters | Preserved | Existing Flutter controls remain caller-owned; regenerate adapters. |

## New opt-in 3.0 contracts

| Capability | Package | Compatibility rule |
| --- | --- | --- |
| `IdentitySessionManager` and coordinated logout | `d_rocket` | Existing transport setup continues to work; adopt identity coordination explicitly. |
| `ResourceState` and resource controllers | `d_rocket` | Replaces duplicated loading/error plumbing only when adopted. |
| `d_rocket_flutter` resource and form projections | `d_rocket_flutter` | Optional; no Bloc, Riverpod, Provider or d_rocket-owned widget is required. |
| `TransportContract` manifests and fingerprints | `d_rocket_builder` | Generated from existing annotations; no second model language is introduced. |
| Diagnostics snapshots, redaction and health reports | `d_rocket` | Vendor-neutral and opt-in; existing diagnostics remain valid. |
| SQLite schema inspection and query-plan review | `d_rocket_engine_sqlite` | SQLite-only additions; no cross-engine parity claim. |

## Engine boundaries

- SQLite remains the authoritative LINQ SQL push-down engine.
- PostgreSQL retains explicit asynchronous provider and typed raw-SQL
  boundaries.
- Web uses IndexedDB and its browser-specific provider behavior; SQLite SQL is
  not promised on Web.
- Mobile connectivity and lifecycle helpers are platform integrations; OS
  background schedulers remain application-owned.

## Required upgrade verification

```bash
dart run build_runner build --delete-conflicting-outputs
dart analyze
dart test
```

For a coordinated release, also run the published-consumer fixture and compare
the generated contract fingerprint against the previous 2.x release. A changed
required field, nullability, enum value set, endpoint or serialized type needs
an explicit compatibility decision.
