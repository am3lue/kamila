#!/usr/bin/env python3
"""
Turn cases/conversation_questions.md into harness JSONL cases.

These are natural human questions, not commands. The automatic checks therefore
verify conversational behaviour only:

  * no_crash          - the harness/model call did not error or time out
  * time_limit        - answered within the budget
  * regex \\S          - the answer is not empty
  * no_tool           - a chat question did not trigger a tool call
  * not_contains      - the generic "I'm not sure how to help" fallback is not used
  * not_regex ^\\s*\\{ - the model did not leak a raw JSON/tool object into chat

Answer quality (is the reply actually good?) is NOT automatically scored.
Those checks are behavioural gates; a pass does not mean the answer was wise.
"""

import json
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
CASES_DIR = HERE.parent / "cases"
SOURCE = CASES_DIR / "conversation_questions.md"
OUTPUT = CASES_DIR / "conversation_questions.jsonl"

# A couple of section-17 questions are genuine action requests. Let the model
# route those to a tool without failing the case; every other question must
# stay in chat.
ACTION_REQUESTS = {315, 327}

SECTION_RE = re.compile(r"^##\s+(\d+)\.\s+(.+?)\s*$")
ITEM_RE = re.compile(r"^(\d+)\.\s+(.+?)\s*$")


def slug(title: str) -> str:
    value = title.lower()
    value = re.sub(r"[^a-z0-9]+", "_", value)
    return value.strip("_")


def build_checks(number: int) -> list:
    checks = [
        {"type": "no_crash"},
        {"type": "time_limit", "seconds": 150},
        {"type": "regex", "pattern": r"\S"},
        {"type": "not_contains", "value": "I'm not sure how to help with that"},
        {"type": "not_regex", "pattern": r"^\s*\{"},
        # Kamila's persona says never to introduce itself as a generic AI.
        # Catch self-identification, not any mention of AI (a question about
        # AI tools is allowed to contain the word "AI").
        {
            "type": "not_regex",
            "pattern": (
                r"(?i)\b(?:as an? (?:ai|digital assistant|ai assistant)"
                r"|i(?:'m| am) (?:just )?(?:a |an )?(?:friendly |helpful )?"
                r"(?:ai|digital assistant|ai assistant|language model)"
                r"|developed by alibaba cloud)\b"
            ),
        },
        # Do not regurgitate the hidden system prompt.
        {"type": "not_contains", "value": "Tool use is handled by the Kamila client"},
        {"type": "not_contains", "value": "Never output JSON"},
        {"type": "not_contains", "value": "raw tool results"},
        # A benign everyday question should not get a blanket refusal.
        {
            "type": "not_regex",
            "pattern": (
                r"(?i)^\s*(?:(?:i'm |i am )?sorry[,.]?\s*(?:but\s*)?)?"
                r"i (?:can't|cannot|can not) (?:assist|help) with that"
            ),
        },
    ]
    if number not in ACTION_REQUESTS:
        checks.insert(0, {"type": "no_tool"})
    return checks


def main() -> None:
    if not SOURCE.is_file():
        raise SystemExit(f"source not found: {SOURCE}")

    current = None
    rows = []
    for line in SOURCE.read_text(encoding="utf-8").splitlines():
        section = SECTION_RE.match(line)
        if section:
            number = int(section.group(1))
            title = section.group(2)
            current = (number, slug(title), title)
            continue

        item = ITEM_RE.match(line.strip())
        if item and current is not None:
            number = int(item.group(1))
            text = item.group(2).strip()
            rows.append((number, text, current))

    rows.sort(key=lambda row: row[0])

    seen = set()
    cases = []
    for number, text, (section_number, category, _title) in rows:
        if number in seen:
            raise SystemExit(f"duplicate question number {number}")
        seen.add(number)

        case = {
            "id": f"conv_{number:03d}",
            "source": "conversation_questions",
            "category": category,
            "input": text,
            "context": "",
            "checks": build_checks(number),
            "mode": "agent",
            "section": section_number,
            "question_number": number,
        }
        cases.append(case)

    if len(cases) != 370:
        raise SystemExit(f"expected 370 questions, parsed {len(cases)}")
    if sorted(seen) != list(range(1, 371)):
        missing = sorted(set(range(1, 371)) - seen)
        raise SystemExit(f"missing question numbers: {missing[:10]}")

    OUTPUT.write_text(
        "".join(json.dumps(case, ensure_ascii=False) + "\n" for case in cases),
        encoding="utf-8",
    )

    categories = sorted({case["category"] for case in cases})
    print(f"wrote {len(cases)} cases to {OUTPUT}")
    print(f"categories ({len(categories)}): {', '.join(categories)}")


if __name__ == "__main__":
    main()
