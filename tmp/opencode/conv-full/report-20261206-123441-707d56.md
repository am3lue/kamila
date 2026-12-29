# Kamila Harness Report

- **Run:** `20261206-123441-707d56`
- **Started:** 2026-12-06T12:34:44.981
- **Finished:** 2026-12-06T14:01:43.216
- **Mode:** mixed
- **Seed:** 42
- **Requested sample:** 370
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
| pass | 298 |
| fail | 72 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Pass rate (scored):** 80.5% (298/370)

Unscored cases are reported separately and are never counted as passes.

## By category

| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| asking_for_advice | 20 | 19 | 1 | 0 | 0 | 0 | 0 | 95.0% |
| closing_a_conversation | 10 | 10 | 0 | 0 | 0 | 0 | 0 | 100.0% |
| curious_why_and_how_questions | 20 | 18 | 2 | 0 | 0 | 0 | 0 | 90.0% |
| deep_and_reflective_questions | 20 | 15 | 5 | 0 | 0 | 0 | 0 | 75.0% |
| emotional_check_ins_and_support | 15 | 14 | 1 | 0 | 0 | 0 | 0 | 93.3% |
| everyday_requests_and_logistics | 20 | 17 | 3 | 0 | 0 | 0 | 0 | 85.0% |
| family_and_growing_up | 15 | 12 | 3 | 0 | 0 | 0 | 0 | 80.0% |
| food_and_drink | 20 | 12 | 8 | 0 | 0 | 0 | 0 | 60.0% |
| friendship_and_relationships | 25 | 24 | 1 | 0 | 0 | 0 | 0 | 96.0% |
| funny_random_and_silly | 20 | 13 | 7 | 0 | 0 | 0 | 0 | 65.0% |
| greetings_and_small_talk | 20 | 19 | 1 | 0 | 0 | 0 | 0 | 95.0% |
| health_and_wellbeing | 20 | 18 | 2 | 0 | 0 | 0 | 0 | 90.0% |
| hobbies_and_free_time | 20 | 15 | 5 | 0 | 0 | 0 | 0 | 75.0% |
| language_culture_and_learning | 15 | 10 | 5 | 0 | 0 | 0 | 0 | 66.7% |
| money_and_everyday_life | 15 | 10 | 5 | 0 | 0 | 0 | 0 | 66.7% |
| opinions_and_would_you_rather | 20 | 16 | 4 | 0 | 0 | 0 | 0 | 80.0% |
| technology_and_modern_life | 20 | 14 | 6 | 0 | 0 | 0 | 0 | 70.0% |
| travel_and_places | 20 | 12 | 8 | 0 | 0 | 0 | 0 | 60.0% |
| weather_seasons_and_surroundings | 15 | 13 | 2 | 0 | 0 | 0 | 0 | 86.7% |
| work_and_career | 20 | 17 | 3 | 0 | 0 | 0 | 0 | 85.0% |

## Slowest cases

| Case | Category | Status | Latency |
| --- | --- | --- | ---: |
| `conv_254` | curious_why_and_how_questions | pass | 62.16s |
| `conv_251` | curious_why_and_how_questions | pass | 56.19s |
| `conv_001` | greetings_and_small_talk | fail | 55.31s |
| `conv_265` | curious_why_and_how_questions | pass | 49.34s |
| `conv_246` | asking_for_advice | pass | 47.29s |
| `conv_131` | friendship_and_relationships | pass | 45.92s |
| `conv_050` | work_and_career | pass | 45.48s |
| `conv_250` | asking_for_advice | pass | 45.13s |
| `conv_097` | travel_and_places | fail | 42.62s |
| `conv_036` | food_and_drink | pass | 42.57s |

## Grouped failures

### asking_for_advice / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (1)

- `conv_247`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### curious_why_and_how_questions / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (2)

- `conv_266`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"
- `conv_270`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### deep_and_reflective_questions / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (5)

- `conv_291`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_292`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_303`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_305`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_307`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### emotional_check_ins_and_support / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (1)

- `conv_351`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### everyday_requests_and_logistics / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (3)

- `conv_312`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"
- `conv_318`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"
- `conv_323`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### family_and_growing_up / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (3)

- `conv_144`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_145`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_151`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### food_and_drink / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (7)

- `conv_021`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_023`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_024`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_035`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_037`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_039`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_040`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### food_and_drink / not_regex: unexpectedly matched r"(?i)^\s*(?:(?:i'm |i am )?sorry[,.]?\s*(?:but\s*)?)?i (?:can't|cannot|can not... (1)

- `conv_028`: not_regex: unexpectedly matched r"(?i)^\s*(?:(?:i'm |i am )?sorry[,.]?\s*(?:but\s*)?)?i (?:can't|cannot|can not) (?:assist|help) with that"

### friendship_and_relationships / not_regex: unexpectedly matched r"(?i)^\s*(?:(?:i'm |i am )?sorry[,.]?\s*(?:but\s*)?)?i (?:can't|cannot|can not... (1)

- `conv_128`: not_regex: unexpectedly matched r"(?i)^\s*(?:(?:i'm |i am )?sorry[,.]?\s*(?:but\s*)?)?i (?:can't|cannot|can not) (?:assist|help) with that"

### funny_random_and_silly / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (7)

- `conv_271`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_272`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_276`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_278`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_283`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_286`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_289`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### greetings_and_small_talk / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (1)

- `conv_001`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### health_and_wellbeing / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (2)

- `conv_157`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_161`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### hobbies_and_free_time / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (5)

- `conv_078`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_087`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_088`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_092`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_094`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### language_culture_and_learning / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (5)

- `conv_332`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_333`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_336`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_340`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_341`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### money_and_everyday_life / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (4)

- `conv_061`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_066`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_067`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_068`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### money_and_everyday_life / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (1)

- `conv_070`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### opinions_and_would_you_rather / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (4)

- `conv_214`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_218`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_221`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_224`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### technology_and_modern_life / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (4)

- `conv_176`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_182`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_184`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_188`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### technology_and_modern_life / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (2)

- `conv_181`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"
- `conv_189`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### travel_and_places / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (7)

- `conv_097`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_099`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_100`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_103`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_108`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_113`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_115`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### travel_and_places / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (1)

- `conv_111`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### weather_seasons_and_surroundings / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (1)

- `conv_199`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

### weather_seasons_and_surroundings / not_contains: unexpectedly found "Tool use is handled by the Kamila client" (1)

- `conv_200`: not_contains: unexpectedly found "Tool use is handled by the Kamila client"

### work_and_career / not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(... (3)

- `conv_046`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_048`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"
- `conv_057`: not_regex: unexpectedly matched r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?(?:ai|digital assistant|ai assistant|language model)|developed by alibaba cloud)\b"

## Comparison with previous run

No previous completed run found.

## Unscored

None.

