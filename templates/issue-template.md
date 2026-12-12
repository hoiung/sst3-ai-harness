# GitHub Issue Template

### Title Format
```
[Type]: Brief description
```

**Types**: Feature, Fix, Refactor, Docs, Test, Chore

### Pre-Issue Research Gate (Stage 1 — MANDATORY)

- [ ] Check `docs/research/` for existing research on this domain
- [ ] Author + run the research swarm per `../standards/stage-1/research-swarm-procedure.md`.
- [ ] Map root cause (not symptom) — why does this need to exist?
- [ ] Identify hidden dependencies: what other systems does this touch?
- [ ] Validate config: are all required config values present and valid? (Fail Fast — missing config = error, not default)
- [ ] Main agent collates all subagent findings into /tmp file: **findings + gaps + plan**
- [ ] Research phase used <30% of context budget
- [ ] Confirm: Issue body scope below reflects research findings, not assumptions

> **Subtask dispatch discipline (#406 F5.1 + F5.3)** — when the authored Workflow has ≥10 subtasks (or ≥10 fallback Agent/Task subagents), follow STANDARDS.md "Subagent Orchestration Discipline":
> - **Scope Snippet Rule** (F5.1): main agent writes a frozen scope snippet and passes its path to each subtask instead of the full issue body (STANDARDS.md "Scope Snippet Rule").
> - **RESULT Block Schema** (F5.2): every swarm subagent ends with the fenced `## RESULT` block (STANDARDS.md "RESULT Block Schema").
> - See `../standards/STANDARDS.md` "Subagent Orchestration Discipline" for the full schema and rules.

### Issue Body

**PREREQUISITE CHECKPOINT** — first lines of every Issue body:

> **PREREQUISITE CHECKPOINT**
- [ ] Confirm: Read ALL sections below line-by-line (Problem/Goal, Expected Behavior, Acceptance Criteria). Evidence required: List 3-5 key scope items when checking this box.

> - [ ] **Fail Fast**: Loud errors, no fallbacks/defaults/silent failures
> - [ ] **No Hardcoded Settings**: Parameters in config files, not embedded in code
> - [ ] **Reuse Existing**: Use existing architecture/patterns, don't duplicate
> - [ ] **LMCE**: Lean, Mean, Clean, Effective
> - [ ] **JBGE**: Just Barely Good Enough (only what prevents problems)
> - [ ] **Single Objective**: This Issue has ONE objective. If mixed (fix + refactor), split now.
> - [ ] **Three-Tier test gate** (canonical: STANDARDS.md "Three-Tier Testing Framework"; WORKFLOW.md "Verification Loop"). Confirm Stage 4 will satisfy each + record the STANDARDS.md tier-evidence line:
>   - [ ] **Unit Tier** — every changed/added unit (callable / response field / config key) gets a checked-in test (cog/piston QC); RUNS every change.
>   - [ ] **Workflow Tier (AP #18 sample-invocation gate)** — a workflow/integration test + a real-CLI sample invocation (the repo's recipe in `reference/ap18-workflow-tier-reference.md`) EXIST; RUNS every change — the sample is the Workflow Tier when a scope trigger in `standards/stage-4/ap18-workflow-tier.md` applies. `structural-inapplicable: <reason>` only when there is genuinely no cross-unit surface.
>   - [ ] **E2E Tier** — an end-to-end/system test EXISTS; RUNS every change, sized to scope (STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3). `structural-inapplicable: <reason>` only when there is genuinely no end-to-end surface. A change a person sees rendered also includes a picture of every touched page at each declared viewport, each read (STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3).

## Problem/Goal

[Clearly state what needs to be done and why. Include business value or technical rationale.]

## Expected Behavior

- [ ] [First expected behavior as checkbox]
- [ ] [Second expected behavior as checkbox]

## Acceptance Criteria

### [Phase 1: Description]
> **PHASE CHECKPOINT**: After this phase, post a checkpoint comment to the issue and CONTINUE to the next phase. Stop only per STANDARDS.md "Keep Going Until Done" (at ~50% remaining: write the handover, stop with `Needs you: /compact`, continue after it).

- [ ] [Specific acceptance criterion]
- [ ] [Specific acceptance criterion]

### [Phase 2: Description]
> **PHASE CHECKPOINT**: After this phase, post a checkpoint comment to the issue and CONTINUE to the next phase. Stop only per STANDARDS.md "Keep Going Until Done" (at ~50% remaining: write the handover, stop with `Needs you: /compact`, continue after it).

- [ ] [Specific acceptance criterion]
- [ ] [Specific acceptance criterion]

### Engineering Requirements (if code changes)
- [ ] **Fix Everything**: All problems found get fixed — no deferrals, no scope excuses, no language boundaries (a RARE EDGE CASE is recorded per `stage-4/ralph-review.md`, not fixed)
- [ ] **Type Contracts**: Every function parameter type annotation verified against actual callers. `None` callers → annotation must be `T | None` with null guard.
- [ ] **Schema Contracts**: Every SQL query's column names verified against actual DB schema (`\d tablename` or migration file). SQL literal values match DB data.
- [ ] **Config Traceability**: Every YAML key added is read by code. Dead config (key in YAML, never read) = FAIL. List key → code location.

### Quality Mantras (VERBATIM — repeat at each phase)

- No inefficiencies, fix optimisation opportunities
- Reliable and robust (not prone to breakage or failing)
- Dedupe duplicate codes
- No bottlenecks
- Runs super fast and safe
- No memory leaks using preventions
- Follows STANDARDS.md
- No false positives — everything real gets fixed
- No such thing as high priority or low priority — all must be fixed

### AC Verifiability Gate (#477 AC 2.8 — Theme 10)

Every Acceptance Criteria checkbox MUST have an explicit verification command/method that is **falsifiable** (binary pass/fail). Codified in `../standards/STANDARDS.md` "Acceptance Criteria Measurability Gate". Author runs the verification sweep at Stage 2 step 4e per the Leader workflow.

**Reject (unfalsifiable)**:
- "subsystem length ≤500 lines" — line counts not bound to a specific file/path
- "improved coverage" — no metric, no threshold, no source of truth
- "cleaner architecture" — subjective, no test
- "better performance" — no baseline, no measurement, no pass/fail

**Accept (falsifiable)**:
- ``wc -l <specific-file>`` returns N where N ≤ 500
- ``pytest tests/<specific>.py`` exit 0 (or specific test count)
- ``grep <pattern> <specific-file>`` returns ≥N matches
- ``coverage report --include=<file>`` returns ≥N% (with N stated)
- File at `<specific-path>:<line-range>` contains the named text/structure
- Command + expected output recorded inline in the AC

**Rule**: ACs without falsifiable verification get rewritten OR moved to Cleanup Requirements with rationale BEFORE subagent dispatch — do NOT pass unfalsifiable ACs into the Stage 3 swarm.

## Cleanup Requirements

### Code Hygiene (REMOVAL)
- [ ] Remove debug code (console.log, print statements, debug flags)
- [ ] Remove abandoned code from failed/rescoped approaches
- [ ] Remove orphaned code from scope/direction changes
- [ ] Verify no commented-out "old" code left behind

### File Housekeeping
- [ ] Document all files created during implementation
- [ ] Specify temp vs permanent files
- [ ] All files properly located per STANDARDS.md

## Context

[Any additional background, constraints, or considerations]

## References

- Related Issues: #X, #Y
- Documentation: [link]
- Graph queries used (when structural-code topic, per AP #19 RESULT discipline): list every `callers_of` / `impact` / `search` call — target, result count, and one spot-check source file:line per query. Makes Stage 3 + Stage 5 re-verification trivial.

---

## Triple-Check Gate (Stage 3 — MANDATORY before Solo Assignment)

### Scope Coverage Audit
- [ ] List all checkboxes in Expected Behavior + Acceptance Criteria: ___ total
- [ ] For each checkbox: confirm research supports a specific implementation approach
- [ ] Any checkbox without a clear approach = STOP and resolve before proceeding

### Anti-Bias Self-Check
- [ ] Am I solution-building before understanding the existing implementation? (If YES → read codebase first)
- [ ] Have I examined the existing code that this touches? (File paths: ___)
- [ ] What am I assuming that could be wrong? (Document here: ___)
- [ ] What will break when I make this change? (Integration risks: ___)
- [ ] Does this solve the root cause or a symptom?

### Scope Verification
- [ ] Independent Workflow-swarm verification: scope vs audit doc = 100% captured
- [ ] **Chat Reconciliation (Verifier-Led)** run per `../standards/stage-3/sanity-check-procedure.md` step 2a; its report is in the Chat Reconciliation section below, signed off by the operator before issue creation
- [ ] Check for dead/obsolete/legacy code cleanup opportunities
- [ ] All scope in issue BODY — never in comments

### Scope Amendment (If gaps found)
- [ ] All gaps added to Acceptance Criteria above (NOT in comments — BODY is permanent scope)
- [ ] Re-run Scope Coverage Audit with amended checkboxes

---

## Chat Reconciliation
<!-- Populated at Stage 3 by the verifier-led 3-model panel (`stage-3/sanity-check-procedure.md` step 2a, AC 7.1). The AC 7.2 binary gate BLOCKS `gh issue create` if this heading is absent — do NOT delete it. STANDARDS.md "Chat Reconciliation (Verifier-Led)". -->
> _Per-model reads (Haiku, Sonnet and Opus — each shown ONLY the operator's raw messages, never the scope) + the main-agent divergence check (`invented` / `dropped` / `inverted`) vs the drafted scope go here. The operator signs off on this report before issue creation._

---

## Solo Assignment (SST3 Automated)

### Execution Guardrails (MANDATORY)

#### Before Starting Work
- [ ] Read CLAUDE.md and load the canon per SST3-solo.md "Mandatory Reading"
- [ ] Read this Issue line-by-line (not skim)
- [ ] List 3-5 key scope items as evidence of reading

#### Codebase Review (Prevent Duplication)
- [ ] **Review scope**: What problem does this solve? What's the expected outcome?
- [ ] **Search for existing code**: Use Glob/Grep/Agent(Explore) to find similar modules
- [ ] **Explore related code**: Find files/modules related to this feature
- [ ] **Identify reuse opportunities**: Can existing code be extended instead of new code?
- [ ] **Document findings**: Note which existing modules/patterns to leverage

#### Branch Creation
- [ ] Create solo branch: `git checkout -b solo/issue-{number}-{description}`; never switch branches after it (CLAUDE.md "Branch Safety (CRITICAL — DO NOT VIOLATE)")

#### During Work (At Each Phase Checkpoint)
- [ ] **Post checkpoint to Issue comment** (format: WORKFLOW.md "Checkpoint Format"), with any blockers or scope changes
- [ ] Commit per WORKFLOW.md "Branch & Commit Discipline"

#### Context Management (For Long Issues)
- [ ] **Before any risky operation**: Ensure checkpoint posted (compaction could happen anytime)

**Checkpoint Content**:
```
## Checkpoint: Phase X Complete
- Current phase: [phase name]
- Files modified: [list]
- Next steps: [what remains]
- Blockers: [if any]
- Resume command: /SST3-solo then "continue Issue #X from Phase Y"
```

#### After Compact (Context Recovery)
- [ ] Re-read CLAUDE.md
- [ ] Re-read STANDARDS.md
- [ ] Re-read this Issue (or last checkpoint comment)
- [ ] Continue from last checkpoint

### Verification Loop (MANDATORY - Repeat Until Clean)

> Canonical: [`SST3/workflow/WORKFLOW.md` "## Verification Loop"](../workflow/WORKFLOW.md#verification-loop). Run that loop here. Don't restate it. (#406 F3.6 dedup — single source of truth.)

- [ ] Verification Loop run, all checks pass per WORKFLOW.md canonical list

### Ralph Review Loop (MANDATORY - preflight script, then Sonnet and Opus)

> **REQUIRED**: Implement → `scripts/ralph-preflight.sh` (exit 0) → Sonnet → Opus; fix cycles, the escalation fix agent and stop-and-report per `standards/stage-4/ralph-review.md`. Signal the counter at both boundaries (`--restart` at each fix cycle / `--escalate` when the fix agent is dispatched).

#### Preflight script (mechanical checks)
- [ ] `bash scripts/ralph-preflight.sh <worktree> <sha> <issue>` exits 0, output pasted (checks: `standards/stage-4/ralph-review.md` "Preflight")

#### Sonnet Subagent (Surface and Logic Checks)
**Model**: `sonnet` (MANDATORY)
**Mode**: PLANNING ONLY - review, do NOT write code
- [ ] Subagent spawned in PLANNING MODE (no code written)
- [ ] SONNET_PASS received
- [ ] Evidence proves completion
- [ ] Scope alignment verified
- [ ] No silent fails, no fake defaults
- [ ] No duplicate modules
- [ ] No dead/obsolete/orphaned code

#### Opus Subagent (Deep Analysis)
**Model**: `opus` (MANDATORY)
**Mode**: PLANNING ONLY - review, do NOT write code
- [ ] Subagent spawned in PLANNING MODE (no code written)
- [ ] OPUS_PASS received
- [ ] Architectural fit
- [ ] No overengineering
- [ ] STANDARDS.md compliant
- [ ] User review checklist complete

**Checklists**: `ralph/`

### Branch & Commit Discipline

- [ ] Commit and push per WORKFLOW.md "Branch & Commit Discipline"

### Merge to Main (BEFORE User Review - Protects Work)
- [ ] Run Ralph Review (preflight script → Sonnet → Opus)
- [ ] Pull main, check for conflicts (Solo Branch Merge Safety: diff for concurrent edits, preserve BOTH)
- [ ] Merge solo branch: `git merge solo/issue-{number}-{description}`
- [ ] Push main: `git push`

### User Review (MANDATORY - Cannot Skip)
- [ ] POST user-review-checklist.md to user in chat (from TEMPLATE — ALL sections mandatory)
- [ ] Work through checklist WITH user
- [ ] Run validation: `python $SST3/check-issue-body-vs-comments.py --issue [NUMBER]`
- [ ] **WAIT** for user approval
- [ ] User approves

### Cleanup (After User Approval)
- [ ] Delete local branch: `git branch -d solo/issue-{number}-{description}`
- [ ] Delete remote branch: `git push origin --delete solo/issue-{number}-{description}`
- [ ] Close Issue
