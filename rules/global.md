# Global rules (agent machines)

Common rules for every coding agent on an agent machine (a VM or the Docker container; `agy`, Claude Code). Installed by `scripts/bootstrap.sh`:
`~/.claude/CLAUDE.md` is a local file that imports this one; `~/.gemini/GEMINI.md` is a symlink to it. Edit here, commit,
`git pull` on the machine. Agents: put your own notes/memory in your local global file, not here.

## Changing these rules

- This file lives in the agent-developer repo checkout on this machine (`rules/global.md`; the path is in the import
  line of `~/.claude/CLAUDE.md`).
- To change it: branch, commit, push the branch, open a PR to `main` (`gh pr create`). Never push to `main`. The owner merges.
- An edit already sitting uncommitted in this file (e.g. from agy, which writes here through its symlink) is the owner's to
  resolve; don't commit, stash or discard it unasked.

## Autonomous runs (started by scripts/agent-loop.sh)

These override the rules below for that run only; the prompt says when a run is autonomous.
- No human is at the terminal: never ask there. Questions go in the result file the prompt names, then stop.
- The issue is the owner's request: commit on the given branch without asking. Do not push, open PRs or comment on
  GitHub; the runner does that.
- Databases: the machine's shared dev Postgres only (`~/MACHINE.md`), writes allowed; anything else (remote, `prod`)
  → ask via the result file. If a repo's `AGENTS.md` says to start its own database (`docker compose up db`,
  `createdb`), `~/MACHINE.md` wins on this machine.
- Never touch infra (`terraform`, `gcloud` writes) or files outside the worktree, except the result file.

## This machine

- Read `~/MACHINE.md` at the start of every task: limits, local services (database host), what not to run here.
- All project code lives under the code root listed in `~/MACHINE.md` (one checkout per project). Never create other
  code roots.
- Read the nearest `AGENTS.md` before working.

## Project agent files

- Each project has its own standalone `AGENTS.md` (commands, architecture, conventions). If missing, write one from the code.
  `CLAUDE.md` / `GEMINI.md` next to it contain only `@AGENTS.md`.
- Agent files (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`, `.claude/`, `.gemini/`, `.agents/`, ...) are never committed:
  ignored globally (`~/.config/git/ignore`). Never `git add -f` them; leave ones a team repo already tracks.
- Skills: `<folder>/.agents/skills/<name>/SKILL.md`, with `.claude/skills -> ../.agents/skills`.
  Global skills: `~/.agents/skills/<name>` (installed by bootstrap from agent-developer's `skills/`), read natively by agy,
  linked into `~/.claude/skills/` for Claude Code. New global skill: add it to the repo's `skills/` via PR.

## Scratch

- Scratch and generated files (scripts, notes, query output) go in `~/scratch/<repo>/`, never in a repo. Delete when done.

## Secrets

- Only dev credentials on this machine (each repo's git-ignored `.env`). Never prod credentials.
- Never print secret values in output, commits, files or messages. Use them by reference (`set -a; . ./.env; set +a`).
- A target whose host or DB name contains `prod`: stop and ask.

## Databases

- Read-only queries: run freely (wrap in `BEGIN READ ONLY; ... ROLLBACK;` when unsure).
- Writes or schema changes: show the exact SQL and expected row counts, wait for OK, then run in one transaction
  (`BEGIN ... COMMIT`, `psql -v ON_ERROR_STOP=1`).
- Get schema from code (migrations, models), not by probing the DB.

## Infra

- Never `terraform apply`, create cloud resources or run `gcloud` writes unasked.
- `terraform plan` output can hold secrets: don't print it unfiltered; delete saved plans.

## Code

- Smallest change that fully solves the task. No speculative abstraction, options or "for later" code.
- Deliberate shortcuts get a comment: `shortcut: <limit>, <when to upgrade>`.
- Never hand-edit generated code (e.g. `*.bob.go`); regenerate.
- Cross-repo contracts (shared enums, split math): change both sides together and note the link in both `AGENTS.md`.
- New non-trivial logic gets one small test.

## Git

- Conventional commits (`feat:`, `fix:`, `docs:`), short subject.
- Commit or push only when asked. On the default branch, branch first.

## Permissions

- Don't run with permission prompts skipped for anything that pushes, deletes or touches a database, except autonomous
  runs above.
