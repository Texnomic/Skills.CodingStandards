# Dependency Injection & Configuration

## Wrapped hosted service (the canonical registration)

Lifecycle services that peers must inject are registered with the wrapper extension — never
bare `AddHostedService`, never bare `AddSingleton`:

```csharp
Services.AddWrappedHostedService<StorageManager>();
```

The wrapper (define it once in the shared hosting library if the repo lacks it):

```csharp
public static IServiceCollection AddWrappedHostedService<TService>(this IServiceCollection Services)
{
    Services.AddSingleton<TService>();                                  // injectable by peers
    Services.AddHostedService<WrappedHostedService<TService>>();        // lifecycle-managed
    return Services;
}
// WrappedHostedService<T> is a sealed IHostedService delegating Start/StopAsync to the singleton.
```

Why it exists:

- Bare `AddHostedService<T>()` → lifecycle but **not injectable** (each resolution differs).
- Bare `AddSingleton<T>()` for a hosted service → injectable but **never starts**; a queue
  consumer registered this way silently hangs every producer.
- The wrapper gives both, with one instance.

## Registration order is the startup contract

Hosted services start in registration order and stop in **reverse**. Dependencies first,
orchestrator **last**:

```csharp
Services.AddWrappedHostedService<StorageManager>();      // leaf resources first
Services.AddWrappedHostedService<LockManager>();
Services.AddWrappedHostedService<ConnectionManager>();
...
Services.AddWrappedHostedService<ExecutionManager>();    // orchestrator LAST: starts last, stops FIRST
```

This is load-bearing for the shutdown drain protocol
([04-background-services.md](04-background-services.md)): the orchestrator's `StopAsync`
empties the other managers' dictionaries, releasing their drain loops. Reorder the list and
shutdown deadlocks.

## Configuration — IOptionsMonitor, read at use site

```csharp
// Bind (section names are human-readable, with spaces):
Services.Configure<ServiceOptions>(Configurations.GetSection("Service Options"));

// Inject and consume:
public class CacheManager(ILogger Logger, IOptionsMonitor<ServiceOptions> OptionsMonitor) : IHostedService
...
foreach (var Pragma in OptionsMonitor.CurrentValue.CachePragmas)   // .CurrentValue at EVERY use
```

- **`IOptionsMonitor<T>`, not `IOptions<T>`** — config loads with `reloadOnChange: true`;
  reading `.CurrentValue` at each use site makes every knob hot-reloadable.
- Never cache `.CurrentValue` in a field — that silently freezes the config.
- The parameter is named `OptionsMonitor` (type-echo naming).

## Registration rules

| Service type | Registration | Why |
|---|---|---|
| Stateful manager / anything peers inject | `AddWrappedHostedService<T>()` | singleton + lifecycle |
| Autonomous sweeper nobody injects | `AddWrappedHostedService<T>()` (uniformity) or `AddHostedService<T>()` | lifecycle |
| Configuration | `Configure<T>(section)` + inject `IOptionsMonitor<T>` | hot reload |
| Standalone queue instances | `AddSingleton(instance)` | same instance for producer + consumer |
| Per-request workflow services (EF-backed apps) | `AddScoped<T>()` | request lifetime |
| Interface → implementation | only when ≥ 2 real implementations exist | [06-code-style.md](06-code-style.md) |

## Inject concrete classes

DI is for lifetime management and composition, not for decorating every class with an
interface. Cross the abstraction line only for genuinely polymorphic seams (≥ 2 real
implementations) or lifetime mismatches.

## Lifetime-mismatch rule

A singleton must never capture a scoped object. Background services touching scoped resources
take the factory:

```csharp
Services.AddDbContextFactory<MyDbContext>(Options => Options.UseSqlite(ConnectionString));

await using var Context = await ContextFactory.CreateDbContextAsync(CancellationToken);
```

## Where registration lives

- **Single-project service**: everything in the host class's `ConfigureServices` override —
  one screen, order visible at a glance.
- **Multi-project platform**: each project exposes `Extensions/ServiceCollectionExtensions.cs`
  with one `Add{Project}...()` method; the composition root calls them in dependency order.
  Registration never happens anywhere else.
