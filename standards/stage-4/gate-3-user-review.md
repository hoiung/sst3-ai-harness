<!-- stages: 4 -->
# Gate 3 — User-Review-Checklist Post

Final Stage-4 gate. Runs AFTER Gate 2 merge lands on origin/master. Uses the `../../templates/user-review-checklist.md` template VERBATIM; do NOT invent custom checklist forms.

<!-- stages: 4 -->
## Canonical procedure

1. Read `../../templates/user-review-checklist.md`. Use the TEMPLATE — do NOT invent your own. <!-- c4:T10 --> Before filling it, re-run every AC's own verify on the final merged tree (`origin/<default>` after Gate 2 lands) and paste each result. For a change a person sees rendered, picture every touched page on the merged or live build (STANDARDS.md "Three-Tier Testing Framework" Run procedure step 3), Read each and list the PNG paths with what each showed.
2. Fill ALL 10 sections. None are optional:
   - Scope Verification
   - Context Checkpoint
   - Gap Analysis — No Excuses Gate
   - How It Works
   - Cross-Issue Impact
   - Discoverability Check
   - Fail Fast Audit
   - Modular Architecture Review
   - Post-Implementation Review Gate
   - Closure Gate
3. Post the completed checklist as a comment on the GitHub Issue.
4. Report to operator: what was merged, Issue URL, checklist comment URL.

<!-- stages: 4 -->
## §3 Gap Analysis — No-Excuses Gate (post-Cut-#9 contract)

Every item in §3 "Items Not Fixed" needs one of the four flags in template §3 (`deferred-FP`, `deferred-N/A`, `edge-case`, `deferred-tracking-issue` with its OPEN-state check and owner-scope check; canonical: template §3 + `stage-5/post-implementation-review-procedure.md` §3-Deferral Re-Litigation Angle).

Items without any flag default to UNVERIFIED → trigger Stage 5 re-litigation. **F-15 (#498)**: this applies to the AGENT's own §3 entries — no self-exemption.

<!-- stages: 4 -->
## Cross-references

- `../../templates/user-review-checklist.md` — the template.
- `.claude/commands/Leader.md` Stage 4 Gate 3 — operator-facing procedure.
- Stage 5 `§3-Deferral Re-Litigation Angle` in `stage-5/post-implementation-review-procedure.md` step 1 — the audit-time enforcement.
