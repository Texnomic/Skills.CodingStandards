<p align="center">
  <img src="logo.png" alt="Texnomic Coding Standards" width="160" />
</p>

<h1 align="center">Texnomic C# Coding Standards</h1>

<p align="center">
  One Agent Skill that teaches any AI coding agent to write C# in the Texnomic house dialect —<br/>
  PascalCase everything, <code>is false</code> pattern negation, primary constructors,<br/>
  Manager/Service federation, and the Serilog logging ritual.
</p>

---

The Texnomic house dialect is deliberate and **non-standard**. Out of the box, every coding
agent "corrects" it back to Microsoft conventions. This repository fixes that — once, for every
agent you use.

**Benchmarked:** in with/without eval runs, agents using this skill passed **100%** of the
house-style assertions (32/32); the same agents without it passed **31%** (10/32) and silently
reverted to standard C# conventions.

## What's inside

- **The skill** — [`skills/texnomic-coding-standards/`](skills/texnomic-coding-standards/):
  a compact [`SKILL.md`](skills/texnomic-coding-standards/SKILL.md) rule card (open
  [Agent Skills](https://agentskills.io) format) plus seven deep-dive
  [reference docs](skills/texnomic-coding-standards/references/) loaded on demand
  (naming, architecture, DI, workers, errors & logging, language idioms, SOLID/DRY).
- **Vendor adapters** — [`adapters/`](adapters/): the same rules pre-packaged as native rule
  files for every major coding agent, generated from the skill by
  [`scripts/sync-adapters.ps1`](scripts/sync-adapters.ps1).
- **Installers** — [`scripts/install.ps1`](scripts/install.ps1) /
  [`scripts/install.sh`](scripts/install.sh): drop the standards into any target repository.

## Quick start

**Claude Code** (plugin):

```bash
git clone https://github.com/Texnomic/Skills.CodingStandards ./texnomic-skills
claude plugin marketplace add ./texnomic-skills
claude plugin install texnomic-coding-standards@texnomic-skills
```

**OpenAI Codex** (plugin):

```bash
codex plugin marketplace add Texnomic/Skills.CodingStandards --ref main
codex plugin add texnomic-coding-standards@texnomic-skills
```

**Any repository, every agent at once** (rules + skill):

```powershell
git clone https://github.com/Texnomic/Skills.CodingStandards
./Skills.CodingStandards/scripts/install.ps1 -Target C:\Path\To\YourRepo -All   # or scripts/install.sh -t ... -a
```

Full per-agent instructions, updates, and uninstall: **[INSTALL.md](INSTALL.md)**.

## Compatibility

Installed into a target repository, the standards are picked up by:

| Agent | Always-on rules | Skill (loaded on demand) |
|---|---|---|
| Claude Code | `CLAUDE.md` → `@AGENTS.md` | plugin, or `.claude/skills/` |
| OpenAI Codex (CLI/ChatGPT) | `AGENTS.md` | plugin, or `.agents/skills/` |
| Cursor | `AGENTS.md` or `.cursor/rules/*.mdc` | `.agents/skills/` (native) |
| GitHub Copilot (VS Code, CLI, cloud agent, code review) | `AGENTS.md` or `.github/instructions/*.instructions.md` | `.agents/skills/` (native) |
| Gemini CLI | `GEMINI.md` → `@./AGENTS.md` | `.agents/skills/` (native) |
| Windsurf / Devin Desktop | `AGENTS.md` or `.windsurf/rules/` | `.agents/skills/` (scanned) |
| Cline | `AGENTS.md` or `.clinerules/` | `.claude/skills/` (honored) |
| Roo Code | `AGENTS.md` or `.roo/rules/` | `.agents/skills/` |
| AWS Kiro | `AGENTS.md` or `.kiro/steering/` | copy skill to `.kiro/skills/` |
| JetBrains Junie | `AGENTS.md` (also `.junie/AGENTS.md`) | copy skill to `.junie/skills/` |
| opencode | `AGENTS.md` | `.claude/skills/` / `.agents/skills/` (native) |
| Amp (Sourcegraph) | `AGENTS.md` | `.agents/skills/` / `.claude/skills/` (native) |
| Zed | `AGENTS.md` | `.agents/skills/` (native) |
| Aider | `CONVENTIONS.md` via `.aider.conf.yml` | — |
| Google Jules, Devin, Factory droid, Warp, goose, Kilo Code | `AGENTS.md` | goose/Factory also scan `.agents/skills/` |

## The dialect, in one glance

```csharp
public sealed class CacheExpiryService(ILogger Logger, IOptionsMonitor<ServiceOptions> OptionsMonitor,
    CacheManager CacheManager, LockManager LockManager) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken StoppingToken)
    {
        Logger.Information("[{Service}] Starting...", nameof(CacheExpiryService));

        using var Timer = new PeriodicTimer(TimeSpan.FromMinutes(1));

        try
        {
            while (await Timer.WaitForNextTickAsync(StoppingToken))
            {
                foreach (var Target in CacheManager.GetTargets())
                {
                    if (CacheManager.HasCache(Target) is false) continue;

                    await ExpireCacheAsync(Target);
                }
            }
        }
        catch (OperationCanceledException)
        {
            Logger.Information("[{Service}] Stopping...", nameof(CacheExpiryService));
        }

        Logger.Information("[{Service}] Stopped.", nameof(CacheExpiryService));
    }
}
```

PascalCase locals and fields (no `_` prefixes), type-echo naming (`Target Target`), `is false` /
`is null` instead of `!x` / `== null`, one blank line between statements, primary constructors,
sealed by default, C# 15 unions for errors-as-values, caught exceptions named `Error`, zero
`using` directives (GlobalUsings), structured Serilog templates with `[{Service}]` + `nameof`. The
[reference docs](skills/texnomic-coding-standards/references/) carry the full rationale.

## Repository layout

```
├── skills/texnomic-coding-standards/   # canonical Agent Skill (edit HERE)
│   ├── SKILL.md                        # the rule card
│   ├── references/01..08-*.md          # deep-dive docs, loaded on demand
│   └── agents/openai.yaml              # Codex/ChatGPT skill metadata
├── adapters/                           # generated per-vendor rule files (do not edit)
├── scripts/
│   ├── sync-adapters.ps1               # regenerate adapters/ from the skill
│   ├── install.ps1 / install.sh        # install into a target repository
├── .claude-plugin/                     # Claude Code plugin + marketplace manifests
├── .codex-plugin/                      # Codex plugin manifest
└── .agents/plugins/                    # cross-agent marketplace manifest
```

## License

[MIT](LICENSE) © Mohamed Samy (Texnomic)
