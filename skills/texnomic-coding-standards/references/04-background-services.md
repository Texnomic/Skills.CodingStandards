# Background Services & Workers

Two archetypes. Pick first, then copy the matching shape.

| | **Manager** (`IHostedService`) | **Sweeper / Consumer** (`BackgroundService`) |
|---|---|---|
| Purpose | stateful resource pool, public methods called by peers | autonomous loop: periodic sweep or queue consumption |
| Run loop | none — `StartAsync`/`StopAsync` only | owns the loop in `ExecuteAsync` |
| Public API | yes (Create/Get/Has/Remove verbs) | none that mutates state |
| Naming | `{Noun}Manager` | `{Noun}Service` |

## The Manager shape

```csharp
public sealed class QueueManager(ILogger Logger) : IHostedService
{
    private readonly ConcurrentDictionary<Target, Channel<Job>> TargetQueues = [];

    public async Task StartAsync(CancellationToken CancellationToken)
    {
        Logger.Information("[{Service}] Started.", nameof(QueueManager));

        await Task.CompletedTask;      // keep the async signature even when the body is sync
    }

    public async Task StopAsync(CancellationToken CancellationToken)
    {
        Logger.Information("[{Service}] Stopping...", nameof(QueueManager));

        while (TargetQueues.IsEmpty is false)
        {
            await Task.Delay(1000, CancellationToken.None);   // deliberately token-less: the drain must finish
        }

        Logger.Information("[{Service}] Stopped.", nameof(QueueManager));
    }
}
```

**Drain protocol**: `StopAsync` announces, polls its own dictionary until empty, announces
again. It relies on the orchestrator (registered last → stopped first) emptying the
dictionaries — registration order is the shutdown contract
([03-di-registration.md](03-di-registration.md)).

Method contracts:

- `CreateX` is **idempotent** — check-first, early-return (silently, or Warning when the caller
  probably erred).
- `GetX`/`RemoveX` are **strict** — a missing resource throws the service's exception.
- Every failed dictionary mutation throws; success paths log Debug.

## The Sweeper shape (PeriodicTimer ritual)

```csharp
public sealed class CacheExpiryService(...) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken StoppingToken)
    {
        Logger.Information("[{Service}] Starting...", nameof(CacheExpiryService));

        using var Timer = new PeriodicTimer(TimeSpan.FromMinutes(1));

        try
        {
            while (await Timer.WaitForNextTickAsync(StoppingToken))
            {
                foreach (var Target in StorageManager.GetTargets())
                {
                    if (StoppingToken.IsCancellationRequested) break;

                    // guard ladder: flat 'is false ... continue;' checks, no else branches
                    if (ConcurrentTime.TryGetValue(Target, out var Timestamp) is false) continue;
                    if (CacheManager.HasCache(Target) is false) continue;

                    await ExpireCacheAsync(Target);
                }
            }
        }
        catch (OperationCanceledException)
        {
            Logger.Information("[{Service}] Stopping...", nameof(CacheExpiryService));  // normal stop signal
        }

        Logger.Information("[{Service}] Stopped.", nameof(CacheExpiryService));
    }
}
```

**Per-item resilience** — one bad item never kills the sweep, and locks never leak:

```csharp
await LockManager.Lock(Target);

try
{
    // the work
}
catch (Exception Error)
{
    Logger.Error(Error, "[{Service}] {Target} Failed To Expire Cache.", nameof(CacheExpiryService), Target);
}
finally
{
    LockManager.Unlock(Target);
}
```

## The queue-consumer shape

One consumer per key, reading a bounded channel, handed its work as a method-group delegate:

```csharp
private async Task TargetThread(Target Target, ChannelReader<Job> Jobs, CancellationToken CancellationToken)
{
    await foreach (var Job in Jobs.ReadAllAsync(CancellationToken))
    {
        // acquire key lock → resolve resources → execute → complete the job's TaskSource → release
    }
}
```

Job completion is sacred: **every** dequeued job ends in exactly one of
`SetResult` / `SetException` (or the `Completed()/Errored()/Canceled()` lifecycle dialect). An
unsignaled job hangs its producer forever. Failures travel as values (a result union — legacy
`OneOf<TResult, TException>` migrates to a union on touch) and surface only through the job's
completion ([05-error-handling.md](05-error-handling.md)).

Families of similar consumers share a template-method base: the base owns
dequeue/organize/parallelize, subclasses override `Run(TJob, CancellationToken)`
([02-architecture-patterns.md](02-architecture-patterns.md), pattern 4). Retryable failures
(e.g. malformed upstream JSON) re-queue with an incremented counter instead of failing:

```csharp
catch (JsonException) when (Job.Retries <= 3)
{
    Job.Retries++;
    await Queue.SendAsync(Job, Job.CancellationToken);
}
```

## Cancellation discipline

- Propagate the token through the data path (`ExecuteReaderAsync(CancellationToken)`,
  `ReadAllAsync(CancellationToken)`, `CommitAsync(CancellationToken)`).
- Check `IsCancellationRequested` at the top of per-item loops.
- Work that **must complete** (shutdown drains, cleanup I/O) passes an explicit, visible
  `CancellationToken.None` — never a silently omitted argument.
- Per-key cancellation: one `CancellationTokenSource` per key;
  `await CancellationTokenSource.CancelAsync()` then await the worker task — **with a timeout,
  or with every wait inside the worker cancellable**, else shutdown hangs.

## Lifecycle logging ritual

Fixed choreography at Information, Title Case, terminal period; every multi-step operation gets
the *Doing X...* line before and the *X Done.* line after; per-resource bookkeeping logs Debug
([05-error-handling.md](05-error-handling.md)):

```
[{Service}] Starting...        → [{Service}] Started.
[{Service}] Stopping...        → [{Service}] Stopped.
{Target} Creating Cache...     → {Target} Cache Created.
```
