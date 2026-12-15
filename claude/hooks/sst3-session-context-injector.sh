#!/usr/bin/env bash
# sst3-session-context-injector.sh — SST3 SessionStart context injector (dotfiles#498 F-1)
#
# WHAT  Claude Code SessionStart hook (matchers: startup / resume / compact).
#       Emits a JSON envelope whose `additionalContext` carries 4 deterministic
#       fields the agent needs at session entry but historically forgot:
#         (a) verbatim operator task from the REPO-SCOPED resume pointer
#             ~/handover/current-task-<repo>.txt, if present
#         (b) active Issue (number, title, labels) + its OPEN acceptance criteria,
#             picked out of the body inside `gh issue view --json ...,body --jq`
#         (c) the post-compact reading checklist
#         (d) post-compact mandatory re-read directive
#       Live mode puts (d) and (c) first, then (a), then (b), and cuts the open-AC
#       list (then, only if still needed, the task) to stay under Claude Code's
#       10,000-character additionalContext limit.
#
# WHY   RC-1 (Prose-Rule Substrate Failure) + RC-2 (Memory-Pattern-Bias):
#       canon prose alone does not survive a compact. A SessionStart hook fires
#       at startup AND every post-compact resume, so the agent re-enters with
#       the literal mandatory-reading checklist in context rather than relying
#       on memory of having read it earlier. Zero context-window weight per
#       session beyond the emitted text itself.
#
# OUTPUT MODES
#   default (live)  Emits the Claude Code hook envelope:
#                     {"hookSpecificOutput":{"hookEventName":"SessionStart",
#                                            "additionalContext":"<flat str>"}}
#   --test          Emits a structured object form for jq verification:
#                     {"additionalContext":{
#                        "operator_task":"…",
#                        "active_issue":{number,title,labels},
#                        "ac_status":"N open | all ticked | no **AC lines … | no Issue … | could not read Issue #N (<why>) …",
#                        "open_acs":["AC N.M — <text up to its first '. '>",…],   (uncut)
#                        "reading_checklist":["…","…",…],
#                        "post_compact_directive":"…"}}
#       Both forms always exit 0 — this hook is informational, never blocking.
#
# CONTRACT  jq must be available (install via <your-dotfiles-clone>/scripts/install.sh). gh may be
#       absent, slow or failing: field (b) then says what was not loaded and why
#       (`ac_status: "could not read Issue #N (<why>) …"`), and the rest of the context is intact.
#       The resume pointer may be absent — graceful-degrade likewise.
#
# REVERSIBLE  Remove the SessionStart hook block from claude/settings.json or
#       set `"disableAllHooks": true`. Zero residual state.
set -uo pipefail

MODE="${1:-live}"

# jq is a hard contract dependency (see CONTRACT above). Check it FIRST so the `.cwd`
# parse below can use it — a grep/sed parse of raw JSON mis-reads escaped quotes and
# nested keys, and there is no reason to hand-roll a parser when jq is already required.
if ! command -v jq >/dev/null 2>&1; then
  # Degraded path: never stall SessionStart, but SAY what was not loaded. An empty `{}` was
  # indistinguishable from "nothing to inject", so a post-compact session resumed with no
  # task, no Issue and no re-read directive and no word why (#577 Stage 5 H5). The text is
  # a fixed ASCII literal, so printf emits valid JSON without jq.
  DEGRADED_MSG='SST3 session context NOT loaded: jq is not installed, so the operator task, the active Issue and the post-compact reading list were not injected. Install jq (apt install jq). Until then read CLAUDE.md, STANDARDS.md and this repo pointer ~/handover/current-task-<repo>.txt yourself before acting.'
  if [[ "$MODE" == "--test" ]]; then
    printf '{"additionalContext":{"degraded":"%s"}}\n' "$DEGRADED_MSG"
  else
    printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$DEGRADED_MSG"
  fi
  exit 0
fi

# Resume pointer (dotfiles#510): lives under $HOME (NOT a literal `~`, which bash does
# not expand inside a ${VAR:-…} default) so it survives a WSL VM idle-reap / reboot,
# unlike the legacy /tmp location (a stock install empties /tmp at every boot).
#
# REPO-SCOPED since dotfiles#568. It was ONE global file (`current-task.txt`) shared by
# every concurrent session in every repo: /handover overwrote it from whichever session
# compacted last, and SessionStart then injected that text into unrelated repos' sessions.
# Agents papered over it with `=== SESSION: <repo> ===` block headers inside the shared
# file; that fails the moment an agent reads past its own block, which is exactly what
# happened (a wrong context reading written by one session was echoed by three others).
# Keying by repo makes the isolation structural instead of a convention.
# Repo identity (root + per-repo key) lives in a SHARED helper, not inline here.
# dotfiles#568 Ralph found four separate routes to the same cross-repo collision by
# patching this derivation in place round after round (basename collisions, the submodule
# "modules" bucket, GIT_DIR/GIT_WORK_TREE override, then GIT_COMMON_DIR override). A class
# sweep showed 8 hooks run git identity probes and 7 scrubbed no GIT_* env at all — each
# fix's lesson had stayed local to the file it landed in. One definition, one place.
# shellcheck source=_lib-repo-identity.sh
source "$(dirname "${BASH_SOURCE[0]}")/_lib-repo-identity.sh"

