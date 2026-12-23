"""
SST3 Limits Configuration
Single source of truth for all SST3 token and line limits.
Used by check-size-limits.py and pre-commit hooks
"""

# Folders that the auto-stage hook tracks. Single source of truth so the same
# list is consumed by auto-stage-tracked-folders.py and any future tooling
# that needs to know which "always-tracked" folders exist (#406 F1.14).
TRACKED_AUTOSTAGE_FOLDERS = ["SST3-metrics", "archive", "docs"]


# Caps (#590 AC 4.7): each SST3 key is the canon total measured after #590's last SST3 .md
# edit (2026-12-13), with no headroom, and the target equals the cap. check-size-limits.py
# exits 1 on every commit when a total is over its cap (> cap; at the cap passes). Raising
# a cap is an edit here in the same commit as the growth, and that commit's feedback
# `replaces:` line says why. CLAUDE_TEMPLATE.md counts from #590 Stage 5 (+4,847 tokens:
# the template counted, not growth; measured after #592); templates +4 for the uv .venv line;
# standards +6 for the "Other live sessions" rule and templates +72 for its CLAUDE_TEMPLATE
# pointer line; the total, re-measured after both, is 14 under its old cap (2026-12-13);
# standards and the total +26 for the CAPTCHA rule's prevention clause (#596, 2026-12-19) and
# +760 for the "Standard page parts" section, two operator rules (2026-12-22).
LIMITS = {
    "SST3_TOTAL_TARGET": 185396,
    "SST3_TOTAL_CAP": 185396,
    "SST3/workflow": 9662,
    "SST3/standards": 65794,
    "SST3/templates": 18407,
    "SST3/reference": 21471,
    ".claude/commands": 17123,
    "CLAUDE.md": 500  # lines, not tokens - user-specified limit
}


def is_token_limit(key):
    """Check if a limit is measured in tokens (vs lines)."""
    return key != "CLAUDE.md"


def count_tokens(text: str) -> int:
    """Approximate token count (chars / 4). Used by check-size-limits.py and suggest-pruning.py."""
    return len(text) // 4
