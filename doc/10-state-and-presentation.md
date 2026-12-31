# Layer 10 — State & Presentation

Layer 10 provides a framework-neutral state contract for data operations. It
owns loading, refresh, cancellation, stale-result rejection, optimistic
updates, rollback and disposal. It does not require Flutter, Bloc, Riverpod or
Provider, and it does not replace those tools when an application chooses to
use them.

## Resource operations

Finite operations and long-lived streams share the
`ResourceStateController<T>` contract. Flutter bindings and other presentation
adapters can consume the same `state`, `states` and `dispose()` surface without
knowing whether the source is REST, SQLite `watch()`, SSE or WebSocket. The
concrete controller still exposes the operation appropriate to its source
(`load`/`refresh` or `start`/`stop`).

Use `ResourceController<T>` for a request or another finite asynchronous
operation:

```dart
final account = ResourceController<Account>(
  loader: (cancellation) async {
    cancellation.throwIfCancelled();
    return api.getAccount(id);
  },
);

await account.load();
await account.refresh();
await account.cancel();
await account.dispose();
```

The loader receives a `ResourceCancellation`. A transport adapter can connect
it to an HTTP cancellation primitive. `RestResourceController<T>` already does
this for d_rocket's `CancelToken`:

```dart
final account = RestResourceController<Account>(
  loader: (cancelToken) => api.getAccount(
    id,
    cancelToken: cancelToken,
  ),
);
```

## State contract

Every accepted transition is exposed through `state` and `states`:

```dart
await account.load();

account.states.listen((state) {
  switch (state.status) {
    case ResourceStatus.loading:
      // Show the initial loading state.
      break;
    case ResourceStatus.refreshing:
      // Preserve the previous value while refreshing.
      break;
    case ResourceStatus.data:
      print(state.value);
      break;
    case ResourceStatus.error:
      print(state.error);
      break;
    default:
      break;
  }
});
```

`ResourceState<T>` carries both the current value and the value replaced by a
transition. Use `hasValue` and `hasPreviousValue` rather than null checks when
`T` itself is nullable:

When a loader fails with a `RestHttpException`, the state also carries the
parsed RFC 9457 problem and its `fieldErrors`. A screen or a model-driven form
can therefore render backend validation without reparsing the response or
maintaining a second error mapper.

```dart
final ResourceState<Account?> state = account.state;
if (state.hasPreviousValue) {
  // `previousValue` may intentionally be null.
  print(state.previousValue);
}
```

When a nullable resource has a meaningful initial `null`, pass
`hasInitialValue: true` to distinguish it from an unloaded resource:

```dart
final profile = ResourceController<Profile?>(
  initialValue: null,
  hasInitialValue: true,
  loader: (_) => api.loadOptionalProfile(),
);
```

The controller guarantees that a result from an older operation cannot replace
a newer operation. `dispose()` cancels the cooperative token, closes the state
stream and prevents future emissions.

## Streams and realtime

Use `ResourceStreamController<T>` for an ORM `watch()` stream, SSE or
WebSocket source:

```dart
final events = ResourceStreamController<Event>(
  source: (cancellation) => eventClient.watch(cancellation),
);

await events.start();
await events.stop();
await events.start(); // A later start is supported.
```

The stream controller exposes `connecting`, `connected`, `failed`, `stopped`
and `disposed` transitions. Events from a stopped or superseded subscription
are ignored.

The same adapter can consume `DbSet<T>.watch()`, a generated SSE client or a
WebSocket stream. The source remains responsible for producing values; Layer
10 owns subscription lifecycle and state transitions.

For explicit source semantics, d_rocket also provides
`RestQueryResourceController`, `OrmResourceController` and
`RealtimeResourceController`:

```dart
final account = RestQueryResourceController<Account>(
  cache: queryCache,
  key: 'account:$id',
  tags: ['account:$id'],
  loader: () => api.getAccount(id),
);

final localAccounts = OrmResourceController<List<Account>>(
  query: () => db.accounts.watch(),
);

final realtime = RealtimeResourceController<AccountEvent>(
  events: () => websocket.messages.map(AccountEvent.fromMessage),
);
```

These adapters project an already-owned source and do not close the cache,
database or realtime transport. `stop()` cancels the subscription and a later
`start()` creates a fresh subscription.

For offline-first work, `SyncResourceController` wraps an existing
`SyncProvider` and exposes one synchronization cycle through the same state
contract. Cancelling or disposing this controller also propagates a
`CancelToken` to the provider, so REST and other cancellable providers can stop
their active transport instead of merely suppressing the late state result.
`FormResourceController<T>` does the equivalent for generated
`FormState<T>` submissions, including server validation failures.

## Framework-neutral form restoration

Forms can persist and restore control state without depending on Flutter or a
specific navigation/state package:

```dart
final FormStateSnapshot saved = form.snapshot();
final Map<String, Object?> payload = saved.toJson();

// Store payload in the platform's restoration mechanism, then later:
form.restoreSnapshot(FormStateSnapshot.fromJson(payload));
```

Snapshots preserve raw values, parsed values, `touched` state and whether a
field is enabled. Validation errors are intentionally not restored because
they may be stale after an application restart; the consumer can call
`validate()` or `validateAsync()` after restoration. Unknown saved fields are
ignored and newly added fields are reset, which keeps restoration compatible
across form versions.

## Multi-step forms

`FormWizard` coordinates independent generated forms without owning widgets or
navigation. Each step keeps its own validation and restoration snapshot:

```dart
final wizard = FormWizard(steps: [
  FormStep(id: 'account', form: accountForm),
  FormStep(id: 'address', form: addressForm),
]);

if (await wizard.next()) {
  // Render the next step. Values in the previous form remain available.
}
await wizard.validateAll();
```

`next()` validates only the current step, `previous()` preserves all values,
and `validateAll()` stops at and selects the first invalid step. The coordinator
does not dispose the caller-owned forms.

## Optimistic updates

```dart
final result = await account.setOptimistic(
  account.state.value!.copyWith(active: false),
  () => api.deactivateAccount(accountId),
);
```

On success the server value is committed. On failure the previous value is
restored and the state becomes `error`, preserving the typed exception and
stack trace for recovery and diagnostics.

## External state managers

The state contract is intentionally dependency-free. An application may expose
`ResourceState<T>` to Bloc, Riverpod, Provider or another state manager through
a small adapter. The data operation, cancellation rules and stale-result
protection remain owned by d_rocket, so the adapter does not duplicate those
guarantees.

## Diagnostics

When diagnostics are enabled, resource transitions are published using the
`state` diagnostic category. The events include operation identity, status,
value presence, stale state and retry metadata. Existing redaction policies
apply before events are stored or sent to DevTools.

Diagnostic sessions are bounded, portable and replayable:

```dart
final DiagnosticSnapshot session =
    DrocketDiagnostics.instance.exportSnapshot();
final DiagnosticSnapshot restored =
    DiagnosticSnapshot.fromJson(session.toJson());
DrocketDiagnostics.instance.importSnapshot(restored);
```

## Design guarantees

- No framework-specific state dependency in `d_rocket`.
- No emission after disposal.
- Cooperative cancellation for loaders and HTTP transports.
- Last-operation-wins behavior for overlapping loads.
- Explicit optimistic commit and rollback behavior.
- Nullable values remain distinguishable from an absent value through
  `ResourceState.hasValue`.
