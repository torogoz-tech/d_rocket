# d_rocket 3.0.1

This maintenance release hardens the runtime contract and adds regression coverage for reported ORM, migration, sync, realtime, form, serialization and security cases.

This release closes the planned ten-layer platform contract while preserving
the existing package topology. The core remains independent from Flutter,
Bloc, Riverpod and Provider.

## Included

This maintenance release includes the following reported-failure fixes:

- auto-migration indexes now use the owning table, safe columns are not
  re-added while an unsafe diff remains pending, and foreign-key delete actions
  are preserved;
- ORM mutation counts come from the active provider, deleted tracker entries
  are removed, saves and sync operations are serialized, and post-commit hook
  failures no longer roll back committed data;
- SSE retry budgets, backoff limits, restart behavior, cursor persistence hooks,
  late-listener buffering and stale connection cancellation are covered;
- forms, strict date parsing, UTC dynamic date encoding, enum map keys and sync
  payload validation have regression coverage;
- SQLite encryption diagnostics reflect the live SQLCipher capability, reject
  unsupported required encryption, apply PRAGMAs in order and redact secrets.

- Framework-neutral `ResourceState` and lifecycle-safe resource controllers
  for REST, ORM, sync, realtime and Forms.
- Coordinated identity headers, single-flight refresh and logout cancellation
  across REST, sync and realtime transports.
- Multi-participant logout lifecycle: application-owned queues, caches and
  transports can register awaited cleanup handlers; identity invalidates
  in-flight refreshes so stale credentials cannot be restored.
- Identity-aware `RestQueryCache` and realtime delivery/outbound queues, plus
  `dRest.useDefaults(identity: ...)` for coordinated REST setup.
- Correlated, bounded and redacted diagnostics with snapshots and exporters.
- Versioned `TransportContract` manifests and generated compatibility reports.
- Deterministic sync conflict snapshots through `DbContext.lastSyncConflicts`.
- Lifecycle-safe realtime pause/resume, cursor recovery and duplicate delivery
  protection.
- Five runnable proof scenarios using one annotated model: REST, SQLite,
  Forms/server errors, realtime and cancellation-aware state.
- The core and SQLite/Postgres/Web runtimes no longer depend directly on the
  Flutter SDK; Flutter bindings and browser smoke tooling remain in their
  owning packages.

## Compatibility and boundaries

SQLite remains the reference engine for LINQ push-down. Postgres and Web keep
their documented provider boundaries. The release does not add a sync package,
compatibility adapters for other model libraries or a required UI state
manager.

The package CI matrix, published-consumer fixture and documented Android/iOS
release-size and battery measurements are separate release evidence artifacts.
This document describes the release contents and does not replace those
measurements or the publication record.
