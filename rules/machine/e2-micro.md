# Machine: GCP e2-micro VM

Copied into `~/MACHINE.md` by `scripts/bootstrap.sh` (default `MACHINE=e2-micro`), followed by this owner's projects.

- 1 GB RAM + 2 GB swap, ~0.25 vCPU sustained (throttled after bursts).
- Go: `export GOGC=20 GOFLAGS=-p=1` (the runner sets it), else big generated packages thrash in swap.
- One API server at a time next to Postgres. Check `free -h` before heavy jobs (builds, `npm install`).
- Databases: ONE shared Postgres 18 + PostGIS for every project. Start it only when needed: `pg up` (= `pg.sh` in
  agent-developer) → `127.0.0.1:5432`, one database + role per project (user = password = database; table below).
  `pg psql <db>` for a shell, `pg down` when done. Never start a project's own database container here, even if its
  `AGENTS.md` says so. Repo `.env` files are made by bootstrap and already point at it; don't regenerate their keys.
- Never run Expo / Metro here.
- Long-running sessions and servers in `tmux`.
