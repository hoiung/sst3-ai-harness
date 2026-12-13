<!-- stages: 4 -->
# Observability + Fail-Fast — Stage-4 Canonical

Two coupled invariants that fire AT WRITE TIME (not after first incident).

<!-- stages: 4 -->
## Observability invariants (AP #12)

Land every new component with the rules of STANDARDS.md "Observability — No Code Without Logs, Metrics, and Audit Trails". At write time also:

1. A log line carries the operation, the input shape (NOT the full input — PII risk) and the result class (success / known-failure / unknown-failure).
2. Metrics are wired into the runtime metrics export (Prometheus / OpenTelemetry / Postgres-backed counters — per repo), with durations as histograms (percentiles) and cache size as a gauge.
3. The audit log is separate from operational logs; it survives log rotation. <!-- c4:T19 --> A step with an external side effect (e.g. a publish or an API write) records the attempt before the effect and checks the live platform after any interrupt before retrying.

<!-- stages: 4 -->
## Fail-Fast invariants

- The rule: STANDARDS.md "Fail Fast, No Silent Fallbacks". At write time also:
- Every `except` clause names the exception class. Bare `except:` is forbidden.
- On error: log structured, emit metric, re-raise unless the function's contract is to swallow (and then the swallow is documented inline with WHY).
- Retry logic is explicit (jittered backoff, max attempts) and the final failure surface is loud.
- A loop over untrusted content asserts forward progress each iteration (its cursor, offset or remaining length strictly moves) and fails loud when it does not; a parser that stops advancing spins forever on the one input nobody tested.

<!-- stages: 4 -->
## Why coupled

Observability without fail-fast = silent failures showing all-green mid-incident. Fail-fast without observability = loud failures with no context (which call site, which input class). Together = loud failure with diagnosable context.

<!-- stages: 4 -->
## Cross-references

- `../../standards/STANDARDS.md` "Fail Fast, No Silent Fallbacks" + "Observability — No Code Without Logs, Metrics, and Audit Trails".
- `../../standards/ANTI-PATTERNS.md` AP #12 (No Observability) + AP #7 (Silent Fallbacks).
- `../../standards/stage-4/contract-verification.md` — the write-time invariants this section supplements.
