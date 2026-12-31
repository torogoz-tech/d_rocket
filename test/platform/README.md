# d_rocket 3.0 platform proof

`platform_proof_model.dart` is the single annotated domain model used by all
five scenarios in `platform_proof_test.dart`. The generated serializer, form,
ORM and REST files are produced by `build_runner`; they are never edited by
hand.

Run the proof from this package:

```sh
dart run build_runner build --delete-conflicting-outputs
dart analyze test/platform
dart test test/platform/platform_proof_test.dart --reporter compact
```

The test covers JSON serialization, a generated REST client projected into a
resource state, SQLite persistence, backend field errors mapped into a form,
SSE delivery and cancellation/stale-completion handling. It is a functional
proof of contract reuse, not a binary-size or battery benchmark.

The Chrome smoke uses `web_platform_smoke_test.dart`, which intentionally
excludes SQLite and other FFI-backed engines. Native SQLite coverage remains
in `platform_proof_test.dart` and the SQLite engine package tests.
