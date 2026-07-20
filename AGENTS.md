# Repository guide for coding agents

This repository distributes the **Texnomic C# Coding Standards** as an Agent Skill plus
per-vendor rule-file adapters. It contains no C# code itself — the standards documents are the
product.

## Single source of truth

`skills/texnomic-coding-standards/SKILL.md` (rule card) and its `references/*.md` (deep dives)
are canonical. Everything under `adapters/` is **generated** from SKILL.md by
`scripts/sync-adapters.ps1` — never edit adapter files by hand.

## Editing workflow

1. Edit `skills/texnomic-coding-standards/SKILL.md` and/or the reference docs.
2. Run `pwsh scripts/sync-adapters.ps1` to regenerate `adapters/`.
3. Commit the skill change and the regenerated adapters together.

## Constraints to preserve

- SKILL.md frontmatter must keep `name: texnomic-coding-standards` (it must match the directory
  name, per the Agent Skills spec) and a `description` under 1024 characters that says what the
  skill does *and* when to trigger.
- Keep the SKILL.md body a compact rule card (target < 120 lines): detail belongs in
  `references/`. The Windsurf adapter hard-fails generation above 12,000 characters — that is
  the canary for the body growing too big.
- Manifest names are load-bearing: `texnomic-coding-standards` (plugin) and `texnomic-skills`
  (marketplace) appear in `.claude-plugin/marketplace.json`, `.claude-plugin/plugin.json`,
  `.codex-plugin/plugin.json`, `.agents/plugins/marketplace.json`, and the install commands in
  README.md / INSTALL.md. Rename in all places or none.
- `scripts/install.ps1` and `scripts/install.sh` must stay behaviorally identical.
