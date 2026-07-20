<#
.SYNOPSIS
    Installs the Texnomic C# coding standards into a target repository.

.DESCRIPTION
    Two layers:
      Layer 1 - rules: always-on/glob-scoped rule files per coding agent
                (AGENTS.md + CLAUDE.md/GEMINI.md bridges + vendor rule files).
      Layer 2 - skill: the full Agent Skill (SKILL.md + references) copied to
                .agents/skills/ (Codex, Cursor, Copilot, Gemini, Amp, opencode,
                Zed, Goose, ...) and .claude/skills/ (Claude Code).

    Existing files are never overwritten unless -Force is given.

.PARAMETER Target
    Root of the repository to install into.

.PARAMETER Vendors
    Which pieces to install. Any of:
      agents-md, claude, gemini, cursor, github-copilot, windsurf,
      cline, roo, kiro, aider, skill
    Default: agents-md, claude, gemini, skill (covers most agents).

.PARAMETER All
    Install every vendor adapter plus the skill.

.PARAMETER Force
    Overwrite files that already exist in the target.

.EXAMPLE
    ./scripts/install.ps1 -Target C:\Repos\MyService -All
#>

param(
    [Parameter(Mandatory)] [string] $Target,
    [string[]] $Vendors = @('agents-md', 'claude', 'gemini', 'skill'),
    [switch] $All,
    [switch] $Force
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot

$KnownVendors = @('agents-md', 'claude', 'gemini', 'cursor', 'github-copilot', 'windsurf', 'cline', 'roo', 'kiro', 'aider', 'skill')

if ($All) { $Vendors = $KnownVendors }

$Unknown = $Vendors | Where-Object { $KnownVendors -notcontains $_ }

if ($Unknown) { throw "Unknown vendor(s): $($Unknown -join ', '). Known: $($KnownVendors -join ', ')" }

if (-not (Test-Path $Target)) { throw "Target directory does not exist: $Target" }

function Copy-Piece {
    param([string] $Source, [string] $Destination)

    if ((Test-Path $Destination) -and (-not $Force)) {
        Write-Warning "Exists, skipped (use -Force to overwrite): $Destination"
        return
    }

    New-Item -ItemType Directory -Force (Split-Path -Parent $Destination) | Out-Null

    Copy-Item $Source $Destination -Force

    Write-Host "  installed: $Destination"
}

foreach ($Vendor in $Vendors) {
    Write-Host "[$Vendor]"

    switch ($Vendor) {
        'skill' {
            foreach ($SkillRoot in @('.agents\skills', '.claude\skills')) {
                $Destination = Join-Path $Target "$SkillRoot\texnomic-coding-standards"

                if ((Test-Path $Destination) -and (-not $Force)) {
                    Write-Warning "Exists, skipped (use -Force to overwrite): $Destination"
                    continue
                }

                New-Item -ItemType Directory -Force $Destination | Out-Null

                Copy-Item (Join-Path $RepoRoot 'skills\texnomic-coding-standards\*') $Destination -Recurse -Force

                Write-Host "  installed: $Destination"
            }
        }
        'claude' {
            $Destination = Join-Path $Target 'CLAUDE.md'

            if (Test-Path $Destination) {
                if (Select-String -Path $Destination -Pattern '@AGENTS\.md' -Quiet) {
                    Write-Host '  CLAUDE.md already imports AGENTS.md - nothing to do.'
                } else {
                    Write-Warning "CLAUDE.md exists. Add this line to it manually: @AGENTS.md"
                }
            } else {
                Copy-Piece (Join-Path $RepoRoot 'adapters\claude\CLAUDE.md') $Destination
            }
        }
        'gemini' {
            $Destination = Join-Path $Target 'GEMINI.md'

            if (Test-Path $Destination) {
                if (Select-String -Path $Destination -Pattern '@\./AGENTS\.md' -Quiet) {
                    Write-Host '  GEMINI.md already imports AGENTS.md - nothing to do.'
                } else {
                    Write-Warning "GEMINI.md exists. Add this line to it manually: @./AGENTS.md"
                }
            } else {
                Copy-Piece (Join-Path $RepoRoot 'adapters\gemini\GEMINI.md') $Destination
            }
        }
        default {
            $AdapterDir = Join-Path $RepoRoot "adapters\$Vendor"

            Get-ChildItem $AdapterDir -Recurse -File -Force | ForEach-Object {
                $Relative = $_.FullName.Substring($AdapterDir.Length + 1)

                Copy-Piece $_.FullName (Join-Path $Target $Relative)
            }
        }
    }
}

Write-Host ''
Write-Host 'Done. Notes:'
Write-Host ' - aider does not auto-load CONVENTIONS.md; the installed .aider.conf.yml wires it in (merge the read: key if you already had that file).'
Write-Host ' - Windsurf/Devin Desktop, Zed, Junie, Warp, Jules, Devin, Factory, Amp, opencode and Codex all read the installed AGENTS.md natively.'
Write-Host ' - Claude Code reads CLAUDE.md, which imports AGENTS.md via @AGENTS.md.'
