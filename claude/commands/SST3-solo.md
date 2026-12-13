---
description: SST3-Solo Mode — load STANDARDS.md + ANTI-PATTERNS.md + the repo CLAUDE.md, prompt for the task, then execute it under the SST3 guardrails (worktree branch safety, verification loop, Ralph Review, user-review checklist).
---

# SST3-Solo Mode

## Mandatory Reading

**SST3 script path — resolve `$SST3` FIRST, in the same shell call**:

```bash
SST3=$( [ -f scripts/load-stage-rules.sh ] && echo scripts/ || echo "<your-dotfiles-clone>/scripts/" )
```

Then invoke every SST3 script as `bash $SST3/<script>.sh ...` and confirm exit 0. A 127 here is a path failure, not a missing inner engine (the reason: Leader.md Guardrails "SST3 script path"). If the fallback branch also 127s, derive the root from the installed command symlink: `dirname $(dirname $(readlink -f ~/.claude/commands))`. Do NOT substitute a full `STANDARDS.md` read on failure: the per-stage cluster files (`stage-N/*.md`) exist ONLY in the loader's output, so a full-canon read silently omits them.

**Post-#498 Phase 4 — per-stage loader**: prefer `bash $SST3/load-stage-rules.sh always` at session start over reading STANDARDS.md in full. The loader emits the `always`-tagged sections of the canon, not the full canon (size: `| wc -c`). Per-stage subsets (`load-stage-rules.sh <N>`) load when entering Stage N. Non-zero exit = STOP; do not proceed on partial canon.

Default per-session reading set:
1. `bash $SST3/load-stage-rules.sh always` — always-load canonical subset.
2. Current repository's `CLAUDE.md` (entire file).
3. `../workflow/WORKFLOW.md` (entire file — defines the 5-stage workflow).

## Governance Enforcement — Checkbox MCP (AP #20)

At each Acceptance Criteria box completion, tick it with `mcp__github-checkbox__update_issue_checkbox(issue_number, checkbox_text, evidence)`; a comment does not replace it. Rule: **AP #20** in `../standards/ANTI-PATTERNS.md` (schema load: STANDARDS.md "MCP Tool Schema Loading"; evidence: `../reference/tool-selection-guide.md` Example 2).

## Per-Session Initialization

On each SST3-solo invocation, run this block ONCE (not per subagent dispatch).

**Per-Stage Feedback Capture (canonical: STANDARDS.md §Per-Stage Feedback Capture)**: at session start, if a feedback file exists for the in-flight Issue (per the `solo/issue-N-*` branch), the agent reads any prior `## Stage <N>` blocks to recover stage-level context after compact. Reconstruction-marker convention applies for stages where observations cannot be recovered.

**Wrapper-lane self-test** — once per SST3-solo invocation, not per subagent dispatch. Same self-test as `WORKFLOW.md` Stage 1 and `stage-1/research-swarm-procedure.md` 1a.

Run `bash $SST3/sst3-self-test.sh`. On any `{"kind":"fixture-drift",...}` NDJSON line, log `[WRAPPER-LANE self-test drift: <fixture-list>]` and halt; recover per `stage-1/research-swarm-procedure.md` step 1a. Exit 127: first rule out an unresolved `$SST3` (a path failure, see the top); a missing inner engine is fixed by `<your-dotfiles-clone>/scripts/install.sh` (no custom PATH workaround), and until then use the subagent-only fallback with documented evidence. Operational notes: `../docs/guides/code-query-playbook.md`.

**github-checkbox availability check** — only if `github-checkbox` is registered in `~/.claude.json`.

Registration detection (explicit): run
`grep -q '"github-checkbox"' ~/.claude.json && echo registered || echo unregistered`
- If `unregistered`: log `[CHECKBOX] Server not registered; skipping availability check. Governance work MAY proceed without MCP invocation only if the skill being invoked does NOT contain AP #20 directives; otherwise STOP.` and continue.
- If `registered`: proceed with the checkbox check below.

