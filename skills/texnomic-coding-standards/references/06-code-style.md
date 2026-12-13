# Code Style — C# Language Idioms

Target: **latest .NET / latest C#**. New language features are adopted aggressively (`.slnx`
solutions, `System.Threading.Lock`, params collections, collection expressions, C# 15 unions and
`closed` hierarchies) — each idiom below is a deliberate choice, not novelty.

## Sealed by default

Every class not designed for inheritance is `sealed` — Managers, Services, controllers, options
POCOs, helpers' nested types, test classes. An unsealed class is a statement that derivation is
intended, and only three kinds of class get to make it: template-method bases
(`WorkerServiceBase<TOptions, TJob>`), `closed` hierarchy roots, and `abstract` bases
(`BaseException`). Structs and records holding data follow the same rule (`sealed` on nominal
record classes intended as leaves of a hierarchy; positional records are leaves by nature).

## Primary constructors (universal)

Every DI-constructed class uses one. Parameters are PascalCase, named exactly after their type,
one per line when several, and consumed **directly as members** — never recaptured into fields:

```csharp
public sealed class CacheManager(ILogger Logger, IOptionsMonitor<ServiceOptions> OptionsMonitor) : IHostedService
```

Traditional constructors survive only where base-chaining forces them (exception classes).

## Pattern matching everywhere

Negation and comparison are spelled with `is` patterns — never `!x`, `== false`, `== null`,
`!= null`:

```csharp
if (WriteConnections.TryAdd(Target, WriteConnection) is false) ...
while (TargetQueues.IsEmpty is false) ...
if (Error.InnerException is null) ...
if (Error is not null) ...
if (Shards.Count is 0) ...
if (Connection.State is not ConnectionState.Closed) ...
while (Result is Status.Busy or Status.Locked);
c is >= '0' and <= '9' or >= 'A' and <= 'Z' or >= 'a' and <= 'z' or '_'
```

Bare `!` is tolerated only for terse emptiness checks inside allocation-free hot loops
(`!Input.IsEmpty`).

**Switch expressions** map value → value. Over an **enum**, always a throwing `_` arm naming the
service exception (enums admit out-of-range values); over a **union** or `closed` hierarchy, no
`_` arm — the compiler checks exhaustiveness, and a missing case must be a compile break, not a
silent fallback. **Switch statements** are reserved for side-effecting dispatch in parsers
(compact one-line cases, `case X when` guards, `case 'a' or 'b':` labels):

```csharp
var StorageDirectory = Storage switch
{
    StorageType.Hot  => OptionsMonitor.CurrentValue.HotStorage,
    StorageType.Cold => OptionsMonitor.CurrentValue.ColdStorage,
    _ => throw new StorageManagerException($"Unsupported Storage Type {Storage}.")
};
```

**Multi-line ternaries** (leading `?`/`:` on their own indented lines) beat if/else for value
selection — including nested three-way selections and arms that are whole object-initializer or
`throw` expressions.

## Vertical rhythm — the signature look

In orchestration/service/controller code, **every statement is its own paragraph**: exactly one
blank line between consecutive statements — including between an assignment and its first use,
and between a log line and the action it describes. Multi-line constructs count as one statement.

Single-spacing is reserved for exactly three cases: (a) low-level hot loops, (b) atomically
paired statements (`X.Release(); throw;`), (c) a guard `return;` directly under its log line.

## Unions and closed hierarchies (C# 15)

- **Unions** are the house shape for "exactly one of these" values — above all errors-as-values
  on worker hot paths ([05-error-handling.md](05-error-handling.md)):

  ```csharp
  public union ExecutionResult(Rows, ExecutionManagerException);
  ```

  Case types are ordinary records/classes; implicit conversions make `return Rows;` just work.
  Name the union after the decision it represents (`{Noun}Result`, `{Noun}Outcome`), PascalCase
  like any type, in `Models/`.
- **Migrate off OneOf**: `OneOf<TResult, TException>` was the pre-C# 15 dialect for the same
  idea. Whenever you touch a file still using it, convert it to a union (and drop the package
  reference once the last usage is gone). Do not start anything new on OneOf.
- **`closed` hierarchies** are for closed sets whose cases carry different data — states,
  protocol messages. `closed` is implicitly `abstract`, restricts derivation to the declaring
  assembly, and is not transitive (mark intermediate bases `closed` too). Switch expressions over
  the direct cases are exhaustive with no `_` arm.
- **Collection expression arguments** pass constructor args inside the literal — use them instead
  of falling back to `new()`:

  ```csharp
  List<string> Names = [with(capacity: Values.Length), .. Values];

  HashSet<string> Lookup = [with(StringComparer.OrdinalIgnoreCase), .. Keys];
  ```

- **Labeled `break`/`continue`**: the guard-ladder style usually makes labels unnecessary —
  prefer extracting the inner loop into a method. A label is acceptable inside the hot-path
  parsing register, where extraction would cost allocations.
- **Memory safety preview**: do not enable `<LangVersion>preview</LangVersion>` for it; adopt
  when it ships stable.

