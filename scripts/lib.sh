# Sourced by the scripts: loads the owner's config (never part of this repo).
# Config dir: $AGENT_CONFIG, default ~/.config/agent-developer (a clone of your private config repo, or plain files).
# Layout: config.example/ in this repo.
AGENT_CONFIG=${AGENT_CONFIG:-"$HOME/.config/agent-developer"}
if [ ! -f "$AGENT_CONFIG/agent.conf" ] || [ ! -f "$AGENT_CONFIG/projects.conf" ]; then
  echo "no config in $AGENT_CONFIG (agent.conf + projects.conf): copy config.example/ there, or set AGENT_CONFIG_REPO and run bootstrap.sh" >&2
  exit 1
fi
# shellcheck source=/dev/null
. "$AGENT_CONFIG/agent.conf"
: "${OWNER:?set OWNER in $AGENT_CONFIG/agent.conf}"
BASE=${BASE:-"$HOME/Projects"}
MACHINE=${MACHINE:-e2-micro}

# projects: projects.conf without comments/blank lines. Fields (whitespace-separated):
#   <owner/repo> <path under BASE> <poll: yes|no> <database|-> <db extensions, comma-separated|-> <.env dir in repo|-> [KEY=VALUE...]
projects() { sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$AGENT_CONFIG/projects.conf"; }
