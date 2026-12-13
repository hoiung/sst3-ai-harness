#!/usr/bin/env bash
# ralph-preflight.sh — the mechanical checks that run before the Sonnet tier of
# Ralph Review (the jobs the dropped Haiku tier did by hand; dotfiles#590 AC 6.2).
#
# Usage:  ralph-preflight.sh <worktree> <expected-sha> <issue-number>
#
# Checks (all run; each prints one "ralph-preflight: <check> PASS|FAIL ..." line):
#   tree     <worktree> is a git toplevel, its HEAD is <expected-sha> (the SHA the
#            reviewers will be given; full or abbreviated) and the tree is clean.
#            A path that is not a toplevel stops here: the other checks would read
#            the wrong tree.
#   doclint  sst3-doc-lint.sh on the diff's changed *.md files (merge-base of
#            origin/<default> and HEAD .. HEAD). FAIL when its "sst3-doc-lint:
#            scanned <N> path(s)" sentinel is missing, it prints ENGINE CRASHED, or
#            a path has more findings than the merge-base copy of that path (only
#            net-new findings count: long governance docs carry many old ones).
#            Both copies are linted under HEAD's markdownlint config
#            (.markdownlint*), so the repo's own rule set and ignores decide
#            what a finding is; a repo with none gets the SST3 house policy
#            (HOUSE_LINT_POLICY below: one line per paragraph and <placeholder>
#            text are not findings).
#            A renamed doc is compared with its merge-base copy under the old name.
#   doclinks sst3-doc-links.sh --strict on the same files (GITHUB_TOKEN from
#            `gh auth token` when unset, so links to private repos resolve). FAIL
#            on exit 2 (lychee crashed), or on exit 1 when a broken link is
#            net-new: a remote URL absent from the merge-base copy of the doc, or
#            a local link whose target existed at the merge-base (this diff moved
#            or deleted it) or whose name the merge-base copy never mentioned (a
#            renamed doc's relative link is resolved from its old place).
#   commits  every non-merge commit subject in origin/<default>..HEAD carries
#            #<issue-number> and none starts with WIP.
#   hygiene  no temp file added (*.tmp, *.bak, a temp/ directory) and no debug-only
#            statement added in a code file: debugger (JS, TS), breakpoint() (Python),
#            set -x (shell). console.log and print are not flagged: they are the output
#            channel of Workers, CLIs and loggers, so a debugging one is the Sonnet
#            tier's call. Docs are not scanned: they name these statements to describe
#            them.
# The repo linter is not run here: each repo's pre-commit hooks run it on every commit.
#
# The default branch is origin/HEAD, else origin/main, else origin/master, fetched
# first so a stale ref does not widen the diff (a failed fetch says so and the
# local ref is used).
#
# Exit:   0 every check passed (dispatch Sonnet); 1 a check failed; 2 an engine is
#         missing (git, markdownlint-cli2 behind sst3-doc-lint.sh, lychee behind
#         sst3-doc-links.sh); 64 usage.
# Test seams: RALPH_PREFLIGHT_DOC_LINT / RALPH_PREFLIGHT_DOC_LINKS replace the two
#         wrapper paths (scripts/tests/test_ralph_preflight.sh).
set -uo pipefail
export LC_ALL=C

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOC_LINT="${RALPH_PREFLIGHT_DOC_LINT:-$HERE/sst3-doc-lint.sh}"
DOC_LINKS="${RALPH_PREFLIGHT_DOC_LINKS:-$HERE/sst3-doc-links.sh}"