## Records for data, classes for behavior

- Small identity values: **positional records**, optionally with consts, computed
  expression-bodied properties, a `ToString` override, and a static `Parse` factory.
- Larger data carriers: **nominal records**, `{ get; init; }` for inputs, `{ get; set; }`
  **only** on members genuinely mutated mid-flight (`Job.InMemory`) — the accessor choice
  documents the mutation contract.
- Services, options POCOs, exceptions: classes. Named concurrent-collection wrappers: sealed
  classes.

## Interfaces — require ≥ 2 real implementations

No interface until two or more concrete **production** implementations exist (or are imminent).
Test doubles don't count. Single-implementation needs stay sealed concrete classes; extract the
interface when the second implementation actually appears.

## Async discipline

- **`ValueTask` is the default** for service-level async — including controller actions
  (`async ValueTask<IResult>`) and extension methods. `Task` is reserved for framework
  contracts (`IHostedService`, `BackgroundService`, hub methods, `Main`) and long-running
  consumer loops. Bridge with `.AsTask()` for `Task.WhenAll`.
- Keep async signatures on no-op bodies: `await Task.CompletedTask;` (or
  `return await ValueTask.FromResult(X);`).
- `await using` for every async disposable (transactions, commands, readers, contexts).
- Fan-out: collect into `List<Task>`, one `await Task.WhenAll(...)`.
- CancellationToken: parameter named exactly `CancellationToken`; propagate through the data
  path; explicit `CancellationToken.None` for must-complete work
  ([05-error-handling.md](05-error-handling.md)).
- **Never `ConfigureAwait(false)`** — services and apps have no SynchronizationContext to escape;
  the call is noise and its absence is uniform. (This is a whole-codebase decision, not per-file.)

## Locking taxonomy

| Need | Primitive | Idiom |
|---|---|---|
| sync micro-critical-section | `System.Threading.Lock` (never `lock (object)`) | `using (MigrationLock.EnterScope())` guarding one brace-less statement |
| async mutex | `SemaphoreSlim(1, 1)` | `WaitAsync` … `Release` in `finally`, or compensating `catch { X.Release(); throw; }` |
| counted reader gate | `SemaphoreSlim(N, N)` | writers drain via acquire-all-permits loop |
| held-check | — | `SemaphoreSlim.CurrentCount is 0` |

## var, strings, collections

- `var` for effectively every local; explicit types only where the compiler requires them
  (declare-before-assign, collection-expression targets: `DirectoryInfo[] Dirs = [ .. A, .. B ];`).
- String composition is interpolation everywhere **except Serilog templates**
  ([05-error-handling.md](05-error-handling.md)).
- Collection expressions `[]` for empty/literal collections, field initializers, spreads.
  Prefer `= [];` over `= new();` in new code.
- Expression-bodied members (`=>`) for any single-expression member, including multi-line LINQ
  chains.
- The C# 14 `field` keyword wherever a property needs trivial accessor logic
  (`public int Count { get; private set => field = Math.Max(0, value); }`) — it deletes the
  manual backing field. Declare an explicit PascalCase field only when members other than the
  property's own accessors read it.

## High-performance parsing register

Hot-path parsers (e.g. a span-walking statement classifier) get their own dialect:

- Static class of tiny private helpers, each taking `ref ReadOnlySpan<char>` as a mutable
  cursor advanced purely by re-slicing (`Input = Input[1..];`, `Input = Input[Keyword.Length..];`).
- Public entry points take `params ReadOnlySpan<T>`, callable with collection-expression spreads
  (`Classify([.. Request.Statements])`).
- ASCII arithmetic tricks guarded by relational patterns, each with an inline comment
  (`var Upper = Input is >= 'a' and <= 'z' ? (char)(Input - 32) : Input;`).
- `// ─────` banner comments partition the file; single-spaced dense code and lowercase
  `i`/`c` locals are correct **in this register only**.
- Never-throw contract: consume malformed input to end-of-input; the real engine downstream
  rejects it.

## Files, namespaces, usings

- File-scoped namespace on line 1; namespace mirrors the folder path exactly.
- **Zero `using` directives in code files.** Everything — BCL, packages, the project's own
  sub-namespaces, aliases — lives once in `GlobalUsings.cs`, ordered System → third-party →
  solution-internal → aliases last (`global using ILogger = Serilog.ILogger;`).
- `<ImplicitUsings>enable</ImplicitUsings>`; one public type per file.
- Nullable reference types are **not enabled** — no `string?`; guard with `is null` /
  `is not null`. (If a repo has NRT on, follow that repo.)

## Comments & docs

- XML doc comments on new/public surface where intent needs stating — essay-length headers with
  `<para>`/`<list>` are welcome on subtle code. Doc density marks code age; raise it as you touch
  things.
- Commented-out code is retained **in place** as documentation of deferred features. Don't
  delete it as "cleanup"; don't add new dead code either.
- Config JSON carries inline `//` comments (the loader accepts them).
