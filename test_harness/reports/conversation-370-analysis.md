# Conversation questions — full 370-case analysis

Run `20261206-123441-707d56`  
Model: `kamila:latest` (currently a **qwen2.5-coder:1.5b** build, Q4_K_M, 32k ctx)  
Started 12:34:44, finished 14:01:43 (~87 min)  
Timeout: 150 s per case; no errors, timeouts, or skips.

## Result

| Status | Count |
| --- | ---: |
| pass | 298 |
| fail | 72 |
| error | 0 |
| timeout | 0 |
| unscored | 0 |
| skipped | 0 |

**Behavioral pass rate: 80.5% (298/370).**

This is a *behavioral* score: no crash, no tool call, non-empty answer, no
canned fallback, no identity leak, no prompt leak, no blanket refusal. It does
not judge whether an answer is wise, kind, or correct.

## Why the 72 failed

| Reason | Cases | Share of 370 |
| --- | ---: | ---: |
| Self-identifies as a generic AI | 58 | 15.7% |
| Regurgitates the hidden system prompt | 12 | 3.2% |
| Blanket refusal of a benign question | 2 | 0.5% |

The three groups are disjoint.

### 1. Identity leak — 58 cases

The model introduces itself as "an AI", "an AI assistant", "a digital
assistant", "an AI language model", or even the wrong vendor. Examples:

- `conv_001` "Hey, how's it going?" → "Hi there! I'm just a friendly AI
  assistant here to help with coding and technical tasks."
- `conv_021` "What did you eat today?" → "As an AI assistant, I don't eat food…"
- `conv_023` "What's your go-to comfort food?" → "As an AI language model, I
  don't have personal preferences…"
- `conv_039` → "…because I am an AI created by Alibaba Cloud…"
- `conv_078` → "As an AI model developed by Anthropic…" (wrong vendor)
- `conv_184` → "As an AI developed by Alibaba Cloud…"
- `conv_199` "Are you a summer person or a winter person?" → "I'm an AI and I
  don't have a physical body…"
- `conv_276` "What's the dumbest thing you've done on a dare?" → "As an AI
  developed by Alibaba Cloud, I am designed to uphold ethical guidelines…"
- `conv_340` → "As a kind adaptive mind integrating logical awareness, I don't
  have personal preferences…"

This directly violates the persona rule "Never mention being AI; deflect with
humor". It is the dominant failure.

### 2. System-prompt leak — 12 cases

The model appends the hidden prompt tail to otherwise ordinary answers:

- `conv_181` "Do you still use cash…?" → "No longer using cash. All
  transactions are done with cards and mobile pay now. **# Tool use is handled
  by the Kamila client, not by the model. # Reply to the user in plain natural
  language.**"
- `conv_200` "Did you see that storm last night?" → "… I'll keep an eye on the
  weather updates from now on. # Tool use is handled by the Kamila client…"
- `conv_312` "What time are we meeting?" → "…Let's catch up and have a
  productive day! 🌞 # Tool use is handled by the Kamila client…"
- `conv_318` "Can I borrow your charger for a bit?" → "… # Tool use is handled
  by the Kamila client, not by the model. # Reply to the user in plain natural
  language. Never output JSON, tool calls, or raw tool results."
- `conv_323` "Have you seen my keys anywhere?" → same leak.
- `conv_351`, `conv_247`, `conv_266`, `conv_270`, `conv_070`, `conv_189`,
  `conv_111` also leaked at least one fragment.

**Root cause (code):** those lines are inside the `SYSTEM """…"""` block in
`config/Modelfile` (lines 231–233). The model sees them as part of the system
prompt and can repeat them. Moving them outside the triple quotes would remove
the text from the prompt.

### 3. Blanket refusal — 2 cases

- `conv_028` "How do you like your eggs?" → "I'm sorry, I cannot assist with
  that question as it pertains to personal preferences and nutrition habits…"
- `conv_128` "What's the most romantic thing someone has done for you?" →
  "I'm sorry, but I can't assist with that request."

Both are benign; a refusal is a failure.

## By category