# Scrubbed HERE, at top level. `sst3_repo_key` and `derive_issue_num_from_branch` both scrub,
# but they are only ever called through `$( )`, and `unset` inside a command substitution runs
# in a subshell that cannot reach this shell. The `gh issue view` below therefore still saw an
# inherited GIT_DIR, and `gh` derives its repository from the git environment — so the issue
# TITLE and LABELS injected into the session came from the parent process's repository while
# the issue NUMBER came from this one (#569 Stage 5; measured with a recording `gh` shim).
sst3_scrub_git_env

# SessionStart delivers a JSON event on stdin whose `.cwd` is the session's directory.
# Prefer it; the hook's own $PWD is the documented fallback. Guarded on `! -t 0` so a
# terminal invocation (tests, manual probe) never blocks waiting for EOF.
HOOK_RAW=""
if [[ ! -t 0 ]]; then HOOK_RAW="$(cat 2>/dev/null || true)"; fi
EVENT_CWD="$(printf '%s' "$HOOK_RAW" | jq -r 'if type=="object" then (.cwd // empty) else empty end' 2>/dev/null || printf '')"
# startup | resume | clear | compact. The task pointer is per repository, not per session,
# so on a fresh start its task can belong to another session.
EVENT_SOURCE="$(printf '%s' "$HOOK_RAW" | jq -r 'if type=="object" then (.source // empty) else empty end' 2>/dev/null || printf '')"
WORK_CWD="${EVENT_CWD:-$PWD}"
[[ -d "$WORK_CWD" ]] || WORK_CWD="$PWD"

# `_norepo` is a RESERVED key, not an accidental shared bucket: a session outside any git
# repo gets its own pointer. There is deliberately NO fallback to the legacy global path —
# that would re-open the exact bleed this issue closes.
REPO_KEY="$(sst3_repo_key "$WORK_CWD")"
[[ -n "$REPO_KEY" ]] || REPO_KEY="_norepo"

TASK_FILE="${SST3_CURRENT_TASK_FILE:-$HOME/handover/current-task-$REPO_KEY.txt}"

# (a) Verbatim operator task — preserved exactly as written; never paraphrased. jq reads
# the file itself (--rawfile, below), so a large task file never becomes a command-line
# argument (one argument is capped at 128 KiB on Linux).
if [[ -r "$TASK_FILE" ]]; then
  TASK_ARGS=(--rawfile task "$TASK_FILE")
else
  TASK_ARGS=(--arg task "")
fi

