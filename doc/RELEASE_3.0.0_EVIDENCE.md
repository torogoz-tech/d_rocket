# d_rocket 3.0.0 release evidence

This checklist is the release evidence boundary for the coordinated 3.0.0
package line. A green local test run is necessary but does not by itself prove
published-consumer compatibility, platform coverage or resource efficiency.

## Evidence matrix

| Gate | Required evidence | Current source of truth |
| --- | --- | --- |
| Local package suite | `sh tool/ci.sh all` passes for all active packages | Workspace CI output |
| Release metadata | Versions, changelogs, licenses and release notes agree | `tool/verify_release_metadata.dart` |
| Documentation | Public package metadata and API links pass | `tool/verify_public_package_docs.dart`, `tool/verify_api_docs.sh` |
| CI topology | Independent repositories, Dart/Flutter SDK boundaries, multiplatform Flutter job and PostgreSQL service are explicit | `tool/verify_ci_sdk_boundaries.dart`, `.github/workflows/ci.yml` |
| Published consumer | A clean consumer resolves all eight coordinated packages from pub.dev and runs generation, analysis, tests and dependency-graph verification | GitHub compatibility workflow, `tool/verify_published_consumer_fixture.dart` and consumer log |
| Platform matrix | GitHub Actions completes Dart 3.11–3.13, Flutter stable, Web/Chrome, Mobile, Flutter bindings and PostgreSQL jobs | GitHub Actions run URL |
| Android size attribution | Release AAB, split APK and non-empty `--analyze-size` JSON with hashes | `collect_flutter_size.sh` output |
| iOS size attribution | Release XCArchive, App Thinning report and hashes | `collect_ios_size.sh` output |
| Runtime efficiency | Physical release measurements for startup, memory, CPU, network, wakeups and battery | Validated `efficiency-report.v2` |
| Post-publication audit | Pub.dev versions, GitHub tags, package links and active documentation agree | Post-publication audit log |

Before publication, `./tool/ci.sh publish-dry-run` is the single command for
validating all eight coordinated package archives. It copies each package to
a clean temporary directory, removes the nested Git metadata, adds only
discardable dependency overrides for the coordinated local graph and runs
Pub's archive validation there. This keeps a release-preparation worktree
safe while still validating the actual archive contents. The current run
passed all eight packages without package-content errors. Pub also reports
dependency-constraint warnings for the deliberately pinned
`analyzer`/plugin toolchain in `d_rocket_builder` and `d_rocket_lints`, plus
the expected temporary override hints; these are compatibility warnings, not
archive-content failures. Release archives
exclude build output, coverage, `.dart_tool` and `pubspec_overrides.yaml`
through package-level `.pubignore` files.

Run the audit after upload with `make post-publication-audit VERSION=3.0.0`
or dispatch `.github/workflows/post-publication-audit.yml`. The Make target
uses the companion version `0.3.0` by default and accepts
`DEVTOOLS_VERSION=...` when needed.
It intentionally fails until every package version and repository tag is
visible, and until active documentation has no pending-release markers or
stale publication claims. The generated JSON report is the audit log.

## Local evidence currently available

- The active package suite, release metadata, documentation metadata, API link
  validation and CI topology validators pass in the workspace.
- The five proof scenarios pass together in `test/platform/platform_proof_test.dart`
  using one annotated model: JSON, REST, SQLite, Forms/RFC 9457, SSE and
  cancellation-safe state.
- The full local active-package run passes through `sh tool/ci.sh all`.
  The command output is the authoritative test-count record for the current
  checkout; package suites include core, builder, lints, SQLite, PostgreSQL,
  Web, Mobile, Flutter bindings and DevTools. PostgreSQL integration tests are
  explicitly skipped when no server is available.
- The ORM regression suite now exercises `@ForeignKey(onDelete: ...)` through
  real builder output, including generated navigation metadata, registry
  lookup, `CASCADE` DDL and the primary-key-only entity shape. The builder also
  preserves enum-valued annotation arguments and emits valid empty column
  lists.
- The LINQ expression runtime now binds every declared lambda parameter,
  covering multi-parameter join and accumulator expressions without changing
  the provider contract. The focused LINQ suite and the full core suite pass.
