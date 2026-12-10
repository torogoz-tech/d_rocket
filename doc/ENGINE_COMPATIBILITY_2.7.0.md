# d_rocket 2.7.0 engine compatibility

This matrix records the evidence used for the 2.7.0 release preparation. It
does not turn an engine into a supported target merely because it shares Dart
types with the core package.

| Package | Scope | Local result | Remaining qualification |
| --- | --- | --- | --- |
| `d_rocket_engine_sqlite` | ORM, LINQ, migrations, nullable values, dates and decimals | `dart analyze` and `dart test` pass | SQLite remains the only engine for LINQ pushdown |
| `d_rocket_engine_web` | IndexedDB/browser adapter and deterministic shim | `dart analyze` and `dart test` pass; browser-only cases are skip-gated | A real browser job is still required for full browser parity |
| `d_rocket_engine_postgres` | Raw SQL and asynchronous query adapter | `dart analyze` and `dart test` pass; integration tests skip without `TEST_PG_URL` | No Postgres LINQ parity claim is made |
| `d_rocket_engine_mobile` | Connectivity and mobile transport bindings | `dart analyze` and `dart test` pass | Platform-device validation remains environment-dependent |

## Shared cases

The release gate covers the cases that are currently common to the engines:

- nullable and non-nullable values;
- `DateTime`, decimal-compatible numeric values, enums and UUIDs at the core
  contract level;
- CRUD/query execution where the engine exposes it;
- migration and watch behavior where the engine exposes it;
- deterministic error and cancellation behavior.

The SQLite suite is the authoritative ORM/LINQ suite for 2.7.0. Postgres and
Web are intentionally reported with their actual adapter boundaries instead
of being presented as interchangeable ORM implementations.

## Platform matrix

The package CI validates Dart 3.11.5, 3.12 and 3.13 with Flutter stable where
the package requires Flutter. Web, Android, iOS, macOS and Linux are supported
according to each package's SDK boundary; a host runner cannot prove every
device-specific behavior. Device and real-browser validation must therefore
remain separate CI jobs or release evidence when those runners are available.

## Release policy

All package versions in this release family are aligned to `2.7.0`, except the
independent DevTools extension, which is `0.3.0`. Local path overrides are used
only for the workspace test matrix; published packages must resolve from
pub.dev-compatible constraints.
