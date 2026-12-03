# Machine: Docker container on the owner's laptop

Copied into `~/MACHINE.md` by `scripts/bootstrap.sh` with `MACHINE=container` (`docker/`, `docs/container.md`),
followed by this owner's projects.

- Linux container (Docker Desktop, shares the host's RAM and CPUs). No special Go flags needed.
- No Docker inside: you can't start containers. The services below already run next to you.
- Database: ONE shared Postgres 18 + PostGIS for every project, service `db`, port 5432, one database + role per
  project (user = password = database; table below), e.g. `psql "postgresql://<db>:<db>@db:5432/<db>"`. Repo `.env`
  files are made by bootstrap and point at it. If a repo's `AGENTS.md` says to start its own database, ignore that here.
- Nothing here is reachable from the host's browser (no published ports).
- The laptop sleeps: a job can pause mid-run; that's fine.
- Never run Expo / Metro here.
