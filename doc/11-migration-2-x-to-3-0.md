# Migrating from d_rocket 2.x to 3.0

This guide describes the 3.0 migration against the package contracts. The 3.0 line keeps
the existing package topology: `d_rocket`, `d_rocket_builder`, the selected
engine package, optional `d_rocket_flutter`, `d_rocket_lints` and the DevTools
extension. It does not add `d_rocket_sync` or adapters for Freezed,
`json_serializable` or `dart_mappable`.

## Required changes

1. Update the coordinated package family together. The core, builder and
   selected engine must resolve to the same 3.0 release line.
2. Regenerate every source file with `dart run build_runner build
   --delete-conflicting-outputs`. Generated files must not be edited manually.
3. Run `dart analyze`, `dart test` and the published-consumer compatibility
   fixture before shipping the app.
4. If the app uses the new state layer, replace duplicated loading/error flags
   with `ResourceController<T>` or one of its source adapters. This is opt-in;
   existing REST, ORM, sync, realtime and form APIs remain valid.

5. If the app uses realtime delivery, review duplicate handling. SSE events
   with a non-null `id` are deduplicated by default. WebSocket deduplication is
   opt-in through a stable `messageId` extractor. Clear the bounded ID history
   when changing tenant or replay context.
   Use `pause()`/`resume()` around application foreground transitions; do not
   keep a transport alive while the owner is intentionally suspended.

## New opt-in contracts

`IdentitySessionManager` centralizes dynamic headers, single-flight refresh,
401 recovery and logout state for REST, sync, SSE and WebSocket. Pass its
`headers` callback to transports and use `onLogout` to stop transport owners;
the manager does not close objects it does not own.

`ResourceState<T>` and `ResourceController<T>` provide deterministic loading,
refresh, cancellation, stale-result rejection, optimistic rollback and
disposal. `d_rocket_flutter` only projects that state into Flutter; it does
not introduce Bloc, Riverpod, Provider or framework-owned controls.

`HealthCheck`/`HealthSnapshot`, `DiagnosticExporter` and contract fingerprints
are also opt-in and vendor-neutral.

SQLite consumers can additionally use `SqliteQueryProvider.inspectSchema()` for
typed catalog inspection and `executeBatch()` for atomic command batches.
CTEs, window functions, FTS5, views and triggers remain explicit typed SQLite
SQL; they are not presented as portable LINQ across the other engines.

## Generated-code compatibility

Keep constructors compatible with generated named arguments. The safest model
shape is a constructor with a named parameter for every serialized field:

```dart
const Account({required this.id, required this.balance});
```

After changing a model, compare the generated JSON/OpenAPI contract with the
previous release. Removed required fields, changed types, changed nullability,
removed enum values and incompatible endpoint changes require a migration or
an explicit compatibility decision.

## Runtime and engine boundaries

SQLite remains the authoritative engine for LINQ SQL push-down. Postgres and
Web retain their documented adapter boundaries; upgrading to 3.0 does not
create a claim of full cross-engine LINQ equivalence. SQLCipher still requires
its native setup. Device, browser and battery behavior must be verified on the
corresponding target rather than inferred from a host test.

## Release verification

The repository proof at `test/platform/platform_proof_test.dart` demonstrates
one annotated model across JSON, generated REST, SQLite, Forms, SSE and state.
The external consumer at `tool/compatibility/published_consumer` resolves
packages from pub.dev and runs generation, analysis and tests. The benchmark
and physical-device methodology remain necessary for any binary-size or
battery claim.
