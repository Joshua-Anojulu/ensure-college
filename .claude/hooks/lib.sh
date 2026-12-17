# Shared by scripts/proof.sh and the hooks in this folder. Source it; do not run it.
#
# A "fingerprint" is a content hash of the files the proof covers: tracked files plus
# untracked files that are not ignored, under the paths below. Two trees with the same
# fingerprint have byte-identical proof inputs, whether or not anything was committed.
#
# Known limits: file names containing a tab or a newline are not supported, and a
# symlink is hashed by its target's content (this repo has neither).

# What the request suite and the dataset validator exercise.
PROOF_PATHS="app api alembic scripts tests requirements.txt requirements-dev.txt alembic.ini vercel.json"
# What only the browser suite can see (CLAUDE.md: frontend changes need the browser suite).
FRONTEND_PATHS="app/static app/templates"

# Scratch prefix under .git, so nothing lands in the working tree.
_proof_gitdir="$(git rev-parse --git-dir 2>/dev/null)"
if [ -n "$_proof_gitdir" ]; then
  PROOF_TMP="$_proof_gitdir/proof-tmp.$$"
else
  PROOF_TMP="${TMPDIR:-/tmp}/proof-tmp.$$"
fi

# Print one hash for the working-tree content of the given paths.
# Lines are "<blob hash><TAB><path>", the same shape head_fingerprint builds from HEAD,
# so the two can be compared directly.
tree_fingerprint() {
  # shellcheck disable=SC2086
  git -c core.quotePath=false ls-files -co --exclude-standard -- $1 2>/dev/null |
    LC_ALL=C sort -u |
    while IFS= read -r f; do [ -f "$f" ] && printf '%s\n' "$f"; done > "$PROOF_TMP.list"
  if [ -s "$PROOF_TMP.list" ]; then
    git hash-object --stdin-paths < "$PROOF_TMP.list" > "$PROOF_TMP.hashes" 2>/dev/null
    paste "$PROOF_TMP.hashes" "$PROOF_TMP.list" | git hash-object --stdin
  else
    printf '' | git hash-object --stdin
  fi
  rm -f "$PROOF_TMP.list" "$PROOF_TMP.hashes"
}

# The same hash, computed for the committed HEAD instead of the working tree.
head_fingerprint() {
  # shellcheck disable=SC2086
  git -c core.quotePath=false ls-tree -r HEAD -- $1 2>/dev/null |
    awk -F'\t' '{ split($1, a, " "); print a[3] "\t" $2 }' |
    LC_ALL=C sort -t "$(printf '\t')" -k2 |
    git hash-object --stdin
}
