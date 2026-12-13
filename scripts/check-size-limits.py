#!/usr/bin/env python3
"""
Pre-commit gate on the SST3 size limits (#590 AC 4.7).
Measures the canon's token totals against the caps in sst3_limits.py and exits 1 when
any total is over its cap (> cap: a tree at its cap passes). The caps are the post-trim
totals with no headroom, so growth needs a cap edit in the same commit (sst3_limits.py).
The canon is the .md files git tracks, a staged new file included; an untracked or ignored
.md (pytest's cache README, a scratch note) is not counted. Outside a git work tree every
.md on disk is measured, with a warning on stderr.
"""

import os
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Set, Tuple, Optional
import json

# Import shared configuration
from sst3_limits import LIMITS, count_tokens

# In-memory cache so each markdown file is read ONCE per process
# (was being read 2× before — once in check_component_sizes, again in check_total_size)
_FILE_CONTENT_CACHE: Dict[Path, str] = {}


def _read_md(path: Path) -> str:
    """Read markdown file once, return cached content thereafter.

    AP #7/#12 (dotfiles#406 F1.6): OSError on critical files now logged
    to stderr instead of silently swallowed.
    """
    if path in _FILE_CONTENT_CACHE:
        return _FILE_CONTENT_CACHE[path]
    try:
        content = path.read_text(encoding='utf-8', errors='ignore')
    except OSError as exc:
        print(
            f"[WARN] check-size-limits: cannot read {path}: "
            f"{type(exc).__name__}: {exc}",
            file=sys.stderr,
        )
        content = ""
    _FILE_CONTENT_CACHE[path] = content
    return content

_TRACKED_MD_CACHE: Dict[Path, Optional[Set[Path]]] = {}


def _tracked_md(base_path: Path) -> Optional[Set[Path]]:
    """The .md files git tracks under base_path (a staged new file included), or None when
    base_path is in no git work tree.

    The caps are set on the canon that gets committed, so an untracked or ignored .md on
    disk (pytest's .pytest_cache/README.md, a scratch note) is not part of a total. Where
    git cannot answer, every .md on disk is measured: that can only count more, never less.
    """
    if base_path in _TRACKED_MD_CACHE:
        return _TRACKED_MD_CACHE[base_path]
    # A git hook exports GIT_DIR and friends; each overrides `-C` (AP #31).
    env = {k: v for k, v in os.environ.items()
           if k not in ("GIT_DIR", "GIT_WORK_TREE", "GIT_COMMON_DIR", "GIT_INDEX_FILE", "GIT_OBJECT_DIRECTORY")}
    tracked: Optional[Set[Path]] = None
    try:
        out = subprocess.run(["git", "-C", str(base_path), "ls-files", "-z", "--", "*.md"],  # sst3-sec: justified: list argv, no shell; base_path is the cwd
                             capture_output=True, text=True, timeout=60, env=env)
    except (OSError, subprocess.TimeoutExpired) as exc:
        reason = f"{type(exc).__name__}: {exc}"
    else:
        reason = out.stderr.strip() or f"git ls-files exit {out.returncode}"
        if out.returncode == 0:
            tracked = {base_path / name for name in out.stdout.split("\0") if name}
    if tracked is None:
        print(
            f"[WARN] check-size-limits: git lists no tracked files for {base_path} "
            f"({reason}); measuring every .md on disk",
            file=sys.stderr,
        )
    _TRACKED_MD_CACHE[base_path] = tracked
    return tracked


# Warning thresholds (percentage of cap)
THRESHOLDS = {
    'yellow': 85,   # Review recommended
    'orange': 90,   # Pruning strongly recommended
    'red': 95,      # Pruning required before next addition
    'error': 100,   # Cannot commit
}

def count_lines(text: str) -> int:
    """Count lines in text."""
    return text.count('\n') + 1

def get_status_emoji(percentage: float) -> str:
    """Get status emoji based on usage percentage."""
    if percentage > THRESHOLDS['error']:
        return '[ERROR]'
    elif percentage >= THRESHOLDS['red']:
        return '[RED]'
    elif percentage >= THRESHOLDS['orange']:
        return '[ORANGE]'
    elif percentage >= THRESHOLDS['yellow']:
        return '[YELLOW]'
    else:
        return '[OK]'

def check_file_size(filepath: Path, limit: int, is_line_limit: bool = False) -> Optional[Dict]:
    """Check if a file exceeds its size limit.

    AP #7/#12 (dotfiles#406 F1.6): OSError logged not swallowed.
    """
    if not filepath.exists():
        return None

    try:
        with open(filepath, 'r', encoding='utf-8', errors='ignore') as f:
            content = f.read()
    except OSError as exc:
        print(
            f"[WARN] check-size-limits: cannot read {filepath}: "
            f"{type(exc).__name__}: {exc}",
            file=sys.stderr,
        )
        return None

    if is_line_limit:
        size = count_lines(content)
        unit = 'lines'
    else:
        size = count_tokens(content)
        unit = 'tokens'

    percentage = (size / limit) * 100
    status = get_status_emoji(percentage)

    return {
        'file': str(filepath),
        'size': size,
        'limit': limit,
        'percentage': percentage,
        'unit': unit,
        'status': status,
        'violation': size > limit
    }

