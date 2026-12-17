#!/usr/bin/env bash
# SessionStart hook. Records what the proof-covered files looked like when the session
# began, so the Stop hook can tell "this session changed something" from "this session
# only talked". It never blocks and prints nothing.
#
# A resumed, compacted or cleared session keeps its original baseline. Rewriting it there
# would let edits made before the resume slip past the Stop hook.

set -u
cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}" || exit 0
[ -f .claude/hooks/lib.sh ] || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
. .claude/hooks/lib.sh

INPUT="$(cat 2>/dev/null || true)"
SOURCE="$(printf '%s' "$INPUT" | sed -n 's/.*"source"[[:space:]]*:[[:space:]]*"\([a-z_]*\)".*/\1/p' | head -n 1)"

if [ "$SOURCE" = "startup" ] || [ ! -f .claude/.proof-baseline ]; then
  mkdir -p .claude
  printf '%s %s\n' "$(tree_fingerprint "$PROOF_PATHS")" "$(tree_fingerprint "$FRONTEND_PATHS")" \
    > .claude/.proof-baseline
  rm -f .claude/.proof-fail-acked
fi
exit 0
