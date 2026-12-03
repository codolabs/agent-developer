#!/usr/bin/env bash
# Create each project's git-ignored .env from its example.env, once (never overwrites: an existing .env may hold keys
# that local data depends on). Driven by projects.conf (envdir + extra KEY=VALUE fields, see config.example/): points
# POSTGRES_* at the shared Postgres (user = password = db) and fills generated values. Run by bootstrap.sh.
set -euo pipefail
here=$(dirname "$(readlink -f "$0")")
. "$here/lib.sh"
case $MACHINE in container) dbhost=db ;; *) dbhost=127.0.0.1 ;; esac

projects | while read -r slug path poll db ext envdir extra; do
  [ "$envdir" = - ] && continue
  d="$BASE/$path/$envdir"; d=${d%/.}
  [ -f "$d/example.env" ] || { echo "skip $slug: no $d/example.env"; continue; }
  [ -f "$d/.env" ] && continue
  ( umask 077; cp "$d/example.env" "$d/.env" )
  set_kv() { # set_kv KEY VALUE: replace KEY=... (also a commented-out one), else append
    local v=${2//|/\\|}
    if grep -q "^#* *$1=" "$d/.env"; then sed -i "s|^#* *$1=.*|$1=$v|" "$d/.env"; else printf '%s=%s\n' "$1" "$2" >>"$d/.env"; fi
  }
  if [ "$db" != - ]; then
    set_kv POSTGRES_HOST "$dbhost"; set_kv POSTGRES_PORT 5432; set_kv POSTGRES_SSLMODE disable
    set_kv POSTGRES_USER "$db"; set_kv POSTGRES_PASSWORD "$db"; set_kv POSTGRES_DB "$db"
  fi
  key=""
  for kv in $extra; do
    k=${kv%%=*} v=${kv#*=}
    case $v in
      @rand-base64-32) v=$(openssl rand -base64 32) ;;
      @ed25519-private|@ed25519-public)
        if [ -z "$key" ]; then key=$(mktemp); openssl genpkey -algorithm ed25519 -out "$key" 2>/dev/null; fi
        if [ "$v" = @ed25519-private ]; then v=$(base64 -w0 "$key"); else v=$(openssl pkey -in "$key" -pubout | base64 -w0); fi ;;
    esac
    set_kv "$k" "$v"
  done
  [ -n "$key" ] && rm -f "$key"
  echo "created $d/.env${db:+ (db $db on $dbhost)}"
done
