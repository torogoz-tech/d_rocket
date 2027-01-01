# d_rocket

> One domain model. Every data surface. Less glue code.

[![pub package](https://img.shields.io/pub/v/d_rocket.svg)](https://pub.dev/packages/d_rocket)
[![pub points](https://img.shields.io/pub/points/d_rocket)](https://pub.dev/packages/d_rocket/score)
[![ci](https://github.com/torogoz-tech/d_rocket/actions/workflows/ci.yml/badge.svg)](https://github.com/torogoz-tech/d_rocket/actions/workflows/ci.yml)
[![license](https://img.shields.io/github/license/torogoz-tech/d_rocket)](https://github.com/torogoz-tech/d_rocket/blob/main/LICENSE)

**Built by [Torogoz Tech](https://torogoz.tech).**

`d_rocket` is a production-oriented data platform for Dart and Flutter. It
connects the domain model to JSON, REST, forms, LINQ queries, local databases,
offline synchronization, WebSockets, SSE and application state without forcing
teams to maintain a separate DTO, serializer, repository and validation model
for every surface.

The result is a smaller conceptual stack, consistent contracts and a faster
path from a backend schema to a working application feature.

## The problem d_rocket solves

Modern applications commonly assemble a different library for every data
concern:

| Concern | The usual cost | With d_rocket |
| --- | --- | --- |
| JSON | Repeated serializers and converters | Annotated models with generated codecs |
| REST | Handwritten clients, headers, retries and pagination | Typed clients generated from the contract |
| Forms | Controllers, duplicated validation and manual error mapping | Model-driven form state and bindings |
| Local data | Separate ORM models and query language | The same model with typed LINQ and an engine adapter |
| Offline-first | Custom queues, conflict code and retry logic | Persistent sync providers and explicit conflict policies |
| Realtime | Unmanaged streams and reconnect boilerplate | Typed WebSocket/SSE clients with lifecycle safety |
| UI state | Ad hoc loading and cancellation flags | Framework-neutral resource state |

`d_rocket` does not hide the architecture. It makes the contracts explicit and
removes the repetitive plumbing between them.

## Why teams choose d_rocket

### One contract across the application

Annotate a model once and reuse it for serialization, REST payloads, form
validation and persistence. Changes are made at the contract boundary instead
of being copied across several layers.

### Adopt only what the product needs

Start with typed JSON and REST. Add forms, SQLite, synchronization or realtime
when the product requires them. The core is engine-agnostic and the adapters
are separate packages, so a REST-only application does not need a database
engine.

### Less code without surrendering control

The builder generates predictable Dart source, not a hidden runtime. Teams can
inspect generated clients, serializers, metadata and registries, while the
runtime remains explicit, testable and compatible with ordinary Dart code.

### Built for unreliable networks

Retries, cancellation, cache invalidation, resumable transfers, authentication
refresh, cursor-aware SSE and WebSocket lifecycle states are data-layer
capabilities. They do not require a particular widget library or state manager.

### A path from prototype to field operations

The same framework supports a simple REST client, a mobile offline-first
workflow, a form with backend errors, a realtime channel and a stateful
operation. That makes it suitable for consumer apps, enterprise workflows,
surveys, inspections, inventory, logistics and financial operations.

## The ten capabilities

| Layer | Capability | What it gives the team |
| --- | --- | --- |
| 1 | Serialization | `@Serializable`, typed JSON, unions, converters, naming policies and multipart/codecs |
| 2 | REST | Generated clients, interceptors, retries, RFC 7807/9457 problem details, pagination, uploads and downloads |
| 3 | LINQ | Deferred, composable queries with filtering, projection, joins, grouping, aggregates and SQL translation |
| 4 | ORM | `DbContext`, tracked `DbSet<T>`, migrations, `watch()`, navigation loading and bulk operations |
| 5 | Sync | Push/pull providers, persistent queues, retry policies, identity lifecycle and conflict resolution |
| 6 | Realtime | Typed WebSocket/SSE clients, reconnectors, dynamic auth, heartbeats, cursors, acknowledgements and presence |
| 7 | Forms | Model-driven validation, async rules, debounce, typed conversion, REST error mapping and generic bindings |
| 8 | Trust and operations | Correlation, redaction, authentication lifecycle, diagnostics and operational events |
| 9 | Data contracts | Generated transport contracts, fingerprints and compatibility reports |
| 10 | State and presentation | Lifecycle-safe resource state for REST, ORM, sync, realtime and forms without a required UI manager |

Read the detailed layer guides in the [documentation directory](https://github.com/torogoz-tech/d_rocket/tree/main/doc).

## Simple examples by layer

### 1. Serialize a model

```dart
@Serializable()
class Customer {
  const Customer({required this.id, required this.name});

  final String id;
  final String name;
}

final customer = CustomerFromJson(<String, dynamic>{
  'id': 'cus_001',
  'name': 'Ana López',
});

final json = CustomerToJson(customer);
```

### 2. Declare a typed REST client

```dart
@RestClient(baseUrl: 'https://api.example.com')
abstract class CustomerApi {
  @HttpGet('/customers/{id}')
  Future<Customer> get(@Path('id') String id);
}
```

### 3. Compose an in-memory LINQ query

```dart
final names = customers
    .where_((customer) => customer.active)
    .orderBy_((customer) => customer.name)
    .select_((customer) => customer.name)
    .toList();
```

The same fluent shape can be translated by a supported database provider when
the query is executed through `DbSet<T>`.

### 4. Persist with the ORM

```dart
final orders = db
    .set<Order>()
    .where_((order) => order.status == OrderStatus.pending);

final pendingOrders = await orders.toListAsync_();
await db.saveChanges();
```

### 5. Synchronize changes

```dart
final sync = RestSyncProvider(
  baseUrl: 'https://api.example.com',
);

final remote = await sync.syncAsync(
  const SyncEnvelope(
    clientId: 'device-001',
    since: 0,
    changes: <SyncChange>[],
  ),
);
```

Sync providers can persist pending work, retry after connectivity returns and
apply an explicit conflict policy instead of silently overwriting data.

### 6. Consume realtime events

```dart
@WebSocketClient(
  url: 'wss://api.example.com/events',
  receiveEventNames: <String>['customer.updated'],
)
abstract class CustomerEvents {}

final events = client.onCustomerUpdated();
```

The generated stream is typed and uses the serializer registry for payload
conversion.

### 7. Validate a model-driven form

```dart
@Form()
class LoginRequest {
  const LoginRequest({required this.email, required this.password});

  @Required()
  final String email;

  @Required()
  final String password;
}

final form = LoginRequestForm();
form.email.onChanged('ana@example.com');
final valid = form.validate();
```

The form state can be connected to any existing Flutter control and can apply
field errors returned by the REST API.

### 8. Add operational correlation

```dart
final diagnostics = DrocketDiagnostics.instance;
diagnostics.configure(enabled: true, includeSensitiveData: false);

final response = await diagnostics.runWithCorrelation(
  'operation-001',
  () => api.getCustomer('cus_001'),
);
```

Correlation and redaction policies keep transport and operational diagnostics
useful without exposing sensitive values.

### 9. Check transport compatibility

```dart
final contract = TransportContract.sync(version: '3');
print(contract.fingerprint);
print(contract.toJson());
```

Generated contract fingerprints help detect incompatible changes before they
reach a client release.

### 10. Expose deterministic resource state

```dart
final resource = ResourceController<Customer>(
  loader: (_) => api.getCustomer('cus_001'),
);

await resource.load();
print(resource.state.value);
```

The controller exposes loading, success, failure, refresh, cancellation and
disposal states without requiring Bloc, Riverpod or Provider.

## One model, multiple surfaces

The following model can participate in JSON, REST, forms and persistence. The
same annotations become the source for generated code and runtime metadata.

```dart
import 'package:d_rocket/d_rocket.dart';

@Serializable()
@Form()
@Table('accounts')
class Account {
  const Account({
    required this.id,
    required this.name,
    required this.balance,
  });

  @PrimaryKey()
  final String id;

  @Required()
  final String name;

  @Column()
  final double balance;
}
```

The generated output provides serialization, form metadata and ORM metadata
without requiring a duplicate `AccountDto`, `AccountFormModel` or database row
class.

## Typed REST in a few lines

```dart
@RestClient(baseUrl: 'https://api.example.com')
abstract class AccountsClient {
  @QueryCache(tags: <String>['account:{id}'])
  @HttpGet('/accounts/{id}')
  Stream<Account> watch(@Path('id') String id);

  @Invalidates(<String>['account:{request.sourceId}'])
  @HttpPost('/transfers')
  Future<TransferReceipt> transfer(@Body() TransferRequest request);
}
```

The generated client handles typed serialization, request construction,
interceptors, cancellation, retry policy, cache invalidation and response
conversion. The query cache is pure Dart and can feed any presentation layer.

REST also includes:

- RFC 7807 and RFC 9457 problem details with validation extensions.
- Typed cursor and RFC 8288 `Link` pagination.
- Multipart upload, streaming upload progress and multipart responses.
- Download progress, cancellation and `Range`/`If-Range` resumption.
- OAuth2 refresh, HMAC signing, gzip, rate limiting, circuit breaking and
  request logging as composable clients.

## Offline-first SQLite without abandoning typed queries

```dart
final pending = await db
    .set<Account>()
    .where_(account => account.balance > 0)
    .orderBy_(account => account.name)
    .toListAsync_();
```

Queries remain composable and deferred until a terminal operation executes
them. The SQLite engine translates supported expressions to SQL, while the
same LINQ surface can run in memory for tests and non-database workflows.

The ORM includes change tracking, transactions, `watch()`, migrations,
navigation loading, bulk operations, SQL diagnostics and custom value
converters for dates, decimals and other domain types. Destructive schema
changes are surfaced for review rather than silently applied.

## Forms that work with existing Flutter controls

The form layer does not replace `TextField`, `DropdownButton` or custom
controls. It binds them to the annotated model and exposes field state,
conversion and errors through a generic API.

```dart
final form = LoginRequestForm();

TextField(
  onChanged: form.email.onChanged,
  decoration: InputDecoration(errorText: form.email.errorText),
);

TextField(
  obscureText: true,
  onChanged: form.password.onChanged,
  decoration: InputDecoration(errorText: form.password.errorText),
);

final result = await form.submit((value) => api.login(value));
```

Forms support synchronous and asynchronous validators, debounce, cross-field
rules, composite bindings, `validating`/`valid`/`invalid` states and direct
mapping of REST validation errors to fields. No controller is required for
each input.

## Realtime that can recover safely

```dart
@SseClient(
  url: 'https://api.example.com/events',
  receiveEventNames: <String>['account.updated'],
)
abstract class EventClient {}
```

`SseReconnector` and `WebSocketReconnector` provide dynamic asynchronous
headers, controlled backoff, authentication recovery, HTTP status reporting,
heartbeat-aware inactivity detection, resumable cursors and observable
connection states. The builder generates an `onAccountUpdated()` stream for
the event name above. Stopping or restarting a connection prevents the
previous generation from delivering late events.

## State without a state-management dependency

`ResourceController<T>` and `ResourceStreamController<T>` coordinate loading,
refresh, cancellation, stale-result rejection, optimistic rollback and
disposal for REST, ORM, sync, realtime and forms. They can be consumed by
Flutter widgets, Bloc, Riverpod, Provider or a custom presentation layer, but
none of those packages is required by the framework.

This keeps d_rocket in the data layer while giving teams a consistent state
contract at the boundary that UI code consumes.

## Install

Read the [3.0.3 upgrade guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/RELEASE_3.0.3.md)
for pending writes, HTTP deadlines and generated models. See the [3.0.2 upgrade guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/RELEASE_3.0.2.md)
for offline queue retention, logout, partial sync acknowledgements and integer validation.

Add only the packages required by your architecture:

```yaml
dependencies:
  d_rocket: ^3.0.3

dev_dependencies:
  d_rocket_builder: ^3.0.3
  build_runner: ^2.4.13
```

For SQLite and Flutter bindings:

```yaml
dependencies:
  d_rocket: ^3.0.3
  d_rocket_engine_sqlite: ^3.0.2
  d_rocket_flutter: ^3.0.0

dev_dependencies:
  d_rocket_builder: ^3.0.3
  d_rocket_lints: ^3.0.1
  d_rocket_devtools_extension: ^0.3.0  # Optional Flutter diagnostics
  build_runner: ^2.4.13
```

Run the generator after changing annotated models or clients:

```sh
dart pub get
dart run build_runner build --delete-conflicting-outputs
dart analyze
dart test
```

The builder generates serializers, REST clients, ORM metadata, migrations,
realtime clients, form adapters and a central `initializeD()` registry.

## Package ecosystem

| Package | Role |
| --- | --- |
| [`d_rocket`](https://pub.dev/packages/d_rocket) | Core runtime, annotations, REST, LINQ, sync, realtime, forms and state contracts |
| [`d_rocket_builder`](https://pub.dev/packages/d_rocket_builder) | `build_runner` code generation |
| [`d_rocket_lints`](https://pub.dev/packages/d_rocket_lints) | Static analysis for common d_rocket mistakes |
| [`d_rocket_engine_sqlite`](https://pub.dev/packages/d_rocket_engine_sqlite) | SQLite ORM and migration engine |
| [`d_rocket_engine_postgres`](https://pub.dev/packages/d_rocket_engine_postgres) | PostgreSQL query engine |
| [`d_rocket_engine_web`](https://pub.dev/packages/d_rocket_engine_web) | IndexedDB and browser engine |
| [`d_rocket_engine_mobile`](https://pub.dev/packages/d_rocket_engine_mobile) | Mobile connectivity integration |
| [`d_rocket_flutter`](https://pub.dev/packages/d_rocket_flutter) | Optional Flutter bindings for forms and resource state |
| [`d_rocket_devtools_extension`](https://pub.dev/packages/d_rocket_devtools_extension) | Flutter DevTools diagnostics companion |

## When d_rocket is a strong fit

Choose d_rocket when you need one or more of these outcomes:

- The same business model must travel through REST, forms and local storage.
- The application must capture data when connectivity is unreliable.
- Teams are repeating serializers, API clients, validation and error mapping.
- Realtime connections need authentication refresh and reliable lifecycle
  handling.
- The data layer must remain independent of Bloc, Riverpod or widget choices.
- You want a unified framework with optional engines instead of a collection of
  tightly coupled packages.

It is also valid to use only the serialization and REST layers. d_rocket does
not require an offline database, a synchronization server or Flutter widgets.

## Documentation and support

- [Torogoz Tech](https://torogoz.tech)
- [Quickstart](https://github.com/torogoz-tech/d_rocket/blob/main/doc/02-quickstart.md)
- [Architecture and layers](https://github.com/torogoz-tech/d_rocket/blob/main/doc/14-architecture.md)
- [Use cases](https://github.com/torogoz-tech/d_rocket/blob/main/doc/15-use-cases.md)
- [REST guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/05-layer-2-rest.md)
- [LINQ guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/06-layer-3-linq.md)
- [ORM and SQLite guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/07-layer-4-orm.md)
- [Realtime guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/09-layer-6-realtime.md)
- [Migration guide](https://github.com/torogoz-tech/d_rocket/blob/main/doc/11-migration-2-x-to-3-0.md)
- [GitHub repository](https://github.com/torogoz-tech/d_rocket)

## Compatibility

The 3.0 release line targets Dart 3.11.5, 3.12 and 3.13 with the current
stable Flutter channel. Package constraints remain aligned with the supported
build and analyzer policy. Run the project CI and the clean-consumer check
before releasing an application.

## License

MIT. See [LICENSE](https://github.com/torogoz-tech/d_rocket/blob/main/LICENSE).

Copyright (c) 2026 Torogoz Tech.
