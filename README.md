# agent-developer

Run coding agents (`agy`, Claude Code) unattended on a small dev machine: a cloud VM (`docs/setup.md`) or a Docker
container on your laptop (`docs/container.md`). You open a GitHub issue; the runner picks it up, a headless agent works
on it in a fixed worktree, and the runner opens the PR (`docs/using-issues.md`, design in `docs/issue-agent.md`).

This repo is generic. Everything about you (GitHub user, code root, which repos, their databases and `.env` values)
lives in your own config, best kept in a private repo: see `config.example/`.

```
config.example/        agent.conf (OWNER, BASE, MACHINE) + projects.conf (repo, path, poll, db, .env): copy to your config
rules/global.md        common rules for every agent (~/.claude/CLAUDE.md imports it; ~/.gemini/GEMINI.md is a symlink to it)
rules/machine/         machine profiles (limits, DB host): e2-micro.md (VM), container.md; bootstrap writes ~/MACHINE.md
                       = profile + your projects and databases
rules/gitignore        global git ignore: agent files never committed (installed as ~/.config/git/ignore)
scripts/bootstrap.sh   config, rules, ~/MACHINE.md, skills, repo clones, .env files; idempotent
scripts/lib.sh         loads your config ($AGENT_CONFIG, default ~/.config/agent-developer)
scripts/pg.sh          shared dev Postgres for all projects: up | down | psql [db] (linked as ~/.local/bin/pg)
scripts/env-init.sh    each repo's .env from its example.env, pointed at the shared DB (only where missing)
scripts/init-repos.sh  Claude writes AGENTS.md for every cloned repo missing one; run after bootstrap
scripts/agent-loop.sh  issue runner: one tick = one GitHub issue → headless agent → PR (linked as ~/.local/bin/agent-loop)
systemd/               user timer + service that run agent-loop every minute (VM)
docker/                Dockerfile + compose (runner + shared Postgres `db`) + entrypoint loop (container); env.example
services/postgres/     shared dev Postgres (PostGIS 18) for the VM
skills/                agent skills (SKILL.md), installed as ~/.agents/skills/<name> (agy) + ~/.claude/skills/<name>.
                       component-preview: HTML preview of one changed UI component
docs/                  setup.md, container.md, using-issues.md (owner guide), issue-agent.md (design)
```

## Install on a machine

```sh
gh repo clone <you>/agent-config ~/.config/agent-developer   # your private config (or copy config.example/ there)
gh repo clone <you>/agent-developer ~/agent-developer        # this repo or your fork; any path works
~/agent-developer/scripts/bootstrap.sh                       # NO_CLONE=1 to skip cloning; MACHINE=container in the container
~/agent-developer/scripts/init-repos.sh                      # after `claude` is logged in; DRY_RUN=1 to list only
```

Update: `git pull` here and in your config, then re-run `bootstrap.sh` (it regenerates `~/MACHINE.md`, clones new repos,
creates missing `.env` files). `rules/global.md` is read in place, so rule edits apply on pull.

Existing files at the link paths are moved to `<file>.bak.<timestamp>`, never overwritten. `~/.claude/CLAUDE.md` is kept
and gets the import line appended, so Claude's memory writes stay local. `~/.gemini/GEMINI.md` is a symlink on purpose:
anything agy writes there lands in this repo as an uncommitted change for you to resolve on `git pull`. Agents propose
rule changes on a branch + PR, never by pushing `main` (see `rules/global.md`).
