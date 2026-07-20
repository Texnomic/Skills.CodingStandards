# Installation

Two independent layers — install either or both:

- **Layer 1 — rules**: always-on (or C#-glob-scoped) rule files each agent reads on every
  request. Guarantees the dialect is enforced even for one-line edits.
- **Layer 2 — skill**: the full [Agent Skill](https://agentskills.io) with progressive
  disclosure — agents see only the name + description until a C# task makes them load the rule
  card, and the seven reference docs only when they need the deep detail.

The fastest path is the installer, which handles both layers for every agent:

```powershell
git clone https://github.com/Texnomic/Skills.CodingStandards
cd Skills.CodingStandards

# Windows
./scripts/install.ps1 -Target C:\Path\To\YourRepo -All

# macOS / Linux
./scripts/install.sh -t /path/to/your-repo -a
```

Default (no `-All`/`-a`) installs the broadly-shared pieces: `AGENTS.md`, the `CLAUDE.md` and
`GEMINI.md` bridges, and the skill under `.agents/skills/` + `.claude/skills/`. Select
individual pieces with `-Vendors cursor,windsurf,skill` (PowerShell) or `-v cursor,windsurf,skill`
(bash). Existing files are never overwritten without `-Force`/`-f`.

Everything below is the manual, per-agent version of the same thing.

---

## Claude Code

**As a plugin** (recommended — auto-updates with `git pull`):

```bash
git clone https://github.com/Texnomic/Skills.CodingStandards ./texnomic-skills
claude plugin marketplace add ./texnomic-skills
claude plugin install texnomic-coding-standards@texnomic-skills
```

Verify with `claude plugin list`; invoke explicitly with `/texnomic-coding-standards`, or let it
trigger automatically on C# work.

**As a repo skill**: copy `skills/texnomic-coding-standards/` into your repo's
`.claude/skills/`. **Always-on rules**: put the adapter `adapters/claude/CLAUDE.md` at your repo
root — it is a one-line `@AGENTS.md` import, so also install `adapters/agents-md/AGENTS.md`. If
you already have a `CLAUDE.md`, just add the line `@AGENTS.md` to it.

## OpenAI Codex (CLI / ChatGPT)

**As a plugin**:

```bash
codex plugin marketplace add Texnomic/Skills.CodingStandards --ref main
codex plugin add texnomic-coding-standards@texnomic-skills
```

Request explicitly with `$texnomic-coding-standards`, or let it trigger implicitly.

**As a repo skill**: copy `skills/texnomic-coding-standards/` to `.agents/skills/` in your repo
(Codex also reads `~/.agents/skills/` for all projects). **Always-on rules**: `AGENTS.md` at the
repo root (Codex concatenates root→cwd; keep it under the 32 KiB combined default budget).

## Cursor

- **Rules**: copy `adapters/cursor/.cursor/rules/texnomic-coding-standards.mdc` into your repo —
  glob-scoped to `**/*.cs`. Cursor also reads `AGENTS.md` natively if you prefer one file.
- **Skill**: Cursor natively loads skills from `.agents/skills/` (and `~/.cursor/skills/`
  globally) — the installer's skill layer covers it.

## GitHub Copilot (VS Code, CLI, cloud agent, code review)

- **Rules**: copy `adapters/github-copilot/.github/instructions/texnomic-coding-standards.instructions.md`
  (path-scoped via `applyTo: "**/*.cs"`). Repo-wide `AGENTS.md` also works across Copilot
  surfaces.
- **Skill**: Copilot reads Agent Skills from `.github/skills/`, `.claude/skills/`, and
  `.agents/skills/` — the installer's skill layer covers it. Personal skills go in
  `~/.copilot/skills/`.

## Gemini CLI

- **Rules**: `GEMINI.md` at the repo root importing the shared file via `@./AGENTS.md`
  (adapter: `adapters/gemini/GEMINI.md`). Alternatively set
  `{"context": {"fileName": ["GEMINI.md", "AGENTS.md"]}}` in `.gemini/settings.json`.
- **Skill**: Gemini CLI reads `.agents/skills/` (workspace) and `~/.agents/skills/` (user) —
  the installer's skill layer covers it. Activation asks for consent on first use.

## Windsurf / Devin Desktop

- **Rules**: copy `adapters/windsurf/.windsurf/rules/texnomic-coding-standards.md`
  (`trigger: glob` on `**/*.cs`; the file is within the 12,000-char limit). Newer builds also
  accept `.devin/rules/`, and root `AGENTS.md` is read natively as always-on.
- **Skill**: Cascade scans `.agents/skills/` and `.claude/skills/` — the installer's skill layer
  covers it.

## Cline

- **Rules**: copy `adapters/cline/.clinerules/texnomic-coding-standards.md` (conditional on
  `**/*.cs` via `paths:` frontmatter). Cline also reads `AGENTS.md`.
- **Skill**: Cline honors `.claude/skills/` (and `.cline/skills/`) — the installer's skill layer
  covers it.

## Roo Code

- **Rules**: copy `adapters/roo/.roo/rules/texnomic-coding-standards.md`. Roo also reads
  `AGENTS.md` by default.
- **Skill**: Roo reads `.roo/skills/` and `.agents/skills/` — the installer's skill layer covers it.

## AWS Kiro

- **Rules**: copy `adapters/kiro/.kiro/steering/texnomic-coding-standards.md`
  (`inclusion: fileMatch` on `**/*.cs`). Kiro also picks up root `AGENTS.md` (always included).
- **Skill**: copy `skills/texnomic-coding-standards/` to `.kiro/skills/texnomic-coding-standards/`
  (workspace) or `~/.kiro/skills/` (global).

## JetBrains Junie

- **Rules**: root `AGENTS.md` is read natively (2026.1+); `.junie/AGENTS.md` takes precedence if
  you want a Junie-specific variant.
- **Skill**: copy `skills/texnomic-coding-standards/` to `.junie/skills/texnomic-coding-standards/`
  (or `~/.junie/skills/` globally).

## opencode

- **Rules**: root `AGENTS.md` (project) or `~/.config/opencode/AGENTS.md` (global). You can also
  aggregate via `opencode.json`: `"instructions": ["AGENTS.md"]`.
- **Skill**: opencode natively reads `.opencode/skills/`, `.claude/skills/`, and
  `.agents/skills/` — the installer's skill layer covers it.

## Amp (Sourcegraph)

- **Rules**: root `AGENTS.md` (Amp reads cwd + parents; subtree files load lazily).
- **Skill**: Amp reads `.agents/skills/` and `.claude/skills/` — the installer's skill layer
  covers it.

## Zed

- **Rules**: root `AGENTS.md`. Note Zed uses exactly one project rules file, first match of:
  `.rules`, `.cursorrules`, `.windsurfrules`, `.clinerules`, `.github/copilot-instructions.md`,
  `AGENT.md`, `AGENTS.md`, `CLAUDE.md`, `GEMINI.md` — if you installed other adapters in the
  same repo, whichever is first in that list shadows the rest (they carry identical content, so
  behavior is the same either way).
- **Skill**: Zed loads skills from `.agents/skills/` (project) and `~/.agents/skills/` (global).

## Aider

Aider loads no rules file automatically. Copy both aider adapters to the repo root:

- `adapters/aider/CONVENTIONS.md`
- `adapters/aider/.aider.conf.yml` (contains `read: [CONVENTIONS.md]`)

If you already have `.aider.conf.yml`, merge the `read:` key instead. One-off alternative:
`aider --read CONVENTIONS.md` or `/read-only CONVENTIONS.md` in chat.

## Google Jules, Devin, Factory droid, Warp, goose, Kilo Code

Root `AGENTS.md` is read natively by all of them — the default installer layer covers it.
Factory droid and goose additionally scan `.agents/skills/` for the full skill.

---

## Updating

- **Plugins**: `cd texnomic-skills && git pull` (Claude Code). For Codex, upgrade the
  marketplace, then remove and re-add the plugin.
- **Copied files**: re-run the installer with `-Force`/`-f` from a fresh `git pull` of this repo.

## Uninstalling

- **Claude Code**: `claude plugin uninstall texnomic-coding-standards@texnomic-skills`, then
  `claude plugin marketplace remove texnomic-skills`.
- **Codex**: `codex plugin remove texnomic-coding-standards`, then remove the marketplace.
- **Copied files**: delete the installed files (`AGENTS.md`, `CLAUDE.md`/`GEMINI.md` bridges,
  the vendor rule files, and the `.agents/skills/` / `.claude/skills/` folders).

## Troubleshooting

- **The agent still writes camelCase locals** — confirm the rules layer is loaded (ask the agent
  "what coding standards apply here?"). Skills alone rely on the agent choosing to load them;
  the rules layer removes that choice. Install both.
- **Windsurf ignores the rule** — per-file rule limit is 12,000 chars and over-budget content is
  silently dropped; keep `global_rules.md` under 6,000 chars if you add one.
- **Codex ignores nested guidance** — combined AGENTS.md budget defaults to 32 KiB
  (`project_doc_max_bytes` in `~/.codex/config.toml`).
- **Claude Code doesn't see AGENTS.md** — Claude Code reads `CLAUDE.md` only; make sure it
  contains the `@AGENTS.md` import line.
- **Skill never triggers** — descriptions are matched against the task; say "C#" or name a
  Texnomic repo in your prompt, or invoke it explicitly (`/texnomic-coding-standards` in Claude
  Code, `$texnomic-coding-standards` in Codex).
