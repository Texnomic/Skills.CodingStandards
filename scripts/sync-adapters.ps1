<#
.SYNOPSIS
    Regenerates every vendor adapter under adapters/ from the canonical skill.

.DESCRIPTION
    skills/texnomic-coding-standards/SKILL.md is the single source of truth.
    This script strips its frontmatter, rewrites reference links to the
    installed-skill location, and wraps the body in each vendor's rule-file
    format (frontmatter, paths, limits). Run it after any SKILL.md edit and
    commit the regenerated adapters together with the change.
#>

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot

$SkillPath = Join-Path $RepoRoot 'skills\texnomic-coding-standards\SKILL.md'

$Raw = Get-Content $SkillPath -Raw

# Strip YAML frontmatter (first '---' ... second '---').
$Match = [regex]::Match($Raw, '(?s)^---\r?\n.*?\r?\n---\r?\n(.*)$')

if (-not $Match.Success) { throw "SKILL.md frontmatter not found." }

$Body = $Match.Groups[1].Value.Trim()

# Rule files land in target-repo roots where references/ does not exist beside
# them; point the links at the installed skill folder instead.
$Body = $Body.Replace('](references/', '](.agents/skills/texnomic-coding-standards/references/')

$Body = $Body.Replace('the numbered docs beside this file', 'the reference docs bundled with the Agent Skill (install layer 2 to get them)')

$Notice = '<!-- Generated from skills/texnomic-coding-standards/SKILL.md by scripts/sync-adapters.ps1 - edit the skill, not this file. -->'

function Write-Adapter {
    param([string] $RelativePath, [string] $Content)

    $FullPath = Join-Path (Join-Path $RepoRoot 'adapters') $RelativePath

    New-Item -ItemType Directory -Force (Split-Path -Parent $FullPath) | Out-Null

    # LF endings + UTF-8 no BOM for cross-platform friendliness.
    [System.IO.File]::WriteAllText($FullPath, $Content.Replace("`r`n", "`n"), [System.Text.UTF8Encoding]::new($false))

    Write-Host "  adapters/$($RelativePath.Replace('\', '/'))"
}

Write-Host 'Generating adapters:'

# ── AGENTS.md (open standard: Codex, Cursor, Copilot, opencode, Amp, Zed, Windsurf/Devin, Jules, Devin, Factory, Warp, Cline, Roo, Junie 2026.1+, Kiro, ...) ──
Write-Adapter 'agents-md\AGENTS.md' @"
$Notice

$Body
"@

# ── Claude Code bridge (reads CLAUDE.md only; @AGENTS.md imports the standard file) ──
Write-Adapter 'claude\CLAUDE.md' @"
$Notice

@AGENTS.md
"@

# ── Gemini CLI bridge (reads GEMINI.md; @path imports are native) ──
Write-Adapter 'gemini\GEMINI.md' @"
$Notice

@./AGENTS.md
"@

# ── Cursor project rule (.mdc, glob-scoped to C#) ──
Write-Adapter 'cursor\.cursor\rules\texnomic-coding-standards.mdc' @"
---
description: Texnomic house C# coding standards and architecture conventions. Apply when writing, reviewing, or refactoring any C# code.
globs: **/*.cs
alwaysApply: false
---

$Notice

$Body
"@

# ── GitHub Copilot path-scoped instructions ──
Write-Adapter 'github-copilot\.github\instructions\texnomic-coding-standards.instructions.md' @"
---
applyTo: "**/*.cs"
---

$Notice

$Body
"@

# ── Windsurf / Devin Desktop rule (12,000 char limit per file) ──
$WindsurfContent = @"
---
trigger: glob
globs: **/*.cs
---

$Notice

$Body
"@

if ($WindsurfContent.Length -gt 12000) { throw "Windsurf adapter exceeds the 12,000-character rule-file limit ($($WindsurfContent.Length))." }

Write-Adapter 'windsurf\.windsurf\rules\texnomic-coding-standards.md' $WindsurfContent

# ── Cline rule (paths: frontmatter makes it conditional on C# files) ──
Write-Adapter 'cline\.clinerules\texnomic-coding-standards.md' @"
---
paths:
  - "**/*.cs"
---

$Notice

$Body
"@

# ── Roo Code rule (plain markdown, no frontmatter supported) ──
Write-Adapter 'roo\.roo\rules\texnomic-coding-standards.md' @"
$Notice

$Body
"@

# ── AWS Kiro steering (fileMatch inclusion) ──
Write-Adapter 'kiro\.kiro\steering\texnomic-coding-standards.md' @"
---
inclusion: fileMatch
fileMatchPattern: "**/*.cs"
---

$Notice

$Body
"@

# ── Aider conventions (not auto-loaded; .aider.conf.yml wires it in) ──
Write-Adapter 'aider\CONVENTIONS.md' @"
$Notice

$Body
"@

Write-Adapter 'aider\.aider.conf.yml' @"
# Loads the Texnomic C# conventions read-only into every aider chat.
# Merge this key into your existing .aider.conf.yml if you already have one.
read: [CONVENTIONS.md]
"@

Write-Host 'Done.'
