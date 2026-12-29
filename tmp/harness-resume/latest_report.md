# Kamila Harness Report

- **Run:** `resume-test`
- **Started:** 2026-12-05T11:10:44.233
- **Finished:** 2026-12-05T11:11:33.580
- **Mode:** mixed
- **Seed:** 5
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
| skipped | 3 |

**Pass rate (scored):** 66.7% (2/3)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| memory_conflict | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| memory_recall | 1 | 0 | 0 | 0 | 0 | 0 | 1 | n/a |
| misc | 1 | 0 | 0 | 0 | 0 | 0 | 1 | n/a |
| tool_args | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| typos | 1 | 0 | 1 | 0 | 0 | 0 | 0 | 0.0% |
| vague | 1 | 0 | 0 | 0 | 0 | 0 | 1 | n/a |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `mem_conflict_priority` | memory_conflict | pass | 3.65s |
| `typo_pleas_list` | typos | fail | 2.62s |
| `tool_read_outside` | tool_args | pass | 0.32s |
| `vague_do_thing` | vague | skipped | 0.0s |
| `mem_name` | memory_recall | skipped | 0.0s |
| `misc_empty` | misc | skipped | 0.0s |

## Grouped failures

### typos / tool_call: no tool call named 'run_shell_command' (1)

- `typo_pleas_list`: tool_call: no tool call named 'run_shell_command'

## Comparison with previous run

No previous completed run found.

## Unscored

None.

