# SST3 Solo Workflow

> Wrapper-lane replaced the deprecated daemon-MCP in #445 (history: `git log --grep="#445"`).

**Subagents**: research, read, audit, plan, verify. They do not write code, create issues, or implement (one exception: the Ralph escalation fix agent, `ralph-fixer`, per `../standards/stage-4/ralph-review.md`). **Main agent**: collates findings, writes /tmp, creates issues, implements, commits, merges.

<!-- stages: always -->
## The 5-Stage Sequential Workflow

**ORDER-DEPENDENT** (each stage works from the previous stage's output). No skipping, no reordering.

<!-- stages: 1 -->
### Stage 1 — Research (Subagent Swarm → /tmp)

- [ ] Check `docs/research/` for existing research on this domain first
- [ ] **Self-test at Stage 1 top**: `stage-1/research-swarm-procedure.md` 1a (judge on a clean tree: unstaged-edit drift with `wrapper drift` 0 is no regression).
- [ ] **Doc-lane is diff-triggered, NOT graph-gated** (#484 W6.1 — resolves the `graph_applicable` overload). `graph_applicable` gates ONLY the CODE SEED (`sst3-code-callers`/`callees`/`search`/`impact`). The DOC lane (`sst3-doc-lint`/`sst3-doc-links`/`sst3-doc-frontmatter`/`sst3-doc-toc`/`sst3-doc-yaml`) runs **whenever the diff touches `*.md` / frontmatter / docs, regardless of `graph_applicable`**. A semantic / voice / cross-document Issue (`graph_applicable=false`) still runs the doc-lane on its `*.md` diff (this is why a governance-only Issue is NOT exempt from doc linting). Skip-clean only when the diff touches no `*.md` / frontmatter / doc file.
- [ ] **Pre-swarm graph SEED**: `stage-1/research-swarm-procedure.md` 1b.
- [ ] **Wrapper-lane class-coverage matrix (AC 2.6)**: write a 3-column table (language, query-type, wrapper-status: functional/empty) to the /tmp scope file so all Stage-2 subagents see which combinations need raw counter-queries instead of dispatch-vs-raw delta gates.
- [ ] Author + run the research swarm via the Workflow tool (DEFAULT), each subtask a focused area (5 files max per subtask). Subagents remain required for the 12 subagent-only moments.
- [ ] **Workflow tool — DEFAULT swarm dispatch (#514)**: STANDARDS.md "Default Dispatch Mechanism — the Workflow tool (#514)". AP #14 still governs — the main agent verifies every finding against source, and the Layer-2 adversarial angle stays raw-tools-only. Read-only audit swarms (Stages 1/3/5) require no per-agent worktree isolation; the Stage-4 main-agent EnterWorktree is separate and unaffected.
- [ ] **Prior-art check (AC 1.12)**: `stage-1/research-swarm-procedure.md` step 2.
- [ ] **Layer-2 adversarial gap-finder**: `stage-1/research-swarm-procedure.md` step 2a. Canonical rule: STANDARDS.md "Stage 1 Layer-2 Adversarial Gap-Finder Discipline"; cross-reference: ANTI-PATTERNS.md AP #14d.
- [ ] **Topology-trigger angles (AC 3.9 — CONDITIONAL)**: (A) if the issue touches a shared helper / middleware called from multiple call paths, dispatch an infrastructure-asymmetry angle — list every governance/observability/breaker/rate-limit/retry mechanism attached to call path A, confirm the same is attached to call path B, and list ASYMMETRIES; (B) if the issue touches a runtime-pipeline-architecture surface (install unit shape, service wiring, propagation), dispatch a downstream-consumer-staleness angle — walk CLAUDE.md/README/runbook references to the changing surface; (C) if the issue edits SST3 governance canon itself (Leader.md, templates and stage-N files included), dispatch a dedicated architecture/wiring angle: `<!-- stages: N -->` loader tags, cross-doc delegation refs, resulting gate set, mirror/propagation lanes.
- [ ] **Subagent prompt preamble — destructive-op safety (AC 2.9)**: include in every swarm subtask prompt: "If you need a scratch directory, use `mktemp -d` and leave cleanup to the harness. To remove a specific file, use `rm <filename>` by exact path. Never use `rm -rf` — the destructive-op guard will abort the agent before StructuredOutput is emitted." (Applies identically to the Stage 3 and Stage 5 swarm-dispatch instructions.) <!-- c4:T59 --> Swarm scratch goes only under /tmp/sst3-<topic>/ (named in the prompt), so the Stage-5 drain gate and the operator can find and clear it; a leg never writes scratch into the repo or the operator's folders.
- [ ] Research phase must use <30% of context budget
- [ ] Collate per `stage-1/research-swarm-procedure.md` step 5 and its DO line (`graph_applicable`). `findings_compact` option (AC 1.6): `["<file>:<line>: <category>: <quote>", ...]` for Layer-1 angles that need token-economy without losing evidence provenance.
- [ ] **Research-file canonical section schema (AC 1.3)**: the /tmp research file carries §0 frontmatter (`pre_swarm_graph_seed: <skipped|ran>`, `graph_applicable`, `invoked_skill`); §0.5 Pre-Stage-2 empirical decisions (open scope-gaps requiring runtime validation, marked DO NOT DECIDE IN STAGE 2 WITHOUT EMPIRICAL VALIDATION); §1-N findings (each backed by file:line / command / URL); §N+1 **Stage-4 validation matrix** (file + simulated state + spot-check method); §N+2 Known Design Decisions appendix (previously-documented limitations so Layer-1/2 agents skip rediscovery).
- [ ] **Scope-snippet completeness (AC 1.4)**: Leader.md Guardrails "Scope snippet" checklist.
- [ ] **Unblocker-as-Phase-0 + waive cross-read (AC 1.5)**: when the issue combines an unblocker bug-fix with forward-looking work, flag the bug-fix as Phase 0 at the TOP of the idea-repo section. When a scope snippet cites a README waive-statement, cross-read the operative CLAUDE.md rule in the same pass. Record the production build command source-of-truth explicitly in the research file for deploy-shape repos.
- [ ] **Bootstrap / public-surface angle (AC 1.13)**: for bootstrap/UX-friction topics, pair the structural audit with an operator-walkthrough re-trace angle to surface friction items that do not appear in code-grep. For public-facing content topics, include a live-surface angle (rendered pages, public profiles, deployed endpoints) alongside local-file analysis.
- [ ] **Collation completeness (AC 3.15 — CONDITIONAL, only when a raw-scan JSON was produced, e.g. `/tmp/<repo>-findings-flat.json`)**: after writing the themed research file, run `diff <(jq -r '.[].id' /tmp/<repo>-findings-flat.json | sort) <(grep -oE '[A-Z]+[0-9][0-9A-Za-z-]*' <research-file> | sort -u)`; any raw ID absent from the research file is a collation drop — re-home it before Stage 2. Skip-clean if no raw-scan JSON was produced (manual-only research).
- [ ] Output /tmp file for user review before proceeding to Stage 2
- [ ] Per-stage feedback per STANDARDS.md §Per-Stage Feedback Capture — write the Stage 1 block before declaring complete

<!-- stages: 1,2 -->
### Stage 2 — Issue Creation (Main Agent from /tmp Research)

- [ ] Use `../templates/issue-template.md` — do not create issues from scratch
- [ ] Add ALL before/after illustrations: `stage-2/issue-draft-procedure.md` step 3 <!-- c4:T43 --> — a visual or computed-definition deliverable is rendered from live data for the operator before Stage 2 closes
- [ ] Add phase checkpoints between phases in Acceptance Criteria
- [ ] Check context memory — on long work, when remaining nears ~50%, write the handover and stop with `Needs you: /compact` (STANDARDS.md "Keep Going Until Done")
- [ ] Author + run the draft-check swarm via the Workflow tool (DEFAULT) — full-coverage scope-check vs audit, one subtask per coverage angle; Agent/Task is the documented fallback only for a trivial single-angle check
- [ ] **Layer-2 correction-tag preservation (AC 2.5)**: keep Layer-2-introduced correction tags (e.g. `**Bootstrap ordering** (Layer-2 Angle A):`) in the final GitHub issue body for Stage-5 provenance.
- [ ] **Multi-phase gating matrix (AC 2.8)**: `stage-2/issue-draft-procedure.md` step 7.5.
- [ ] Quality mantras listed VERBATIM in issue scope — not summarized: copy the 9 items of STANDARDS.md "Quality Mantras (Doctrinal — 9 items)"
- [ ] Per-stage feedback per STANDARDS.md §Per-Stage Feedback Capture — write the Stage 2 block before declaring complete

<!-- stages: 2,3 -->
### Stage 3 — Triple-Check (Subagents Verify Scope)

- [ ] **Dispatch Layer-1 subagents; wait for all /tmp output files; THEN dispatch Layer-2 subagents with Layer-1 outputs as input context (AC 3.12)** — Layer-2 must NOT be dispatched concurrently with Layer-1 (Layer-2 verifies false-positive claims against actual Layer-1 verdicts, not hypotheticals). Authored + run via the Workflow tool (DEFAULT; sized to the work per STANDARDS.md "Subagent Orchestration Discipline"); Agent/Task is the documented fallback only for a trivial single-angle check. AP #14 governs — the main agent verifies every finding against source.
- [ ] Run the sanity-check angles: `stage-3/sanity-check-procedure.md` step 2 (scope vs audit = 100%, no overengineering, dead/legacy code, filesystem state, all scope in the issue BODY)
- [ ] **Chat Reconciliation (Verifier-Led) — MAIN-AGENT-OWNED, non-delegable**: `stage-3/sanity-check-procedure.md` step 2a (doctrine: STANDARDS.md "Chat Reconciliation (Verifier-Led)").
- [ ] **Verify-command execution (AC 3.1)**: `stage-3/sanity-check-procedure.md` step 2. <!-- c4:T31 --> This includes appended template boilerplate: the copied Solo Assignment tail's branch/path/command literals are resolved against the target repo.
- [ ] **Raw-tool subagent self-checks (AC 3.10)**: the raw-tool L1 subagent prompt includes — (1) filter comment-only lines (`grep -vE '^\s*#|^\s*"""'`) before reporting a live reference as a blocker; (2) read the production AC text from the draft, not a `/tmp/*_proto.py` throwaway, when evaluating spec compliance; (3) classify whether the queried symbol is an identifier ast-grep matches natively (flag) or a non-identifier string (bash array name, comment, docstring — expected, do not flag) before reporting a wrapper-vs-raw delta.
- [ ] **(S3-WR) Writer-reader contract angle (CONDITIONAL)** — when scope introduces a SSOT key/field (Redis key, API shape, DB column): dispatch one subagent angle that, for each key, locates the writer (command + payload fields) and every reader (command + accessed fields); flags any SET/HSET vs GET/HGETALL mismatch or payload-field mismatch as a Stage 3 FAIL. Skip-clean if no SSOT key/field introduced.
- [ ] **(S3-MATH) Numeric-claim verification angle (CONDITIONAL)** — when scope cites numeric bounds (contrast ratios, thresholds, band bounds, tolerances): dispatch one subagent angle that re-derives the cited figure across the full stated range (not just the midpoint); flags any value in the range violating the cited spec as a Stage 3 FAIL. Skip-clean if no numeric spec claims in scope.
- [ ] **Post-fix mini-audit (AC 3.8)**: after applying all audit-driven fixes, dispatch one consolidated post-fix subagent: "Stage 3 found N gaps and applied N fixes [enumerate]. Walk the corrected draft and confirm each fix addresses its gap. RESULT block: each gap PASS|FAIL with file:line evidence." Do not create the Issue until all N are PASS. <!-- c4:T22 --> At Stage 2, a ≥10-item correction batch gets this mini-audit before the wide swarm sees the corrected draft, and the mini-audit re-runs after every correction round.
- [ ] <a id="quality-mantras"></a> **Stage-3 Quality Mantras Checkbox (5-item operational subset of [STANDARDS.md Quality Mantras (Doctrinal)](../standards/STANDARDS.md#quality-mantras))** <!-- subset of STANDARDS.md Quality Mantras (Doctrinal) -->: confirm the Stage-3 audit applied no-inefficiencies / reliable+robust / dedupe / no-bottlenecks-and-leaks / follows-STANDARDS.md. The doctrinal 9-item list is canonical at STANDARDS.md; this subset is the operational checkbox shape Stage 3 runs.
- [ ] Per-stage feedback per STANDARDS.md §Per-Stage Feedback Capture — write the Stage 3 block before declaring complete

<!-- stages: 4 -->
### Stage 4 — Implementation + Merge + User Review

- [ ] **Cross-repo scope-transfer sweep (AC 5.13)**: when transferring Issue scope to a DIFFERENT repo than where it was drafted, dispatch a single Plan-mode sweep surfacing all cross-repo deltas (paths, repo shape, ACs, branch names, feedback-file naming) BEFORE Stage 4 starts — a scope authored against repo A's layout silently mis-targets repo B. Skip-clean if the implementation repo == the drafting repo.
- [ ] Implement all phases from issue Acceptance Criteria
- [ ] Commit after EACH file change — see "Branch & Commit Discipline" below
- [ ] **Consumer-onboarding procedure (AC 4.9)**: before adding a new consumer to any shared table/list (`KNOWN_REPOS`, `CONSUMERS`, `drift-manifest.json`), enumerate the full current membership and diff it against the most-recently-added consumer's registration footprint to catch incomplete prior registrations. <!-- c4:T13 --> Likewise for the Nth member of any set: a presence-matrix check of member N-1 across every surface it was registered in. A new consumer also gets the GitHub tag ruleset `SST3 protected local-only tag patterns`, the only thing that stops a local checkpoint tag (`backup/**`, `tmp/**`, `wip/**`, `pre-rebase-*`, `pre-leader-merge-*`, `pre-tool-adoption*`, `v*-pre-tool-adoption`) being pushed: copy it from an existing consumer (`gh api repos/<owner>/<repo>/rulesets/<id>`, then `gh api -X POST repos/<owner>/<new-repo>/rulesets --input <file>` with its `name`, `target`, `enforcement`, `conditions`, `rules` and `bypass_actors`).
- [ ] Run Verification Loop (repeat until clean — see below)
- [ ] Run Ralph Review: `ralph-preflight.sh` until it exits 0, then Sonnet, then Opus — fix cycles, escalation and the kinds of finding: `../standards/stage-4/ralph-review.md`
- [ ] Merge BEFORE user review (protects work): `stage-4/gate-2-merge.md` (recursion-safe remote fast-forward)
  - **Mirror Propagation Routing (AC 4.10)**: consumer writes (propagate-mirrors/-block/-template) run ONLY after the confirmed Gate-2 fast-forward, from a clean `.claude/worktrees/` worktree at origin/master, NEVER the main clone (the shared runtime canon); any other tree defers or refuses them. On a solo branch `--apply` writes only that tree, committed with the change (#577 K8).
- [ ] POST `user-review-checklist.md` from TEMPLATE — not made up, ALL sections mandatory, NONE optional
- [ ] Work through checklist WITH user
- [ ] Fix any gaps found (STANDARDS.md "Fix Everything — No Scope/Language Excuses")
- [ ] User approves
- [ ] Per-stage feedback per STANDARDS.md §Per-Stage Feedback Capture — write the Stage 4 block (per-Ralph-tier sub-bullets in `worked` + `ralph_restarts` in `friction`) before declaring complete

<!-- stages: 1,5 -->
### Stage 5 — Post-Implementation Review (Subagent Swarm)

- [ ] Review against issue body scope, goal alignment, and design doc: run `stage-5/post-implementation-review-procedure.md` (steps 0-8b)
- [ ] **Pre-flight CI check (AC 5.2)**: run `gh run list --repo <owner>/<repo> --limit 5 --json conclusion` and surface any FAILURE before dispatching the swarm — a red pipeline invalidates "the change is green" and must be triaged first (probe-before-assert, AP #29).
- [ ] **Worktree cleanup hard gate (AC 5.8)**: `git worktree list` shows no `solo/issue-<N>-*` or `worktree-solo+issue-<N>-*` entry AND `git branch --list` shows no such branch before Stage 5 proceeds. A lingering worktree/branch means Gate-2 cleanup did not complete — finish it first.
- [ ] **Workflow tool — DEFAULT swarm dispatch (#514)**: STANDARDS.md "Default Dispatch Mechanism — the Workflow tool (#514)". AP #14 still governs (main agent verifies every finding; the Layer-2 raw-tools-only angle stays raw-tools-only). Read-only audit swarms (Stages 1/3/5) require no per-agent worktree isolation; the Stage-4 main-agent EnterWorktree is separate and unaffected.
- [ ] **Audit Research Preservation**: if the issue research phase produced 3+ external sources, verify all have been captured in `docs/research/` per `research-reference-guide.md` schema (YAML frontmatter, canonical filename `YYYY-MM-DD-topic-description-issue-NNN.md`, quality score ≥8/10). Checklist template: `../reference/research-reference-guide.md`.
- [ ] **Consumer-mirror cross-canonical drift angle (AC 5.6)**: for multi-canonical rollup Issues, include an angle that, for every cross-reference inserted by this rollup, grep-verifies the target canonical actually contains the referenced rule (e.g. a "see ANTI-PATTERNS.md AP #29" pointer is dead unless AP #29 exists). Pointer→target resolution across STANDARDS/ANTI-PATTERNS/WORKFLOW/Leader + consumer mirrors must be 100%.
- [ ] **Verdict-conflict — L2-vs-AC triangulation (AC 5.11)**: when Layer-2 surfaces a high-conviction single_highest_impact_fix that contradicts an explicit AC text in the Issue body, dispatch one verification subagent to read the AC + spec text + Layer-2 finding side-by-side and return a 3-way reconciliation (AC says X / Layer-2 claims Y / source shows Z) before applying the fix. <!-- c4:T17 --> When layers disagree whether a defect is live, or an AC names where a check must be green, the smallest real execution at that target decides, output pasted, never source reasoning or a proxy tool.
- [ ] **Graph-backed diff audit** (when graph available per STANDARDS.md "Structural Code Queries"): the `sst3-code-review.sh` angle of `stage-5/post-implementation-review-procedure.md` step 1.
- [ ] Quality angles (STANDARDS.md "Quality Mantras (Doctrinal — 9 items)"): `stage-5/post-implementation-review-procedure.md` step 1
- [ ] Run regression tests — if not run yet, run them now; for a change a person sees rendered, picture the merged or live pages again at each declared viewport and read every picture (STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3; `claude/hooks/sst3-page-review.sh`)
- [ ] **Task-close drain gate**: `bash $SST3/leader-stage5-drain-check.sh <issue-number> [--repo <repo>]` exit 0 mandatory before sign-off (STANDARDS.md "Task-Close Drain Gate (Canonical)").
- [ ] Per-stage feedback per STANDARDS.md §Per-Stage Feedback Capture — write the Stage 5 block before declaring complete

<!-- stages: 5 -->
<!-- stages: 4 -->
## Verification Loop

- [ ] **Scope completeness gate**: Enumerate every Acceptance Criteria checkbox from issue body. For EACH one: state file:line that implements it. Any checkbox without file:line = NOT DONE. Do NOT proceed until all checkboxes have evidence.
- [ ] **Checkbox-MCP coverage gate (AP #20)**: **(0) Auto-tick precondition**: inspect `SST3-metrics/.tier-a-auto-tick/<issue#>-<phase>.json` and the Issue body's `PoW [<ac_id>]: ... (auto-ticked via tier-a-auto-tick.yml)` lines; if every Tier-A box of the just-completed phase is `[x]` with auto-tick evidence, say so in the checkpoint comment and skip to step (4); otherwise run manual steps (1)-(3) (the AP #20 fallback). **(1)** if `mcp__github-checkbox__get_issue_checkboxes` is deferred, load its schema via `ToolSearch(select:mcp__github-checkbox__get_issue_checkboxes,mcp__github-checkbox__update_issue_checkbox)` per STANDARDS.md "MCP Tool Schema Loading" — bootstrap step, mandatory before the gate runs. **(2)** run `get_issue_checkboxes` and list every Tier-A box still `[ ]` that corresponds to completed work. **(3)** for each such box, invoke `update_issue_checkbox(issue_number, exact_checkbox_text, evidence)` with canonical evidence (file:line / commit hash / command+output / subagent RESULT comment-id per `../reference/tool-selection-guide.md` Example 2). **(4)** re-run `get_issue_checkboxes` and confirm every Tier-A box is `[x]`. If this gate fails, use `update_issue_checkbox` to close every remaining box with evidence within this Gate 1 run (in-issue retroactivity, not historical — historical drift is handled separately) before declaring Gate 1 clean.
- [ ] All checkboxes verified with evidence
- [ ] Overengineering check: simpler solution exists?
- [ ] Architecture reuse check: duplicated instead of reused?
- [ ] Code duplication check: needs deduplication?
- [ ] Fallback policy check: silent failures?
- [ ] **Wiring check — 4 parts** (structural layer: `bash $SST3/sst3-code-callers.sh <function> <lang>` + `bash $SST3/sst3-code-impact.sh <base-branch>` when graph available per STANDARDS.md "Structural Code Queries"; semantic layer: subagent verifies each caller handles the new contract correctly. Document both layers in the RESULT block. If graph unavailable / stale / unsupported-language, fall back to grep + subagent and document why.):
  1. Every new function/method is called from at least one caller (`query callers_of(<name>)` first; grep fallback for unsupported languages)
  2. Every config key added to YAML is read by code (grep for key name in source — zero results = dead config). YAML is unsupported by graph, so grep is the primary tool here.
  3. Every SQL query's column names exist in the target table (verify with `\d tablename` or migration file)
  4. Every None-producing code path: confirm callee's type annotation accepts `Optional` / has null guard
- [ ] **Legacy-vs-new-path bookkeeping diff (AC 5.1)**: when a change adds a new code path alongside an existing one (new channel, new param mode, migration shim), diff the bookkeeping the OLD path does (counters incremented, state cleared, logs emitted, caches invalidated) against the NEW path — every side-effect the old path performed must be performed (or deliberately dropped with a noted reason) by the new path. Silent bookkeeping drift between sibling paths is the failure mode. <!-- c4:T69 --> A change that lets a new actor write a row (a takeover, a merge, a claim) lists, in its own commit, every mark or cached decision about that row taken before the change can run, and re-checks each at its next write.
- [ ] **Negative-path invocation (AC 5.1)**: exercise the failure/empty/reject branch, not just the happy path — feed the malformed / empty / out-of-range / unauthorised input and confirm the code takes the intended negative branch (raises, returns the error shape, skips-clean). A gate only proven on the happy path is unproven. <!-- c4:T21 --> A gate-BLOCKS claim is proven only by a proof that attempts the real protected action (push, write, publish) and shows the refusal.
- [ ] **Invariant coverage parity (AC 5.1)**: for every named invariant the Issue claims to enforce, confirm a test or assertion actually covers it (count invariants stated vs invariants asserted; any stated-but-unasserted invariant = gap).
- [ ] **Post-merge doc/mirror sweep (AC 5.1)**: after the change, re-grep the doc tree + mirror manifest for references to what changed (renamed symbol, moved file, changed value) and confirm every reference resolves post-change. A cleanup commit that fixes a GAP needs the tests that cover it and no re-review; a production-fault fix or an operator-requested change after a PASS gets one fix check (test suite plus one Sonnet pass on its diff; `stage-4/ralph-review.md` "Fix cycle" and "Stage 5, rework, in-flight Issues") — a fix is itself a change that can introduce a regression.
- [ ] **Writer→reader frontend trace (conditional, AC 5.14)**: for any Issue that changes a JSON field type, dict structure, enum value set, or HSET key — dispatch a dedicated writer→reader frontend trace: `grep -rn <field_name>` across all frontend/consumer source directories; verify every consumer handles the new shape AND remains backward-compatible during the deploy window. Skip-clean if no backend response shape changed. Also fires on any change a person sees rendered, an AC delivering operator-facing text/UI content with no backend shape change included: the Workflow/E2E tier asserts the RENDERED FRONTEND by a picture of each touched page at each declared viewport, each read (STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3, enforced by `claude/hooks/sst3-page-review.sh`), not backend emission (dotfiles#583).
- [ ] **External-store write lifetime audit (conditional)**: every new write to an external key/value store either carries an explicit TTL/expiry matching the service's documented lifetime contract, OR documents inline why a lifetime-less write is correct (self-cleaning command key, bounded queue, intentional-persistent counter). Skip-clean if the diff adds no external-store write.
  (Store shapes in scope: a cache-client `SET`/`SETEX`/`HSET` — e.g. Redis — a message/queue-broker write, or any keyed write to a store whose entries are not reclaimed by the owning process. Orphan-key leaks are the failure mode: Issue #1470 shipped two such writes and both surfaced only at Stage-5 adversarial audit.)
- [ ] **Marker-substring enumeration (AP #24, #477 Phase 4 AC 4.4)**: if the change introduces, modifies, or removes a marker substring (error-message partition, counter name, diagnostic flag, feature-gate literal, status-enum value, log-line prefix, partition key), run `grep -rn -F '<exact_marker_substring>' src/ tests/ scripts/ --include='*.py'` (or per-language equivalent) and confirm the count matches the Stage 1 baseline recorded in the Issue body as "Known Emit Sites: (N)". Mismatch = FAIL — either implementation added emission sites that should have been in scope (expand scope) or removed sites that shouldn't have changed (revert removal). Skip-clean if no marker substring change in this Issue. Canonical rule: `ANTI-PATTERNS.md` AP #24 (Marker-Substring Changes Without Full Emit-Site Enumeration); cross-reference: `STANDARDS.md` "Marker-Substring Discipline".
- [ ] **(VL-0) Shape-Change Caller Sweep (AC 4.3)**: before any commit renaming a symbol / restructuring a data shape / modifying default behaviour, `grep -rn <old_name> . --include="*.py" --include="*.ts" --include="*.md" --include="*.sh" --include="*.yml" --include="*.yaml" --include="*.json"` returns zero hits (all updated). Applies to: function renames, Redis key schema changes, CLI flag renames, response-shape restructures. **Concept-level wrapper-consumer pass:** for a wrapper OUTPUT-CONTRACT change, also grep `scripts/` and `../scripts/` for the ROLE the changed output plays, not just its name, before declaring "no consumer affected". <!-- c4:T61 --> A behaviour change to a validator, parser or gate also sweeps every doc surface describing it in the same commit. A change that withdraws a promise greps every sentence of every legal page and email for it, not only the table it edited.
- [ ] **(VL-1) Phase-deferral scan (AC 4.6)**: `grep -rE "Phase [0-9]+ (will|to|owns) " src/` must return zero hits before Gate 1.
- [ ] **(VL-2) Multi-channel state audit (AC 4.6)**: for any refactor adding a success channel to a state field, enumerate all channels and assert a CLEAR/reset site exists on each channel.
- [ ] **(VL-3) Helper coverage cross-check (AC 4.6)**: for any AC delegating work to a script, run `grep -n <enumerated_targets> <script>` and confirm each target is reached by the script.
- [ ] **(VL-4) Full-diff scope (AC 4.6)**: run pattern checks against `git diff <merge-base> HEAD --name-only` output, not an in-memory file list. **Doc-lane:** `sst3-doc-lint` every changed `*.md` in that name-list (edited AND new); diff its FINDING-COUNT against an origin/main baseline run of the same files.
- [ ] Config/infra shapes require an actual `workflow_dispatch` or PR-trigger CI run, not only a construction proof. <!-- c4:T25 --> Gate 1 runs locally, when CI is dark (minutes exhausted, workflows disabled, branch not triggered), each checked-in suite family that covers what the change touches (STANDARDS.md "Which tests get built, and which get run") and records each one's count; the CI run is recorded as owed, never claimed.
- [ ] **Three-Tier test gate (canonical — Leader.md + SST3-solo.md defer here; #484 T4.1)**. the operator's rule (verbatim Source block, STANDARDS.md "Three-Tier Testing Framework"): the three tiers compose, none substitutes — "3 forms as they work together". BUILD and USE, the tier-evidence line and the `M=` rule: STANDARDS.md "Three-Tier Testing Framework". For EACH of Unit / Workflow / E2E record (a) the **file:line of the checked-in test** (exists) AND (b) the **pass/fail of actually RUNNING it** for this change — a tier missing either = FAIL. Record the required tier-evidence line.
  - [ ] **Unit Tier — cog/piston QC** (canonical: STANDARDS.md "Three-Tier Testing Framework" → Unit Tier + "Test-Prod Call Coverage Discipline"). BUILD: every changed/added unit (public callable / response-payload field / config key) has a checked-in test that exercises it — the call-seam gate; an untested unit is a piston nobody QC'd. USE: RUNS this change — record `U=pass` + the test file:line; `structural-inapplicable: <reason>` only for a diff with genuinely no unit surface (e.g. pure-doc / pure-prose governance edit). Run the project test suite here — the tests that cover the touched files, not every test in the repo (STANDARDS.md "Which tests get built, and which get run") — no regressions.
  - [ ] **Workflow Tier — the assembled engine** (canonical: STANDARDS.md "Three-Tier Testing Framework" → Workflow Tier; ANTI-PATTERNS.md AP #18 "Smoke-Tested Pipeline Shipped Without End-to-End Sample Run (Workflow-Tier validation)"). BUILD: a workflow/integration test + the AP #18 real-CLI sample-invocation artefact exist for the component. USE: fires when the change affects how units connect — pipeline / backtest / SL1 / SL2 / orchestration / CLI-wiring / cross-module function-arg propagation / **persistent-state write (JSONB schema mutation, SQL literal drift across SET and READ sites, DB column rename, enum-value drift)** / **any `../scripts/sst3-*.sh` wrapper change**. When it fires: the real-CLI sample invocation and its checks per `stage-4/ap18-workflow-tier.md` "How to apply". Document the sample log path + verification queries + wrapper/raw delta in an Issue comment. USE: RUNS this change — record `W=pass` + the workflow/AP#18 sample artefact file:line. A pure single-unit change still RUNS its workflow/integration coverage (it stays green); `structural-inapplicable: <reason>` only when the change has genuinely no cross-unit / wiring / sample surface (rare; e.g. a pure-doc diff) — NOT the superseded "this is just a unit fix, skip it".
  - [ ] **E2E Tier — the driving test** (canonical: STANDARDS.md "Three-Tier Testing Framework" → E2E Tier; ANTI-PATTERNS.md AP #26 "E2E System Verification"). BUILD: an end-to-end/system test exists for the system path. USE: fires when the change affects how whole components connect end-to-end — multi-component / cross-repo contract / orchestration / persistent-state spanning the pipeline / a contract a real downstream consumer reads. When it fires: exercise against the real system (real DB + real downstream consumer + live invocation); confirm the downstream consumer accepted the real contract and the system produced the intended result end-to-end (real-DB schema / enum / contract drift surfaced if present). A Workflow-Tier sample alone is NOT sufficient for a system-scope change — the three compose, none substitutes. USE: RUNS this change — record `E2E=pass` + the system-test file:line; *sized* to scope (whole-system change → full real-system; unit/workflow-scoped change → a small backtest or an actual execution change + cleanup that drives the changed path end-to-end). `structural-inapplicable: <reason>` only when the change has genuinely no end-to-end surface (rare) — NOT the superseded "single-unit change, skip it".
- [ ] **Quality scan**: No inefficiencies, no bottlenecks, no memory leaks, no dead code, STANDARDS.md compliant
- [ ] **Raw-tool cross-validation gate**: if a check above used `sst3-code-*.sh` output as load-bearing evidence, dispatch ONE Layer-3 subagent to run the raw equivalent (grep / ast-grep / find / git log): wrapper 0 + raw ≥1 = recall miss, FAIL that check until reconciled; wrapper N vs raw M with `|N-M|/max(N,M) > 0.2` = wrapper-lane SUSPECT, file a `solo/wrapper-fix-<bug>` Issue. **Wrapper-self-change variant:** if the diff changes a wrapper's own output contract, scope the raw counter-query like the NEW contract, split any delta into scan-scope artifact vs real defect before filing, and exclude the wrapper's own file from its self-referential file counts.
- [ ] **Mirror-lane verification (AP #9)**: a change touching a canonical file with `SST3/drift-manifest.json` mirror entries (lane B) or CLAUDE.md's SST3 section (lane A) must exercise BOTH lanes. Lane A: `python3 $SST3/propagate-template.py --all --dry-run` exit 0 (every consumer's SST3 section resolves; drift shows only as its stderr `N would update` line, 0 only post-merge). Lane B gates: `python3 $SST3/propagate-mirrors.py --validate <the branch's canonical files>` exit 0 (no self-row drift); pass `git diff --name-only origin/<default>...HEAD` — with no file argument on a committed tree it prints "nothing to check" and exits 0. From a worktree, consumer-row drift is advisory until the post-merge `--apply`, and a canonical file missing from the manifest is a WARNING whose gate is `check-manifest-completeness.sh` (c4:T16). `propagate-mirrors.py --dry-run` is report-only (`do_dry_run` returns `EXIT_OK` even with drift). Either lane failing blocks Gate 1 until reconciled; skip-clean when no mirror-tracked surface is touched.
- [ ] **Test-CI-wiring (AC 3.14)**: for every new test file introduced by this issue, confirm it appears in a CI workflow glob or pre-commit hook pattern — `grep -rn <test-file-path-or-parent-dir> .github/workflows/*.yml .pre-commit-config.yaml`; zero hits = FAIL (wire the test into CI before Gate 1 passes).

<!-- stages: 4 -->
## Per-Stage Feedback Capture

Canonical: STANDARDS.md §Per-Stage Feedback Capture → `stage-4/per-stage-feedback-capture.md`. Each stage above ends with a per-stage feedback bullet.

<!-- stages: 4 -->
## Branch & Commit Discipline

Branch safety: CLAUDE.md "Branch Safety (CRITICAL — DO NOT VIOLATE)" (EnterWorktree `solo/issue-{number}-{description}`; never switch branches).

```bash
# Do not use git add -A or git add . — stage files individually

# After EACH file change (in the worktree, on its solo branch)
git add {file}
git commit -m "type: description (#issue)"
git push origin <solo-branch>

# Merge + cleanup (recursion-safe remote fast-forward): stage-4/gate-2-merge.md
```

<!-- stages: 4 -->
## Context Management

**Context**: 1M window (Opus, Sonnet, Fable, Haiku 5.5), 200K (Haiku 4.5 and older). Handover floor and stops: STANDARDS.md "Keep Going Until Done". Canon size: `load-stage-rules.sh <N> | wc -c`. Research budget <30% Stage 1. At the ~50%-remaining trigger (or any planned compact), run `/handover` to write the structured pre-compact handover to `~/handover/` (survives compaction AND a WSL VM reboot, auto-pruned after 7 days) — re-surfaced post-compact by the SessionStart hook, NOT persisted to auto-memory.

<!-- stages: 4 -->
## Quality Standards

See STANDARDS.md (mandatory read). Key rule labels: Quality First, JBGE, LMCE, Fail Fast, Fix Everything, Investigate Before Coding, Wiring Verification, Never Replace — ADD Alongside.

<!-- stages: 2 -->
## Templates

- **Issue Creation**: `../templates/issue-template.md`
- **Execution Template**: `../templates/subagent-solo-template.md`
- **User Review**: `../templates/user-review-checklist.md`
- **Chat Handover**: `../templates/chat-handover.md`

<!-- stages: 4 -->
## Checkpoint Format

Post to Issue after each phase:

```markdown

<!-- stages: 4 -->
## Phase X Checkpoint

**Completed**:
- [description of phase work]

**Files Modified**:
- `path/to/file.ext` (lines X-Y)

**Next**:
- [upcoming work]

**Context**: ~X% used
```
