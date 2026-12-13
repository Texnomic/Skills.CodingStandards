# Naming

**Everything is PascalCase.** Locals, parameters, loop variables, private fields, constants,
properties, methods, types. No camelCase, no Hungarian, no `_` sigils — scope and `this.`
disambiguate. When repos genuinely diverge, match the repo you are in; never mix dialects in one
repo.

## Locals, parameters, loop variables

```csharp
var FileName = Path.GetFileNameWithoutExtension(ShardFile.Name);

public async ValueTask<SqliteConnection> CreateCache(Target Target, SqliteConnection OnDiskConnection)

.Where(Pair => Pair.Key.Database == Database)          // real lambda names, never single letters

for (var Attempt = 0; Attempt < 10; Attempt++)          // descriptive nouns, not i/j

foreach (var Pragma in OptionsMonitor.CurrentValue.CachePragmas)
```

Permitted exception: allocation-free hot-loop/parsing code may drop to conventional lowercase
`i`/`c` — a deliberate register shift (see [06-code-style.md](06-code-style.md)), not an
inconsistency.

## Private fields

PascalCase, no underscore prefix, `readonly` wherever possible, initialized inline:

```csharp
private readonly ConcurrentDictionary<Target, FileInfo> ConcurrentStorage = new();

private readonly SemaphoreSlim CreateSemaphoreSlim = new(1, 1);

private const string LinuxSharedMemoryPath = "/dev/shm";
```

Legacy files may still carry `_camelCase` fields. Follow the file you are editing; never
bulk-"fix" in either direction.

## Type-echo naming (deliberate)

One instance of a type in scope → name it exactly after the type (C#'s Color-Color resolution
keeps statics reachable):

```csharp
Target Target;                                                       // parameter

var JsonObject = new JsonObject();                                   // local

public async Task StartAsync(CancellationToken CancellationToken)    // CancellationToken.None still resolves
```

`this.X = X;` only where field and parameter collide (exception constructors).

## The Async suffix — a contract marker, not a compiler flag

- **Suffixed**: request/wire-level APIs (`ExecuteAsync`, `SerializeAsync`) and every hub method —
  *even when the body is synchronous* — because the client-side contract is uniform.
- **Bare**: resource-lifecycle verbs on managers (`CreateCache`, `GetConnection`, `Lock`,
  `Unlock`, `RemoveQueue`) — even when they are `async ValueTask`.
- Controller actions: single bare verbs matching the `[action]` route token
  (`Create`, `Delete`, `Execute`, `List`) — no prefix, no suffix.

## Class role suffixes (load-bearing)

| Suffix | Means | Contract |
|---|---|---|
| `Manager` | singleton owning one keyed resource pool (one `ConcurrentDictionary`) | `IHostedService`; public methods for peers; no run loop |
| `Service` | autonomous periodic/queue-driven worker | `BackgroundService`; loop in `ExecuteAsync` |
| `Helper` | static platform/utility class | stateless |
| `{Type}Extensions` | static extension-method class | one file per extended type |
| `Hub`, `Controller`, `{Name}Options`, `{Service}Exception` | as expected | — |
| *(none)* | domain data types (records, enums, unions) | no role suffix; unions read as the decision they carry (`ExecutionResult`) |

## Methods

Per-class CRUD verb vocabulary echoing the class's domain noun; booleans prefixed `Has`/`Is`:

```csharp
CreateCache / GetCache / HasCache / SyncCache / RemoveCache
CreateQueue / RemoveQueue / GetQueueReader / GetQueueWriter / HasPendingJobs
```

## Exceptions

One class per stateful service, `{ServiceName}Exception`, all deriving from a project-local
`abstract BaseException : Exception`. Caught variable is **always `Error`**. Messages are
interpolated, Title Case, terminal period: `$"Failed To Create Queue For Target {Target}."`

```csharp
catch (Exception Error)
{
    Logger.Error(Error, "[{Service}] {Target} Failed To Expire Cache.", nameof(CacheExpiryService), Target);
}
```

## Enums and generic parameters

Singular PascalCase type, PascalCase members; explicit numeric values + XML docs when member
*order* carries semantics. Generic parameters are `T`-prefixed: `WorkerService<TOptions, TJob>`.

```csharp
/// <summary>Ordered so the highest numeric value wins when batching (max-fold).</summary>
public enum StatementKind { Read = 0, Write = 1, SchemaWrite = 2, System = 3 }
```

## Namespaces, files, folders

- Namespace = folder path exactly: `{Company}.{Product}.{Assembly}.{Folder}`.
- File-scoped namespace on line 1; zero `using` directives in any file
  ([06-code-style.md](06-code-style.md)).
- One public type per file, file named after the type. Relaxation: a family of tightly-coupled
  sibling records may share one collectively-named file.
- All data shapes (records, enums, unions, jobs, DTOs) live in `Models/` — no per-kind
  fragmentation — until the project outgrows one folder; then split by concern.

## Rewrite-in-place

During a large rewrite, scaffold the successor as a sibling type with a numeric suffix
(`ExecutionManager2`) in the same folder until it replaces the original. Dormant drafts are
never registered in DI.