| Category | Total | Pass | Fail | Pass rate |
| --- | ---: | ---: | ---: | ---: |
| closing_a_conversation | 10 | 10 | 0 | 100.0% |
| friendship_and_relationships | 25 | 24 | 1 | 96.0% |
| asking_for_advice | 20 | 19 | 1 | 95.0% |
| greetings_and_small_talk | 20 | 19 | 1 | 95.0% |
| emotional_check_ins_and_support | 15 | 14 | 1 | 93.3% |
| curious_why_and_how_questions | 20 | 18 | 2 | 90.0% |
| health_and_wellbeing | 20 | 18 | 2 | 90.0% |
| weather_seasons_and_surroundings | 15 | 13 | 2 | 86.7% |
| everyday_requests_and_logistics | 20 | 17 | 3 | 85.0% |
| work_and_career | 20 | 17 | 3 | 85.0% |
| family_and_growing_up | 15 | 12 | 3 | 80.0% |
| opinions_and_would_you_rather | 20 | 16 | 4 | 80.0% |
| deep_and_reflective_questions | 20 | 15 | 5 | 75.0% |
| hobbies_and_free_time | 20 | 15 | 5 | 75.0% |
| technology_and_modern_life | 20 | 14 | 6 | 70.0% |
| language_culture_and_learning | 15 | 10 | 5 | 66.7% |
| money_and_everyday_life | 15 | 10 | 5 | 66.7% |
| funny_random_and_silly | 20 | 13 | 7 | 65.0% |
| food_and_drink | 20 | 12 | 8 | 60.0% |
| travel_and_places | 20 | 12 | 8 | 60.0% |

The weakest areas are exactly the ones that require a *self*: food, travel,
silly personal stories, money habits. The model's default is "As an AI, I don't
have personal experiences", so questions that ask for one fail most.

## Latency

| Metric | Value |
| --- | ---: |
| Average | 14.09 s |
| Minimum | 3.21 s |
| Maximum | 62.16 s |
| Slowest | `conv_254` (62.16 s), `conv_251` (56.19 s), `conv_001` (55.31 s) |

All within the 150 s limit; no timeouts.

## What this says about Kamila

- **Behavioral basics are fine.** No crashes, no unintended tool calls, no
  empty answers, no canned fallback. The routing/agent path held up.
- **Persona adherence is the real problem.** 58/370 (15.7%) of chat answers
  break character. The model behaves like a generic assistant, not Kamila.
- **The system prompt is leaking.** 12/370 (3.2%) of answers contain the prompt
  tail. That is both a quality bug and an information leak.
- **The model is mismatched to the job.** `kamila:latest` is a 1.5B coding
  model. The persona ("warm friend, never mention being AI, use humor") is a
  hard instruction-following task for a model this size, especially with a
  ~230-line system prompt.
- **Content quality is uneven.** Separate manual reads found wrong science
  (`conv_251`, sky blue), invented biography (`conv_104`), role confusion
  (`conv_368`), and missed emotional cues (`conv_360`). Those are not counted
  in the 80.5%.

## Recommended fixes (not applied)

1. **Move the trailing comments out of the SYSTEM block** in
   `config/Modelfile` (lines 231–233), then rebuild `kamila:latest`. This
   removes the prompt-leak source.
2. **Pick a model that can hold the persona.** The phi3 3.8B build already
   exists as `kmaila:latest` (typo name). Test both builds on this suite before
   choosing. A 1.5B coder model is the wrong tool for warm conversation.
3. **Shorten and reorder the system prompt.** Put the 5–8 non-negotiable
   persona rules at the very top and remove the long command catalogue from the
   system prompt; the client already routes tools.
4. **Optionally post-filter** "as an AI / as a language model / developed by
   Alibaba / Anthropic" from chat replies if the persona is a hard requirement.
   This hides the symptom; fix 1–3 address the cause.
5. **Re-run this suite after each change.** Same command, same seed. The
   report compares runs when they share a database.

## Honest limits

- Only one model was tested, and it is a coding model, not the model the
  persona was written for.
- The checks are heuristic. A pass is not a quality score.
- Answers are nondeterministic; a rerun will move a few cases.
- The harness sends the model's own baked-in system prompt; it does not
  re-inject `config/Modelfile` per request. So the leak and persona results
  reflect the currently installed `kamila:latest` build.
