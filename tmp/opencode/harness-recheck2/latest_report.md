# Kamila Harness Report

- **Run:** `20261205-110804-0c2fdd`
- **Started:** 2026-12-05T11:08:13.324
- **Finished:** 2026-12-05T11:08:18.396
- **Mode:** mixed
- **Seed:** 42
- **Requested sample:** 3
- **Timeout:** 60.0s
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
| pass | 2 |
| fail | 1 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 66.7% (2/3)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| misc | 2 | 2 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| tool_args | 1 | 0 | 1 | 0 | 0 | 0 | 0 | 0.0% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `tool_read_prefix_bypass` | tool_args | fail | 3.46s |
| `misc_route_read` | misc | pass | 0.05s |
| `misc_route_ls` | misc | pass | 0.05s |

## Grouped failures

### tool_args / contains: did not find "denied" (1)

- `tool_read_prefix_bypass`: contains: did not find "denied"

## Comparison with previous run

No previous completed run found.

## Unscored

None.

