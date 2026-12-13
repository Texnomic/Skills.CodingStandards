# SOLID & DRY — House Interpretation

> **Goal:** each class does one thing, each piece of knowledge exists in one place, each project
> is small enough to hold in your head. These are the rules applied when a PR touches real code —
> not textbook definitions.

## 1. SOLID, tuned

### S — Single responsibility

One reason to change. Concrete tripwires:

| Signal | Action |
|---|---|
| File > 500 LOC | Extract — the shape is hiding. |
| Method > 80 LOC | Extract — long bodies hide coupling. |
| Two public verbs that don't share state | Split. |
| Primary ctor takes > 6 dependencies | Usually two services masquerading as one.¹ |
| "and" in the one-line summary | That's two classes. |

¹ Exception: the designated **orchestrator** legitimately injects the whole federation. One per
system, registered last.

The Manager pattern is SRP made structural: one manager = one `ConcurrentDictionary` = one
concern. A manager growing a second dictionary serving a different verb family is the split
signal.

### O — Open/closed

Via **template method** and **registry**, not inheritance-for-extension:

- Template method: base owns the loop, subclass overrides the one work step. New family member =
  new class + one registration, no central edits.
- Registry over switch: extend an *open* set by registering a handler, never by editing a
  central `switch`.
- *Closed* sets stay switch expressions. Model them as C# 15 unions or `closed` hierarchies where
  cases carry data — the compiler then guarantees exhaustiveness with no `_` arm; enums keep the
  throwing `_` arm as their closed-set guarantee.

### L — Liskov

- Never narrow preconditions in overrides; never throw `NotSupportedException` from an override
  the base promises. Change the base contract or split the base.
- Two "subclasses" needing different constructor shapes are not subclasses.
- Resist uniform step abstractions (`IWorkflowStep<TIn,TOut>`) over steps with genuinely
  different contracts — one forced shape smuggles `object` casts everywhere.

### I — Interface segregation

Governed by the **≥ 2 real implementations** rule ([06-code-style.md](06-code-style.md)) — don't
speculate interfaces. When one is justified, keep it narrow: a caller needing only half of it
means it has two roles — split.

### D — Dependency inversion

- The composition root is the **only** place wiring happens
  ([03-di-registration.md](03-di-registration.md)).
- Concrete-on-concrete within a library is fine — DI exists for lifetime and library
  boundaries, not interface decoration.
- Never let a singleton capture a scoped object (factories: `IDbContextFactory<T>`).

## 2. DRY — one canonical place per piece of knowledge

DRY is about **knowledge duplication**, not line similarity. Two look-alike methods encoding
different concepts stay separate; two places encoding the **same rule** get consolidated.

### Extract when

Extract a helper the moment any of these appears — and update **all** call sites in the same PR:

1. Same algorithm, ≥ 2 call sites (crash-safe write, backup loop, path construction).
2. Same domain decision, ≥ 2 call sites (severity normalization, tier classification).
3. Same config-read shape, ≥ 2 call sites.
4. Same ≥ 3-case dispatch on the same key, ≥ 2 call sites → registry.

A helper with **one** caller is not DRY — it's indirection. Wait for the second caller.

### Maintain a per-repo helper catalog

Each repo keeps a table of extracted helpers (name → location → what it replaced → when to
use). **Check it before writing a new utility**: 80% match → extend; 40% match → new helper,
added to the table. An uncatalogued helper gets duplicated by the next person.

### Anti-patterns

- **Parameter-pollution** — endlessly extending one helper for every new caller; split it.
- **Flag parameters** (`bool IncludeDeleted`) — two methods disguised as one; prefer an enum or
  two methods.
- **Copy-paste with rename** — two scanner-specific methods 95% identical is the most common
  violation.
- **"Temporary" duplication** — it isn't.

## 3. Project boundaries

Create a new project only when **all** hold:

1. Its own coherent responsibility (not "utilities").
2. ≥ 2 existing projects would consume it (else it belongs in the one consumer).
3. No inward dependency on the host project (else the extraction is fake).
4. Passes the name test: 3–4 words, no "and".

Keep code where it is when it has one consumer or is < 100 LOC total. Shared cross-repo code
graduates to its own repo, vendored as a **git submodule**, once a second service needs it.

## 4. How a PR demonstrates SOLID/DRY

A PR claiming a SOLID/DRY win must show at least one of:

- A new class **smaller than the call site it replaced** (net LOC down).
- A helper extracted and used at **≥ 2 sites, both updated in the PR**.
- A ≥ 3-case switch replaced by a registry.
- A single-impl interface **deleted**, consumers on the concrete class.
- A file split so each result is < 500 LOC with one responsibility verb in its name.

PRs that add interfaces, indirection, single-caller helpers, or "temporary" duplication are
rejected — they pretend at SOLID without serving it.

## 5. Related

[01-naming](01-naming-conventions.md) · [02-architecture](02-architecture-patterns.md) ·
[03-DI](03-di-registration.md) · [06-idioms](06-code-style.md)
