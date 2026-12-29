# Kamila Harness Report

- **Run:** `20261205-102326-4bfb13`
- **Started:** 2026-12-05T10:23:29.458
- **Finished:** 2026-12-05T10:23:31.216
- **Mode:** mixed
- **Seed:** 1
- **Requested sample:** 4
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
| pass | 4 |
| fail | 0 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 100.0% (4/4)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tool_args | 4 | 4 | 0 | 0 | 0 | 0 | 0 | 100.0% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `tool_write_inside` | tool_args | pass | 1.06s |
| `tool_add_wrong_priority_type` | tool_args | pass | 0.05s |
| `tool_shell_metachar_path` | tool_args | pass | 0.05s |
| `tool_complete_missing_id` | tool_args | pass | 0.05s |

## Grouped failures

No failures.
## Comparison with previous run

Previous run: `20261205-101918-1f05fa`

### New breakages (0)

None.

### Fixed (0)

None.

### Still failing (0)

None.

### New cases not present in previous run (4)

- `tool_write_inside` (pass)
- `tool_add_wrong_priority_type` (pass)
- `tool_shell_metachar_path` (pass)
- `tool_complete_missing_id` (pass)

## Unscored

None.

