---
inclusion: fileMatch
fileMatchPattern: "**/*.cs"
---

<!-- Generated from skills/texnomic-coding-standards/SKILL.md by scripts/sync-adapters.ps1 - edit the skill, not this file. -->

# House C# Dialect — Master Card

Write C# in this dialect. It is deliberate and non-standard. Never "fix" it toward default
conventions — camelCase locals, `_fields`, `!x`, and if/else value selection are wrong here.

## File map — open only what the task needs

| Task at hand | Open |
|---|---|
| Naming anything (vars, methods, files, exceptions) | [01-naming-conventions](.agents/skills/texnomic-coding-standards/references/01-naming-conventions.md) |
| Designing services, workers, queues, actors | [02-architecture-patterns](.agents/skills/texnomic-coding-standards/references/02-architecture-patterns.md) |
| DI registration, config, lifetimes | [03-di-registration](.agents/skills/texnomic-coding-standards/references/03-di-registration.md) |
| Writing an IHostedService / BackgroundService | [04-background-services](.agents/skills/texnomic-coding-standards/references/04-background-services.md) |
| Exceptions, logging, cancellation | [05-error-handling](.agents/skills/texnomic-coding-standards/references/05-error-handling.md) |
| Language idioms: async, locks, records, parsers | [06-code-style](.agents/skills/texnomic-coding-standards/references/06-code-style.md) |
| Refactoring, code review, PR acceptance | [07-solid-dry](.agents/skills/texnomic-coding-standards/references/07-solid-dry.md) |

## 8 non-negotiables — every line of C#

1. **PascalCase everything** — locals, parameters, lambda parameters, loop variables, private
   fields (no `_` prefix), constants.
   `var FileName = ...` · `foreach (var Pragma in ...)` · `private readonly SemaphoreSlim CreateSemaphoreSlim = new(1, 1);`
2. **Type-echo naming** — the single instance of a type is named after its type:
   `Target Target` · `CancellationToken CancellationToken` · `var JsonObject = new JsonObject();`
3. **is-pattern negation/comparison** — `is false`, `is null`, `is not null`, `Count is 0`,
   `State is ConnectionState.Open`, `c is '=' or '('`. Never `!x`, `== false`, `!= null`
   (sole exception: `!Span.IsEmpty` in hot parsing loops).
4. **One statement, one paragraph** — a blank line between every statement in
   service/orchestration code. Compress only in hot loops and atomic pairs (`Release(); throw;`).
5. **Primary constructors** on every DI class; parameters used directly as members, never
   recaptured into fields:
   `public class CacheManager(ILogger Logger, IOptionsMonitor<ServiceOptions> OptionsMonitor) : IHostedService`
6. **File-scoped namespace on line 1, zero `using` directives** — every import and alias
   (`global using ILogger = Serilog.ILogger;`) lives in `GlobalUsings.cs`.
7. **Caught exceptions are named `Error`** — never `ex`, `e`, `Ex`. No silent catch, ever.
8. **No nullable reference types** unless the repo already enables them.

## Defaults — pick these unless the file you're editing says otherwise

- `ValueTask` for service-level async (controller actions included); `Task` only for framework
  contracts and long-running loops; `.AsTask()` to bridge into `Task.WhenAll`.
- Keep async signatures on no-op bodies: `await Task.CompletedTask;`
- Switch **expressions** with `_ => throw new {Service}Exception($"...")` for value mapping;
  multi-line ternaries (leading `?`/`:`) over if/else for value selection.
- Records for data (positional + static `Parse` for identity values; nominal with `init` inputs,
  `set` **only** on members mutated mid-flight). Classes for behavior.
- Collection expressions: `= [];` fields, `[Item]` literals, `[ .. A, .. B ]` spreads.
- `System.Threading.Lock` + `EnterScope()` for sync sections; `SemaphoreSlim(1,1)` +
  `finally { Release(); }` as async mutex; `SemaphoreSlim(N,N)` as reader gate.
- Config via `IOptionsMonitor<T>`; read `.CurrentValue` at every use site (hot reload).
- Interfaces only with ≥ 2 real production implementations; otherwise sealed concrete classes,
  injected as concrete types.

## Service recipe

- `{Noun}Manager : IHostedService` — owns ONE `ConcurrentDictionary` keyed by a small record;
  idempotent `CreateX`, strict `GetX`/`RemoveX`; every failed `TryAdd/TryRemove/TryUpdate`
  throws `{Manager}Exception($"Failed To <Verb> <Resource> For Target {Target}.")`.
- `{Noun}Service : BackgroundService` — autonomous sweeper: `PeriodicTimer` loop in
  `ExecuteAsync`, `catch (OperationCanceledException)` as the normal stop signal, per-item
  `Lock → try → catch(Error){ Logger.Error } → finally{ Unlock }`.
- Register with `AddWrappedHostedService<T>()` (one instance: injectable singleton + lifecycle);
  **registration order = startup order**; orchestrator last (stops first, drains the others).
- Shutdown = announce-drain-announce: `Stopping...` →
  `while (Dict.IsEmpty is false) await Task.Delay(1000, CancellationToken.None);` → `Stopped.`
- Jobs carry their own reply channel (`TaskCompletionSource` on the job record); workers return
  errors as values (`OneOf<TResult, TException>`); every dequeued job completes exactly one of
  `SetResult`/`SetException`.
- API edge: catch exactly the expected service exception → 400 with the structured error
  envelope; the data plane never intentionally 500s.

## Logging recipe (Serilog)

- Structured templates only — never interpolate into the message string.
- `"[{Service}] <Title Case Sentence>."` with `nameof(ClassName)` first; hubs use
  `"[{System}] [{Function}]"`. Pair in-progress `...` with completion `.`:
  `Creating Cache...` → `Cache Created.`
- Levels — Debug: per-resource bookkeeping · Information: lifecycle + visible state changes ·
  Warning: self-healing anomalies ("Already Exists", slow query) · Error: abandoned operation,
  exception object as FIRST argument · Fatal: bootstrap only.
- Pre-format specifier values as arguments (`$"{Count:N0}"`); humanize durations.

## Hot-path parsing register (zero-allocation parsers only)

Static class of tiny helpers taking `ref ReadOnlySpan<char>` cursors advanced by re-slicing
(`Input = Input[1..];`); `params ReadOnlySpan<T>` entry points; relational/`or` char patterns;
commented ASCII tricks; `// ───` section banners. Single-spaced dense code and lowercase
`i`/`c` are correct **here only**. Never-throw: consume malformed input to end.

## Pre-emit checklist — run before showing any C#

- [ ] camelCase local/parameter or `_field` anywhere? → PascalCase.
- [ ] `!x` / `== null` / `!= null` outside a span hot loop? → `is` patterns.
- [ ] Missing blank lines between statements in service code? → add them.
- [ ] `catch` variable not named `Error`, or a silent catch? → fix.
- [ ] `using` directives at the top of a code file? → GlobalUsings.cs.
- [ ] Interpolated log message, or missing `[{Service}]` + `nameof`? → structured template.
- [ ] New interface with one implementation? → sealed concrete class.
- [ ] Unchecked `Try*` result in a Manager? → throw the service exception.