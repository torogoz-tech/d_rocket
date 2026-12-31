# d_rocket 3.0 Flutter measurement fixture

This project is a reproducible input for release-size measurements. It keeps
one annotated `BenchmarkModel` and exposes three targets:

- `main_minimal.dart`: serialization/value contract usage.
- `main_offline_first.dart`: the same model plus SQLite.
- `main_full_stack.dart`: the same model plus Flutter bindings and mobile
  connectivity integration.

Generate the outputs from the source model before building:

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart analyze lib
```

Build each target in release mode with the collector in the parent directory.
The collector copies the AAB/APK artifacts into the profile directory and
records SHA-256 hashes, so later profiles cannot overwrite earlier evidence.

These targets are measurement inputs, not proof that d_rocket is smaller or
uses less battery. A valid comparison also needs a conventional implementation
with the same Flutter engine, assets, architectures, workload and build mode.
