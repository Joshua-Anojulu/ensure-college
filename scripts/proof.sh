#!/usr/bin/env bash
# The proof for this repo, in one command. This is what CLAUDE.md means by "verify".
#
#   bash scripts/proof.sh          request suite + dataset validation
#   bash scripts/proof.sh --e2e    the above, then the browser suite (Playwright)
#
# It prints a short summary (full output goes to .claude/.proof-log) and records the
# result in .claude/.proof together with a fingerprint of the files it checked. The Stop
# hook in .claude/hooks/require-proof.sh reads that record, so "the proof was run on
# exactly this tree" is something the harness checks, not something an agent asserts.
#
# Exit status: 0 = passed, 1 = failed, 3 = the tree changed while the proof was running.

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
# shellcheck source=../.claude/hooks/lib.sh
. .claude/hooks/lib.sh

WANT_E2E=0
for arg in "$@"; do
  case "$arg" in
    --e2e) WANT_E2E=1 ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "proof.sh: unknown argument: $arg" >&2; exit 1 ;;
  esac
done

mkdir -p .claude
LOG=.claude/.proof-log
: > "$LOG"

record() {  # record <PASS|FAIL|STALE> <fingerprint> <e2e 0|1> <note>
  printf '%s %s %s %s %s\n' "$1" "$2" "$3" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$4" > .claude/.proof
}

# Prefer the project virtualenv (Windows layout first, since that is where this repo
# started), then whatever python is on PATH.
PY=""
for cand in .venv/Scripts/python.exe .venv/bin/python python3 python; do
  if [ -x "$cand" ] || command -v "$cand" >/dev/null 2>&1; then PY="$cand"; break; fi
done
if [ -z "$PY" ]; then
  echo "proof.sh: no python found" >&2
  record FAIL "$(tree_fingerprint "$PROOF_PATHS")" 0 "no python"
  exit 1
fi

if ! "$PY" -c 'import fastapi, pytest' >/dev/null 2>&1; then
  # A cloud session or a CI job starts from a bare clone, so install there. On a
  # developer machine, leave the environment alone and say what is missing.
  if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || [ "${CI:-}" = "true" ]; then
    echo "proof.sh: installing requirements-dev.txt (bare clone)" >&2
    "$PY" -m pip install -q -r requirements-dev.txt >>"$LOG" 2>&1 ||
      "$PY" -m pip install -q --break-system-packages -r requirements-dev.txt >>"$LOG" 2>&1
  fi
  if ! "$PY" -c 'import fastapi, pytest' >/dev/null 2>&1; then
    echo "proof.sh: test dependencies are missing. Run: $PY -m pip install -r requirements-dev.txt" >&2
    record FAIL "$(tree_fingerprint "$PROOF_PATHS")" 0 "dependencies missing"
    exit 1
  fi
fi

FP_BEFORE="$(tree_fingerprint "$PROOF_PATHS")"
FAILED=""

echo "== request suite =="
if "$PY" -m pytest tests -q --ignore=tests/e2e -p no:cacheprovider >>"$LOG" 2>&1; then
  tail -n 1 "$LOG"
else
  FAILED="request suite"
  tail -n 25 "$LOG"
fi

echo "== dataset validation =="
MARK=$(wc -l < "$LOG")
if "$PY" scripts/validate_dataset.py >>"$LOG" 2>&1; then
  tail -n 1 "$LOG"
else
  FAILED="${FAILED:+$FAILED, }dataset validation"
  tail -n +"$((MARK + 1))" "$LOG" | tail -n 25
fi

RAN_E2E=0
if [ "$WANT_E2E" = 1 ] && [ -z "$FAILED" ]; then
  echo "== browser suite =="
  MARK=$(wc -l < "$LOG")
  if "$PY" -m pytest tests/e2e -q -p no:cacheprovider >>"$LOG" 2>&1; then
    RAN_E2E=1
    tail -n 1 "$LOG"
  else
    FAILED="browser suite"
    tail -n +"$((MARK + 1))" "$LOG" | tail -n 25
    echo "(if Chromium is missing: $PY -m playwright install chromium)" >&2
  fi
fi

FP_AFTER="$(tree_fingerprint "$PROOF_PATHS")"
if [ "$FP_BEFORE" != "$FP_AFTER" ]; then
  echo "PROOF STALE: files changed while the proof was running. Run it again." >&2
  record STALE "$FP_AFTER" 0 "tree changed during the run"
  exit 3
fi

if [ -n "$FAILED" ]; then
  echo "PROOF FAILED: $FAILED. Full output: $LOG" >&2
  record FAIL "$FP_AFTER" 0 "$FAILED"
  exit 1
fi

if [ "$RAN_E2E" = 1 ]; then
  echo "PROOF PASSED (request suite, dataset validation, browser suite)"
else
  echo "PROOF PASSED (request suite, dataset validation; browser suite not run)"
fi
record PASS "$FP_AFTER" "$RAN_E2E" "ok"
exit 0
