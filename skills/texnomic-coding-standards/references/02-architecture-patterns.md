# Architecture Patterns

Seven structural shapes, scale-independent — they hold for a one-project service and a
sixteen-project platform alike.

## 1 — Manager federation

The backend is a federation of single-responsibility singletons ("Managers"), each owning
**exactly one concern**, materialized as one `ConcurrentDictionary` keyed by a small identity
record:

```csharp
public sealed class QueueManager(ILogger Logger) : IHostedService
{
    private readonly ConcurrentDictionary<Target, Channel<Job>> TargetQueues = [];
    // CreateQueue / RemoveQueue / GetQueueReader / GetQueueWriter / HasPendingJobs
}
```

- Managers inject each other as **concrete classes** — no interfaces, no mocking seams
  (≥ 2-implementations rule, [06-code-style.md](06-code-style.md)).
- One orchestrator composes the managers; register it **last** so it starts last and stops first
  ([03-di-registration.md](03-di-registration.md)).
- Every failed `TryAdd`/`TryRemove`/`TryUpdate` throws that manager's dedicated exception — a
  failed concurrent mutation is a corrupted invariant, never ignored.

## 2 — Queue worker with job-carried completion

Producer → queue → consumer, where the job record carries its own reply channel:

```csharp
public record Job
{
    public string Statement { get; init; }
    public TaskCompletionSource<List<JsonObject>> TaskSource { get; init; }  // the reply channel
    public bool InMemory { get; set; }          // set-able ONLY because it is mutated mid-flight
    public bool UseTransaction { get; init; }
}
```

- Producer enqueues, then awaits `Job.TaskSource.Task`.
- Consumer completes **exactly one** of `SetResult`/`SetException` — an unsignaled job hangs its
  caller forever.
- Exceptions never fly across the queue boundary: worker internals return a result **union**
  (`public union ExecutionResult(Rows, ExecutionManagerException);` — errors as values,
  [05-error-handling.md](05-error-handling.md)); only `SetException` re-materializes the failure
  at the awaiting caller; only the API edge converts it to a response. Legacy code returns
  `OneOf<TResult, TException>` — migrate it to a union whenever you touch it.
- Prefer bounded `System.Threading.Channels` (`Channel.CreateBounded<TJob>(n)`, backpressure via
  `WriteAsync`, raw `TaskCompletionSource`). TPL Dataflow `BufferBlock<TJob>` with
  `Completed()/Errored()/Canceled()` lifecycle methods is the earlier dialect — same pattern.

## 3 — Per-key actor

Parallelism = **many keys, one worker per key** — never concurrent access to one key's resource.

- One consumer task per key (`await foreach (var Job in Reader.ReadAllAsync(Token))`), started by
  handing a method-group delegate to the thread-owning manager.
- The per-key worker owns the key's resource (a file, a process, a slot) for each job's duration.
- Evolution direction: collapse per-key state scattered across N managers into **one actor
  record per key** (its queues, connections, worker handles, locks) — data-oriented per-key
  ownership over service-oriented lookups.

## 4 — Template method for worker families

Base class owns the loop (dequeue/organize/retry); subclass overrides the one work step:

```csharp
public sealed class MyWorkerService(...) : WorkerServiceBase<MyWorkerOptions, MyJob>(...)
{
    protected override async ValueTask Run(MyJob Job, CancellationToken CancellationToken)
    { /* only the work step */ }
}
```

Adding a family member = Options + Job + Service + one DI registration. No central edits.

## 5 — Registry over switch

Dispatch over an **open** set is a registry (DI multi-binding / keyed lookup), not a `switch`:
extend by registering one more handler, not by editing a central switch. Smell: a ≥ 3-case
`switch` on a string/type name that grows over time ([07-solid-dry.md](07-solid-dry.md)).
**Closed** sets stay switch expressions — declared as a C# 15 `union` or `closed` hierarchy they
are compiler-checked exhaustive with no `_` arm; enums keep the throwing `_` arm
([06-code-style.md](06-code-style.md)).

## 6 — Composition root as host subclass

`Program.Main` is two lines: `new Host().Run(Args)`. The host class subclasses the shared
web-host base and overrides exactly two template methods: `ConfigureServices` (all DI) and
`ConfigureApplication` (middleware + endpoints). Config loading, logger bootstrap, and metrics
live in the base — never re-implemented per service.

## 7 — Observability as a side-channel

Admin/dashboard reads never consume or lock the data they observe: snapshot methods use
`TryPeek`/key enumeration over live concurrent collections and return dedicated snapshot
records. Slightly stale reads are by design; polling UIs tolerate them.

## Scatter-gather result merging

Sharded execution fans one request out to N shards × M statements and merges
statement-index-major (`Result{i}` concatenates statement *i*'s rows across all shards) — the
contract that keeps sharding transparent. Any fan-out API must state its merge contract this
explicitly.
