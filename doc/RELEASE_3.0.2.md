# d_rocket 3.0.2 upgrade guide

Upgrade `d_rocket`, `d_rocket_builder` and, for SQLite applications,
`d_rocket_engine_sqlite` to 3.0.2 together. Flutter, mobile and lint integrations
remain compatible at 3.0.1. Run `dart run build_runner build`, analyze generated
files and compile the tests that import the generated registry.

## Offline work and logout

File-backed queues retain committed work beyond 10,000 entries. A positive
queue limit rejects the new operation inside the save transaction. Monitor
disk usage and retry only after capacity is available. SQLite reports the
original storage error when the engine has already rolled back.

A database linked to an identity closes on logout. Use a distinct file and
sync state store per owner. Reopen them only for the authenticated owner.
The application owns that mapping. An in-memory database ends at close.
To discard unsent operations explicitly, set `clearPendingOnLogout: true`
when opening the linked database. This deletes the queue, not business rows.

## Sync server contract

Call `await db.context.syncAsync(provider, stateStore: store, maxBatchSize: 100)`
after bootstrapping the context. The optional positive limit bounds outgoing
changes per round after filtering. The default sends all eligible changes.
The client still reads the durable queue into memory. Retry with backoff
when the server cannot make progress.

Use unique UUID primary keys across new records. The initial create uses that
UUID as `changeId`. Other mutations get independent persistent IDs. Servers
should deduplicate retries by client and operation ID. Older queued entries
without a change ID retain their `tableName:pk:type:version` fallback key.

A server supporting partial acknowledgement returns an array on every
successful response, including an empty array if nothing was accepted.

```json
{
  "clientId": "device-7",
  "since": 42,
  "changes": [],
  "results": [
    {"changeId": "01963be4-9614-784d-aa54-8967206bd20d", "status": "synchronized"},
    {"changeId": "01963be4-9614-784d-aa54-8967206bd20e", "status": "retryable"}
  ]
}
```

Only `synchronized` and `alreadySynchronized` acknowledge matching sent
operations. Unreported and unknown outcomes remain queued. Malformed or
duplicate result entries fail the exchange. Omitting the entire `results`
field preserves legacy acknowledgement of the full transmitted batch.
Use this only when the server commits the entire batch.

Inbound write failures propagate. The client keeps the previous checkpoint
and may replay already applied rows. Serve changes from the supplied
`since` cursor and make application of repeated changes idempotent.
A successful download checkpoint is independent of pending outbound retries.

## Numeric and query behavior

Generated JSON and ORM integer readers accept integers and finite integral
numbers such as `105.0`. They reject `105.9` instead of truncating it.
Use a decimal converter or a fractional field type when fractions are intended.

LINQ closures run locally before paging and counting. For large data sets
use translated expressions for SQL pushdown. Generated field mappings resolve
Dart names such as `totalCents` to physical columns such as `total_cents`.
