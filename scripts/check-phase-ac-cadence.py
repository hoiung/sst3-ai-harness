#!/usr/bin/env python3
"""
check-phase-ac-cadence.py — AP #20 Tier A interleave enforcement (#454 follow-up).

Pre-commit hook (commit-msg stage): on a `solo/issue-N-*` branch, when a commit
carries a `Phase: M` trailer, verify all Tier A acceptance criteria in the
phases before M are already `[x]` on the parent issue. Block the commit if any
are still `[ ]` — the violation that #454 surfaced was 21/21 ACs batch-closed at
end rather than per-phase.

"Before M" is number order (1..M-1) unless the Issue states its own order on an
`Implementation order:` line (its Gating Matrix runs phases out of number order,
e.g. `Implementation order: Phase 0 → 1 → 2 → 3 → 5 → 6 → 4 → Ralph → …`); then
it is the phases listed ahead of M on that line (dotfiles#590: Phase 5 work ran
before Phase 4 and the number-order gate refused it).

When the commit's subject names its ACs (`AC 4.1`) and the Issue's Gating Matrix
(`| AC | Blocked by |`) has a row for every one of them, only those rows'
blockers are required ticked (an AC id, a range `1.2-1.5`, or `Phase(s) N`),
since such an Issue runs its ACs across phases in matrix order (dotfiles#595:
`5.1 → 3.1, 3.2 → 4.3 → 5.3 → 4.1, …`). A row's AC named with a qualifier
(`4.3 measure`, `5.1 verify`) applies when the commit message holds that
word; an AC whose rows are all qualified and none named takes them all. A
named AC with no row keeps the phase rule above for the whole commit.

Tier A vs Tier B:
- Tier A (this hook): checkboxes under `### Phase N` headings — phase deliverables.
- Tier B (not gated): checkboxes under `## Engineering Requirements`,
  `## Cleanup Requirements`, etc. — cross-cutting meta. AP #20 Phase 9 cadence
  permits batched-at-end for Tier B.

Bypass (genuine emergency only):
    SKIP=sst3-phase-ac-cadence git commit -m "..."

Graceful-skip conditions (return 0):
- Branch is not `solo/issue-N-*` (master/main work, etc.)
- Commit message has no `Phase: M` trailer
- Phase is 0 or 1 (no prior phases to gate on; an order line that runs a
  later phase ahead of Phase 1 is not read)
- gh CLI unavailable / unauthenticated / network down
- Issue has no `### Phase N` structure (e.g. #454 itself, created out of band)
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

# #509 AC6.5: the solo-branch matcher is now single-sourced in sst3_utils
# (was a local BRANCH_RE that drifted from the other 4 sites). The canonical
# form is the union/most-permissive correct alternation; the cadence/tier-a
# narrowing #495 left in place was #495-scope-specific, and this Issue (whose
# named invariant IS the matcher) safely unifies — verified the cadence +
# tier-a unit tests stay green (positive forms still match, main/master/feature
# still return None) and the broad form does not re-recognise this branch
# differently (no self-block).
sys.path.insert(0, str(Path(__file__).resolve().parent))
from sst3_utils import PhaseTrailerError, parse_solo_branch_issue, read_phase_trailer  # noqa: E402
PHASE_HEADING_RE = re.compile(r"^###\s+Phase\s+(\d+)")
OTHER_H3_RE = re.compile(r"^###\s+(?!Phase\s+\d+)")
H2_RE = re.compile(r"^##\s+")
CHECKBOX_RE = re.compile(r"^- \[([ x])\]\s+(.+)$")
ORDER_LINE_RE = re.compile(r"^Implementation order:\s*(.+)$", re.MULTILINE)
ORDER_STEP_RE = re.compile(r"^(?:Phase\s+)?(\d+)\.?$")
# dotfiles#495 FRAG-2 (AC 4.1): HTML-comment marker tagging a self-gate AC.
# The marker MUST appear on the line IMMEDIATELY PRECEDING the checkbox.
# Example: `<!-- self-gate-ac: closes-on-stage-5-sign-off -->`
SELF_GATE_TAG_RE = re.compile(r"^<!--\s*self-gate-ac:\s*.*-->\s*$")


def run(cmd: list[str], timeout: int = 10) -> tuple[int, str]:
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return r.returncode, r.stdout
    except (subprocess.TimeoutExpired, FileNotFoundError):
        return 1, ""


def get_branch() -> str:
    rc, out = run(["git", "rev-parse", "--abbrev-ref", "HEAD"])
    return out.strip() if rc == 0 else ""


def issue_num_from_branch(branch: str) -> int | None:
    return parse_solo_branch_issue(branch)


def phase_from_message(msg: str) -> int | None:
    """The shared reader: the LAST `Phase:` line, its leading number (#577).
    Raises PhaseTrailerError for a value with no number."""
    return read_phase_trailer(msg)


def fetch_issue_body(num: int) -> str | None:
    rc, out = run(["gh", "issue", "view", str(num), "--json", "body"])
    if rc != 0:
        return None
    try:
        return json.loads(out).get("body", "")
    except json.JSONDecodeError:
        return None


def implementation_order(body: str) -> list[int] | None:
    """The phase numbers on the Issue's `Implementation order:` line, in order.

    Steps that are not a bare phase number (`Ralph`, `Gate 1`, `install.sh …`)
    are skipped. None when the body has no such line or it names no phase.
    """
    m = ORDER_LINE_RE.search(body)
    if not m:
        return None
    order: list[int] = []
    for step in re.split(r"→|->", m.group(1)):
        sm = ORDER_STEP_RE.match(step.strip())
        if sm and int(sm.group(1)) not in order:
            order.append(int(sm.group(1)))
    return order or None


def prior_phases(body: str, phase: int) -> list[int]:
    """Phases whose Tier A ACs must be ticked before a `Phase: <phase>` commit:
    those listed ahead of it on the `Implementation order:` line, else 1..phase-1."""
    order = implementation_order(body)
    if order and phase in order:
        return order[: order.index(phase)]
    return list(range(1, phase))


SUBJECT_AC_RE = re.compile(r"\bAC\s+(\d+\.\d+)\b")
AC_ID_RE = re.compile(r"^\*\*AC\s+(\d+\.\d+)\*\*")
MATRIX_HEAD_RE = re.compile(r"^\|\s*AC\s*\|\s*Blocked by\s*\|", re.IGNORECASE)
REF_RE = re.compile(r"(?<![\w.])(\d+)\.(\d+)(?:\s*-\s*(\d+)\.(\d+))?(?![\w.])")
PHASE_REF_RE = re.compile(r"\bPhases?\s+(\d+(?:\s*(?:,|and)\s*\d+)*)", re.IGNORECASE)


def acs_from_subject(msg: str) -> list[str]:
    """The ACs the commit's subject line names (`... AC 4.1`, `AC 3.1, AC 3.2`)."""
    subject = msg.splitlines()[0] if msg else ""
    return SUBJECT_AC_RE.findall(subject)


def matrix_rows(body: str) -> list[tuple[str, str]]:
    """The Gating Matrix's rows as (AC cell, Blocked-by cell)."""
    rows: list[tuple[str, str]] = []
    lines = body.split("\n")
    for i, line in enumerate(lines):
        if not MATRIX_HEAD_RE.match(line):
            continue
        for row in lines[i + 1 :]:
            if not row.startswith("|"):
                break
            cells = [c.strip() for c in row.strip().strip("|").split("|")]
            if len(cells) < 2 or set(cells[0]) <= set("-: "):
                continue
            rows.append((cells[0], cells[1]))
        break
    return rows


def _expand(m: re.Match, known: dict[str, tuple]) -> list[str]:
    """One AC ref or same-phase range, kept to the AC ids the Issue has."""
    a, b = int(m.group(1)), int(m.group(2))
    if m.group(3) is None:
        ids = [f"{a}.{b}"]
    else:
        c, d = int(m.group(3)), int(m.group(4))
        ids = [f"{a}.{n}" for n in range(b, d + 1)] if a == c else [f"{a}.{b}", f"{c}.{d}"]
    return [i for i in ids if i in known]


def blockers_of(cell: str, known: dict[str, tuple]) -> list[str]:
    """The AC ids a Blocked-by cell names: ids, ranges, and every AC of a named phase."""
    found = [i for m in REF_RE.finditer(cell) for i in _expand(m, known)]
    for m in PHASE_REF_RE.finditer(cell):
        for n in re.findall(r"\d+", m.group(1)):
            found += [i for i, v in known.items() if v[3] == int(n)]
    return list(dict.fromkeys(found))


def matrix_blockers(body: str, msg: str, acs: list[str],
                    known: dict[str, tuple]) -> list[str] | None:
    """The blockers the matrix gives the commit's ACs; None when one has no row."""
    rows = matrix_rows(body)
    needed: list[str] = []
    for ac in acs:
        found = False
        plain: list[str] = []
        qualified: list[tuple[str, list[str]]] = []
        for ac_cell, blocked in rows:
            for segment in ac_cell.split(","):
                seg = re.sub(r"\([^)]*\)", "", segment)
                hit = next((m for m in REF_RE.finditer(seg) if ac in _expand(m, known)), None)
                if hit is None:
                    continue
                found = True
                word = re.sub(r"[`*_]", "", seg[hit.end():]).strip().lower()
                if word:
                    qualified.append((word, blockers_of(blocked, known)))
                else:
                    plain.extend(blockers_of(blocked, known))
        if not found:
            return None
        named = [b for w, b in qualified if re.search(rf"\b{re.escape(w)}\b", msg, re.I)]
        if not named and not plain:
            named = [b for _, b in qualified]  # all qualified and none named: take them all
        needed += plain + [x for b in named for x in b]
    return list(dict.fromkeys(n for n in needed if n not in acs))


def parse_phase_acs(body: str) -> dict[int, list[tuple[bool, str, bool]]]:
    """Parse `### Phase N` sections and their `- [ ]`/`- [x]` checkboxes.

    Phase scope ends when a different `## ` section or a non-Phase `### ` heading
    appears, so Engineering Requirements / Cleanup Requirements / Quality
    Mantras (Tier B) are correctly excluded.

    dotfiles#495 FRAG-2 (AC 4.1): each AC carries an additional `is_self_gate`
    bool. True iff the line IMMEDIATELY PRECEDING the checkbox matches
    `^<!--\\s*self-gate-ac:\\s*.*-->\\s*$`. Self-gate ACs are recognised by
    main() as cadence-exempt (per AC 4.2). The return-type change is paired
    with the call-site unpack in main() in the same commit (AC 4.1 ATOMICITY
    REQUIREMENT — never stage parser ahead of caller).
    """
    phases: dict[int, list[tuple[bool, str, bool]]] = {}
    current = None
    prev_line = ""  # AC 4.1: tracks the immediately-preceding line for self-gate detection
    for line in body.split("\n"):
        if H2_RE.match(line) or OTHER_H3_RE.match(line):
            current = None
            prev_line = line
            continue
        m = PHASE_HEADING_RE.match(line)
        if m:
            current = int(m.group(1))
            phases.setdefault(current, [])
            prev_line = line
            continue
        if current is not None:
            cb = CHECKBOX_RE.match(line)
            if cb:
                is_self_gate = bool(SELF_GATE_TAG_RE.match(prev_line))
                phases[current].append((cb.group(1) == "x", cb.group(2), is_self_gate))
        prev_line = line
    return phases


def main() -> int:
    if len(sys.argv) < 2:
        return 0
    branch = get_branch()
    issue = issue_num_from_branch(branch)
    if issue is None:
        return 0

    # An unreadable message or a Phase value with no number stops the commit:
    # both used to return 0, which skipped the cadence check (#577 escalation).
    try:
        msg = Path(sys.argv[1]).read_text(encoding="utf-8")  # sst3-sec: justified: the commit-msg hook's own argv, read as text
        phase = phase_from_message(msg)
    except (OSError, UnicodeDecodeError, PhaseTrailerError) as exc:
        sys.stderr.write(f"sst3-phase-ac-cadence: cannot read the Phase trailer: {exc}\n")
        return 1
    if phase is None or phase <= 1:
        return 0

    body = fetch_issue_body(issue)
    if body is None:
        sys.stderr.write(
            f"sst3-phase-ac-cadence: gh issue view {issue} unavailable; "
            "skipping cadence check (graceful degrade)\n"
        )
        return 0

    phases = parse_phase_acs(body)
    if not phases:
        return 0

    known = {
        m.group(1): (checked, text, self_gate, p)
        for p, acs in phases.items()
        for checked, text, self_gate in acs
        if (m := AC_ID_RE.match(text))
    }
    named = acs_from_subject(msg)
    by_matrix = matrix_blockers(body, msg, named, known) if named else None
    if by_matrix is not None:
        open_blockers = [
            (known[b][3], known[b][1]) for b in by_matrix if not known[b][0] and not known[b][2]
        ]
        if not open_blockers:
            return 0
        sys.stderr.write(
            f"\nsst3-phase-ac-cadence: AP #20 Tier A violation — the Gating Matrix "
            f"blocks AC {', '.join(named)} on issue #{issue} until these are ticked:\n\n"
        )
        for p, text in open_blockers:
            preview = text[:100] + ("…" if len(text) > 100 else "")
            sys.stderr.write(f"  Phase {p}: [ ] {preview}\n")
        sys.stderr.write("\nBypass (genuine emergency only): SKIP=sst3-phase-ac-cadence\n\n")
        return 1

    open_priors: list[tuple[int, str]] = []
    for prior in prior_phases(body, phase):
        # AC 4.1 + 4.2 (dotfiles#495 FRAG-2): unpack the new 3-tuple
        # (checked, text, is_self_gate). ACs with is_self_gate=True are
        # treated as cadence-exempt — self-referential closure dependency
        # ACs (e.g. AC whose verification literal IS the Stage-5 sign-off of
        # the Issue containing them) MUST NOT block Phase-N+1 commits.
        for checked, text, is_self_gate in phases.get(prior, []):
            if not checked and not is_self_gate:
                open_priors.append((prior, text))

    if not open_priors:
        return 0

    sys.stderr.write(
        f"\nsst3-phase-ac-cadence: AP #20 Tier A violation — commit advances "
        f"to Phase {phase} but earlier phases on issue #{issue} have unchecked "
        "acceptance criteria"
        + (" (order from its `Implementation order:` line)" if phase in (implementation_order(body) or []) else "")
        + ":\n\n"
    )
    for p, text in open_priors:
        preview = text[:100] + ("…" if len(text) > 100 else "")
        sys.stderr.write(f"  Phase {p}: [ ] {preview}\n")
    sys.stderr.write(
        "\nClose each via mcp__github-checkbox__update_issue_checkbox with "
        "canonical evidence per dotfiles/reference/tool-selection-guide.md "
        "Example 2, then re-commit.\n"
        "\nBypass (genuine emergency only): "
        "SKIP=sst3-phase-ac-cadence git commit ...\n\n"
    )
    return 1


if __name__ == "__main__":
    sys.exit(main())
