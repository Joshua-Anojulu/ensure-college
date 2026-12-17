# Agent harness rails (2026-12-17)

Status: implemented on branch `claude/harness-rails-2026-12`, awaiting human sign-off.
Review status: **not cross-model reviewed.** It was written in a cloud session where Codex
and the plan-hardening skills are not installed. That gap is the reason this change exists.

## The problem

CLAUDE.md promises a chain: plan, cross-model review, build, proof. Every enforcing part of
that chain lived in `~/.claude` on one machine. `.gitignore` excluded `.claude/`, so the
repository carried the promise and none of the machinery. A cloud session and the monthly
scheduled task both start from a fresh clone, so they ran on instructions alone.

Evidence found on 2026-12-17:

- `.gitignore` line 37 ignored all of `.claude/`.
- CLAUDE.md gave the proof as "369 request tests" and "39 browser tests". The suites hold 492 and 158.
- The dev server command only worked on Windows.
- The scheduled task's prompt asked for a `Co-Authored-By` trailer; CLAUDE.md forbids one.
- Pull request #5 (deadline re-verification for November) had been open since 2026-11-01.
- `main` deploys to production and had no branch protection and no rulesets.

## What this change adds

| File | What it does |
|---|---|
| `scripts/proof.sh` | The proof as one command, on any OS. Records the result with a fingerprint of the files it checked. |
| `.claude/settings.json` | Wires the two hooks below, and deny rules for `.env` and for pushing to `main`. |
| `.claude/hooks/session-start.sh` | Records what the proof-covered files looked like when the session began. |
| `.claude/hooks/require-proof.sh` | Stop hook. Blocks the end of a turn until the proof has been run on the session's exact tree. |
| `.claude/agents/reviewer.md` | A reviewer limited to Read, Grep and Glob. It labels its own output as same-model. |
| `.claude/skills/deadline-reverify/SKILL.md` | The monthly task's rules, versioned and reviewable here instead of living in a web form. |
| `AGENTS.md` | A pointer to CLAUDE.md for Codex, Copilot and Junie. |
| `.github/workflows/claude-review.yml` | Optional independent review of each pull request. Inert until a secret is added. |
| `.github/dependabot.yml` | Monthly grouped updates for the pinned GitHub Actions. |
| `.github/workflows/ci.yml` | Read-only token, cancellation of superseded runs, pip cache, timeouts. Test commands unchanged. |

## What the Stop hook guarantees, exactly

It guarantees one thing: a turn cannot end with proof-covered files changed in this session
unless `scripts/proof.sh` has been run on exactly that tree. "Exactly" is a content hash
over tracked and untracked files under `app api alembic scripts tests` plus the requirement
files, `alembic.ini` and `vercel.json`. If files under `app/static` or `app/templates`
changed, the proof on record must include the browser suite.

It does not guarantee that the proof passed. A failed proof blocks the stop once, so the
agent must read the failure. If the same tree is still failing at the next stop, the turn
ends and the human sees a `PROOF FAILED` notice. The alternative is an agent that loops on
a failure it cannot fix, or one that edits a test until the gate goes quiet. CI is the
gate that refuses a red change.

Other limits, stated plainly:

- The baseline is taken at session start. Without it (older client, hooks off at startup) the hook falls back to the last commit, which misses changes that were committed during the session.
- It is a hook in a file an agent can edit. It stops skipping by omission, not a determined adversary. The CI workflow and a branch rule on `main` are outside the agent's reach; this hook is not.
- The deny rules for `git push` match common spellings only. They are a second layer.
- In a cloud thread of a Claude Project, a repository's `.claude/settings.json` hooks and permission rules do not load (Claude Code docs, "Settings in cloud sessions"). The same page says a cloud session with one repository outside a project does read the committed file, which covers the scheduled task.
- Override for one session: `export EC_SKIP_PROOF_GATE=1`.

## How it was tested

The scripts were exercised by calling them directly with the input a hook receives, in a
cloud session, against this repository:

- 28 scenario checks, all passing: clean tree, docs-only edit, covered edit, proof then stop, resume keeps the baseline, frontend edit asks for `--e2e`, a proof for a different tree is refused, a failing proof blocks once and then raises the notice, deleted and untracked files, a file name with spaces, an edit made while the proof was running (recorded as `STALE`, exit 3), the human override, and the fallback when no baseline exists.
- `bash scripts/proof.sh` from a bare clone: installed the dependencies, 492 request tests passed, dataset validation passed, about 50 seconds.
- `bash scripts/proof.sh --e2e` after a frontend edit: 492 request tests and 158 browser tests passed, about 7.5 minutes, and the Stop hook then allowed the turn to end.

## Not verified

- That the hooks fire on every surface you use. Nothing here was run through a live Claude Code hook dispatch. The first session after merge is the real test: change a file under `app/`, try to end the turn, and the Stop hook should send the agent to `scripts/proof.sh`.
- `claude-review.yml` with a real token. It follows the workflow in the Claude Code GitHub Actions docs, with a narrower trigger and a guard for the missing secret.
- The deny rules' exact matching against unusual `git push` spellings.

## What still needs a human

1. Merge or close pull request #5. This month's run produced no branch, and whether it found nothing or failed quietly cannot be told from the repository.
2. Add a branch rule on `main`: require the `Validate` checks and a pull request. Until then, "never push to main" is a request.
3. After this merges, replace the scheduled task's prompt with: `Run this repository's deadline-reverify skill (.claude/skills/deadline-reverify/SKILL.md) for the current month and follow it exactly. If the file is missing, stop and report that.`
4. Decide whether to switch on `claude-review.yml` (steps are in the file).
5. Decide whether the plan-hardening skills should be added to the claude.ai account and Codex to the cloud environment, so the cross-model review can run where the work now happens.
