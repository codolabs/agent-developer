#!/usr/bin/env bash
# Shared dev Postgres (PostGIS 18) for every project in projects.conf: one role + database each (user = password = name).
#   pg.sh up          start it (VM: services/postgres, 127.0.0.1:5432; container: service `db` is already up) and
#                     create missing roles, databases and extensions
#   pg.sh down        stop it, data kept (VM only)
#   pg.sh psql [db]   psql as the superuser (default db: postgres)
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
. "$here/lib.sh"
dir="$(cd "$here/.." && pwd)/services/postgres"
dc() { docker compose -f "$dir/compose.yml" "$@"; }
if [ "$MACHINE" = container ]; then
  su_psql() { PGPASSWORD=postgres psql -h db -U postgres "$@"; }
else
  su_psql() { dc exec -T postgres psql -U postgres "$@"; }
fi

ensure_sql() {
  projects | while read -r _ _ _ db ext _; do
    [ "$db" = - ] && continue
    printf "SELECT format('CREATE ROLE %%I LOGIN PASSWORD %%L', '%s', '%s') WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '%s')\\\\gexec\n" "$db" "$db" "$db"
    printf "SELECT format('CREATE DATABASE %%I OWNER %%I', '%s', '%s') WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = '%s')\\\\gexec\n" "$db" "$db" "$db"
    if [ "$ext" != - ]; then
      printf '\\c %s\n' "$db"
      for e in ${ext//,/ }; do printf 'CREATE EXTENSION IF NOT EXISTS %s;\n' "$e"; done
      printf '\\c postgres\n'
    fi
  done
}

case ${1:-up} in
  up)
    [ "$MACHINE" = container ] || dc up -d --wait postgres >/dev/null
    ensure_sql | su_psql -v ON_ERROR_STOP=1 -q -d postgres
    echo "postgres up; databases: $(projects | awk '$4 != "-" {printf "%s ", $4}')(user = password = name)"
    ;;
  down) [ "$MACHINE" = container ] && { echo "container: db is a compose service, stop it from the host" >&2; exit 1; }; dc stop postgres ;;
  psql) shift; if [ "$MACHINE" = container ]; then su_psql -d "${1:-postgres}"; else dc exec postgres psql -U postgres -d "${1:-postgres}"; fi ;;
  sql)  ensure_sql ;;   # print the ensure SQL (debug)
  *) echo "usage: $0 up|down|psql [db]" >&2; exit 2 ;;
esac
