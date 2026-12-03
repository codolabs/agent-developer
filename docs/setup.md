# Setup guide: a dev machine for coding agents

How to set up any Linux machine (x86_64, Debian/Ubuntu) so coding agents (`agy`, Claude Code) can develop the projects in
`~/Projects` on it. Tested first on a free GCP `e2-micro`; other machines skip step 1A.

Order: machine → swap → tools → agents → bootstrap → init repos → projects.

Container on your laptop instead of a VM: `docs/container.md` (it replaces steps 1-5).

## 1. Get a machine

### 1A. GCP e2-micro (free tier)

Free only if **all** hold:

| Condition | Value |
|---|---|
| Machine type | `e2-micro` (2 shared vCPU, ~0.25 vCPU sustained, 1 GB RAM) |
| Count | one per **billing account** (check no other project on that account runs one) |
| Region | `us-west1`, `us-central1` or `us-east1` |
| Disk | up to 30 GB `pd-standard` (`pd-balanced` is billed) |
| Provisioning | `STANDARD` (Spot is not free tier) |

Still billed: the external IPv4 (~$3–4/month, unless covered) and egress past 1 GB/month. VPC, subnets, firewall rules and
IAP SSH are free. `e2-small` (2 GB) is not free (~$12–15/month full time).

Use Terraform (or the console). A good shape:

- own VPC + subnet, one firewall rule: tcp:22 from IAP `35.235.240.0/20` only (no public SSH)
- OS Login, Shielded VM (vTPM + integrity monitoring), a service account with no project roles
- ephemeral external IP (needed for egress: agents, `go mod`, npm, Docker pulls)
- startup script that adds a 2 GB swap file
- `prevent_destroy` (the boot disk holds the work and is deleted with the VM)
- its own Terraform state prefix, separate from any prod root

After the first apply: enabling Compute may auto-create network `default` with SSH/RDP open to the world. Delete its rules:

```sh
gcloud compute firewall-rules list --project <project>
gcloud compute firewall-rules delete default-allow-ssh default-allow-rdp default-allow-icmp default-allow-internal --project <project>
```

SSH (and forward dev ports to your laptop):

```sh
gcloud compute ssh <vm> --zone <zone> --project <project> --tunnel-through-iap
gcloud compute ssh <vm> --zone <zone> --project <project> --tunnel-through-iap -- -L 5173:localhost:5173 -L 8080:localhost:8080
```

Optional on the laptop, faster IAP uploads: `$(gcloud info --format="value(basic.python_location)") -m pip install numpy`.

### 1B. Any other machine

Needs: SSH access, x86_64 Linux, outbound internet. Bigger free option: Oracle Cloud Always Free (Ampere, up to
4 vCPU / 24 GB; arm64, so download arm64 builds below).

## 2. Swap (machines under 4 GB RAM)

Skip if the machine already has it (`free -h`). The GCP example adds it at boot.

```sh
sudo fallocate -l 2G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

## 3. Tools

Base:

```sh
sudo apt-get update && sudo apt-get install -y git tmux curl ca-certificates gh
gh auth login            # as a separate bot account, not yours (docs/issue-agent.md: else no notifications);
                         # device-code flow, no browser needed; the account must reach every repo you clone
git config --global user.name <bot> && git config --global user.email <bot-id>+<bot>@users.noreply.github.com
```

Per project, as its repo needs (versions from `go.mod`, CI workflows, compose files):

```sh
# Go (version from go.mod)
curl -fsSL https://go.dev/dl/go<version>.linux-amd64.tar.gz | sudo tar -C /usr/local -xz
echo 'export PATH=$PATH:/usr/local/go/bin:$HOME/go/bin' >> ~/.profile
# Node (major from CI)
curl -fsSL https://deb.nodesource.com/setup_<major>.x | sudo bash - && sudo apt-get install -y nodejs
sudo corepack enable                    # pnpm/yarn at the version in package.json "packageManager"
export COREPACK_ENABLE_DOWNLOAD_PROMPT=0  # in ~/.profile: no prompt in headless runs
# Docker (databases via compose); log out and in after
curl -fsSL https://get.docker.com | sudo sh && sudo usermod -aG docker $USER
```

No `build-essential` unless a repo uses cgo or you run `go test -race`.

## 4. Agents

Run each one once right after installing: its login must work without a browser on the machine (device code or
paste-the-URL). Run sessions in `tmux` so they survive SSH drops.

**agy** (Google Antigravity CLI): one static binary, published on the bucket the Homebrew cask `antigravity-cli` uses.
Find the current version on a Mac with
`brew info --json=v2 --cask antigravity-cli | python3 -c "import json,sys;print(json.load(sys.stdin)['casks'][0]['url'])"`,
then swap `darwin-arm/cli_mac_arm64` for `linux-x64/cli_linux_x64` (arm64 machines: `linux-arm/cli_linux_arm64`).

```sh
mkdir -p ~/.local/bin
curl -fL https://storage.googleapis.com/antigravity-public/antigravity-cli/<version>-<build>/linux-x64/cli_linux_x64.tar.gz \
  | tar -xz -C ~/.local/bin antigravity
