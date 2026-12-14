# Testing

**xUnit, real components, no mocking frameworks.** Test code is house-dialect C# — every rule in
the master card applies (PascalCase locals, is-patterns, blank-line rhythm, sealed classes, zero
`using` directives, caught exceptions named `Error`) — with the two deliberate test-only
conventions below.

## Projects and files

- One test project per production project: `{Project}.Tests` beside it, same namespace scheme
  with `.Tests` inserted.
- One test class per class under test: `{Class}Tests`, `sealed`, file named after it.
- Shared setup lives in xUnit fixtures (`IClassFixture<T>` / collection fixtures), named
  `{Resource}Fixture` — never in inherited test base classes.

## Naming — short method, DisplayName sentence

Test methods are short PascalCase phrases; the readable specification lives in `DisplayName`,
written exactly like a log message: Title Case sentence, terminal period.

```csharp
[Fact(DisplayName = "Create Cache Is Idempotent.")]
public async Task CreateCacheIdempotent()

[Fact(DisplayName = "Get Connection Throws When Target Is Missing.")]
public async Task GetConnectionMissing()

[Theory(DisplayName = "Classifier Handles Malformed Input Without Throwing.")]
[InlineData("")]
[InlineData("GARBAGE ( [")]
public void ClassifierNeverThrows(string Input)
```

No underscores in method names — the dialect bans them in tests too; `DisplayName` carries the
scenario instead.

## AAA comments — the one sanctioned narrating comment

Every test body is partitioned by `// Arrange`, `// Act`, `// Assert` markers. This is a
deliberate exception to the no-narration comment rule: tests are read as specifications, and the
markers make the phase boundaries scannable. Blank-line rhythm still applies within each phase.

```csharp
[Fact(DisplayName = "Remove Connection Disposes The Connection.")]
public async Task RemoveConnectionDisposes()
{
    // Arrange
    var Target = Target.Parse("Alpha/Main");

    await ConnectionManager.CreateConnection(Target, CancellationToken.None);

    // Act
    await ConnectionManager.RemoveConnection(Target);

    // Assert
    Assert.False(ConnectionManager.HasConnection(Target));
}
```

A test with no meaningful arrange (or a one-line act) may drop the empty section rather than
carry a marker over nothing.

## Real components, not mocks

The DI rule (concrete classes, no single-implementation interfaces) means there are no mocking
seams — by design. Tests wire **real** components:

- Real managers/services composed directly or via the host builder, with test configuration.
- Real storage in its lightest form: in-memory or temp-file SQLite, a temp directory for file
  resources.
- The API edge via the in-process test server (`WebApplicationFactory`-style), not HTTP to a
  deployed instance.
- **No mocking frameworks** (Moq, NSubstitute, FakeItEasy are all foreign here), and never
  introduce an interface just to fake something — that violates the ≥ 2-implementations rule.
- A true external boundary (clock, remote HTTP) is handled the same way production handles
  variation: a small concrete test implementation behind the existing seam, or test
  configuration — not a generated mock.

## Test data — real samples, never placeholders

Tests exercise the shapes production sees. Placeholder values (`"foo"`, `"test1"`, `"aaa"`,
random GUIDs standing in for structured input) are banned wherever a real shape exists — use a
genuine sample: a real statement, a captured payload, an actual file. Small samples are
hardcoded inline; anything bigger is a fixture artifact.

- `TestData/` in the test project holds fixture artifacts, grouped by scenario
  (`TestData/Payloads/`, `TestData/Statements/`). Checked-in files are marked
  `CopyToOutputDirectory=PreserveNewest` and loaded by path relative to
  `AppContext.BaseDirectory`.
- Artifacts **too big for git** live under `TestData/External/`, which is added to
  `.gitignore`. The `{Resource}Fixture` that owns them downloads each artifact on first run
  **only when missing**, so every later run — and every test class sharing the fixture — reuses
  the cached copy:

```csharp
public sealed class CorpusFixture : IAsyncLifetime
{
    private const string CorpusUrl = "https://datasets.example.com/corpus-v3.db";

    public string CorpusPath { get; } = Path.Combine(AppContext.BaseDirectory, "TestData", "External", "Corpus.db");

    public async ValueTask InitializeAsync()
    {
        if (File.Exists(CorpusPath))
        {
            return;
        }

        Directory.CreateDirectory(Path.GetDirectoryName(CorpusPath));

        using var HttpClient = new HttpClient();

        await using var Stream = await HttpClient.GetStreamAsync(CorpusUrl);

        await using var FileStream = File.Create(CorpusPath);

        await Stream.CopyToAsync(FileStream);
    }

    public async ValueTask DisposeAsync() => await ValueTask.CompletedTask;
}
```

Pin the artifact (version it in the URL or file name) so a cached copy and a fresh download are
always the same bytes; delete the folder to force a re-fetch.

## No empty or superficial tests

Every test must be able to fail on a plausible regression. Before keeping a test, answer:
*"what code change would make this go red?"* No answer — no test.

**Beware confirmation-shaped testing**: the implementer choreographs the scenarios the
implementation handles. Nobody wrote the adversarial permutations — close order, mode switches
mid-session, checkpoints racing writers — because the test list came from the code, not from the
protocol. Derive the test list from the **contract** (the spec, the protocol, the documented
behavior) before reading the implementation; then every hole in the implementation is a test the
contract demanded, not one the code suggested.

- No body-less, commented-out, or permanently-`Skip`ped tests; implement or delete.
- Never assert the arrange: `Assert.NotNull(Thing)` right after constructing `Thing` proves
  nothing.
- No tautologies — asserting a value equals itself, or re-asserting what `[InlineData]` injected.
- "Does not throw" is a valid assertion only where never-throwing is the documented contract
  (the hot-path parsing register); everywhere else assert the resulting state or returned value.
- Coverage is a byproduct, never the goal — a test that exists to move a percentage gets deleted
  in review.

## Assertions

- Plain xUnit `Assert` — no assertion libraries.
- One behavior per test; several asserts on the same outcome are fine, asserting two unrelated
  behaviors is two tests.
- Async tests are `async Task` (xUnit requirement — the `ValueTask` default does not apply to
  test signatures). `[Theory]` + `[InlineData]` for value matrices; parameters PascalCase.

## What tests must still honor

- Cancellation: pass real tokens where the API takes one; `CancellationToken.None` is fine in
  arrange/cleanup.
- Drain-protocol services: stop the host (or call `StopAsync`) in cleanup so shutdown paths run —
  shutdown deadlocks are a test's business to catch.
- Logging is not asserted on — log output is for humans; assert on state and behavior.