Checkbox availability check (registered case):
1. Load schema: `ToolSearch(query="select:mcp__github-checkbox__health_check,mcp__github-checkbox__get_issue_checkboxes,mcp__github-checkbox__update_issue_checkbox,mcp__github-checkbox__get_issue_events,mcp__github-checkbox__list_issue_comments,mcp__github-checkbox__update_issue_comment")` — mandatory pre-bootstrap per `../standards/STANDARDS.md` "MCP Tool Schema Loading".
2. Call `mcp__github-checkbox__health_check`. On error, log `[CHECKBOX] health_check failed: <error>; retrying once.` and retry once. If second attempt fails, log `[CHECKBOX unavailable: ...]` and **HARD STOP** — do not proceed with governance-sensitive work under any circumstances. This is fail-fast by design (AP #20 + STANDARDS.md "MCP Tool Schema Loading"). Layer 1 (phase-boundary close-out in "During Work") + Layer 3 (the final check in "Verification Loop") both REQUIRE this bootstrap to have succeeded — if the bootstrap STOPs, do not run those layers. There is no "proceed with warning" path. (Cadence: once per SST3-solo invocation, same as the wrapper-lane check.)

This is the structural-query layer (graph) + governance-signal layer (github-checkbox); the subagent swarm remains your semantic layer. Rule detail for the wrapper-lane structural-query layer lives in STANDARDS.md "Structural Code Queries"; rule detail for checkbox-MCP bootstrap lives in STANDARDS.md "MCP Tool Schema Loading" + "Governance Evidence Signal (Canonical)".

## Solo Mode Summary

**Handover at**: ~50% remaining (STANDARDS.md "Keep Going Until Done" item 1)

## 5-Stage Sequential Workflow

**ORDER-DEPENDENT** — do not reorder, skip, or skim.

**Roles** (subagents, main agent): `../workflow/WORKFLOW.md` top paragraph

### Stage 1 — Research (Subagent Swarm → /tmp)

**Stage 1 mandatory-reading directive**: run `bash $SST3/load-stage-rules.sh 1` at Stage-1 entry (research / subagent-swarm / pre-swarm SEED rules). Parity with `Leader.md` Stage 1. Non-zero exit = STOP; do not proceed on partial canon. <!-- c4:T46 --> Before the load, fetch and fast-forward the canon clone when clean on its default branch; otherwise report its branch and behind-count first. In a worktree session, file state read from the shared clone before `EnterWorktree` is re-derived at the point of use.

- Run `standards/stage-1/research-swarm-procedure.md` (emitted by the Stage-1 load above)

### Stage 2 — Issue Creation (Main Agent from /tmp)

**Stage 2 mandatory-reading directive**: run `bash $SST3/load-stage-rules.sh 2` at Stage-2 entry. This is what loads the `standards/stage-2/*.md` cluster — the pre-dispatch author self-check catalogue (a)–(t) and the L1/L2 prompt-angle catalogue. Without it those checks are unreachable in solo mode. Parity with `Leader.md` Stage 2. Non-zero exit = STOP; do not proceed on partial canon.

- Run `standards/stage-2/issue-draft-procedure.md` (emitted by the Stage-2 load above) <!-- c4:T43 --> (a visual or computed-definition deliverable is rendered from live data for the operator before Stage 2 closes)

### Stage 3 — Triple-Check (Subagents Verify Scope)

**Stage 3 mandatory-reading directive**: run `bash $SST3/load-stage-rules.sh 3` at Stage-3 entry (skill-canonical compliance / scope-vs-audit / raw-tool counter-query rules). Parity with `Leader.md` Stage 3. Non-zero exit = STOP; do not proceed on partial canon.

- Run `standards/stage-3/sanity-check-procedure.md` (emitted by the Stage-3 load above)
- **Chat Reconciliation** (main agent, non-delegable): run sanity-check-procedure.md step 2a and pause for operator sign-off before issue creation (doctrine: STANDARDS.md "Chat Reconciliation (Verifier-Led)")

### Stage 4 — Implementation + Merge + User Review

**Stage 4 mandatory-reading directive**: run `bash $SST3/load-stage-rules.sh 4` at Stage-4 entry — emits the Stage-4-tagged canon PLUS every `stage-4/*.md` extract file (verification-loop, ralph-review, the gate files, three-tier-testing, and the rest — the loader's glob is the authority on the set, deliberately not restated as a count here because a hardcoded count drifts as files are added). Parity with `Leader.md` Stage 4; the "Before Starting Work" checklist item below is the same invocation. Non-zero exit = STOP; do not proceed on partial canon.

- Implement all phases, commit per file
- **Tests: build for what real inputs do, run only what covers the change** (canonical: STANDARDS.md "Which tests get built, and which get run")
- **When-needed (NOT every run)**: for goal / discovery / analysis / iterate-until-met work, invoke `/goal-loop` (wraps native `/goal`, loops until every acceptance gate passes or an honest NO-GO is recorded)
- Verification Loop (repeat until clean)
- **Pre-Ralph vacuity sweep (parity with Leader.md step 6.5(0))**: run `bash $SST3/sst3-test-vacuity.sh` over the diff's test files (plus `--count-in <doc>` for any allowlist-shaped dict the diff touches) and FIX every finding BEFORE dispatching any Ralph tier — exit 1 blocks the Sonnet dispatch.
- **Pre-Ralph citation sweeper (parity with Leader.md step 6.5(0a))** <!-- c4:T37 -->: run `python3 $SST3/check-sst3-citations.py --sweep-body <issue-body.md> --repo-root <repo>` over the Issue body, PoW lines included, and fix every flagged citation before Ralph's Sonnet tier; exit 1 blocks dispatch.
- Ralph Review: run `bash $SST3/ralph-preflight.sh <worktree> <sha> <issue-number>` until it exits 0, then Sonnet, then Opus (both required, `subagent_type=ralph-review`); finding kinds, fix cycles and the one-fix-agent escalation per `standards/stage-4/ralph-review.md`. Signal `bash ~/.claude/hooks/sst3-ralph-restart-counter.sh --restart` at each fix cycle and `--escalate` when the fix agent (`ralph-fixer`) is dispatched.
- Merge to main BEFORE user review via Gate 2, the remote fast-forward (`standards/stage-4/gate-2-merge.md`; STANDARDS.md "Solo Branch Merge Safety")
- POST user-review-checklist.md from TEMPLATE (ALL sections mandatory)
- POST a mandatory closing-summary comment before close (dotfiles#528 AC 3.7): carry the sentinel `<!-- sst3-closing-summary -->` on a line of its own + outcome + commit SHAs + completeness JSON + Ralph verdicts; then re-run `bash $SST3/leader-stage5-completeness-check.sh <N> --expect-closing-comment` (C18 fail-closed → PASS). Use `gh issue comment`, never `--body-file` (clobbers checkbox state, AC 5.5).
- **Leader.md parity** (also apply this Leader.md Stage-4 step): worktree setup + pre-commit formatter staging hygiene — when a formatter hook (end-of-file-fixer / trailing-whitespace) modifies a file mid-commit, re-stage by exact pathspec and re-commit; never `| tail -N` between hook output and exit-code propagation under `set -e` [AC 4.2]

### Stage 5 — Post-Implementation Review (Subagent Swarm)

**Stage 5 mandatory-reading directive**: run `bash $SST3/load-stage-rules.sh 5` at Stage-5 entry (adversarial-audit / completeness-gate / regression / wrapper-vs-raw delta / §3-deferral re-litigation rules). Parity with `Leader.md` Stage 5. Non-zero exit = STOP; do not proceed on partial canon.

- Run `standards/stage-5/post-implementation-review-procedure.md` (emitted by the Stage-5 load above)
- At the start of each Stage-5 round, inside the Stage-5 fix worktree, signal `bash ~/.claude/hooks/sst3-ralph-restart-counter.sh --stage5` (Stage 5 has its own limit of 2 fix cycles; parity with Leader.md Stage 5)

## Task Description

Describe the task you need to complete:

[User will provide task description here]

## Execution Guardrails (Built-in)

### Before Starting Work
- [ ] Read CLAUDE.md in full
- [ ] Load the STANDARDS canon via `bash $SST3/load-stage-rules.sh 4` (Stage-4 subset + always carve-out) — the #498 per-stage loader, preferred over a full STANDARDS.md read (see file top). Non-zero exit = STOP; do not proceed on partial canon
- [ ] Read Issue line-by-line (not skim)
- [ ] Enter a worktree per CLAUDE.md "Branch Safety (CRITICAL — DO NOT VIOLATE)": the `EnterWorktree` tool named `solo/issue-{number}-{description}`; never switch branches.

### During Work (At Each Phase Checkpoint)
- [ ] Post checkpoint to Issue comment
- [ ] **Close Tier A checkboxes via MCP** (AP #20 Layer 1, execute mode only): before the next phase, tick each Tier A box this phase completed with `mcp__github-checkbox__update_issue_checkbox` and evidence per `../reference/tool-selection-guide.md` Example 2 (full rule: `../claude/commands/Leader.md` Stage 4 step 3a).
- [ ] Check context: at ~50% remaining, write the handover and stop with `Needs you: /compact` (STANDARDS.md "Keep Going Until Done")
- [ ] Commit after each file change (WORKFLOW.md "Branch & Commit Discipline")

### After Compact (Context Recovery)
- [ ] Re-read CLAUDE.md
- [ ] Re-run `bash $SST3/load-stage-rules.sh <stage>`
- [ ] Re-read Issue (or last checkpoint comment)
- [ ] Continue from last checkpoint

## Verification Loop

> Canonical: ../workflow/WORKFLOW.md "## Verification Loop" — run that loop here. The SST3-solo-specific gates below extend it; the generic checks (Overengineering / Architecture reuse / Code duplication / Fallback policy / Wiring / Quality scan) live in the canonical; do not restate them here (Cut #3, AC 1.6).

- [ ] **Layer 3 — Checkbox-MCP coverage gate (AP #20)**: `../workflow/WORKFLOW.md` is canonical — run its "Verification Loop" "Checkbox-MCP coverage gate (AP #20)" in full.
- [ ] **Per-stage feedback gate**: every `/Leader` stage executed in this session has its `## Stage <N>` block written (canonical: STANDARDS.md §Per-Stage Feedback Capture)
- [ ] **Three-Tier test gate (Unit / Workflow / E2E)**: `../workflow/WORKFLOW.md` is canonical — run its "Verification Loop" "Three-Tier test gate" (tier definitions and the tier-evidence line: STANDARDS.md "Three-Tier Testing Framework").
- [ ] **AP #18 sample-invocation = the Workflow Tier of the Three-Tier test gate above**: WORKFLOW.md "Verification Loop" Workflow Tier (rule: ANTI-PATTERNS.md AP #18)

## Quality Standards

Quality First, JBGE, LMCE (lean, mean, clean, effective), Fail Fast, Fix Everything, Investigate Before Coding, Not Done Until Working: each defined in STANDARDS.md.