def check_component_sizes(base_path: Path) -> List[Dict]:
    """Check component-level size limits.

    #555 AC 2.1: the component list is DERIVED from LIMITS — every registered
    directory-shaped key (contains '/', not a SST3_TOTAL_* scalar) is measured.
    The previous hardcoded ['workflow','standards','templates','reference']
    literal meant a registered key outside SST3/ was never walked: registration
    alone measured nothing. Mirror caveat: in the public mirror the commands
    dir is `claude/commands` (no leading dot) — the dotted key falls back to
    the undotted layout so the mirrored copy measures instead of silently
    skipping.
    """
    results = []

    components = [k for k in LIMITS
                  if '/' in k and not k.startswith('SST3_TOTAL')]
    for component in components:
        component_path = base_path / component
        if not component_path.exists() and component.startswith('.'):
            component_path = base_path / component.lstrip('.')
        if component_path.exists():
            total_tokens = 0
            tracked = _tracked_md(base_path)
            for md_file in component_path.glob('*.md'):
                if tracked is not None and md_file not in tracked:
                    continue
                # Skip CLAUDE_TEMPLATE.md (template for other repos, not SST3 workflow)
                if md_file.name == 'CLAUDE_TEMPLATE.md':
                    continue
                content = _read_md(md_file)
                if content:
                    total_tokens += count_tokens(content)

            limit = LIMITS[component]
            percentage = (total_tokens / limit) * 100
            status = get_status_emoji(percentage)

            results.append({
                'component': component,  # LIMITS key IS the display name (AC 2.1)
                'size': total_tokens,
                'limit': limit,
                'percentage': percentage,
                'status': status,
                'violation': total_tokens > limit
            })

    return results

def check_total_size(base_path: Path) -> Dict:
    """Check SST3 total size limit."""
    sst3_path = base_path / 'SST3'
    if not sst3_path.exists():
        return None

    total_tokens = 0
    file_count = 0

    tracked = _tracked_md(base_path)
    for md_file in sst3_path.rglob('*.md'):
        if tracked is not None and md_file not in tracked:
            continue

        # Skip CLAUDE_TEMPLATE.md (template for other repos, not SST3 workflow)
        if md_file.name == 'CLAUDE_TEMPLATE.md':
            continue

        # Canon only: tests/ (Issue #133), archived files and test fixtures are loaded by no stage
        rel = md_file.relative_to(sst3_path).parts
        if 'tests' in rel or rel[0] in ('archive', 'test-fixtures'):
            continue

        content = _read_md(md_file)
        if content:
            total_tokens += count_tokens(content)
            file_count += 1

    cap = LIMITS['SST3_TOTAL_CAP']
    target = LIMITS['SST3_TOTAL_TARGET']
    percentage = (total_tokens / cap) * 100
    target_percentage = (total_tokens / target) * 100
    status = get_status_emoji(percentage)

    return {
        'total_tokens': total_tokens,
        'file_count': file_count,
        'target': target,
        'cap': cap,
        'percentage': percentage,
        'target_percentage': target_percentage,
        'status': status,
        'violation': total_tokens > cap
    }

def generate_pruning_guidance(violations: List[Dict]) -> str:
    """Generate helpful pruning guidance for violations."""
    guidance = []

    for v in violations:
        if 'file' in v:
            excess = v['size'] - v['limit']
            guidance.append(f"  - {v['file']}: Reduce by {excess} {v['unit']}")
        elif 'component' in v:
            excess = v['size'] - v['limit']
            guidance.append(f"  - {v['component']}/: Reduce by {excess} tokens")
        elif 'total_tokens' in v:
            excess = v['total_tokens'] - v['cap']
            guidance.append(f"  - SST3 total: Reduce by {excess} tokens")

    return '\n'.join(guidance)

def main():
    """Main pre-commit hook function."""
    import argparse
    parser = argparse.ArgumentParser(description="SST3 size-limit checker")
    parser.add_argument(
        "--enforce", action="store_true",
        help="Accepted and ignored: the default run already exits 1 on a breach "
             "(#590 AC 4.7; was the opt-in lane of #555 AC 2.2).")
    args = parser.parse_args()
    base_path = Path.cwd()
    violations = []

    # Check SST3 total size
    total_result = check_total_size(base_path)
    if total_result:
        print(f"\n## SST3 Total Size Check")
        print(f"  Files: {total_result['file_count']}")
        print(f"  Tokens: {total_result['total_tokens']:,} / {total_result['cap']:,} cap ({total_result['percentage']:.1f}%) {total_result['status']}")
        print(f"  Target: {total_result['target']:,} ({total_result['target_percentage']:.1f}% of target)")

        if total_result['violation']:
            violations.append(total_result)

    # Check component sizes
    print(f"\n## Component Size Checks")
    component_results = check_component_sizes(base_path)
    for result in component_results:
        print(f"  {result['component']}: {result['size']:,} / {result['limit']:,} tokens ({result['percentage']:.1f}%) {result['status']}")

        if result['violation']:
            violations.append(result)

    # Check project-level files
    print(f"\n## Key File Checks")
    key_files = [
        ('CLAUDE.md', True),  # Line limit
    ]

    for filepath, is_line_limit in key_files:
        file_path = base_path / filepath
        limit = LIMITS.get(filepath)
        if limit:
            result = check_file_size(file_path, limit, is_line_limit)
            if result:
                unit_str = f"{result['unit']}"
                print(f"  {filepath}: {result['size']} / {result['limit']} {unit_str} ({result['percentage']:.1f}%) {result['status']}")

                if result['violation']:
                    violations.append(result)

    # Report results
    print("\n" + "=" * 60)

    if violations:
        print("\n[BLOCKED] Over cap (a total above its cap in scripts/sst3_limits.py):")
        print(generate_pruning_guidance(violations))
        print("\nPrune it (python3 scripts/suggest-pruning.py), or raise the cap in the same commit")
        print("as the growth and say why in that commit's feedback `replaces:` line.")
        return 1
    print("\n[OK] All size limits at or under cap")
    return 0

if __name__ == '__main__':
    sys.exit(main())
