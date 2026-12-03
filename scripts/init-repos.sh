#!/usr/bin/env bash
# Write a standalone AGENTS.md (+ CLAUDE.md = @AGENTS.md) for every cloned repo under ~/Projects that has none,
# using Claude Code headless. Run after bootstrap.sh and after logging in to claude; re-run after cloning more repos.
# Idempotent: repos with AGENTS.md are skipped. One repo at a time (small machines). DRY_RUN=1 lists only.
set -euo pipefail

root="${1:-$HOME/Projects}"
prompt='Write a standalone AGENTS.md for this repo from its code: purpose, commands (setup, build, test, run, deploy),
architecture (main packages/folders and what they do), conventions, and cross-repo contracts if any. Keep it short and
factual; read the code, do not guess. Then create CLAUDE.md containing only the line @AGENTS.md. Follow the global rules.
Do not change any other file. Do not commit.'

if [ "${DRY_RUN:-}" != 1 ]; then command -v claude >/dev/null || { echo "claude not installed" >&2; exit 1; }; fi

find "$root" -maxdepth 4 -type d -name .git -prune -print | sort | while read -r git; do
  dir=$(dirname "$git")
  if [ -f "$dir/AGENTS.md" ]; then
    # AGENTS.md written by another agent (e.g. agy): only the CLAUDE.md pointer is missing, no LLM needed
    if [ ! -e "$dir/CLAUDE.md" ]; then
      echo "pointer $dir/CLAUDE.md"
      if [ "${DRY_RUN:-}" != 1 ]; then echo '@AGENTS.md' >"$dir/CLAUDE.md"; fi
    fi
    continue
  fi
  echo "init $dir"
  if [ "${DRY_RUN:-}" = 1 ]; then continue; fi
  # </dev/null: claude must not eat the repo list on stdin
  (cd "$dir" && claude -p "$prompt" --permission-mode acceptEdits --allowedTools "Read,Glob,Grep,Write,Edit" </dev/null) \
    || echo "failed: $dir" >&2
done