mv ~/.local/bin/antigravity ~/.local/bin/agy
echo 'export PATH=$HOME/.local/bin:$PATH' >> ~/.profile && . ~/.profile
agy update && agy          # self-update (user-owned, no sudo), then log in
```

**Claude Code** (optional):

```sh
curl -fsSL https://claude.ai/install.sh | bash && claude   # then log in
```

Laptop-only global config (hooks, MCP servers, tools not installed on the machine) is not copied.

## 5. Bootstrap (this repo)

```sh
mkdir -p ~/.config
gh repo clone <you>/agent-config ~/.config/agent-developer   # your private config (agent.conf + projects.conf),
                                                             # or copy config.example/ there and edit it
gh repo clone <you>/agent-developer ~/agent-developer        # this repo (or your fork); any path works
~/agent-developer/scripts/bootstrap.sh                       # NO_CLONE=1 to skip cloning project repos
```

Or let bootstrap clone the config: `AGENT_CONFIG_REPO=<you>/agent-config ~/agent-developer/scripts/bootstrap.sh`.

It installs the common rules (`~/.gemini/GEMINI.md` symlink, `~/.claude/CLAUDE.md` import), links the global git ignore,
writes `~/MACHINE.md` (machine profile + your projects and databases), links `~/.local/bin/agent-loop` and
`~/.local/bin/pg`, clones every repo in `projects.conf` under `BASE`, and creates each repo's `.env` where missing
(`scripts/env-init.sh`: from `example.env`, pointed at the shared Postgres, generated dev keys; never overwrites).
Safe to re-run; re-run after pulling this repo or your config.

Config (`config.example/`): `agent.conf` = `OWNER` (whose issues the runner takes), `BASE` (code root), optional
`MACHINE`; `projects.conf` = one line per repo: path, whether the runner polls it, its database (+ extensions), which
`example.env` to turn into `.env`, and extra `.env` values (with key generators).

Database: one shared Postgres for every project (`services/postgres`). Start it when needed with `pg up` (it also
creates missing roles, databases and extensions from `projects.conf`), stop with `pg down`. Agents only use it.

## 6. Init repos (Claude writes each repo's AGENTS.md)

Run once after bootstrap, with `claude` logged in; re-run after cloning more repos. It walks every git repo under
`~/Projects`, skips those that already have an `AGENTS.md`, and has Claude Code (headless, file read/write tools only)
write a standalone `AGENTS.md` plus `CLAUDE.md` = `@AGENTS.md`. One repo at a time; nothing is committed (agent files are
git-ignored).

```sh
DRY_RUN=1 ~/agent-developer/scripts/init-repos.sh   # list repos it would init
~/agent-developer/scripts/init-repos.sh
```

## 7. Projects

For each repo:

1. `.env`: bootstrap made it from `example.env` (shared DB, generated dev keys). Add what can't be generated (e.g. a
   third-party dev API key) by hand. Dev credentials only, never prod.
2. Start what you work on (`pg up` first if it needs the DB); open it on the laptop through the forwarded ports.

## Small machine limits (1 GB RAM + 2 GB swap)

| Work | Fits? |
|---|---|
| `agy` / Claude Code | Yes (idle VM ~355 Mi used; agy adds little) |
| Go API (`go build`, `go run`) | Yes, with `GOGC=20` and `-p 1` (below) |
| Vite + SolidJS/React dev server | Yes; a mid-size SolidJS app measured: `pnpm install` 6 s, `pnpm build` 71 s |
| Postgres/PostGIS in Docker | Yes (~60 MB plain, ~115 MB PostGIS): one shared instance for all projects (`pg up`); one API at a time next to it |
| Expo / React Native (Metro) | No: runs out of memory. Keep on the laptop |

Go on 1 GB: large generated packages (e.g. bob models) need ~550 MB to compile. With default settings the build
thrashes in swap (killed after 24 min, 90% iowait). Use `GOGC=20 go test -p 1 ./...` (or `export GOGC=20 GOFLAGS=-p=1`).
A mid-size Go API (bob models) measured: cold ~29 min, warm 93 s (`-count=1`), 34 s with cached results. The build cache is keyed on the
package directory, so keep one fixed checkout path per repo (a new path recompiles the repo's own packages).

CPU is throttled after bursts: long builds take minutes. Check `free -h` before heavy jobs; if swap use passes ~1 GB, stop
something or move to a bigger machine.
