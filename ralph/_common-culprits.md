# Ralph Review — Shared 5-Culprits Reference (#406 F3.4)

> **Architectural design**: Each Ralph tier scans for the same 5 patterns at *increasing depth*. The depth-layering is intentional (per ANTI-PATTERNS.md #8 + Verified Intentional Design). This file holds the shared framing so the category numbers and names stay in sync; each tier file keeps its own depth-appropriate bullets.

## The 5 Categories

Each tier checks these patterns. Bullets in the per-tier files differ by depth, not by category.

| # | Category | Surface (Sonnet) | Logic (Sonnet) | Architectural (Opus) |
|---|---|---|---|---|
| 1 | Duplicate Code (DRY/Modularity) | Visible copy-paste | Same logic in N files | Same pattern implemented differently |
| 2 | On-the-fly Calculations (Hardcoded Settings) | Magic numbers in calculations | Inline business formulas | Calculation constants varying by env |
| 3 | Hardcoded Settings | Embedded URLs/paths/credentials | R-multiples, percentages, timeouts | User-configurable values in code |
| 4 | Obsolete/Dead Code (LMCE) | Commented-out blocks, dead TODOs | Never-called functions, unused imports | Modules never instantiated, dead endpoints |
| 5 | Silent Fallbacks (Fail Fast) | `catch{}` swallow, `\|\| default` | `.get(k, {})` chains, `try/except: pass` | Cascading defaults masking root cause |
| 6 | State-Machine Mutation Correctness (Conditional) | Visible counter / flag / enum mutations | Mutation-site trace, exactly-once semantics, try/except double-mutation | Authority duplication across modules, concurrent-safety primitives present |

## Tier Files
- `sonnet-review.md` — surface and logic-trace checks
- `opus-review.md` — architectural checks
- (`haiku-review.md` is the published sst3-skills plugin's surface checklist; SST3 does not dispatch it.)

## Rule
Tier-specific bullet content lives in the tier files. The category numbers/names live HERE — change them once, propagate by re-reading.

## Not a culprit: a missing cap
No tier reports a missing limit on coverage (pages, items, areas or results read) or on flat-rate Claude subscription usage: STANDARDS.md "Caps and limits". A limit the diff keeps with no reason written beside it is Category 3 (Hardcoded Settings).
