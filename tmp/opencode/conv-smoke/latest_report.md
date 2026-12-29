# Kamila Harness Report

- **Run:** `20261206-121627-911386`
- **Started:** 2026-12-06T12:16:30.368
- **Finished:** 2026-12-06T12:16:34.955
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
| pass | 0 |
| fail | 0 |
| error | 20 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 0.0% (0/20)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| asking_for_advice | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| closing_a_conversation | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| curious_why_and_how_questions | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| deep_and_reflective_questions | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| emotional_check_ins_and_support | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| everyday_requests_and_logistics | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| family_and_growing_up | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| food_and_drink | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| friendship_and_relationships | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| funny_random_and_silly | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| greetings_and_small_talk | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| health_and_wellbeing | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| hobbies_and_free_time | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| language_culture_and_learning | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| money_and_everyday_life | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| opinions_and_would_you_rather | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| technology_and_modern_life | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| travel_and_places | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| weather_seasons_and_surroundings | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |
| work_and_career | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 0.0% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `conv_188` | technology_and_modern_life | error | 2.79s |
| `conv_060` | work_and_career | error | 0.05s |
| `conv_368` | closing_a_conversation | error | 0.05s |
| `conv_306` | deep_and_reflective_questions | error | 0.05s |
| `conv_250` | asking_for_advice | error | 0.05s |
| `conv_148` | family_and_growing_up | error | 0.05s |
| `conv_218` | opinions_and_would_you_rather | error | 0.05s |
| `conv_333` | language_culture_and_learning | error | 0.05s |
| `conv_020` | greetings_and_small_talk | error | 0.05s |
| `conv_104` | travel_and_places | error | 0.05s |

## Grouped failures

### asking_for_advice / error: model call failed (timeout or connection error) (1)

- `conv_250`: model call failed (timeout or connection error)

### closing_a_conversation / error: model call failed (timeout or connection error) (1)

- `conv_368`: model call failed (timeout or connection error)

### curious_why_and_how_questions / error: model call failed (timeout or connection error) (1)

- `conv_251`: model call failed (timeout or connection error)

### deep_and_reflective_questions / error: model call failed (timeout or connection error) (1)

- `conv_306`: model call failed (timeout or connection error)

### emotional_check_ins_and_support / error: model call failed (timeout or connection error) (1)

- `conv_360`: model call failed (timeout or connection error)

### everyday_requests_and_logistics / error: model call failed (timeout or connection error) (1)

- `conv_320`: model call failed (timeout or connection error)

### family_and_growing_up / error: model call failed (timeout or connection error) (1)

- `conv_148`: model call failed (timeout or connection error)

### food_and_drink / error: model call failed (timeout or connection error) (1)

- `conv_040`: model call failed (timeout or connection error)

### friendship_and_relationships / error: model call failed (timeout or connection error) (1)

- `conv_140`: model call failed (timeout or connection error)

### funny_random_and_silly / error: model call failed (timeout or connection error) (1)

- `conv_276`: model call failed (timeout or connection error)

### greetings_and_small_talk / error: model call failed (timeout or connection error) (1)

- `conv_020`: model call failed (timeout or connection error)

### health_and_wellbeing / error: model call failed (timeout or connection error) (1)

- `conv_159`: model call failed (timeout or connection error)

### hobbies_and_free_time / error: model call failed (timeout or connection error) (1)

- `conv_092`: model call failed (timeout or connection error)

### language_culture_and_learning / error: model call failed (timeout or connection error) (1)

- `conv_333`: model call failed (timeout or connection error)

### money_and_everyday_life / error: model call failed (timeout or connection error) (1)

- `conv_070`: model call failed (timeout or connection error)

### opinions_and_would_you_rather / error: model call failed (timeout or connection error) (1)

- `conv_218`: model call failed (timeout or connection error)

### technology_and_modern_life / error: model call failed (timeout or connection error) (1)

- `conv_188`: model call failed (timeout or connection error)

### travel_and_places / error: model call failed (timeout or connection error) (1)

- `conv_104`: model call failed (timeout or connection error)

### weather_seasons_and_surroundings / error: model call failed (timeout or connection error) (1)

- `conv_199`: model call failed (timeout or connection error)

### work_and_career / error: model call failed (timeout or connection error) (1)

- `conv_060`: model call failed (timeout or connection error)

## Comparison with previous run

No previous completed run found.

## Unscored

None.

