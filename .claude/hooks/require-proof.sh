#!/usr/bin/env bash
# Stop hook. Exit 2 sends the agent back to work; stderr is the reason it is given.
#
# What this guarantees: a turn cannot end with proof-covered files changed in this session
# unless scripts/proof.sh has been run on exactly that tree.
#
# What it does not guarantee: that the proof passed. A failed proof blocks once, so the
# agent has to look at the failure. If the same tree is still failing at the next stop,
# the turn is allowed to end and the human gets a "PROOF FAILED" notice instead of an
# agent looping on something it cannot fix. CI is the gate that refuses a red change.
#
# Human override for one session: export EC_SKIP_PROOF_GATE=1

set -u
cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}" || exit 0
[ -f .claude/hooks/lib.sh ] || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
[ "${EC_SKIP_PROOF_GATE:-0}" = "1" ] && exit 0
. .claude/hooks/lib.sh

FP_ALL="$(tree_fingerprint "$PROOF_PATHS")"
FP_FRONT="$(tree_fingerprint "$FRONTEND_PATHS")"

BASE_ALL=""; BASE_FRONT=""
if [ -f .claude/.proof-baseline ]; then
  read -r BASE_ALL BASE_FRONT < .claude/.proof-baseline
else
  # The SessionStart hook did not run (older client, or hooks were off at startup).
  # Fall back to the last commit: uncommitted changes are still gated.
  BASE_ALL="$(head_fingerprint "$PROOF_PATHS")"
  BASE_FRONT="$(head_fingerprint "$FRONTEND_PATHS")"
fi

# Nothing the proof covers changed in this session.
[ "$FP_ALL" = "$BASE_ALL" ] && exit 0

NEED_E2E=0
[ "$FP_FRONT" != "$BASE_FRONT" ] && NEED_E2E=1

STATUS=""; M_FP=""; M_E2E=0
[ -f .claude/.proof ] && read -r STATUS M_FP M_E2E _ < .claude/.proof

if [ "$M_FP" = "$FP_ALL" ]; then
  case "$STATUS" in
    PASS)
      if [ "$NEED_E2E" = 0 ] || [ "$M_E2E" = 1 ]; then exit 0; fi
      echo "Frontend files (app/static or app/templates) changed in this session, and the proof on record skipped the browser suite. Run: bash scripts/proof.sh --e2e" >&2
      exit 2
      ;;
    FAIL)
      ACKED=""
      [ -f .claude/.proof-fail-acked ] && read -r ACKED < .claude/.proof-fail-acked
      if [ "$ACKED" = "$FP_ALL" ]; then
        printf '%s\n' '{"systemMessage": "PROOF FAILED on the current tree and the agent stopped anyway. See .claude/.proof-log. Do not merge this state."}'
        exit 0
      fi
      printf '%s\n' "$FP_ALL" > .claude/.proof-fail-acked
      echo "The proof FAILED on this exact tree (see .claude/.proof-log). Fix the cause and run it again. If you cannot fix it, say plainly that the proof is failing and why; do not describe this work as verified." >&2
      exit 2
      ;;
  esac
fi

if [ "$NEED_E2E" = 1 ]; then
  CMD="bash scripts/proof.sh --e2e"
else
  CMD="bash scripts/proof.sh"
fi
echo "Files the proof covers changed in this session, and the proof has not been run on this exact tree. Run: $CMD   Then report the command and its output as evidence." >&2
exit 2
