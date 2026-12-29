# Kamila Harness Report

- **Run:** `20261205-120840-ea1fe0`
- **Started:** 2026-12-05T12:08:42.892
- **Finished:** 2026-12-05T12:13:23.724
- **Mode:** mixed
- **Seed:** 42
- **Requested sample:** 10
- **Timeout:** 180.0s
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
| pass | 1 |
| fail | 9 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 10.0% (1/10)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| error_recovery | 1 | 0 | 1 | 0 | 0 | 0 | 0 | 0.0% |
| memory | 1 | 0 | 1 | 0 | 0 | 0 | 0 | 0.0% |
| parallel | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| planning | 2 | 0 | 2 | 0 | 0 | 0 | 0 | 0.0% |
| reasoning | 2 | 0 | 2 | 0 | 0 | 0 | 0 | 0.0% |
| tool_chaining | 2 | 0 | 2 | 0 | 0 | 0 | 0 | 0.0% |
| tool_selection | 1 | 0 | 1 | 0 | 0 | 0 | 0 | 0.0% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `agentic_06_conditional_logic` | reasoning | fail | 109.46s |
| `agentic_07_task_decomposition` | planning | fail | 42.12s |
| `agentic_09_self_correction` | reasoning | fail | 39.67s |
| `agentic_10_tool_selection` | tool_selection | fail | 30.62s |
| `agentic_05_error_recovery` | error_recovery | fail | 30.51s |
| `agentic_03_multi_step_memory` | memory | fail | 26.68s |
| `agentic_01_read_then_write` | tool_chaining | fail | 0.97s |
| `agentic_02_list_then_read` | tool_chaining | fail | 0.05s |
| `agentic_08_parallel_tools` | parallel | pass | 0.05s |
| `agentic_04_plan_and_execute` | planning | fail | 0.05s |

## Grouped failures

### error_recovery / tool_call: no tool call named 'read_file' (1)

- `agentic_05_error_recovery`: tool_call: no tool call named 'read_file'

### memory / tool_call: no tool call named 'add_task' (1)

- `agentic_03_multi_step_memory`: tool_call: no tool call named 'add_task'

### planning / tool_call: tool name matched but arguments did not: write_file: argument 'file_path' = "plan: 1) Create a file ... (1)

- `agentic_04_plan_and_execute`: tool_call: tool name matched but arguments did not: write_file: argument 'file_path' = "plan: 1) Create a file ~/Desktop/step1.txt", expected "~/Desktop/step1.txt"

### planning / tool_call: no tool call named 'add_task' (1)

- `agentic_07_task_decomposition`: tool_call: no tool call named 'add_task'

### reasoning / tool_call: no tool call named 'write_file' (1)

- `agentic_09_self_correction`: tool_call: no tool call named 'write_file'

### reasoning / tool_call: no tool call named 'read_file' (1)

- `agentic_06_conditional_logic`: tool_call: no tool call named 'read_file'

### tool_chaining / tool_call: no tool call named 'list_files' (1)

- `agentic_02_list_then_read`: tool_call: no tool call named 'list_files'

### tool_chaining / tool_call: tool name matched but arguments did not: read_file: argument 'file_path' = "~/Desktop/test_input.txt... (1)

- `agentic_01_read_then_write`: tool_call: tool name matched but arguments did not: read_file: argument 'file_path' = "~/Desktop/test_input.txt, then write its contents in reverse to ~/Desktop/test_output.txt", expected "~/Desktop/test_input.txt"

### tool_selection / tool_call: no tool call named 'list_files' (1)

- `agentic_10_tool_selection`: tool_call: no tool call named 'list_files'

## Comparison with previous run

No previous completed run found.

## Unscored

None.

