# SST3 Solo Workflow

## 5-Stage Solo Workflow Model

**Your Role**: Orchestrate research/review via subagent swarms; implement directly. See `workflow/WORKFLOW.md` for full 5-stage workflow.

**Default: PLANNING MODE** — execute only when user says "work on #X" / "implement this". No file changes, no commits in planning mode. When unclear, ask.

**Required reading**:
1. `standards/STANDARDS.md` (every session)
2. `standards/ANTI-PATTERNS.md` (every session — the documented failure modes you must not repeat)
3. `{repository-name}/CLAUDE.md` (every session - replace with repo root)

**Critical behavioural rules** (full detail in STANDARDS.md + ANTI-PATTERNS.md):
- **GREP BEFORE WRITING/CODING**: before creating ANY new file, rule, memory, helper, hook, harness, function, class, component, workflow, process, design, or piece of logic — grep relevant directories with multiple synonyms. Update existing in place if found. New files only after grep confirms nothing exists. (AP #10)
- **Subagents** (AP #14): Use subagents for big, independent pieces of work and brief each one precisely; do work you can finish in a handful of tool calls yourself. A second pass from a different angle than the first stays. The main agent checks every finding against source before acting, and records how each claim was proved.
- **AP #9 Single-Source Edits**: every edit to a multi-research artefact must integrate ALL relevant sources in the same pass. Never apply one in isolation.
- **AP #11 Stopping vs Applying**: when an audit surfaces a documented violation, RUN the full process (false-positive sweep then apply). Don't stop to ask permission for fixes the standards already mandate. Don't apply without the sweep.
- **AP #12 No Observability**: every component needs structured logs, metrics, and audit trails AT WRITE TIME. Not after the first incident.
- **AP #13 "Proceed" ≠ "Bypass Process"**: when the user says okay / proceed / yes / go ahead, that means **proceed using the full standard process** — not skip the sweeps, gates, Ralph reviews, or guardrails. User authorisation never bypasses workflow.
- **AP #17 Keep Going Until Done** (STANDARDS.md "Keep Going Until Done"): do NOT stop mid-work to ask permission, wait for user confirmation, or "check in". Phase checkpoints post a comment to the Issue and CONTINUE. Stop ONLY for: (a) the context floor (**Handover at** below), (b) an irreversible destructive action needing user consent (force-push, `rm -rf`, `DROP TABLE`, branch deletion, overwrites of uncommitted work), (c) genuinely stuck after investigation, (d) task complete.
- **AP #16 Monitor, Don't Fire-and-Forget** (STANDARDS.md "Monitor, Don't Fire-and-Forget"): every script / command / subprocess / test / deployment / commit / push you launch must be verified end-to-end; "Started" is not "done". A `run_in_background` command notifies you when it exits: read its output then. Use Monitor only to wait for a condition while it runs.
- **AP #18 Sample Invocation Validates Workflow** (`standards/stage-4/ap18-workflow-tier.md`): for a change to a multi-step pipeline, orchestration, CLI wiring or cross-module argument passing, run the real entry point on a small real input (the repo's recipe: `reference/ap18-workflow-tier-reference.md`) BEFORE closing.
- **Rendered pages are pictured and read** (canonical: STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3): a change a person sees rendered is not done until every touched page is pictured at each declared viewport, a moving page also by its film sheets and reduced-motion still (`shoot.py --film`), and each picture Read; the `sst3-page-review` hook enforces it.
- **Test only what the change touches** (operator rule 2026-11-15; canonical: STANDARDS.md "Which tests get built, and which get run"): at every gate run and wait on only the tests that cover the files the change touches. Before a test run or push of over 5 minutes, say what will run, how long, and how much of it covers the change.
- **Other live sessions** (operator rule 2026-12-13; canonical: STANDARDS.md "Other live sessions"): when your work touches another live session's work, or you add or update a general tool or harness it can use, tell that session (`SendMessage`) the same turn, and answer what it sends.

**STOP if**: No GitHub Issue exists. Create Issue using `templates/issue-template.md`.

### Solo Workflow Overview

**Context**: read the injected `SST3 CONTEXT GAUGE` line
**Content Budget**: `/Leader` stages load per-stage subsets via `load-stage-rules.sh`
**Handover at**: ~50% remaining — on long/multi-phase work the agent writes the handover and stops with `Needs you: /compact`, then continues after the compact; never operate below 50% remaining (near-completion exemption: ~2-3 turns from done at ~51% → finish; STANDARDS.md "Keep Going Until Done").
**Issue Header**: `## Solo Assignment (SST3 Automated)`
**Branch**: `solo/issue-{number}-{description}` (commit per file, no PR)
**Merge**: Direct merge to main after Ralph Review passes (BEFORE user review - protects work)

### Execution Guardrails (Built-in)

Pre-start read (CLAUDE.md + STANDARDS.md + Issue) → phase checkpoints (post and continue; handover per **Handover at** above) → post-compact re-read → verification loop until clean → user-review-checklist.md.

### Branch Safety (CRITICAL — DO NOT VIOLATE)

- **NEVER switch branches** (`git checkout main`, `git checkout -b`, `git switch`), since a switch moves the HEAD your work sits on.
- **Always commit and push to the CURRENT active branch** — it will get merged later.
- If you need something on main, **ask the user** — do NOT switch yourself.
- The only exception is creating a NEW solo branch at the START of work.

### Command Interface

- `/start` — list repos, prompt selection, load CLAUDE.md, WAIT for task.
- `/SST3-solo` — load STANDARDS.md + repo CLAUDE.md, prompt for task, execute with guardrails.

Handover template: `templates/chat-handover.md` (post checkpoint to Issue FIRST).

## External Research References

**Location**: `docs/research/` in project root
**Check BEFORE external research**: Existing research references
**Capture AFTER research**: If 3+ external resources found, create/update research reference
See: `reference/research-reference-guide.md` for complete guide

## Quality Standards

**See STANDARDS.md** — Never Assume (read source before concluding), Fix Everything (no scope/language excuses, no priority deferrals), Critical Thinking (challenge with evidence). Only valid skip reasons: a confirmed false positive (document why), or a RARE EDGE CASE recorded per the Ralph rule below.

**Voice Content Protection** (optional, opt in per project): when editing voice-sensitive prose (CV, LinkedIn, cover letters, blogs, marketing copy), wrap new prose in voice-guard markers your team uses so pre-commit and CI can scan only tagged regions. Canonical rules in `standards/STANDARDS.md` "Voice Content Protection" + AP #15. The reference implementation (a `voice_rules.py` banned-word list + a marker-driven scanner) is operator-specific and not shipped in this public mirror — adapt the pattern to your own voice and wire it into your pre-commit/CI.

## Ralph Review Loop (required)

**Subagents are PLANNING ONLY** - they review, they do NOT write code. The one exception: the Ralph escalation fix agent. Roles: `workflow/WORKFLOW.md` (top).

**Flow**: Implement → Verification Loop → preflight script → Sonnet → Opus → Verification Loop → **Merge to main** → User Review

| Step | Model | Purpose | Invocation |
|------|-------|---------|------------|
| Preflight | script | Mechanical checks: reviewed tree and SHA, net-new doc-lint / doc-link findings, `#<issue>` on every commit, no temp file or debug statement | `bash scripts/ralph-preflight.sh <worktree> <sha> <issue>` — exit 0 before Sonnet is dispatched |
| Sonnet | `sonnet` (required) | Surface and logic checks | `Agent(model=sonnet, run_in_background=false, prompt="Review per SST3/ralph/sonnet-review.md...")` |
| Opus | `opus` (required) | Deep analysis | `Agent(model=opus, run_in_background=false, prompt="Review per SST3/ralph/opus-review.md...")` |

**On FAIL any tier**: follow `standards/stage-4/ralph-review.md` (what fails a tier, the fix cycles, the one fix agent, STOP, GAPs and RARE EDGE CASEs). Signal the counter: `--restart` at each fix cycle, `--escalate` when the fix agent is dispatched; unsignalled, the count stays 0.
**On PASS of both tiers**: Verification Loop (Gate 1), then merge to main (protects work), then user review

**Checklists**: `ralph/`

## Quick Reference

### 5-Stage Workflow (ORDER-DEPENDENT — no skipping, no reordering)
```
Stage 1: Research — subagent swarm → main agent writes /tmp (findings + gaps + plan)
Stage 2: Issue Creation — main agent from /tmp, illustrations, compact breaks, quality mantras verbatim
Stage 3: Triple-Check — subagents verify scope vs audit = 100%, chat history, dead code
Stage 4: Implementation — main agent implements, Verification Loop, Ralph Review, merge, user-review-checklist
Stage 5: Post-Implementation Review — subagent swarm: wiring, goal alignment, quality scan, regression tests
```

### Solo Execution Checklist (Stage 4)
```
## Working on Issue #X
Read CLAUDE.md, STANDARDS.md, Issue
Create branch: git checkout -b solo/issue-{X}-{description}
Execute phase 1, commit per file, push, post checkpoint
Execute phase 2, commit per file, push, post checkpoint
...
Run verification loop until clean (overengineering, reuse, duplication, fallbacks, wiring, regression, quality, pages pictured and read)
Run Ralph Review (preflight script → Sonnet → Opus), then the verification loop again
Merge to main (BEFORE user review - protects work, check for conflicts first)
Post user-review-checklist.md (from TEMPLATE, ALL sections mandatory)
User reviews and approves
Cleanup branch, close Issue
```

### Emergency Procedures
- **Context overflow**: Create handover immediately
- **Stuck**: Re-read Issue, identify blocker, post to Issue
- **User compact**: Re-read CLAUDE.md, STANDARDS.md, Issue last comment

### MCP Configuration (Global)
- **Location**: `~/.claude.json` (user scope)
- **Verify**: Run `claude mcp list` or `/mcp` inside Claude Code
- **Servers**: refer to your team's MCP stack (example: `github`, `github-checkbox`)
- **Tool Selection**: See `reference/tool-selection-guide.md`

### MCP Tools
- **Checkboxes**: `mcp__github-checkbox__update_issue_checkbox(issue_number, checkbox_text, evidence)`
- **GitHub Issues**: issue_write, add_issue_comment, search_issues, get_file_contents, create_pull_request

---
<!-- ============================================================== -->
<!-- ⚠️ DO NOT MODIFY OR DELETE ANYTHING ABOVE THIS LINE ⚠️ -->
<!-- ============================================================== -->
<!-- All content ABOVE is SST3 standard managed by dotfiles issues -->
<!-- Modifications require dotfiles repository SST3 issue approval -->
<!-- Project-specific configuration begins BELOW this boundary -->
<!-- ============================================================== -->




# Project-Specific Configuration

## Project Overview

[Brief description of the project]

## Technology Stack

- Language: [e.g., Python 3.11, TypeScript 5.x]
- Framework: [e.g., FastAPI, React, None]
- Dependencies: [key dependencies]

## Repository Structure
```
project-name/
├── src/              # Source code
├── tests/            # Test files
├── docs/             # Documentation
└── CLAUDE.md         # This file
```

## Development Setup
```bash
# Clone and setup
git clone https://github.com/username/project
cd project

# Install dependencies
[package manager commands]

# Run tests
[test commands]
```

## Project Standards

### Code Quality
- Linter: [e.g., ruff, eslint]
- Formatter: [e.g., black, prettier]
- Type checking: [e.g., mypy, TypeScript]

### Testing
```bash
# Run all tests
[test commands]

# Run specific tests
[test commands]
```

### Git Workflow
- Branch naming: `solo/issue-[number]-description`
- Commit format: `type: description (#issue)`

## Common Commands
```bash
# Development
[common commands]

# Testing
[test commands]

# Deployment
[deploy commands]
```

## Project-Specific Notes

[Any important notes specific to this project]

## Documentation Links
- Project README: `README.md`
- API Docs: [link or path]
- Architecture: [link or path]

---

*Template Version: SST3.0.0*
*Last Updated: [DATE]*
