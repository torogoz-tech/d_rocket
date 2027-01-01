# d_rocket 3.0.3 upgrade guide

Use core and builder 3.0.3 together. Keep the SQLite engine at 3.0.2.
Flutter bindings, the mobile engine and lints remain compatible at 3.0.1.
The runtime requires package:http 1.6.0 or a compatible later 1.x release.

```yaml
dependencies:
  d_rocket: 3.0.3
  d_rocket_engine_sqlite: 3.0.2

dev_dependencies:
  d_rocket_builder: 3.0.3
  build_runner: ^2.10.3
```

Run `dart pub get` and `dart run build_runner build`. Flutter applications
can restore packages with `flutter pub get`. Keep the generated registry
initialization before the first REST call or ORM read. No schema change
is required for this patch.

## Pending writes

Two distinct objects can share the same identity hash. Earlier versions
could replace a tracked object before saving it. The tracker now keeps both
objects and follows each through rekeying and removal. Audit existing local
records against source receipts if a previous save was short. The update
cannot reconstruct an operation that never reached storage.

## HTTP transfers

The default REST transport applies one deadline to opening the connection,
uploading and reading the response. A request timeout takes precedence over
the client default. Allow enough time for the entire transfer. Cancellation
also stops the upload producer. The client closes a stalled owned connection
independently of other calls. An injected transport stays under its caller's
ownership and must support abort signals to interrupt its own I/O.

A timeout after submission leaves the server outcome uncertain. Use a
stable operation ID and reconcile the result before retrying a write.
See [transport ownership](05-layer-2-rest.md#cancellation-and-transfer-lifecycle).

## Generated clients and models

* A null optional query argument omits the key. An empty string still
  sends a value. Pass the literal string `'null'` only if the API expects it.
* An ORM boolean accepts `true`, `false`, integer `1` or integer `0`.
  Nullable fields preserve SQL NULL. Other stored values raise a format error.
* Register each annotated element type for collection encoding and root list
  decoding. A converter explicitly registered for the list takes priority.
  After `Serializer.reset()`, register the models again.