- The REST layer now exposes the opt-in `RestResult<T>` typed outcome. It
  preserves `RestHttpException` and RFC 9457 details, normalizes unexpected
  failures to `NetworkException`, and preserves successful nullable values.
  Its focused regressions and the full REST suite pass while the existing
  exception-based API remains unchanged.
- Serializable unions now have an end-to-end generated matcher regression:
  the central registry emits one typed `match<Union>` helper, and subtype
  serializers register under the union root so object and discriminator
  dispatch work together across separate source files.
- Sync scope regression coverage now verifies that filtered changes are omitted
  from the outbound envelope and that excluded durable changes remain queued
  after the successful round-trip.
- Durable replay priority is covered against the SQLite queue: priority is
  persisted, higher-priority changes replay first, and equal-priority changes
  remain FIFO-compatible.
- SSE manual-acknowledgement coverage verifies at-least-once redelivery: an
  event not acknowledged before disconnect is delivered again after cursor
  reconnect, while automatic mode retains bounded duplicate suppression.
- The Dart-only five-scenario benchmark emits `d_rocket.benchmark.v2` JSON on
  the local SDK and is retained as diagnostic evidence only. The latest local
  run used 1,000 iterations on Dart 3.13.7/macOS arm64 and recorded the five
  expected scenarios (`rest`, `sqlite`, `form`, `realtime` and
  `stateCancellation`) with stale-completion rejection enabled. It is not a
  battery, memory or binary-size result.
- The checked-in Flutter fixture produced Android arm64 release artifacts for
  all three profiles on Flutter 3.47.8 / Dart 3.13.7. Each profile has an
  isolated AAB, split APK and the actual Flutter App Size
  `aab-code-size-analysis_*.json` report with SHA-256 metadata. The collector
  rejects Gradle `output-metadata.json` and VM snapshot JSON as attribution.
  The matching conventional baseline was built with the same toolchain and
  workload, and the comparator validates both attribution trees before
  reporting deltas.
- The same fixture produced unsigned iOS `Runner.xcarchive` artifacts for all
  three profiles, with deterministic hashes for every archive file. The
  archives are build evidence only; App Thinning and signing/distribution
  artifacts are still required for store-size evidence. The candidate versus
  conventional archive-content comparison currently reports deltas of
  `+24,833` bytes (minimal), `+49,317` bytes (offline-first) and `+56,101`
  bytes (full-stack) from the latest local archive pair. Candidate totals are
  171,926,143 bytes, 172,059,120 bytes and 171,954,872 bytes; baseline totals
  are 171,901,310 bytes, 172,009,803 bytes and 171,898,771 bytes,
  respectively. These are unsigned archive-content deltas, not App Store size
  measurements.
- With the executable profile targets, the latest observed Android arm64
  artifacts were: minimal AAB 17,411,102 bytes / APK 17,068,157 bytes;
  offline-first AAB 17,481,660 bytes / APK 17,199,229 bytes; full-stack AAB
  17,428,285 bytes / APK 17,133,693 bytes. These numbers describe this
  fixture and toolchain only;
  they are not a baseline comparison or a general framework-size claim.
- A matching handwritten baseline fixture was built with the same Flutter
  3.47.8 / Dart 3.13.7 release flags. The reproducible comparator reports
  observed AAB deltas of +747 bytes (minimal), +20,710 bytes (offline-first)
  and +22,674 bytes (full-stack); arm64 APK deltas are +516 bytes, +66,052
  bytes and +66,052 bytes. The comparator also validates App Size attribution
  and reports category deltas. For example, the minimal profile attributes
  +7,396 bytes to `d_rocket`, +896 to application code, +1,255 to native
  content, +518 to resources and +323 to Flutter. App Size attribution is an
  uncompressed tree and is not expected to add up to the compressed AAB delta.
  These are fixture-specific diagnostic deltas, not a universal binary-size
  claim.
