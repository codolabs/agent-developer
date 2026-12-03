#!/usr/bin/env bash
# Container entrypoint (docs/container.md).
#   loop (default): wait for gh login, clone + bootstrap agent-developer and your config, then one runner tick every
#                   AGENT_INTERVAL s.
#   shell:          interactive shell, e.g. first-time logins (gh, agy, claude).
# Env (docker/.env, see docker/env.example): AGENT_REPO (this repo, owner/name), AGENT_CONFIG_REPO (your private
# config repo), AGENT_HOME (checkout path of this repo, default ~/agent-developer).
set -euo pipefail
repo=${AGENT_HOME:-"$HOME/agent-developer"}

case "${1:-loop}" in
  loop) ;;
  shell) exec bash ;;     # not -l: Debian's /etc/profile resets PATH (drops Go)
  *) exec "$@" ;;
esac

until gh auth status >/dev/null 2>&1; do
  echo "gh not logged in. Run: docker compose run --rm runner shell   (then gh auth login, agy, claude)"
  sleep 300
done
gh auth setup-git

: "${AGENT_REPO:?set AGENT_REPO in docker/.env}"
if [ ! -d "$repo/.git" ]; then gh repo clone "$AGENT_REPO" "$repo"; fi
git -C "$repo" pull -q --ff-only || echo "agent-developer: pull failed, using the local checkout"
cfg=${AGENT_CONFIG:-"$HOME/.config/agent-developer"}
if [ -d "$cfg/.git" ]; then git -C "$cfg" pull -q --ff-only || echo "config: pull failed, using the local checkout"; fi
MACHINE=container "$repo/scripts/bootstrap.sh"
MACHINE=container "$repo/scripts/pg.sh" up || echo "pg.sh up failed (is service db up?)"

while :; do
  "$repo/scripts/agent-loop.sh" || echo "$(date -u +%FT%TZ) tick failed (exit $?)"
  sleep "${AGENT_INTERVAL:-60}"
done
