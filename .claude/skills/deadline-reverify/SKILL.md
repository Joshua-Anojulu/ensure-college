---
name: deadline-reverify
description: Monthly re-verification of scholarship, summer program and competition deadlines in app/data against official sponsor pages. Use when the scheduled task fires, or when asked to re-verify deadlines. Not for adding new entries.
---
# Monthly deadline re-verification

These rules are non-negotiable. They restate CLAUDE.md's "Data honesty over completeness".

## 0. Look at what the last run left behind

List this repository's open pull requests (for example `gh api "repos/<owner>/<repo>/pulls?state=open"`).

- If an earlier `deadline-reverify-*` pull request is still open, start this month's branch from that branch's head instead of from `main`, so one pull request carries everything. Say so in the first line of the new pull request body and name the pull request it supersedes. Do not close or merge anything; that is the human's call.
- If GitHub access fails or the repository cannot be read, stop and report the failure. Do not guess.

## 1. Collect

In `app/data/scholarships.json`, `app/data/summer_programs.json` and `app/data/competitions.json`, collect:

- every entry whose `deadline` is the literal `VERIFY` (note its `estimated_deadline`), and
- every entry whose ISO `deadline` is now in the past.

## 2. Check each one against its official page

Visit the entry's official page: its `url` or `verification.source_url`. Sponsor sites only. Never an aggregator, never memory, never a search result snippet.

## 3. Update, without guessing

- Set an ISO `deadline` only if the official site explicitly states an upcoming-cycle date that is today or later.
- Set `rolling` only if the official site states it.
- Otherwise keep `VERIFY`, and record the newest officially observed past date in `estimated_deadline`. Move a just-passed ISO deadline there too.
- Never extrapolate a date from last year's pattern.
- Stamp `verification.last_verified_at` with today's date only for entries whose facts you fully re-checked. A single-field confirmation does not earn the stamp.

Keep a working list as you go: entry id, field, old value, new value, the official URL, and the words on the page that state the date. That list becomes the pull request body.

## 4. Prove it

Run `bash scripts/proof.sh`. It must end with `PROOF PASSED`. If it fails, fix the data error it names and run it again. Do not open a pull request on a failing proof.

## 5. Hand it over

- If nothing changed, do not create a branch or a pull request.
- Otherwise create `deadline-reverify-<YYYY-MM>`, commit only the dataset files, push the branch, and open a pull request. Follow CLAUDE.md's Git section: no `Co-Authored-By` trailer in this repository. Never push to `main`; it deploys to production.
- Pull request body: the supersedes line if step 0 applies, then two tables built from your working list. First, entries with a confirmed new date (id, old, new, official URL, the page's wording). Second, entries still `VERIFY`, each with the reason (page not updated, page unreachable, date ambiguous).

End your final message with exactly one line in this form, so a run that changed nothing is still distinguishable from a run that broke:

`RESULT: <n> updated, <m> still VERIFY, <k> unreachable, PR <url or none>`