- The Web engine exposes `IndexedDbSyncStateStore` for durable browser sync
  identity/watermark state. Its persistence, clear-on-logout and close/reopen
  behavior passes the VM suite and the real Chrome IndexedDB suite; the full
  Web Chrome run passes 73 tests with 5 documented skips.
- The benchmark fixture is also a CI gate: it resolves dependencies, runs
  `build_runner`, analyzes generated output and executes widget tests for both
  the d_rocket and conventional baseline projects.
- The clean consumer gate was rerun after the Trust/Security/Operations lint
  additions. It resolved the coordinated 3.0.0 source line in a temporary
  directory, generated the serializer, REST, form, realtime and registry
  outputs, reported no analyzer issues, passed four tests and inspected the
  dependency graph. The fixture now exercises value helpers, a generated form
  and a typed SSE event method in addition to REST. This is source-line
  evidence with temporary path overrides; the separate pub.dev consumer check
  remains the publication gate.
- The clean publish-archive gate was rerun after its sandbox was added. All
  eight coordinated archives passed Pub validation without package-content
  errors. Builder and lints retain the documented dependency-constraint
  warnings because their analyzer/plugin versions are intentionally pinned.
  This validates package contents locally; it does not upload packages or
  prove that the 3.0.0 versions are already present on pub.dev.
- The Dart-only benchmark is diagnostic only. It is intentionally rejected by
  the physical efficiency-report validator and must not be used as a battery,
  binary-size or platform-efficiency claim.
- Android and iOS collectors fail when required release attribution artifacts
  are absent; they do not create placeholder reports. The iOS collector also
  requires archive `Info.plist` metadata and records that attribution came from
  an Xcode Organizer App Thinning report. Its default archive path is resolved
  after normalizing the project path, so relative invocations do not construct
  a duplicated project prefix.
- The Android runtime collector now requires exactly one physical online device,
  rejects emulators, requires at least three runs and stores raw startup,
  memory, CPU, network, battery, alarm and scheduler output. It intentionally
  does not calculate an efficiency claim. The current workstation has no
  Android device connected, so this gate remains open.
- The iOS runtime collector requires one booted physical CoreDevice and an
  actually installed release bundle, then stores raw Activity Monitor, Power
  Profiler and Network traces for at least three runs. It intentionally does
  not calculate a battery or efficiency advantage; its negative installation
  check was verified with `exit 66` because the benchmark bundle is not
  installed on the current iPhone. A signed build attempt was also made and
  Xcode blocked it with `No Accounts` / missing provisioning profile for the
  fixture bundle; the unsigned archive was correctly not installed.
- The efficiency-report validator now rejects symbolic, non-JSON or missing
  attribution references and validates the Flutter App Size root when a saved
  report is supplied. Its regression suite covers the rejection path and the
  six-profile saved-report path with temporary valid/invalid App Size files.

## Release evidence still requiring external state

- The eight lockstep repositories must expose the same 3.0.0 source line to the
  release workflow. The DevTools companion remains independently versioned.
- A GitHub Actions run must complete the platform matrix from a clean checkout.
- The macOS `ios-archive-fixture` CI job must build and compare all three
  candidate/baseline archives from a clean checkout; the collector resolves
  dependencies explicitly before building. The same comparison is available
  locally through `make ios-archive-compare CANDIDATE=... BASELINE=...`. This
  proves reproducible
  archive generation, but does not close the App Thinning gate.
- The iOS archive metadata parser has regression coverage for valid rows,
  invalid SHA-256 values, malformed rows, missing files and empty files.
- A clean external consumer must resolve the coordinated packages from pub.dev
  after publication.
- Android has paired local release artifacts and a reproducible candidate /
  conventional-baseline comparison. iOS App Thinning artifacts and physical
  device measurements must still be collected before making cross-platform
  size, battery or resource-efficiency claims.
- The post-publication audit must be recorded after the coordinated upload.

The release is not considered evidence-complete until each external row has a
linked artifact or run log. This document deliberately does not replace those
artifacts.

The post-publication audit command and workflow are already implemented; their
pre-publication negative run correctly reports that 3.0.0 is absent from
pub.dev and that the corresponding GitHub tags do not exist yet. This is an
expected external-state failure, not a package or documentation failure.
