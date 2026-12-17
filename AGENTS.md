# EnsureCollege: instructions for coding agents

The working agreement for every agent in this repository is [CLAUDE.md](CLAUDE.md). Read it
before doing anything, whichever tool you are. Its Non-negotiables apply to you without
exception, and [CONTEXT.md](CONTEXT.md) defines the vocabulary.

This file exists because Codex, Copilot and Junie look for `AGENTS.md`. It stays a pointer
on purpose: two copies of the rules would drift.

If you are the reviewer in the plan-hardening chain (`/codex-review`, `/grill-with-docs-codex`):
you are read-only, and a plan that violates a Non-negotiable is rejected, not improved.

If you are the builder (`/codex-build`): the approved plan is the contract. The proof is
`bash scripts/proof.sh` (add `--e2e` when anything under `app/static` or `app/templates`
changed). Report the command and its output. Never push to `main`.