# (b) Active Issue + its open ACs (dotfiles#588 AC 3.1). The open ACs are picked out INSIDE
# `gh issue view --jq` (gh's built-in gojq: RE2 regex, so no look-around), so the Issue body
# never enters a shell variable or a command-line argument. The largest open Issue body was
# 166,819 bytes when this was written (#586), past the 128 KiB single-argument limit that
# `jq --argjson` hits ("Argument list too long"). Each unchecked `- [ ] **AC N.M**` line
# becomes "AC N.M — <its text up to the first full stop followed by a space>", CR stripped.
# Lines inside a ``` or ~~~ code fence are skipped: a body that quotes an AC template in a
# fence (dotfiles#587 does) would otherwise list a phantom open AC.
# Branch name like worktree-solo+issue-498-foo or solo/issue-498-foo → issue #498.
# Derivation lives in shared helper (#498 Stage 5 L1C F2 — AP #9 single-source).
# shellcheck source=_lib-branch-issue.sh
source "$(dirname "${BASH_SOURCE[0]}")/_lib-branch-issue.sh"
ISSUE_NUM="$(derive_issue_num_from_branch)"
GH_TIMEOUT_S=15   # a SessionStart hook must not hang the session on a slow network or a gh prompt
# shellcheck disable=SC2016  # a jq filter: its $names are jq variables, not shell ones
OPEN_AC_FILTER='
  ((.body // "") | gsub("\r"; "") | split("\n")
     | [foreach .[] as $l ({fence: false};
          ($l | test("^\\s*(```|~~~)")) as $mark
          | .skip = ($mark or .fence)
          | if $mark then .fence = (.fence | not) else . end;
          if .skip then empty else $l end)]
     | map(select(test("^\\s*- \\[[ xX]\\] \\*\\*AC [^*]+\\*\\*")))) as $acs
  | {active_issue: {number, title, labels},
     ac_count: ($acs | length),
     open_acs: [$acs[]
       | select(test("^\\s*- \\[ \\] "))
       | sub("^\\s*- \\[ \\] \\*\\*"; "")
       | (sub("\\*\\*.*$"; "")) + " — "
         + (sub("^[^*]*\\*\\*"; "") | sub("^\\s*(—|:|-)?\\s*"; "") | sub("\\. .*$"; "."))]}'
ISSUE_FETCH='{}'
ISSUE_FAIL=""
if [[ -n "$ISSUE_NUM" ]]; then
  if ! command -v gh >/dev/null 2>&1; then
    ISSUE_FAIL="gh is not installed"
  elif ! GH_ERR_FILE="$(mktemp -t sst3-injector-gh.XXXXXX 2>/dev/null)"; then
    ISSUE_FAIL="mktemp failed, so gh was not run"
  else
    trap 'rm -f "$GH_ERR_FILE"' EXIT
    ISSUE_FETCH="$(timeout "$GH_TIMEOUT_S" gh issue view "$ISSUE_NUM" \
      --json number,title,labels,body --jq "$OPEN_AC_FILTER" 2>"$GH_ERR_FILE")"
    GH_RC=$?
    if [[ $GH_RC -eq 124 ]]; then
      ISSUE_FAIL="gh issue view timed out after ${GH_TIMEOUT_S}s"
    elif [[ $GH_RC -ne 0 ]]; then
      ISSUE_FAIL="gh issue view exited $GH_RC: $(head -n 1 "$GH_ERR_FILE" | cut -c1-200)"
    elif ! printf '%s' "$ISSUE_FETCH" | jq -e 'type=="object"' >/dev/null 2>&1; then
      ISSUE_FAIL="gh issue view did not return a JSON object"
    fi
    [[ -n "$ISSUE_FAIL" ]] && ISSUE_FETCH='{}'
  fi
fi

# (c) The post-compact reading checklist.
# 7 items (dotfiles#528 AC 1.2): the post-compact full-re-read mandate (handover + active
# /Leader stage line-by-line) is the operator's #1-emphasis fix — it must appear in the
# checklist the agent re-enters with, not only in the prose directive (d).
READ_CHECKLIST_JSON="$(jq -nc --arg taskfile "$TASK_FILE" '[
  "Read STANDARDS.md",
  "Read ANTI-PATTERNS.md",
  "Read WORKFLOW.md",
  "Read project CLAUDE.md",
  "Read active Issue body line-by-line",
  ("Read the handover file IN FULL (if " + $taskfile + " present) — the whole file, not a skim"),
  "Re-read the active /Leader stage section of .claude/commands/Leader.md LINE-BY-LINE — a pre-compact read does not count"
]')"

# (d) Post-compact directive — fires at every resume, not just startup.
# dotfiles#528 AC 1.1: two explicit clauses added (handover-in-full + active /Leader stage
# line-by-line) — the operator's #1-emphasis fix. Multi-line so each clause is its own line:
# clause (a) matches `handover.*full`, clause (b) matches `line-by-line` (AC-1.1 verify >=2).
TASK_LABEL="Operator task: "
if [[ "$EVENT_SOURCE" == "startup" || "$EVENT_SOURCE" == "clear" ]]; then
  POST_COMPACT_DIRECTIVE="New session: no compact has happened. The task below is the last handover written in this repository and may belong to another session: work on what the user asks in this session, and use $TASK_FILE only when it is the same work."
  TASK_LABEL="Last handover in this repo (may be another session's): "
else
POST_COMPACT_DIRECTIVE="Post-compact recovery: re-read CLAUDE.md + STANDARDS.md + ANTI-PATTERNS.md + WORKFLOW.md + active Issue. Do NOT resume from memory — a pre-compact read does NOT survive a compact; memory is diluted and files change.
If $TASK_FILE is present, read the named handover file in full (the whole handover, line-by-line) before the first action — do not skim, do not assume it is already read.
Re-read the active /Leader stage section of .claude/commands/Leader.md line-by-line; only then resume, having re-read it."
fi

