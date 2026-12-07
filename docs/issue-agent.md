# Issue agent loop (design)

Status: **stages 1-3 built** (`scripts/agent-loop.sh`, `systemd/`): `agent:quick` issues → PR; `agent` issues → plan
comment → `/go` → PR. Review phase and auto re-queue on owner replies are next. `/stop` not built. Security hardening is
deliberately deferred (see "Later").

Plan (built): label `agent` → plan run (read-only prompt, never pushes) → result `plan` → issue comment
`<!-- agent:plan -->`, label `agent:plan-review`. Owner: `/go` (only valid in `agent:plan-review`) → build as
`agent:quick`, which implements the newest plan; `/agent <feedback>` → re-plan (label `agent`). A plan-run question or
failure carries `phase=plan` in its marker, so `/agent` on it re-plans instead of building. Feedback needs `/agent`;
plain comments don't requeue yet (stage 5).

Follow-up (built): comment `/agent <feedback>` (owner only) on the open issue or as a top-level comment on its agent PR (not in a PR review body or inline review comment). The runner requeues
the issue (reaction 👀 = queued, 😕 = ignored: closed issue, not the owner's, or not an agent PR), continues on the
same branch with a follow-up prompt (issue + PR + inline review comments, PR labels left alone) and posts an
"Updated" comment on the PR. Re-adding `agent:quick` by hand still works.

Report (built): for a scan/audit issue that asks for no code change, the agent writes `report` + numbered findings in
the result file; the runner posts them as an issue comment (`<!-- agent:report -->`), sets `agent:review`, opens no PR.
The owner picks fixes with `/agent fix 1 and 3`; `/agent` comments take priority over the issue text in every run.

Release label (built): a `done` result may carry `release: patch|minor|none` on line 2; the runner adds `release:patch`,
`release:minor` or `release:none` to the new PR (not on follow-ups) for repos whose deploy picks the version from labels, so concurrent
agent PRs never bump a version file to the same number. See `using-issues.md` §6.

Stages (each tested before the next): 1 `agent:quick` → PR, run by hand · 2 timer on · 3 plan phase (`agent`, `/go`) ·
4 review phase (fix on PR review) · 5 auto re-queue on owner replies.

## Run it

```sh
# by hand, one tick (in tmux); logs in ~/scratch/agent-loop/
~/.local/bin/agent-loop        # = scripts/agent-loop.sh, linked by bootstrap

# on a timer (stage 2)
mkdir -p ~/.config/systemd/user
ln -sf <agent-developer>/systemd/agent-loop.{service,timer} ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now agent-loop.timer
sudo loginctl enable-linger "$USER"          # keep user timers running with nobody logged in
journalctl --user -u agent-loop -f           # watch
systemctl --user disable --now agent-loop.timer   # stop
```

UI preview: for a visual change the agent also writes `~/scratch/agent-loop/<repo>-<n>.preview.html`, one
self-contained file showing only the changed component (before/after, 375 px and 1280 px in `<iframe srcdoc>`, UI library
from CDN at the installed version, sample data). The runner posts it as a secret gist (link-only) and puts the link plus
an open command in the PR: `gh gist view <id> --raw --filename <file> > /tmp/x.html && open /tmp/x.html`. It's a
hand-copied mock-up for judging layout, not a render of the real code.

Stage 1 contract: the agent edits and commits in the worktree, then writes `~/scratch/agent-loop/<repo>-<n>.result`
(first line `done` + PR description, or `question` + questions). The runner pushes, opens the PR (`Closes #n`), comments,
and sets labels. Every bot comment carries a hidden marker (`<!-- agent:question phase=build -->`, ...) so later stages can
tell plans, questions and failures apart and know which phase to resume. Labels exist on both repos.

Goal: the dev machine works on its own. The owner describes a feature or fix in a GitHub issue; an agent on the machine
plans it, builds it and opens a PR; the owner steers everything from GitHub (works from the mobile app).

## Components

```
systemd user timer (every 1 min)
  └─ scripts/agent-loop.sh        bash, no AI: polls GitHub, claims work, sets up workspace, sets labels
       └─ agent, headless          started only when there is work; one fresh session per phase; exits when done
```

- The timer wakes the **script**, not an agent. Idle ticks cost ~1 s, a few MB RAM and no AI tokens.
- `loginctl enable-linger` so the timer runs with nobody logged in.
- One job at a time (`flock`): a 1 GB machine can't run two. Ticks during a job exit at once; the queue drains one job per tick.
- Polling interval: 1 min (pickup delay ≤ 1 min against tasks of 10–60 min). ~240 GitHub API calls/hour for 4 repos, far under
  the 5000/hour limit. Shorter than ~30 s gains nothing. Instant pickup would need a webhook, i.e. a public endpoint: not used.
- The **runner decides outcome labels** from facts (does a PR exist for the branch? did the bot comment?), not from what the
  agent says. A crashed or confused agent still ends in a correct state.

## Phases

```
owner: issue + label `agent`
 ① PLAN    agent reads issue + code → comments a plan (approach, files, tests, open questions)
           → `agent:plan-review`                                   (owner notified)
 owner:    `/go` → approved        any other comment → feedback → agent re-plans
 ② BUILD   agent implements the approved plan → runs tests → reviews its own diff → pushes branch → PR "Closes #n"
           → `agent:review`                                        (owner notified)
 ③ REVIEW  owner reviews the PR
           request changes / line comments → agent fixes on the same branch, replies per comment → `agent:review`
           approve + merge → issue closes automatically
```

Small issues: label `agent:quick` instead of `agent` → skip ①, build directly.

Owner commands (issue or PR comment, from anywhere):

| Comment | Effect |
|---|---|
| `/go` | approve the plan, start building |
| any other text | feedback: re-plan, answer a question, or (on a PR) fix request |
| `/stop` | abort, label `agent:stopped` |

Labels (state machine): `agent` / `agent:quick` (queued) → `agent:planning` → `agent:plan-review` → `agent:building` →
`agent:review` ⇄ `agent:fixing`; side states `agent:blocked`, `agent:failed`, `agent:stopped`.

Re-trigger: the runner requeues an issue/PR in a waiting state (`agent:plan-review`, `agent:blocked`, `agent:review`) when
it has a comment or review **from the owner** newer than the bot's last action. No manual relabeling.

## One job

1. Claim: set the phase label, comment "started".
2. Workspace: one persistent git worktree per repo, `~/scratch/<repo>/agent-wt` (fixed path keeps Go's build cache and
   `node_modules` warm). Each job: `checkout -f -B agent/issue-<n>` from `origin/<default>` (or the existing remote branch
   on later attempts), `git clean -ffdx -e node_modules`, copy the git-ignored `AGENTS.md`, `CLAUDE.md`, `.env`. JS deps
   reinstall only when the lockfile hash changes (`pnpm-lock.yaml` or `package-lock.json`). Agent env: `GOGC=20
   GOFLAGS=-p=1`. The owner's checkout in `~/Projects` is never touched.
3. Run the agent headless (timeout 60 min) with a fixed phase prompt. It reads the issue/PR with all comments
   (`gh issue view n --comments`, `gh pr view --comments`) — that is its only memory between phases, plus the branch.
4. Outcome → labels (runner checks GitHub). No PR and no bot comment after a build → `agent:failed` + log tail on the issue.
5. Detach the worktree (kept for the next job; branch and PR stay). Log: `~/scratch/agent-loop/<repo>-<n>-<phase>-<time>.log`.

## Questions from the agent

Headless runs have no terminal to answer in.

| Agent behavior | Result |
|---|---|
| Posts the question with `gh issue comment` and exits (the rule) | `agent:blocked`; owner answers on GitHub; runner requeues on the answer |
| "Asks" only in its final output | Nobody reads it: no PR, no comment → `agent:failed`, log tail (with the question) posted on the issue |
| Hits a permission prompt | Headless never prompts: permission is bypassed or denied; never hangs; timeout covers the rest |

Rules for autonomous runs go in `rules/global.md`: never ask in the terminal; questions go on the issue, then exit; the issue
is permission to branch, commit, push the branch and open a PR; never push `main`.

## Notifications: needs a bot account

Problem: if `gh` on the machine is logged in as the owner, every comment and PR the agent makes is authored by the owner,
and **GitHub never notifies you about your own activity**. Questions, plans and PRs would arrive silently.

Fix: a separate machine account for the agent (e.g. `<you>-bot`):

- GitHub allows a person one machine account in addition to their own (free; needs its own email).
- `gh auth login` on the machine as the bot; add the bot as collaborator (write) on every polled repo, incl. org repos.
- Bot comments/PRs then notify the owner like a teammate's, including GitHub mobile push notifications.
- The runner tells the two apart: comments from the owner = commands/answers; from the bot = agent output.
- First step of the later security work: the bot has only the access it is given.

Alternative: a GitHub App (`<name>[bot]` identity, installation tokens) — same effect, more setup. Not needed yet.

The owner answers everything in the GitHub mobile app: notifications, issue comments, PR reviews (approve / request changes /
line comments), merge, labels.

## Agent and model (decided 2026-11-27)

A label on the issue picks the **CLI and model**; no label = default. Mapping is a small table in the runner (one line per
choice):

| Label | CLI | Command |
|---|---|---|
| none (default) | agy | `agy -p "<prompt>" --model gemini-4-neon-medium --dangerously-skip-permissions` |
| `run:claude-opus` | Claude Code | `claude -p "<prompt>" --model claude-opus-5-5 --effort medium --dangerously-skip-permissions` |
| `run:agy-opus` | agy | `agy -p "<prompt>" --model claude-opus-5-5-medium --dangerously-skip-permissions` |

- Read at every phase: relabel between phases to switch (e.g. plan with Opus, build with Gemini).
- Quota: `claude` uses the Claude subscription; agy (any model, incl. Opus) uses the Antigravity quota.
- Rules reach both: Claude via `~/.claude/CLAUDE.md` import + repo `CLAUDE.md` -> `@AGENTS.md`; agy via the
  `~/.gemini/GEMINI.md` symlink. To check on the machine: agy reads each repo's `AGENTS.md` (else `init-repos.sh` also
  writes `GEMINI.md` = `@AGENTS.md`); `agy models` shows the same ids.

## Open decisions

- Repos to poll: `poll = yes` lines in your `projects.conf`. The bot needs write access to each (incl. org repos).
- Bot account: `gh` on the machine logged in as the bot, git identity = the bot's noreply address. Record which repos it
  can write in your config repo.

## Later

- Security: only act on issues/comments from the owner (prompt injection via others' issues, esp. org repos); fine-grained
  token for the bot; branch protection on `main`; what the agent may run without prompts; no prod credentials (already a rule).
- Cost and quota limits per day; a `/status` command; parallel jobs on a bigger machine.
