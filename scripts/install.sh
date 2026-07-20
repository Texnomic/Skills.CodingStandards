#!/usr/bin/env bash
# Installs the Texnomic C# coding standards into a target repository.
#
# Layers:
#   Layer 1 - rules: AGENTS.md + CLAUDE.md/GEMINI.md bridges + vendor rule files.
#   Layer 2 - skill: full Agent Skill copied to .agents/skills/ and .claude/skills/.
#
# Usage:
#   ./scripts/install.sh -t /path/to/repo             # default set: agents-md,claude,gemini,skill
#   ./scripts/install.sh -t /path/to/repo -a          # everything
#   ./scripts/install.sh -t /path/to/repo -v "cursor,windsurf,skill"
#   ./scripts/install.sh -t /path/to/repo -a -f       # overwrite existing files

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

TARGET=""
VENDORS="agents-md,claude,gemini,skill"
FORCE=0

KNOWN="agents-md claude gemini cursor github-copilot windsurf cline roo kiro aider skill"

while getopts "t:v:af" opt; do
  case "$opt" in
    t) TARGET="$OPTARG" ;;
    v) VENDORS="$OPTARG" ;;
    a) VENDORS="$(echo "$KNOWN" | tr ' ' ',')" ;;
    f) FORCE=1 ;;
    *) echo "Usage: $0 -t <target-repo> [-v vendor,vendor] [-a] [-f]" >&2; exit 2 ;;
  esac
done

[ -n "$TARGET" ] || { echo "Missing -t <target-repo>" >&2; exit 2; }
[ -d "$TARGET" ] || { echo "Target directory does not exist: $TARGET" >&2; exit 2; }

copy_piece() { # $1 = source file, $2 = destination file
  if [ -e "$2" ] && [ "$FORCE" -ne 1 ]; then
    echo "  exists, skipped (use -f to overwrite): $2"
    return
  fi
  mkdir -p "$(dirname "$2")"
  cp "$1" "$2"
  echo "  installed: $2"
}

IFS=',' read -ra LIST <<< "$VENDORS"
for VENDOR in "${LIST[@]}"; do
  case " $KNOWN " in
    *" $VENDOR "*) ;;
    *) echo "Unknown vendor: $VENDOR (known: $KNOWN)" >&2; exit 2 ;;
  esac

  echo "[$VENDOR]"
  case "$VENDOR" in
    skill)
      for SKILL_ROOT in ".agents/skills" ".claude/skills"; do
        DEST="$TARGET/$SKILL_ROOT/texnomic-coding-standards"
        if [ -e "$DEST" ] && [ "$FORCE" -ne 1 ]; then
          echo "  exists, skipped (use -f to overwrite): $DEST"
          continue
        fi
        mkdir -p "$DEST"
        cp -R "$REPO_ROOT/skills/texnomic-coding-standards/." "$DEST/"
        echo "  installed: $DEST"
      done
      ;;
    claude)
      DEST="$TARGET/CLAUDE.md"
      if [ -e "$DEST" ]; then
        if grep -q '@AGENTS\.md' "$DEST"; then
          echo "  CLAUDE.md already imports AGENTS.md - nothing to do."
        else
          echo "  WARNING: CLAUDE.md exists. Add this line to it manually: @AGENTS.md"
        fi
      else
        copy_piece "$REPO_ROOT/adapters/claude/CLAUDE.md" "$DEST"
      fi
      ;;
    gemini)
      DEST="$TARGET/GEMINI.md"
      if [ -e "$DEST" ]; then
        if grep -q '@\./AGENTS\.md' "$DEST"; then
          echo "  GEMINI.md already imports AGENTS.md - nothing to do."
        else
          echo "  WARNING: GEMINI.md exists. Add this line to it manually: @./AGENTS.md"
        fi
      else
        copy_piece "$REPO_ROOT/adapters/gemini/GEMINI.md" "$DEST"
      fi
      ;;
    *)
      ADAPTER_DIR="$REPO_ROOT/adapters/$VENDOR"
      (cd "$ADAPTER_DIR" && find . -type f | sed 's|^\./||') | while read -r REL; do
        copy_piece "$ADAPTER_DIR/$REL" "$TARGET/$REL"
      done
      ;;
  esac
done

echo ""
echo "Done. Notes:"
echo " - aider does not auto-load CONVENTIONS.md; the installed .aider.conf.yml wires it in (merge the read: key if you already had that file)."
echo " - Windsurf/Devin Desktop, Zed, Junie, Warp, Jules, Devin, Factory, Amp, opencode and Codex all read the installed AGENTS.md natively."
echo " - Claude Code reads CLAUDE.md, which imports AGENTS.md via @AGENTS.md."