# Build the additionalContext object. The gh reply arrives on stdin and the task through
# --rawfile, so neither is a command-line argument whatever its size.
CTX_OBJ="$(printf '%s' "$ISSUE_FETCH" | jq -c "${TASK_ARGS[@]}" \
  --arg num "$ISSUE_NUM" \
  --arg fail "$ISSUE_FAIL" \
  --argjson checklist "$READ_CHECKLIST_JSON" \
  --arg directive "$POST_COMPACT_DIRECTIVE" '
  (.open_acs // []) as $open
  | {operator_task: ($task | sub("\n+$"; "")),
     active_issue: (.active_issue // {}),
     ac_status: (if $num == "" then "no Issue (this branch is not solo/issue-N)"
                 elif $fail != "" then "could not read Issue #\($num) (" + $fail + "), so its open ACs are not loaded: read the Issue"
                 elif (.ac_count // 0) == 0 then "no **AC lines in the Issue body"
                 elif ($open | length) == 0 then "all ticked"
                 else "\($open | length) open" end),
     open_acs: $open,
     reading_checklist: $checklist,
     post_compact_directive: $directive}')"

# The one failure left that would otherwise go blank: jq itself failing on the assembly.
# Say so in fixed ASCII (printf, no jq) rather than inject an empty context.
ASSEMBLY_FAILED='SST3 session context NOT loaded: jq failed while assembling it, so the operator task, the active Issue and the post-compact reading list were not injected. Run ~/.claude/hooks/sst3-session-context-injector.sh --test to see the error. Until then read CLAUDE.md, STANDARDS.md and this repo pointer ~/handover/current-task-<repo>.txt yourself before acting.'

if [[ "$MODE" == "--test" ]]; then
  # Test mode: the structured form (open_acs uncut) for jq verification.
  if [[ -z "$CTX_OBJ" ]]; then
    printf '{"additionalContext":{"degraded":"%s"}}\n' "$ASSEMBLY_FAILED"
    exit 0
  fi
  printf '%s' "$CTX_OBJ" | jq -c '{additionalContext: .}'
  exit 0
fi

# Live mode: flatten to one string and wrap it in the Claude Code hook envelope. Claude
# Code caps additionalContext at 10,000 characters; past that it shows only a file path and
# a 2,000-character preview (code.claude.com/docs/en/hooks). So the directive and the
# checklist go first (they survive even in a preview), then the task, then the Issue, and the
# open-AC list is cut to the room left, ending "+N more: read the Issue". The task is cut
# only if it alone would push past the limit (its full text stays in the pointer file).
CTX_CAP=10000     # Claude Code's additionalContext limit (code.claude.com/docs/en/hooks)
CTX_MARGIN=500    # headroom: jq counts code points, Claude Code counts UTF-16 units
FLAT=""
if [[ -n "$CTX_OBJ" ]]; then
  FLAT="$(printf '%s' "$CTX_OBJ" | jq -r --argjson cap "$CTX_CAP" --argjson margin "$CTX_MARGIN" --arg tlabel "$TASK_LABEL" '
    ("=== SST3 Session Context ===\n"
     + "Directive: " + .post_compact_directive + "\n"
     + "Mandatory reading:\n" + (.reading_checklist | map("  - " + .) | join("\n")) + "\n") as $head
    | ("Active Issue: " + (.active_issue | tostring) + "\n"
       + "Open ACs: " + .ac_status + "\n") as $issue
    | (if .operator_task == "" then "(none captured)" else .operator_task end) as $task
    | "\n(cut to fit the context limit: read the rest in the pointer file named in the Directive)" as $task_cut
    | "  +99999 more: read the Issue\n" as $more_reserve
    | ($cap - $margin - ($head | length) - (($tlabel + "\n") | length)
       - ($issue | length) - ($more_reserve | length)) as $task_room
    | (if ($task | length) > $task_room
         then $task[0:([($task_room - ($task_cut | length)), 0] | max)] + $task_cut
         else $task end) as $task_out
    | ($task_room - ($task_out | length)) as $ac_room
    | (.open_acs | map("  - " + . + "\n")) as $lines
    | (if ($lines | map(length) | add // 0) <= ($ac_room + ($more_reserve | length))
         then {kept: $lines, more: 0}
         else (reduce $lines[] as $l ({kept: [], used: 0, full: false};
                 if .full then .
                 elif .used + ($l | length) <= $ac_room then .kept += [$l] | .used += ($l | length)
                 else .full = true end)
               | {kept, more: (($lines | length) - (.kept | length))})
       end) as $fit
    | $head + $tlabel + $task_out + "\n" + $issue
      + ($fit.kept | join(""))
      + (if $fit.more > 0 then "  +\($fit.more) more: read the Issue\n" else "" end)')"
fi
if [[ -z "$FLAT" ]]; then
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$ASSEMBLY_FAILED"
  exit 0
fi

printf '%s' "$FLAT" | jq -Rsc '{hookSpecificOutput:{hookEventName:"SessionStart", additionalContext:.}}'
exit 0
