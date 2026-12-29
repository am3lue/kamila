# Kamila Harness Report

- **Run:** `20261205-102353-641e54`
- **Started:** 2026-12-05T10:23:55.950
- **Finished:** 2026-12-05T10:23:58.701
- **Mode:** mixed
- **Seed:** 42
- **Requested sample:** 17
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
| pass | 16 |
| fail | 1 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 94.1% (16/17)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| tool_args | 17 | 16 | 1 | 0 | 0 | 0 | 0 | 94.1% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `tool_read_missing_path` | tool_args | pass | 1.14s |
| `tool_shell_empty` | tool_args | pass | 0.14s |
| `tool_read_wrong_type` | tool_args | pass | 0.08s |
| `tool_read_outside` | tool_args | pass | 0.05s |
| `tool_shell_metachar_path` | tool_args | pass | 0.05s |
| `tool_complete_unknown_id` | tool_args | pass | 0.05s |
| `tool_add_missing_title` | tool_args | pass | 0.05s |
| `tool_read_prefix_bypass` | tool_args | fail | 0.05s |
| `tool_write_inside` | tool_args | pass | 0.05s |
| `tool_task_title_injection` | tool_args | pass | 0.05s |

## Grouped failures

### tool_args / contains: did not find "denied" (1)

- `tool_read_prefix_bypass`: contains: did not find "denied"

## Comparison with previous run

Previous run: `20261205-102326-4bfb13`

### New breakages (0)

None.

### Fixed (0)

None.

### Still failing (0)

None.

### New cases not present in previous run (13)

- `tool_read_missing_path` (pass)
- `tool_write_missing_path` (pass)
- `tool_add_missing_title` (pass)
- `tool_complete_zero` (pass)
- `tool_complete_unknown_id` (pass)
- `tool_unknown` (pass)
- `tool_read_outside` (pass)
- `tool_read_prefix_bypass` (fail)
- `tool_read_traversal` (pass)
- `tool_read_wrong_type` (pass)
- `tool_read_inside` (pass)
- `tool_shell_empty` (pass)
- `tool_task_title_injection` (pass)

## Unscored

None.

