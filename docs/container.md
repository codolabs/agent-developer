# Agent machine in a Docker container (on your laptop)

Runs the same issue runner (`scripts/agent-loop.sh`) as the VM, in a Linux container on your laptop. Files:
`docker/Dockerfile`, `docker/compose.yml`, `docker/entrypoint.sh`. Machine notes for agents: `rules/machine/container.md`
(linked as `~/MACHINE.md`).

| | VM (`docs/setup.md`) | Container (this doc) |
|---|---|---|
| Runs | always | only while the laptop is awake (lid closed = sleep) |
| Speed | e2-micro, Go needs `GOGC=20 -p=1` | Mac CPUs, Go defaults |
| Database | shared Postgres (`pg up`, `services/postgres`) | shared Postgres = service `db` (roles + databases from `projects.conf`) |
| Isolation | own VM | container: no access to your home, `~/.claude`, other `gh` accounts, Docker socket |

**Never run both against the same repos**: the job lock is per machine, so both would take the same issue. Stop the VM
timer first (below).

## Layout

- Image: Debian bookworm + Go (from `go.mod`), Node 22 + corepack, `gh`, `psql`, Python 3; `agy` and Claude Code are
  installed into the user's home.
- Volume `home` = `/home/agent` (user `agent`): logins (`gh`, `agy`, `claude`), `~/Projects/...` clones, worktrees in
  `~/scratch`, Go and node caches. `agy` and `claude` self-update inside it. Rebuilding the image keeps it.
- Volume `pgdata`: Postgres data (PostGIS 18). One database + role per project (from `projects.conf`, made by `pg.sh up` on
  every start), reachable only from the runner as `db:5432`. No ports are published to the host.
- No Docker inside the container (no socket, no DinD): agents can't start containers; the DB is a sibling service.

## First run

```sh
cd <agent-developer>/docker
cp env.example .env                       # set AGENT_REPO, AGENT_CONFIG_REPO
docker compose build
docker compose up -d db
docker compose run --rm runner shell      # interactive shell in the home volume
```

In that shell, once:

```sh
gh auth login                             # as your bot account (or pipe a token: gh auth login --with-token)
git config --global user.name <bot>
git config --global user.email <bot-id>+<bot>@users.noreply.github.com
agy                                       # log in (paste-the-URL flow), then /exit
claude                                    # log in, then /exit
exit
```

Repo `.env` files are made by bootstrap on start (shared DB at `db`, generated dev keys); add anything that can't be
generated with `docker compose cp <file> runner:<path>`.

If a VM polls the same repos, stop its timer first (`systemctl --user disable --now agent-loop.timer` there). Then:

```sh
docker compose up -d
docker compose logs -f runner
```

On start the entrypoint waits for `gh` login, clones `AGENT_REPO` and (via bootstrap) `AGENT_CONFIG_REPO` (or pulls
them), runs `MACHINE=container scripts/bootstrap.sh` (rules, skills, repo clones, `.env`), `pg.sh up` (roles +
databases), then one runner tick every 60 s (`AGENT_INTERVAL`).

## Operate

| Do | Command (in `docker/`) |
|---|---|
| Watch | `docker compose logs -f runner`; per-job logs: `docker compose exec runner ls ~/scratch/agent-loop` |
| Shell in the running container | `docker compose exec runner bash` |
| Pause / resume | `docker compose stop runner` / `docker compose start runner` |
| Update runner, rules or config | push the repo, then `docker compose restart runner` (entrypoint pulls both) |
| Rebuild tools (Go/Node bump) | edit `Dockerfile`, `docker compose up -d --build` |
| Reset a project DB | `docker compose exec db psql -U postgres -c 'DROP DATABASE <db>'`, then `docker compose restart runner` (recreates it) |
| Wipe everything | `docker compose down -v` (deletes logins, clones and DB data) |
| Back to the VM | `docker compose stop runner`, then on the VM (disable removed the linked units): `ln -sf <agent-developer>/systemd/agent-loop.{service,timer} ~/.config/systemd/user/ && systemctl --user daemon-reload && systemctl --user enable --now agent-loop.timer` |

Runner settings: owner and repos in your config (`agent.conf`, `projects.conf`); env in `compose.yml`: `AGENT_GOGC` /
`AGENT_GOFLAGS` (empty = Go defaults), `AGENT_INTERVAL`.
