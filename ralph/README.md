# Ralph Review Loop

Automated quality review for SST3 workflow: a preflight script, then a Sonnet tier and an Opus tier. The flow is stated once, in `../dotfiles/SST3/standards/stage-4/ralph-review.md`; this page is how to run it.

> **PLANNING MODE ONLY**
> Review subagents are REVIEWERS, not implementers. They:
> - **DO**: Read files, verify evidence, check compliance, report findings
> - **DO NOT**: Write code, edit files, make commits, fix issues
>
> If a production fault is found, the subagent reports it → the main agent runs a fix cycle (`../dotfiles/SST3/standards/stage-4/ralph-review.md`). The one exception to "reviewers never write" is the escalation fix agent (`ralph-fixer`).

## What

Main agent runs the preflight script, then spawns 2 review subagents in sequence, each reviewing the whole diff once:
- **Preflight** (`../dotfiles/SST3/scripts/ralph-preflight.sh`): mechanical checks (list: `../dotfiles/SST3/standards/stage-4/ralph-review.md` "Preflight, then the tiers")
- **Sonnet**: Surface and logic checks - evidence, scope, fallbacks
- **Opus**: Deep checks - architecture, standards, review

`haiku-review.md` is kept only as the checklist of the published sst3-skills plugin; it is not dispatched by SST3.

### The 5 Common Culprits

Every tier scans for these STANDARDS.md violations at increasing depth:

| Violation | What | Standard |
|-----------|------|----------|
| **Duplicate Code** | Same logic in multiple places | DRY, Modularity |
| **On-the-fly Calculations** | Inline math/formulas that should be in config | No Hardcoded Settings |
| **Hardcoded Settings** | Magic numbers, embedded config values | STANDARDS.md |
| **Obsolete/Dead Code** | Old code that should have been deleted | LMCE |
| **Silent Fallbacks** | Defaults that hide errors | Fail Fast |

## Setup

No plugin. Each tier is one dispatch of the `ralph-review` subagent type, defined in `.claude/agents/ralph-review.md` with `Write` / `Edit` / `NotebookEdit` disallowed, so a reviewer cannot change the tree. The installer links that directory as `~/.claude/agents`, so the type resolves in every repo.

## Usage

**Main agent dispatches each tier in the FOREGROUND, one at a time (each reviewer reads STANDARDS.md + its tier checklist):**

```text
# Preflight (exit 0 before Sonnet is dispatched)
bash $SST3/ralph-preflight.sh <worktree> <sha> <issue-number>

# Sonnet: surface and logic checks
Agent(model=sonnet, subagent_type=ralph-review, run_in_background=false, prompt="Review per SST3/standards/STANDARDS.md and SST3/ralph/sonnet-review.md ...")

# Opus: deep checks
Agent(model=opus, subagent_type=ralph-review, run_in_background=false, prompt="Review per SST3/standards/STANDARDS.md and SST3/ralph/opus-review.md ...")
```

**Flow:**
1. Main agent completes implementation
2. Runs the preflight script until it exits 0
3. Dispatches Sonnet
4. Sonnet PASS → dispatches Opus
5. Opus PASS → Verification Loop (Gate 1), then merge, then user review
6. A tier FAIL (a PRODUCTION FAULT) starts a fix cycle; the loop is bounded at 2 fix cycles, then one fix agent, then stop-and-report (`../dotfiles/SST3/standards/stage-4/ralph-review.md`). Signal `sst3-ralph-restart-counter.sh --restart` at each fix cycle, `--escalate` when the fix agent is dispatched, `--stage5` at the start of each Stage-5 round.
7. GAPs and RARE EDGE CASEs: `../dotfiles/SST3/standards/stage-4/ralph-review.md` "The three kinds of finding".

## Learn

- [sonnet-review.md](sonnet-review.md) - Sonnet checklist
- [opus-review.md](opus-review.md) - Opus checklist
- [haiku-review.md](haiku-review.md) - the sst3-skills plugin's surface checklist (SST3 does not dispatch it)
- [Ralph technique](https://ghuntley.com/ralph/) - Original methodology
