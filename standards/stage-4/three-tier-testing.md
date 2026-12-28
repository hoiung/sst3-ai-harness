<!-- stages: 4 -->
# Three-Tier Testing Framework — Stage-4 Canonical

Rules: STANDARDS.md "Three-Tier Testing Framework" (BUILD vs USE, Run procedure, tier-evidence line) and "Which tests get built, and which get run". Project test suite ("no regressions") = the checked-in Unit + Workflow + E2E tests that cover what the change touches, not every test in the repo.

<!-- stages: 4 -->
## Tiers

| Tier | Scope | Runs (all 3 every change — dotfiles#528; each tier runs the tests that cover the touched files) |
|------|-------|----------------|
| Unit     | Single function / class / module | Every change. |
| Workflow | Cross-module CLI invocation / state propagation | Every change — AP #18 real-CLI sample when a scope trigger in `ap18-workflow-tier.md` applies; else its workflow/integration coverage. |
| E2E      | Real-system end-to-end against real DB / real services | Every change, sized to scope — full real-system when the change affects entire system / persistence / live-trade safety; else a small backtest or an actual execution change + cleanup. A change a person sees rendered includes its page pictures, each read (STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3). |

<!-- stages: 4 -->
## BUILD vs USE

- **BUILD** and **USE**: STANDARDS.md "Three-Tier Testing Framework" "BUILD vs USE"; the evidence is its required tier-evidence line. Stage-4 additions:
  - **No pre-commit gate verifies test presence** — the BUILD-existence enumeration at the Verification Loop (WORKFLOW.md three-tier gate) plus the Ralph `sonnet-review.md` per-tier sections are the gate.
  - E2E tests that execute real SQL seed SYNTHETIC rows and never read prod data or gate a prod-read behind `requires_postgres`.
  - Name tests by file or node id: `pytest -k <word>` matches file names too, and an empty `$(grep -l …)` runs the whole suite.
- **PROVE (opt-in — `ralph-review.md` "Proof of a fix")**: an opted-in gate carries its mutation result in the tier-evidence line, within whichever tier holds that gate (spec: `mutation-verification.md`). Append `M=<reddened+control-green|unproven|n/a:not-opted-in>` to the tier-evidence line.

<!-- stages: 4 -->
## AP #18 sample-invocation = the Workflow Tier USE clause

The Workflow-Tier USE clause is AP #18; its rule and how to apply: `ap18-workflow-tier.md` (same Stage-4 load).

<!-- stages: 4 -->
## Cross-references

- `../../workflow/WORKFLOW.md` "Verification Loop" canonical tier checkboxes.
- `../../standards/STANDARDS.md` "Three-Tier Testing Framework" subsection.
- `../../standards/ANTI-PATTERNS.md` AP #18 — sample-invocation = Workflow Tier USE clause.
- Per-shape recipes: see the "Tier coverage (Unit / Workflow / E2E)" column of the per-shape recipe table in `../../reference/ap18-workflow-tier-reference.md`.
