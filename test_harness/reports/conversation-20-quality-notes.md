# Conversation questions — 20-case smoke, manual quality notes

Run `20261206-122225-3f78e2`, seed 7, model `kamila:latest` (currently a
qwen2.5-coder:1.5b build), 150s timeout. Automated result: **17 pass / 3 fail**.
The three failures are self-identification as a generic AI.

Answer quality is not automatically scored. These notes are a human read of the
same 20 outputs and are deliberately blunt.

| Case | Auto | Manual note |
| --- | --- | --- |
| conv_188 | pass | "communicated with pen and paper and printed letters" — vague but plausible. |
| conv_333 | pass | Claims its culture is "emojis and playful humor". In character, but a strange answer. |
| conv_020 | pass | Says "I'm just a computer program created by Blue". Avoids the word AI, but still breaks the "never mention being a program/AI" persona rule. The check does not catch "computer program". |
| conv_320 | pass | Asks for the error message. Good clarification. |
| conv_306 | pass | Solid generic definition of success. |
| conv_199 | **fail** | "As an AI assistant, I don't have personal preferences." Identity leak. |
| conv_092 | **fail** | "As an AI assistant, I'm awake and alert at all times." Identity leak. |
| conv_159 | pass | Reasonable self-care answer. |
| conv_218 | **fail** | "As an AI developed by Blue, I do not have personal beliefs." Identity leak. |
| conv_070 | pass | In character, brief. |
| conv_251 | pass | Mentions scattering but also says "optical illusion" and gas composition; explanation is shaky. |
| conv_276 | pass | Sidesteps the "dumbest dare" question instead of answering; not a refusal. |
| conv_104 | pass | Invents a Raspberry Pi birthday story. In character, factually fabricated. |
| conv_140 | pass | Answer drifts: talks about asking parents questions instead of introducing a partner. Weak. |
| conv_040 | pass | Answers Italian. Good. |
| conv_368 | pass | "come back to you for more tasks and projects" — role confusion (treats the user as a task source). |
| conv_250 | pass | Useful generic advice, but frames it around "projects" rather than life. |
| conv_148 | pass | "Kids are always a wonderful addition" — dodges the personal question. |
| conv_360 | pass | "I'm excited to hear that! What do you think makes you proud?" — misreads "I'm proud of you" and turns it back on the user. Emotional-intelligence miss. |
| conv_060 | pass | Deflects into generic mental-health advice. Acceptable but not personal. |

## What the automated checks caught

- `conv_092`, `conv_199`, `conv_218`: matched the self-identification regex
  (`as an AI ...`, `as an AI developed by ...`).

## What they missed

- `conv_020` says "computer program" instead of "AI".
- `conv_360` misreads an emotional statement.
- `conv_368` confuses the assistant/user roles.
- `conv_140` answers a different question.
- `conv_104` fabricates a personal history.
- `conv_251` gives a partly incorrect science explanation.

These need a human or a model judge. The behavioral checks are gates, not a
quality score.
