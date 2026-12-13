# Error Handling & Logging

## Exception taxonomy — one class per service

Every stateful service defines `{ServiceName}Exception`, deriving from one project-local
`abstract BaseException : Exception` with exactly two constructors:

```csharp
public abstract class BaseException : Exception
{
    protected BaseException(string Message) : base(Message) { }
    protected BaseException(string Message, Exception InnerException) : base(Message, InnerException) { }
}
```

- Dispatch is **catch-by-type** — no error codes. The API boundary catches exactly the service
  exception it expects and maps it to a structured error response; nothing else is caught there.
- Extra diagnostic context rides on `public readonly` **fields** assigned with `this.`
  disambiguation (`public readonly Target Target;`).
- Messages: interpolated, Title Case, terminal period, canonical shape
  `$"Failed To <Verb> <Resource> For Target {Target}."`.

## Throw on failed Try*

Every `ConcurrentDictionary` mutation checks its boolean and escalates — a failed concurrent
mutation is a corrupted invariant:

```csharp
if (TargetThreads.TryAdd(Target, ThreadTask) is false)
{
    throw new ThreadManagerException($"Failed To Start Thread For Target {Target}.");
}
```

If registration fails *after* acquiring a disposable resource, clean up **before** throwing.
(Relaxation: client-facing hub state may use unchecked `TryAdd`/`GetOrAdd` where racing creates
are benign and idempotent.)

## Errors as values on hot paths

Inside worker loops, catch at the leaf, wrap in the service exception, and **return** it — the
loop survives; the failure surfaces only through the job's completion. The result type is a
C# 15 **union** of success and the service exception:

```csharp
public union ExecutionResult(Rows, ExecutionManagerException);

private async ValueTask<ExecutionResult> ExecuteAsync(...)
{
    try { ...; return Rows; }
    catch (Exception Error)
    {
        return new ExecutionManagerException(Target, Command.CommandText, "Execution Exception.", Error);
    }
}

// the consumer routes the union into the job's reply channel:
switch (Result)
{
    case Rows Rows: Job.TaskSource.SetResult(Rows); break;
    case ExecutionManagerException Error: Job.TaskSource.SetException(Error); break;
}
```

Switch **expressions** over a union are compiler-checked exhaustive — no `_` arm, and adding a
case type breaks every switch that must handle it (that break is the feature). Legacy code on
`OneOf<TResult, TException>` encodes the same pattern — migrate it to a union whenever you touch
such a file.

The HTTP edge converts the typed exception into the wire envelope — data-plane failures are
**400 with a structured body**, never a raw 500:

```csharp
catch (ExecutionManagerException Error)
{
    return CreateBadResponse(Error);   // logs + BadRequest(ErrorResponse{ Resource, Error, Detail })
}
```

## No silent catch (mandatory)

Every `catch` logs the exception **or** rethrows. Forbidden: empty bodies, comment-only bodies,
catching into a variable never logged. Minimum acceptable shape:

```csharp
catch (Exception Error)
{
    Logger.Debug(Error, "[{Service}] Best-Effort Cleanup Failed.", nameof(MyService));
}
```

- Pass the exception object as the **first** Serilog argument — logging `Error.Message` strips
  the stack trace.
- A catch that only `throw;`s (optionally under a `when` filter) is fine.
- Sites that cannot reach a logger (bootstrap, static ctors) write to `Console.Error`.
- `OperationCanceledException` during shutdown is the *normal stop signal*: catch it, log the
  `Stopping...` line at Information (no exception object), exit the loop.

## Logging conventions

Serilog only (`global using ILogger = Serilog.ILogger;`), injected as the **first**
primary-constructor parameter, named `Logger`. Never `Microsoft.Extensions.Logging`.

### Template shape

Structured templates, never interpolation. Bracketed `nameof()` context first, Title Case,
terminal period; in-progress lines end `...`; subject-first word order:

```csharp
// Services / controllers: [{Service}] prefix
Logger.Debug("[{Service}] {Target} Queue Created.", nameof(QueueManager), Target);

// Hubs (and anywhere the method matters): [{System}] [{Function}]
Logger.Information("[{System}] [{Function}] [{Channel}] Client {ConnectionId} Subscribed.",
    nameof(PubSubHub), nameof(SubscribeAsync), Channel, Context.ConnectionId);

// Controller catch blocks capture the action via [CallerMemberName]:
private BadRequest<ErrorResponse> CreateBadResponse(ExecutionManagerException Error,
    [CallerMemberName] string Caller = null) ...
```

Values needing format specifiers are pre-interpolated as arguments (`$"{Count:N0}"`,
`$"{Progress}%"`); durations are humanized (`StopWatch.Elapsed.Humanize()`).

### Level semantics

| Level | Use for |
|---|---|
| `Debug` | per-resource internal bookkeeping (queue/lock/connection created-removed), payload traces |
| `Information` | lifecycle ritual (Starting.../Started./Stopping.../Stopped.), externally-visible state changes, *Doing X... / X Done.* pairs |
| `Warning` | self-healing anomalies: idempotent no-ops ("Already Exists"), memory pressure, slow queries, retries |
| `Error` | operation failed and was abandoned — **always** with the exception as first argument; the service keeps running |
| `Fatal` | host bootstrap / process-death only; long-running services log Error and survive |
| `Verbose` | effectively unused |

## Guard clauses

Flat check-then-exit ladders at the top of methods — `is false` / `is null` patterns, one
condition per `if`, exit via `throw`/`return`/`continue`, **no else after an exiting guard**:

```csharp
if (ConnectionManager.HasConnection(Database) is false)
{
    throw new ExecutionManagerException(Target, $"Database {Database} Don't Exist.");
}

if (CacheManager.HasCache(Target) is false) continue;
```

## Cancellation & cleanup interplay

- Data path: propagate the `CancellationToken`.
- Must-complete cleanup (shutdown drains, sync-to-disk): explicit `CancellationToken.None`,
  visibly written at the call site.
- Lock-protected work in loops: `Lock → try → catch(Error){ Logger.Error } → finally{ Unlock }`
  — the finally-release is non-negotiable.
