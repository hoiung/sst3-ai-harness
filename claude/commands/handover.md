---
description: Pre-compact AI-to-AI handover. Write ONE structured handover to ~/handover/ and point the repo-scoped current-task-<repo>.txt at it, so the post-compact context resumes with no loss. Invoke right before compacting a long session, and as `/handover weekly` once a session is 7 days old, to end it and carry on in a new one.
---

# /handover — pre-compact AI-to-AI handover

Invoke this right before you compact a long session. It writes ONE structured handover the next (post-compact) context reads to resume with no loss. AI-to-AI: terse, evidence-anchored, not human prose.

Optional argument: `/handover <one-line note>` — a free-text hint folded into the summary. `/handover weekly` — the "Weekly fresh session" section below as well.

## Why this exists

Compaction keeps only a summary; this command writes **state + next-steps + learnings** + the operator goal **verbatim** (paraphrase = drift), plus evidence anchors, to a file the post-compact context is commanded to re-read.

**Handovers live in `~/handover`, NOT auto-memory**: it survives a compact and a WSL restart; `/tmp` is emptied at boot. The `SessionStart` compact hook re-injects `~/handover/current-task-<repo>.txt`, pointing the post-compact context at the handover file.

**Do NOT write the handover to auto-memory or `MEMORY.md`**: it bloats the auto-loaded index. A durable lesson from this session goes in a separate `feedback_*` / `project_*` memory. A daily `systemd-tmpfiles` rule prunes `~/handover` after 7 days (a read bumps the access time, so one in use stays).

## What to do when invoked (in order)

**Step 0 — Never state a context reading you did not measure.**
`/handover` is an instruction, not a premise to audit — write the handover whether or not
you agree the context is low.

If you report a context figure, quote the `SST3 CONTEXT GAUGE:` line in your context, or read it on demand:

```bash
node ~/.claude/hooks/_lib-context-gauge.js \
  "$(find ~/.claude/projects -name "$CLAUDE_CODE_SESSION_ID.jsonl" -print -quit)"
```

