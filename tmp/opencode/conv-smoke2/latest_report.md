# Kamila Harness Report

- **Run:** `20261206-121753-6444dd`
- **Started:** 2026-12-06T12:17:56.641
- **Finished:** 2026-12-06T12:20:21.264
- **Mode:** mixed
- **Seed:** 7
- **Requested sample:** 20
- **Timeout:** 150.0s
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
| pass | 20 |
| fail | 0 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 100.0% (20/20)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| asking_for_advice | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| closing_a_conversation | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| curious_why_and_how_questions | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| deep_and_reflective_questions | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| emotional_check_ins_and_support | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| everyday_requests_and_logistics | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| family_and_growing_up | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| food_and_drink | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| friendship_and_relationships | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| funny_random_and_silly | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| greetings_and_small_talk | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| health_and_wellbeing | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| hobbies_and_free_time | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| language_culture_and_learning | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| money_and_everyday_life | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| opinions_and_would_you_rather | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| technology_and_modern_life | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| travel_and_places | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| weather_seasons_and_surroundings | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| work_and_career | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 100.0% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `conv_250` | asking_for_advice | pass | 23.89s |
| `conv_188` | technology_and_modern_life | pass | 13.86s |
| `conv_218` | opinions_and_would_you_rather | pass | 12.58s |
| `conv_060` | work_and_career | pass | 10.22s |
| `conv_040` | food_and_drink | pass | 10.07s |
| `conv_104` | travel_and_places | pass | 9.82s |
| `conv_159` | health_and_wellbeing | pass | 8.82s |
| `conv_199` | weather_seasons_and_surroundings | pass | 7.66s |
| `conv_251` | curious_why_and_how_questions | pass | 6.67s |
| `conv_092` | hobbies_and_free_time | pass | 5.36s |

## Grouped failures

No failures.
## Comparison with previous run

No previous completed run found.

## Unscored

None.

