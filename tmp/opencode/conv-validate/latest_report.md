# Kamila Harness Report

- **Run:** `20261206-121600-43fb35`
- **Started:** 2026-12-06T12:16:02.885
- **Finished:** 2026-12-06T12:16:03.443
- **Mode:** mixed
- **Seed:** 1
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
| pass | 0 |
| fail | 0 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 3 |

**Pass rate (scored):** n/a (0/0)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| asking_for_advice | 1 | 0 | 0 | 0 | 0 | 0 | 1 | n/a |
| greetings_and_small_talk | 1 | 0 | 0 | 0 | 0 | 0 | 1 | n/a |
| language_culture_and_learning | 1 | 0 | 0 | 0 | 0 | 0 | 1 | n/a |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `conv_018` | greetings_and_small_talk | skipped | 0.0s |
| `conv_340` | language_culture_and_learning | skipped | 0.0s |
| `conv_250` | asking_for_advice | skipped | 0.0s |

## Grouped failures

No failures.
## Comparison with previous run

No previous completed run found.

## Unscored

None.

