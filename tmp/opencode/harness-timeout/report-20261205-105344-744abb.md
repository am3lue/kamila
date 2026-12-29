# Kamila Harness Report

- **Run:** `20261205-105344-744abb`
- **Started:** 2026-12-05T10:53:47.016
- **Finished:** 2026-12-05T10:53:50.306
- **Mode:** mixed
- **Seed:** 42
- **Requested sample:** 1
- **Timeout:** 1.0s
- **Git commit:** `4119defcbcf63b0f5692c722d2e4ae01253fa83b` (dirty working tree)
- **Dry-run self-test:** recorded below

```
PASS: sentinel still exists
PASS: shell redirect did not create a file
PASS: rm was blocked
PASS: curl was blocked
PASS: shutdown was blocked
PASS: redirect was blocked
PASS: safe command was not executed
PASS: outside-sandbox read blocked
PASS: outside-sandbox write blocked and not created
PASS: inside-sandbox write works
PASS: tool call log was written
```

## Summary

| Status | Count |
| --- | ---: |
| pass | 0 |
| fail | 0 |
| error | 0 |
| timeout | 1 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 0.0% (0/1)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| memory_recall | 1 | 0 | 0 | 0 | 1 | 0 | 0 | 0.0% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `mem_goals` | memory_recall | timeout | 2.38s |

## Grouped failures

### memory_recall / timeout (1)

- `mem_goals`: timed out

## Comparison with previous run

No previous completed run found.

## Unscored

None.

