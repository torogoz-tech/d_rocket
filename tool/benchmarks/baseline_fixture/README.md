# Conventional baseline fixture

This fixture mirrors the three d_rocket measurement targets with handwritten
JSON mapping, direct SQLite calls and direct connectivity/Flutter usage. It is
kept separate so the dependency graph does not contain d_rocket when measuring
the baseline.

Build it with the same Flutter SDK, target architecture, assets and release
flags as `../flutter_fixture`. Compare the copied AAB/APK artifacts and the
Flutter attribution reports; never compare debug or unsigned store artifacts
as if they were delivered application sizes.
