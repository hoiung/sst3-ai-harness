<!-- stages: 4 -->
# Gate 2 — Recursion-Safe Remote Fast-Forward Merge

Stage-4 merge gate: a worktree-isolated remote FF push that touches NO shared working tree (#488).

<!-- stages: 4 -->
## Canonical procedure (dotfiles#488 AC 1.3)

1. Ensure all work committed by exact pathspec (do not use `git add -A`). Detect the default branch, written `<default>` below: `git remote show origin | sed -n 's/.*HEAD branch: //p'`.
2. Publish the solo branch: `git push origin <solo-branch>` (skip when its tip is already on origin). One ref per push command: several refs in one push run the push hooks once per ref on the same commit.
3. Server-side fast-forward: `git push origin <solo-branch>:<default>`. The page-review gate (`claude/hooks/sst3-page-review.sh`) refuses this push (exit 2) while a page file it brings has no picture read since its change: take and Read the pictures it names (STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3), then push again. A non-fast-forward rejection is step 4.
4. On non-fast-forward rejection (transient pre-push race): `git fetch origin <default>` then `git rebase origin/<default>` INSIDE the worktree, retry step 3. Bounded ≤3 attempts. **NEVER** `--force` / `--force-with-lease`: it would overwrite the other solo branch that just landed.
5. `ExitWorktree action:keep` until push confirmed landed (`git ls-remote origin <default>` == solo tip); then `ExitWorktree action:remove`; then `git push origin --delete <solo-branch>`; then `git fetch --prune`.
6. Mirror gates (#577 K8) `check-claude-template-propagation`, `sst3-mirror-presence`, `sst3-skills-mirror-drift` need merged canon in consumers: skip by id on the solo branch; after step 5 propagate from a clean origin/master worktree, re-run all three.

<!-- stages: 4 -->
## Branch-switch invariant

This gate runs ONLY `git push` / `git fetch` / `git rebase` INSIDE the isolated worktree. It NEVER:
- branch-switches in the shared clone
- local-merges (`git merge` in main)
- resets the shared main working tree

This is the dotfiles#488 chokepoint. The shared-clone branch-switch class moves every concurrent agent's HEAD; the worktree-isolated remote FF is the cure.

One write follows a dotfiles push, by operator ruling (#577 sign-off): the runtime canon clone (where `~/.claude/commands` links) is caught up with `origin/<default>`, because every consumer's drift and SEC hooks refuse while it is behind. That is `git fetch origin` there (on every firing), then `git merge --ff-only origin/<default>` only when the clone is on the default branch with no tracked changes and not ahead; it is never checked out, switched, reset or stashed. The PostToolUse hook `claude/hooks/sst3-canon-ff.sh` does it after any push from a dotfiles checkout; after a push run in the background, the agent does the same by hand. A clone on another branch, with tracked changes or ahead of origin is left as it is and reported to the operator.

<!-- stages: 4 -->
## When the rebase race fires

`origin/<default>` advances between step 2 and step 3 (another solo branch landed in the same window). Fetch + rebase + retry handles it; the 3-attempt bound prevents indefinite spin on a real fault (protected-branch rule, server-side reject).

<!-- stages: 4 -->
## Cross-references

- `.claude/commands/Leader.md` Stage 4 Gate 2 — operator-facing procedure.
- `CLAUDE.md` "Branch Safety (CRITICAL — DO NOT VIOLATE)" — the prose-level invariant.
- `claude/hooks/sst3-branch-guard.sh` — runtime backstop (dotfiles#490).
- `claude/hooks/sst3-destructive-op-guard.sh` — DENY on `--force` / `--force-with-lease` / `filter-repo` / `reset --hard` / `branch -D` (#498 F-4); its head comment carries the merged-branch `branch -D` exception (#577 AC 1.4).
- `claude/hooks/sst3-page-review.sh` — refuses step 3 while a page file it brings has unread pictures (dotfiles#583).