if [[ $# -ne 3 ]]; then
    echo "usage: ralph-preflight.sh <worktree> <expected-sha> <issue-number>" >&2
    exit 64
fi
WT="$1"; WANT_SHA="$2"; ISSUE="$3"
if ! [[ "$ISSUE" =~ ^[0-9]+$ ]]; then
    echo "ralph-preflight: issue number must be digits, got '$ISSUE'" >&2
    exit 64
fi
command -v git >/dev/null 2>&1 || { echo "ralph-preflight: git not installed" >&2; exit 2; }

FAILED=()
ENGINE_MISSING=0
TMP="$(mktemp -d -t ralph-preflight.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

pass() { echo "ralph-preflight: $1 PASS${2:+ — $2}"; }
fail() { echo "ralph-preflight: $1 FAIL — $2"; FAILED+=("$1"); }
g() { git -C "$WT" "$@"; }

finish() {
    if [[ $ENGINE_MISSING -eq 1 ]]; then
        echo "ralph-preflight: ENGINE MISSING — install it (scripts/install.sh) and re-run; Sonnet is not dispatched"
        exit 2
    fi
    if [[ ${#FAILED[@]} -gt 0 ]]; then
        echo "ralph-preflight: FAIL (${FAILED[*]}) — fix and re-run before dispatching Sonnet"
        exit 1
    fi
    echo "ralph-preflight: PASS — dispatch Sonnet on $HEAD_SHA"
    exit 0
}

# --- tree -------------------------------------------------------------------
HEAD_SHA=""
TOP="$(git -C "$WT" rev-parse --show-toplevel 2>/dev/null || true)"
WT_REAL="$(cd "$WT" 2>/dev/null && pwd -P || true)"
if [[ -z "$TOP" || -z "$WT_REAL" || "$(cd "$TOP" && pwd -P)" != "$WT_REAL" ]]; then
    fail tree "'$WT' is not a git worktree toplevel (toplevel: ${TOP:-none})"
    finish
fi
HEAD_SHA="$(g rev-parse HEAD)"
WANT_FULL="$(g rev-parse --verify --quiet "${WANT_SHA}^{commit}" 2>/dev/null || true)"
DIRTY="$(g status --porcelain --untracked-files=normal)"
if [[ "$WANT_FULL" != "$HEAD_SHA" ]]; then
    fail tree "HEAD is $HEAD_SHA, the reviewers are given '$WANT_SHA'${WANT_FULL:+ ($WANT_FULL)}"
elif [[ -n "$DIRTY" ]]; then
    fail tree "uncommitted changes: $(printf '%s' "$DIRTY" | head -3 | tr '\n' ';')"
else
    pass tree "$WT_REAL at $HEAD_SHA, clean"
fi

# --- base -------------------------------------------------------------------
DEF="$(g symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || true)"
if [[ -z "$DEF" ]]; then
    for b in origin/main origin/master; do
        g rev-parse --verify --quiet "$b" >/dev/null && { DEF="$b"; break; }
    done
fi
if [[ -z "$DEF" ]]; then
    fail base "no origin/HEAD, origin/main or origin/master ref in '$WT'"
    finish
fi
if ! timeout 60 git -C "$WT" fetch -q origin "${DEF#origin/}" 2>/dev/null; then
    echo "ralph-preflight: base — fetch of $DEF failed; using the local ref"
fi
MB="$(g merge-base "$DEF" HEAD 2>/dev/null || true)"
if [[ -z "$MB" ]]; then
    fail base "no merge-base between $DEF and HEAD"
    finish
fi

# --- doclint / doclinks -------------------------------------------------------
# BASE_OF maps each changed doc to its merge-base name: a renamed doc (git diff -M) is
# compared with its own earlier copy, never counted as new.
DOCS=(); declare -A BASE_OF=()
while IFS=$'\t' read -r st a b; do
    if [[ "$st" == R* ]]; then DOCS+=("$b"); BASE_OF["$b"]="$a"; else DOCS+=("$a"); BASE_OF["$a"]="$a"; fi
done < <(g diff --name-status -M --diff-filter=d "$MB" HEAD -- '*.md')
# The markdownlint policy for both copies: the repo's own config at HEAD, else the SST3
# house policy. The policy lives in this script so every copy carries it: the flat
# mirror's scripts/ dir has no repo root two levels up. The dotfiles root
# .markdownlint-cli2.jsonc states the same rules (test_ralph_preflight.sh compares them);
# its ignores name that repo's own dated records and are not house policy: elsewhere a
# changed doc is linted wherever it sits, as the doc lane does.
HOUSE_LINT_POLICY='{"config": {"MD013": false, "MD033": false}}'
mapfile -t CFG < <(g ls-tree --name-only HEAD | grep -E '^\.markdownlint' || true)
put_cfg() { # <dir>
    local f
    if [[ ${#CFG[@]} -gt 0 ]]; then for f in "${CFG[@]}"; do g show "HEAD:$f" >"$1/$f"; done
    else printf '%s\n' "$HOUSE_LINT_POLICY" >"$1/.markdownlint-cli2.jsonc"; fi
}
if [[ ${#DOCS[@]} -eq 0 ]]; then
    pass doclint "no *.md in the diff"
    pass doclinks "no *.md in the diff"
else
    # lint_counts <dir> <out-prefix> <paths...>: run the wrapper in <dir>; per-path
    # finding counts go to <out-prefix>.counts; return the wrapper's exit code.
    lint_counts() {
        local dir="$1" out="$2"; shift 2
        ( cd "$dir" && bash "$DOC_LINT" "$@" >"$out.stdout" 2>"$out.stderr" )
        local rc=$?
        jq -r '.file' <"$out.stdout" 2>/dev/null | sort | uniq -c | awk '{print $2"\t"$1}' >"$out.counts"
        return $rc
    }
    mkdir -p "$TMP/headtree"; put_cfg "$TMP/headtree"
    g archive HEAD -- "${DOCS[@]}" | tar -x -C "$TMP/headtree"
    lint_counts "$TMP/headtree" "$TMP/head" "${DOCS[@]}"; LRC=$?
    if [[ $LRC -eq 127 ]]; then
        echo "ralph-preflight: doclint — $(head -1 "$TMP/head.stderr")"; ENGINE_MISSING=1
    elif grep -q 'ENGINE CRASHED' "$TMP/head.stderr" "$TMP/head.stdout" || [[ $LRC -ne 0 ]]; then
        fail doclint "sst3-doc-lint.sh crashed (exit $LRC): $(grep -m1 -h 'ENGINE CRASHED\|ERROR' "$TMP/head.stderr" "$TMP/head.stdout")"
    elif ! grep -qE 'sst3-doc-lint: scanned [0-9]+ path\(s\)' "$TMP/head.stderr" "$TMP/head.stdout"; then
        fail doclint "no 'sst3-doc-lint: scanned <N> path(s)' sentinel: the linter did not run"
    else
        # The merge-base copies (under their merge-base names), same policy, in a scratch tree.
        mkdir -p "$TMP/base"; put_cfg "$TMP/base"
        BASE_PATHS=()
        for p in "${DOCS[@]}"; do g cat-file -e "$MB:${BASE_OF[$p]}" 2>/dev/null && BASE_PATHS+=("${BASE_OF[$p]}"); done
        if [[ ${#BASE_PATHS[@]} -gt 0 ]]; then
            g archive "$MB" -- "${BASE_PATHS[@]}" | tar -x -C "$TMP/base"
            lint_counts "$TMP/base" "$TMP/basecount" "${BASE_PATHS[@]}" || true
        else
            : >"$TMP/basecount.counts"
        fi
        NETNEW=""
        while IFS=$'\t' read -r path n; do
            b="$(awk -F'\t' -v p="${BASE_OF[$path]:-$path}" '$1==p{print $2}' "$TMP/basecount.counts")"
            [[ "$n" -gt "${b:-0}" ]] && NETNEW+="$path ($((n - ${b:-0})) new; $n now, ${b:-0} at merge-base); "
        done <"$TMP/head.counts"
        if [[ -n "$NETNEW" ]]; then
            fail doclint "net-new findings: $NETNEW"
        else
            pass doclint "${#DOCS[@]} changed doc(s), no net-new finding"
        fi
    fi

    ( cd "$WT_REAL" && GITHUB_TOKEN="${GITHUB_TOKEN:-$(gh auth token 2>/dev/null || true)}" \
        bash "$DOC_LINKS" --strict "${DOCS[@]}" >"$TMP/links.stdout" 2>"$TMP/links.stderr" ); KRC=$?
    case $KRC in
        0)   pass doclinks "${#DOCS[@]} changed doc(s), no broken link" ;;
        1)   NEWLINKS=""; OLD=0
             while IFS=$'\t' read -r file url; do
                 base="$TMP/linkbase"; : >"$base"
                 old="${BASE_OF[$file]:-$file}"
                 g show "$MB:$old" >"$base" 2>/dev/null || true
                 if [[ "$url" == file://* ]]; then
                     tgt="${url#file://}"; tgt="${tgt%%#*}"; rel="${tgt#"$WT_REAL"/}"
                     # A renamed doc's link: the target it named from its old place.
                     [[ "$old" != "$file" ]] && rel="$(realpath -m --relative-to="$WT_REAL" "$WT_REAL/$(dirname "$old")/$(realpath -m --relative-to="$WT_REAL/$(dirname "$file")" "$tgt")")"
                     if g cat-file -e "$MB:$rel" 2>/dev/null || ! grep -qF -- "$(basename "$tgt")" "$base"; then
                         NEWLINKS+="$file -> $rel; "
                     else OLD=$((OLD + 1)); fi
                 elif grep -qF -- "$url" "$base"; then OLD=$((OLD + 1))
                 else NEWLINKS+="$file -> $url; "; fi
             done < <(jq -r '"\(.file)\t\(.url)"' <"$TMP/links.stdout" 2>/dev/null | sort -u)
             if [[ -n "$NEWLINKS" ]]; then
                 fail doclinks "net-new broken link(s): $NEWLINKS"
             else
                 pass doclinks "no net-new broken link ($OLD already broken at the merge-base, not counted)"
             fi ;;
        127) echo "ralph-preflight: doclinks — $(head -1 "$TMP/links.stderr")"; ENGINE_MISSING=1 ;;
        *)   fail doclinks "sst3-doc-links.sh crashed (exit $KRC): $(head -1 "$TMP/links.stderr")" ;;
    esac
fi

# --- commits ------------------------------------------------------------------
BAD=""
while IFS= read -r subj; do
    [[ -z "$subj" ]] && continue
    if [[ "$subj" =~ ^[Ww][Ii][Pp]([^A-Za-z]|$) ]]; then
        BAD+="WIP: '$subj'; "
    elif ! [[ "$subj" =~ \#${ISSUE}([^0-9]|$) ]]; then
        BAD+="no #$ISSUE: '$subj'; "
    fi
done < <(g log --no-merges --format=%s "$DEF..HEAD")
if [[ -n "$BAD" ]]; then
    fail commits "$BAD"
else
    pass commits "every subject in $DEF..HEAD carries #$ISSUE"
fi

# --- hygiene ------------------------------------------------------------------
TEMPS="$(g diff --name-only --diff-filter=A "$MB" HEAD | grep -E '(^|/)temp/|\.tmp$|\.bak$' || true)"
DEBUG="$(g diff -U0 --no-color "$MB" HEAD | awk '
    /^\+\+\+ / { f = substr($0, 7); next }
    /^\+/ {
        l = substr($0, 2)
        if (f ~ /\.(js|jsx|ts|tsx|mjs|cjs|vue|svelte)$/ && l ~ /^[ \t]*debugger[ \t]*;?[ \t]*$/) print f ": " l
        else if (f ~ /\.py$/ && l ~ /^[ \t]*breakpoint\(\)/) print f ": " l
        else if (f ~ /\.(sh|bash)$/ && l ~ /^[ \t]*set[ \t]+-[A-Za-z]*x/) print f ": " l
    }' | head -5)"
if [[ -n "$TEMPS" || -n "$DEBUG" ]]; then
    fail hygiene "${TEMPS:+temp file(s) added: $(printf '%s' "$TEMPS" | tr '\n' ' ')}${DEBUG:+debug statement(s) added: $(printf '%s' "$DEBUG" | tr '\n' ';')}"
else
    pass hygiene "no temp file or debug statement added"
fi

finish
