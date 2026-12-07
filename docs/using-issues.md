# Using the issue agent (owner guide)

How to get work done by the agent on the VM from GitHub (web or mobile). Only what works today. How it is built:
`docs/issue-agent.md`.

Repos it watches: those with `poll = yes` in your `projects.conf`. It only takes **open issues you opened** (`OWNER` in
`agent.conf`).

## 1. Write the issue

One issue = one small, clear change. Write it so someone who can't ask you questions can do it:

- **What is wrong now**: where (page, component, file if you know it), what it looks like or does.
- **What you want**: the result, not only "make it better". Point to an existing pattern if one fits ("look like the
  Analytics date navigator").
- **What must not change**: behaviour to keep.
- **Screenshots**: describe them in words too. The agent probably can't open images pasted into a private repo.
- Never put secrets (tokens, passwords, real customer data) in issues or comments: the agent reads them all.

## 2. Queue it

Add the label **`agent:quick`**. The VM checks every minute, runs one job at a time, oldest issue first.

Pick the agent (optional, add before or together with `agent:quick`):

| Label | Agent |
|---|---|
| none | `agy` + Gemini 4 Neon medium (default) |
| `run:claude-opus` | Claude Code + Claude Opus 5.5 |
| `run:agy-opus` | `agy` + Claude Opus 5.5 medium |

Rough time from pickup to PR on an e2-micro: small web-UI change ~5 min. Mid-size Go repo: first job ~30 min (cold build), later
~8–10 min.

### Bigger change: plan first (`agent`)

Use the label **`agent`** instead of `agent:quick` when you want to see the approach before any code. The agent reads
the issue and code, changes nothing, and posts a **plan** comment (approach, files, tests, risks, open questions with
its default answers). Label becomes `agent:plan-review`. Then:

- **`/go`** → it builds that plan and opens a PR, same as `agent:quick`.
- **`/agent <feedback>`** → it revises the plan and posts a new one.

`/go` only works while the issue is in `agent:plan-review` (else 😕).

## 3. Follow the labels

| Label | Meaning | You do |
|---|---|---|
| `agent:quick` | queued for build | wait |
| `agent` | queued for plan | wait |
| `agent:working` | agent is running (comment "Started plan/build" on the issue) | wait |
| `agent:plan-review` | plan posted on the issue | `/go`, or `/agent <feedback>` |
| `agent:review` | PR is open, or a report is posted on the issue | review the PR or read the report |
| `agent:blocked` | agent asked a question (comment on the issue) | answer, then `/agent` |
| `agent:failed` | no result (log tail in a comment) | fix the issue text or comment, then `/agent` |

The GitHub **Status** dropdown (Backlog / In review / Done) moves by itself: In review when the PR opens, Done on merge.
The agent doesn't set it; ignore it or set it by hand.

## 4. Review the PR

The PR says what changed and how it was tested. For a UI change it has a **Preview** link (a secret gist) and a command
to open it on your laptop:

```sh
gh gist view <id> --raw --filename <file> > /tmp/x.html && open /tmp/x.html
```

The preview is a hand-made mock-up of only the changed component (phone and desktop, before and after), for judging
layout. It is not the real app.

## 5. Ask for changes: `/agent`

Comment **`/agent <what to change>`** from your account, either:

- on the open issue, or
- as a normal comment on the agent's PR (the conversation tab).

Within a minute the comment gets a reaction: 👀 = queued, 😕 = ignored (issue closed, not opened by you, or not an agent
PR). The agent continues on the same branch, reads the issue, the PR comments and the inline review comments, and posts
an **Updated** comment on the PR. It does not touch the PR's release label.

`/agent` inside a review body ("Request changes") or inside an inline code comment does **not** start a run. Tip: leave
inline comments, then post one normal PR comment `/agent see the review comments`.

Re-adding the label `agent:quick` by hand does the same as `/agent`.

## 5b. Scan / audit tasks (report, no PR)

Ask only for a check, e.g. "Scan the codebase: are all prev/next navigators (month, week, range) styled the same? List
the differences." The agent changes nothing and posts a **report** comment on the issue: numbered findings with
file:line and a suggested fix. Then reply `/agent fix 1 and 3` (or `/agent fix all`) and the next run makes a PR.

If the issue asks for a change ("make them consistent"), the agent changes code and opens a PR directly.

## 6. Merge and deploy

Each repo's own release rule applies (its `AGENTS.md`); the agent follows it in its PR. Whether merging deploys is up
to that repo's CI. Keep a short per-repo deploy summary for yourself in your config repo (e.g. `notes/projects.md`).

**Release by label (recommended).** Don't let PRs bump a version file: two agent PRs open at once both bump from the
same `main` to the same number, the first merge deploys and tags it, and the second is skipped as "already released".
A PR can't know which PR merges first, so pick the number after the merge:

- Every merge ships a patch by default; the PR label only changes that: `release:minor` (feature) or `release:none`
  (merge without deploy; `release:patch` = same as no label). The agent writes `release: patch|minor|none` on line 2
  of its result file and the runner adds the matching label to the new PR; change it while reviewing if you disagree.
  Follow-up runs leave the label alone.
- The deploy workflow (serialized with `concurrency`) takes the newest version tag, bumps it by the biggest kind among
  all changes since that tag (minor > patch > none), deploys, and tags the result. Counting every PR since the tag keeps a release whose
  run was cancelled or failed. The tag is the source of truth; pass it to the build (e.g. `APP_VERSION`).
- A direct push to `main` ships as a patch too; `[skip ci]` in its commit message holds it. Manual run:
  `gh workflow run deploy -f bump=patch|minor`.
- Create the labels in each repo (`release:patch`, `release:minor`, `release:none`); if one is missing the runner still
  opens the PR, unlabeled, and a missing `release:none` then means it deploys.

Merging the PR closes the issue (`Closes #n`).

## 7. Cancel

- Queued, not started: remove `agent:quick`.
- Running: there is no stop command on GitHub. On the VM: `systemctl --user stop agent-loop.service` (the next tick marks
  the issue `agent:failed`).
- Don't want the PR: close it; close the issue too, or `/agent` later starts from the old branch.

## On GitHub Mobile

Everything above works in the app: labels from the issue's edit menu, `/agent` as a comment, reactions show on the
comment. Opening the preview needs a browser on your laptop (or open the gist link and read the HTML).