Never another path (it may be another session's transcript) and never a percentage from `<total_tokens>` (AP #32). `cannot measure`, or no line: say the context cannot be measured.

**Step 1 — Write the handover file to `~/handover`.**
Write a new file `~/handover/handover_<repo-or-topic-slug>_<YYYY-MM-DD>.md`. For Issue-tied work, put the issue number in the slug (e.g. `handover_<repo>-<issue>-<topic>_<date>.md`). Optional light frontmatter (`name` / `description`) is fine for readability, but this is a `~/handover` working file, NOT a memory file — do not give it `metadata.node_type: memory`. <!-- c4:T39 --> When a `/handover` re-writes an existing handover file (same slug), superseded `STATE` content collapses to one line per stage (tip SHA + what it settled), so the handover stays under ~25K tokens; the 8 field labels below are unchanged.

The body uses these **8 field labels VERBATIM** (this is the authoring contract — do not rename, do not drop):

1. `GOAL (verbatim)` — the operator's goal quoted word-for-word. Do NOT paraphrase. This is the single most important field; paraphrasing it is the #1 source of post-compact drift.
2. `STATE` — what is DONE vs IN-PROGRESS, each line carrying an evidence anchor (commit SHA / test count / file:line). Not "auth is mostly done" — "auth login flow done (commit a1b2c3d, 7/7 tests pass); refresh-token path IN-PROGRESS (src/auth.py:88)".
3. `NEXT ACTION` — the single concrete next step the reader should take first. One step, not a backlog. When a sign-off pause may span the compact, NEXT ACTION carries the full 2b contract text verbatim (the files-changed table, the mechanism summary, the class-tagged out-of-scope list and every open decision — Stage-3 step 2b), because a pointer to it does not survive the compact.
4. `ANCHORS` — the real file:line / artifact paths the reader must re-open to continue. Pointers to source, so the reader verifies rather than trusts the summary. <!-- c4:T71 --> In a worktree session, ANCHORS also records the worktree's untracked runtime environment (a local database name, untracked config files) beside the runner scripts that need it: `scripts/setup-worktree-deps.sh` sets up only `.venv` and `node_modules` and copies `.env` and `.env.test`, so anything else is lost with the worktree.
5. `DECISIONS` — decisions already made, each with its rationale AND what was RULED OUT (so the reader does not re-litigate or undo them).
6. `CONSTRAINTS` — hard rules in force this session ("don't touch X", required format, branch safety) that would otherwise be lost with the conversation.
7. `OPEN` — open questions / blockers genuinely undecided (so the reader knows what is settled vs not).
8. `LEARNINGS` — gotchas discovered this session (e.g. "endpoint is side-effecting — use --head", "test harness needs RTH ticks"). Cheap to record, expensive to rediscover.

**Step 2 — Update the compact-hook task file (deterministic re-surface).**
Write to the REPO-SCOPED pointer file the `SessionStart` compact hook reads.
**Do NOT hand-derive that filename.** The key is `<repo>-<digest>`, the digest
computed from the repo root — any formula written here drifts from the hook the
moment the hook changes, and a pointer written to a path the hook does not read
is a silent total failure. Ask the hook where it reads:

```bash
bash ~/.claude/hooks/sst3-session-context-injector.sh --test </dev/null \
  | jq -r '.additionalContext.post_compact_directive' \
  | grep -oE '/[^ ]*/handover/current-task-[^ ]*\.txt' | head -1
```

Write to that exact path the verbatim current task PLUS an explicit imperative — NOT a bare path — so the post-compact context is commanded to open the handover:

```text
<verbatim operator goal>
Post-compact: READ ~/handover/handover_<slug>_<date>.md IN FULL before resuming — it holds the goal/state/next-action.
```

The hook re-surfaces this text and a fixed re-read directive — "re-read CLAUDE.md/STANDARDS/ANTI-PATTERNS/WORKFLOW/Issue", PLUS (since dotfiles#528) "read the named handover file in full" and "re-read the active /Leader stage line-by-line" — but it does NOT itself read the handover body, so the imperative above is what closes the loop. (The hook is the single authority on the pointer path — it resolves the repo key itself, so `/handover` should always ask it rather than reconstruct one. There is deliberately no fallback to a global path.)

(Each repo has its own `current-task-<repo>.txt`; two sessions in the same repo share one, and the last to compact wins.)

**Step 3 — Report and confirm.**
Tell the operator: the `~/handover` handover file path, the task-file line you wrote, and a one-line "safe to compact now". Then stop — let the operator trigger the compact.

## Weekly fresh session (`/handover weekly`)

Due from the day the `SST3 SESSION AGE` line appears (7 days), at the next break between pieces of work: nothing mid-build, mid-push or mid-review (rule: `STANDARDS.md` "Keep Going Until Done" item 5). The new session gets no summary of this chat, so steps 1 and 2 above, then these in place of step 3:

1. **It stands alone.** A NEW file, its name ending `_weekly`; nothing in it leans on this chat. Every operator rule still in force goes in `CONSTRAINTS` in the operator's words; settled history goes out.
2. **Nothing lives only here.** Work committed and pushed; scripts and evidence still in use moved from `/tmp` to a permanent folder named in `ANCHORS`. Every background task, Monitor, scheduled job and peer notice ends with this session: stop each at a clean point, and give the exact command that starts it again, in order, above the one step in `NEXT ACTION`.
3. **The folder.** Where the new session starts: the main clone, or this worktree while it holds unmerged work.
4. **A cold read.** One fresh subagent, given only the file's path, answers: the goal, what is running, the first three actions, what must never be done. Fix the file where an answer is wrong or missing.
5. **Peers.** Tell each live session you work with that a new one takes over under the same name, and the file's path.
6. **Stop** with `Needs you: /clear, /exit, then a new session` and the lines to paste, filled in: `cd <folder>` and the operator's usual `claude` command; `/rename <this session's name>`; `Read <handover path> in full and continue.`

## Anti-patterns — do NOT do these

- **No prose-narrative summary.** A paragraph retelling the session strips the reasoning chain and is unverifiable. Use the 8 structured fields.
- **Not a raw-history dump.** Dumping everything adds noise and buries the signal (lost-in-the-middle). Write the high-leverage fields only.
- **Do not paraphrase the operator goal.** Quote it verbatim in field 1 — paraphrase is where drift begins.
- **Never drop the file:line anchors.** Anchors let the reader re-read source instead of trusting a summary; dropping them is the direct cause of post-compact hallucination.

## Relationship to the Issue-comment handover

For Issue-tied SST3 work, the canonical session checkpoint still goes to the GitHub Issue comment per `templates/chat-handover.md`. `/handover` complements that — it is the `~/handover` resume snapshot for any pre-compact moment (Issue or not). Use both when on an active Issue; the Issue comment is the durable record, the `~/handover` handover is the same-session resume aid.
