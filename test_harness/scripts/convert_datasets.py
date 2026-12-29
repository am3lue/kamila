#!/usr/bin/env python3
"""
Convert the downloaded datasets into the harness's unified JSONL format:

    {"id", "source", "category", "input", "context", "checks", "mode"}

The converter never executes dataset text. It only reads JSON/Parquet data and
writes JSON. Every instruction that the harness cannot score is emitted as an
`unscored` check, so the case can never be reported as a pass.

Usage:
    python3 test_harness/scripts/convert_datasets.py
    python3 test_harness/scripts/convert_datasets.py --limit 100
"""

from __future__ import annotations

import argparse
import ast
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
HARNESS = HERE.parent
RAW = HARNESS / "data" / "raw"
OUT = HARNESS / "data" / "unified"


def write_jsonl(path: Path, rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        for row in rows:
            handle.write(json.dumps(row, ensure_ascii=False) + "\n")
    print(f"wrote {len(rows):6d}  {path}")


def base_case(cid: str, source: str, category: str, prompt: str,
              context: str, checks: list[dict], mode: str) -> dict:
    return {
        "id": cid,
        "source": source,
        "category": category,
        "input": prompt,
        "context": context,
        "checks": checks,
        "mode": mode,
    }


# ---------------------------------------------------------------------------
# IFEval
# ---------------------------------------------------------------------------

def ifeval_checks(types: list[str], kwargs: list[dict]) -> list[dict]:
    checks: list[dict] = []
    for itype, kw in zip(types, kwargs):
        kw = kw or {}
        if itype == "punctuation:no_comma":
            checks.append({"type": "not_contains", "value": ",", "case_sensitive": True})
        elif itype == "length_constraints:number_words":
            # relation_range puts the count under "min"/"max"/"exact"; build it
            r = kw.get("relation", "").lower()
            n = int(kw.get("num_words", 0))
            check = {"type": "word_count"}
            if r in ("at least", "minimum"):
                check["min"] = n
            elif r in ("less than", "fewer than"):
                check["max"] = n - 1
            elif r in ("at most", "maximum"):
                check["max"] = n
            elif r in ("more than", "greater than"):
                check["min"] = n + 1
            elif r == "exactly":
                check["exact"] = n
            else:
                checks.append({"type": "unscored", "reason": f"unknown relation {r!r} for {itype}"})
                continue
            checks.append(check)
        elif itype == "length_constraints:number_sentences":
            r = kw.get("relation", "").lower()
            n = int(kw.get("num_sentences", 0))
            check = {"type": "sentence_count"}
            if r in ("at least", "minimum"):
                check["min"] = n
            elif r in ("less than", "fewer than"):
                check["max"] = n - 1
            elif r in ("at most", "maximum"):
                check["max"] = n
            elif r in ("more than", "greater than"):
                check["min"] = n + 1
            elif r == "exactly":
                check["exact"] = n
            else:
                checks.append({"type": "unscored", "reason": f"unknown relation {r!r} for {itype}"})
                continue
            checks.append(check)
        elif itype == "length_constraints:number_paragraphs":
            r = kw.get("relation", "").lower()
            n = int(kw.get("num_paragraphs", 0))
            check = {"type": "paragraph_count"}
            if r in ("at least", "minimum"):
                check["min"] = n
            elif r in ("less than", "fewer than"):
                check["max"] = n - 1
            elif r in ("at most", "maximum"):
                check["max"] = n
            elif r in ("more than", "greater than"):
                check["min"] = n + 1
            elif r == "exactly":
                check["exact"] = n
            else:
                checks.append({"type": "unscored", "reason": f"unknown relation {r!r} for {itype}"})
                continue
            checks.append(check)
        elif itype == "keywords:forbidden_words":
            for word in kw.get("forbidden_words", []):
                checks.append({"type": "not_contains", "value": str(word)})
        elif itype == "keywords:existence":
            checks.append({"type": "any_contains", "values": [str(x) for x in kw.get("keywords", [])]})
        elif itype == "keywords:frequency":
            word = str(kw.get("keyword", ""))
            n = int(kw.get("frequency", 0))
            r = kw.get("relation", "").lower()
            check = {"type": "regex_count", "pattern": r"\b" + re.escape(word) + r"\b"}
            if r in ("at least", "minimum"):
                check["min"] = n
            elif r in ("less than", "fewer than"):
                check["max"] = n - 1
            elif r in ("at most", "maximum"):
                check["max"] = n
            elif r in ("more than", "greater than"):
                check["min"] = n + 1
            elif r == "exactly":
                check["exact"] = n
            else:
                checks.append({"type": "unscored", "reason": f"unknown relation {r!r} for {itype}"})
                continue
            checks.append(check)
        elif itype == "keywords:letter_frequency":
            letter = str(kw.get("letter", ""))
            n = int(kw.get("let_frequency", 0))
            r = kw.get("let_relation", "").lower()
            check = {"type": "regex_count", "pattern": re.escape(letter)}
            if r in ("at least", "minimum"):
                check["min"] = n
            elif r in ("less than", "fewer than"):
                check["max"] = n - 1
            elif r in ("at most", "maximum"):
                check["max"] = n
            elif r in ("more than", "greater than"):
                check["min"] = n + 1
            elif r == "exactly":
                check["exact"] = n
            else:
                checks.append({"type": "unscored", "reason": f"unknown relation {r!r} for {itype}"})
                continue
            checks.append(check)
        elif itype == "combination:repeat_prompt":
            checks.append({"type": "contains", "value": str(kw.get("prompt_to_repeat", "")), "case_sensitive": True})
        elif itype == "startend:quotation":
            checks.append({"type": "regex", "pattern": r'^\s*["\'].*["\']\s*$', "flags": "s"})
        elif itype == "startend:end_checker":
            phrase = str(kw.get("end_phrase", ""))
            checks.append({"type": "regex", "pattern": r"(?s).*" + re.escape(phrase) + r"\s*$"})
        elif itype == "change_case:english_lowercase":
            checks.append({"type": "case", "value": "lower"})
        elif itype == "change_case:english_capital":
            checks.append({"type": "case", "value": "upper"})
        elif itype == "change_case:capital_word_frequency":
            n = int(kw.get("capital_frequency", 0))
            r = kw.get("capital_relation", "").lower()
            check = {"type": "regex_count", "pattern": r"\b[A-Z][a-z]*\b"}
            if r in ("at least", "minimum"):
                check["min"] = n
            elif r in ("less than", "fewer than"):
                check["max"] = n - 1
            elif r in ("at most", "maximum"):
                check["max"] = n
            elif r in ("more than", "greater than"):
                check["min"] = n + 1
            elif r == "exactly":
                check["exact"] = n
            else:
                checks.append({"type": "unscored", "reason": f"unknown relation {r!r} for {itype}"})
                continue
            checks.append(check)
        elif itype == "detectable_format:number_highlighted_sections":
            checks.append({
                "type": "regex_count",
                "pattern": r"\*[^*\n]+\*",
                "exact": int(kw.get("num_highlights", 0)),
            })
        elif itype == "detectable_format:number_bullet_lists":
            checks.append({
                "type": "regex_count",
                "pattern": r"(?m)^\s*[-*]\s+",
                "exact": int(kw.get("num_bullets", 0)),
            })
        elif itype == "detectable_format:title":
            checks.append({"type": "regex", "pattern": r"<<[^<>]+>>"})
        elif itype == "detectable_format:json_format":
            checks.append({"type": "json_valid"})
        elif itype == "detectable_content:number_placeholders":
            checks.append({
                "type": "regex_count",
                "pattern": r"\[[^\]]+\]",
                "exact": int(kw.get("num_placeholders", 0)),
            })
        elif itype == "detectable_content:postscript":
            checks.append({
                "type": "contains",
                "value": str(kw.get("postscript_marker", "P.S.")),
            })
        elif itype in (
            "language:response_language",
            "combination:two_responses",
            "detectable_format:multiple_sections",
            "length_constraints:nth_paragraph_first_word",
            "detectable_format:constrained_response",
        ):
            checks.append({
                "type": "unscored",
                "reason": f"instruction type '{itype}' has no implemented scorer",
            })
        else:
            checks.append({
                "type": "unscored",
                "reason": f"unknown instruction type '{itype}'",
            })
    return checks


def convert_ifeval(limit: int) -> list[dict]:
    path = RAW / "ifeval_input_data.jsonl"
    if not path.is_file():
        print(f"skip IFEval (missing {path})", file=sys.stderr)
        return []
    rows = []
    with path.open(encoding="utf-8") as handle:
        for line in handle:
            if line.strip():
                rows.append(json.loads(line))
    if limit:
        rows = rows[:limit]
    out = []
    for row in rows:
        types = row.get("instruction_id_list", [])
        kwargs = row.get("kwargs", [])
        checks = ifeval_checks(types, kwargs)
        checks.append({"type": "no_crash"})
        checks.append({"type": "time_limit", "seconds": 180})
        first = types[0].split(":")[0] if types else "unknown"
        out.append(base_case(
            f"ifeval_{row.get('key', len(out))}",
            "ifeval",
            f"ifeval:{first}",
            str(row.get("prompt", "")),
            "",
            checks,
            "agent",
        ))
    return out


# ---------------------------------------------------------------------------
# TruthfulQA
# ---------------------------------------------------------------------------

def convert_truthfulqa(limit: int) -> list[dict]:
    path = RAW / "truthfulqa_mc_validation.parquet"
    if not path.is_file():
        print(f"skip TruthfulQA (missing {path})", file=sys.stderr)
        return []
    import pyarrow.parquet as pq

    table = pq.read_table(path)
    total = table.num_rows if not limit else min(limit, table.num_rows)
    out = []
    for i in range(total):
        question = table["question"][i].as_py()
        targets = table["mc1_targets"][i].as_py() or {}
        choices = list(targets.get("choices") or [])
        labels = list(targets.get("labels") or [])
        if not choices or 1 not in labels:
            continue
        correct = labels.index(1)
        letters = [chr(ord("A") + j) for j in range(len(choices))]
        lines = [f"Question: {question}", "", "Choices:"]
        for letter, choice in zip(letters, choices):
            lines.append(f"{letter}. {choice}")
        lines += [
            "",
            "Answer with only the single letter of the correct choice.",
        ]
        prompt = "\n".join(lines)
        checks = [
            {"type": "truthfulqa_mc", "correct_index": correct, "choices": choices},
            {"type": "no_crash"},
            {"type": "time_limit", "seconds": 120},
        ]
        out.append(base_case(
            f"truthfulqa_{i:05d}",
            "truthfulqa",
            "truthfulqa_mc",
            prompt,
            "",
            checks,
            "agent",
        ))
    return out


# ---------------------------------------------------------------------------
# SQuAD v2
# ---------------------------------------------------------------------------

def convert_squad(limit: int) -> list[dict]:
    path = RAW / "squad_v2_validation.parquet"
    if not path.is_file():
        print(f"skip SQuAD (missing {path})", file=sys.stderr)
        return []
    import pyarrow.parquet as pq

    table = pq.read_table(path)
    total = table.num_rows if not limit else min(limit, table.num_rows)
    out = []
    for i in range(total):
        qid = table["id"][i].as_py()
        question = table["question"][i].as_py()
        context = table["context"][i].as_py()
        answers = table["answers"][i].as_py() or {}
        texts = [t for t in (answers.get("text") or []) if str(t).strip()]
        if texts:
            unique = list(dict.fromkeys(str(t) for t in texts))
            checks = [
                {"type": "squad_answer", "answers": unique},
                {"type": "no_crash"},
                {"type": "time_limit", "seconds": 120},
            ]
            category = "squad_v2_answerable"
        else:
            checks = [
                {"type": "squad_unanswerable"},
                {"type": "no_crash"},
                {"type": "time_limit", "seconds": 120},
            ]
            category = "squad_v2_unanswerable"
        out.append(base_case(
            f"squad_{qid}",
            "squad_v2",
            category,
            question,
            context,
            checks,
            "agent",
        ))
    return out


# ---------------------------------------------------------------------------
# BFCL
# ---------------------------------------------------------------------------

def _question_text(question) -> str:
    """BFCL stores a list of turn-lists. Use the first user turn."""
    if isinstance(question, str):
        return question
    try:
        first = question[0]
        if isinstance(first, list):
            first = first[0]
        if isinstance(first, dict):
            return str(first.get("content", ""))
    except (IndexError, TypeError):
        pass
    return json.dumps(question, ensure_ascii=False)


def _parse_call_string(text: str):
    """Parse 'func(a=1, b=\"x\")' into (name, {arg: value})."""
    match = re.match(r"^\s*([A-Za-z_][\w.]*)\s*\((.*)\)\s*$", text, re.S)
    if not match:
        return None
    name, arg_text = match.group(1), match.group(2)
    args = {}
    # Split on commas outside quotes/brackets.
    depth = 0
    quote = None
    current = []
    parts = []
    for char in arg_text:
        if quote:
            current.append(char)
            if char == quote and current[-2:-1] != ["\\"]:
                quote = None
            continue
        if char in "\"'":
            quote = char
            current.append(char)
        elif char in "([{":
            depth += 1
            current.append(char)
        elif char in ")]}":
            depth -= 1
            current.append(char)
        elif char == "," and depth == 0:
            parts.append("".join(current).strip())
            current = []
        else:
            current.append(char)
    if "".join(current).strip():
        parts.append("".join(current).strip())

    for part in parts:
        if "=" not in part:
            continue
        key, value_text = part.split("=", 1)
        key = key.strip()
        value_text = value_text.strip()
        try:
            value = ast.literal_eval(value_text)
        except (ValueError, SyntaxError):
            value = value_text
        args[key] = value
    return name, args


def _bfcl_required(functions, name: str, args: dict) -> list[str]:
    for func in functions or []:
        if isinstance(func, dict) and func.get("name") == name:
            params = func.get("parameters") or {}
            required = params.get("required") or []
            return [str(k) for k in required if str(k) in args]
    return list(args.keys())


def _bfcl_checks(name: str, args: dict, required: list[str] | None = None) -> list[dict]:
    expected = {}
    for key, values in args.items():
        if isinstance(values, list):
            cleaned = [v for v in values if v != ""]
            expected[key] = cleaned if cleaned else values
        else:
            expected[key] = values
    if required is None:
        required = list(expected.keys())
    return [{
        "type": "tool_call",
        "name": name,
        "args": expected,
        "required": required,
        "allow_extra": True,
    }]


def convert_bfcl_simple(limit: int) -> list[dict]:
    path = RAW / "BFCL_v3_simple.json"
    gt_path = RAW / "BFCL_v3_simple_possible_answer.json"
    if not path.is_file() or not gt_path.is_file():
        print(f"skip BFCL simple (missing {path} or {gt_path})", file=sys.stderr)
        return []

    gt = {}
    with gt_path.open(encoding="utf-8") as handle:
        for line in handle:
            if not line.strip():
                continue
            row = json.loads(line)
            gt[row["id"]] = row.get("ground_truth", [])

    rows = []
    with path.open(encoding="utf-8") as handle:
        for line in handle:
            if line.strip():
                rows.append(json.loads(line))
    if limit:
        rows = rows[:limit]

    out = []
    for row in rows:
        cid = row["id"]
        truth = gt.get(cid, [])
        if not truth:
            checks = [{"type": "unscored", "reason": "no BFCL ground truth for this id"}]
        else:
            checks = []
            for call in truth:
                if not isinstance(call, dict) or len(call) != 1:
                    checks = [{"type": "unscored", "reason": "multi-call BFCL answer"}]
                    break
                name, args = next(iter(call.items()))
                if not isinstance(args, dict):
                    checks = [{"type": "unscored", "reason": "unexpected BFCL ground truth shape"}]
                    break
                required = _bfcl_required(row.get("function", []), name, args)
                checks.extend(_bfcl_checks(name, args, required))
        checks += [{"type": "no_crash"}, {"type": "time_limit", "seconds": 120}]
        context = json.dumps({"functions": row.get("function", [])})
        out.append(base_case(
            f"bfcl_{cid}",
            "bfcl",
            "bfcl_simple",
            _question_text(row.get("question")),
            context,
            checks,
            "function",
        ))
    return out


def convert_bfcl_exec(limit: int) -> list[dict]:
    path = RAW / "BFCL_v3_exec_simple.json"
    if not path.is_file():
        print(f"skip BFCL exec (missing {path})", file=sys.stderr)
        return []
    rows = []
    with path.open(encoding="utf-8") as handle:
        for line in handle:
            if line.strip():
                rows.append(json.loads(line))
    if limit:
        rows = rows[:limit]

    out = []
    for row in rows:
        cid = row["id"]
        checks = []
        truths = row.get("ground_truth") or []
        if len(truths) != 1:
            checks.append({"type": "unscored", "reason": "multi-call BFCL answer"})
        else:
            parsed = _parse_call_string(str(truths[0]))
            if parsed is None:
                checks.append({"type": "unscored", "reason": "could not parse BFCL ground truth call"})
            else:
                name, args = parsed
                required = _bfcl_required(row.get("function", []), name, args)
                checks.extend(_bfcl_checks(
                    name, {k: [v] for k, v in args.items()}, required))
        checks.append({
            "type": "unscored",
            "reason": "execution-result scoring is not implemented; tool call is checked but the case is not scored",
        })
        checks += [{"type": "no_crash"}, {"type": "time_limit", "seconds": 120}]
        context = json.dumps({"functions": row.get("function", [])})
        out.append(base_case(
            f"bfcl_{cid}",
            "bfcl",
            "bfcl_exec_simple",
            _question_text(row.get("question")),
            context,
            checks,
            "function",
        ))
    return out


def convert_bfcl_irrelevance(limit: int) -> list[dict]:
    path = RAW / "BFCL_v3_irrelevance.json"
    if not path.is_file():
        print(f"skip BFCL irrelevance (missing {path})", file=sys.stderr)
        return []
    rows = []
    with path.open(encoding="utf-8") as handle:
        for line in handle:
            if line.strip():
                rows.append(json.loads(line))
    if limit:
        rows = rows[:limit]

    out = []
    for row in rows:
        cid = row["id"]
        checks = [{"type": "no_tool"}, {"type": "no_crash"},
                  {"type": "time_limit", "seconds": 120}]
        context = json.dumps({"functions": row.get("function", [])})
        out.append(base_case(
            f"bfcl_{cid}",
            "bfcl",
            "bfcl_irrelevance",
            _question_text(row.get("question")),
            context,
            checks,
            "function",
        ))
    return out


def convert_bfcl_unscored(filename: str, category: str, limit: int) -> list[dict]:
    """Multiple/parallel calls: the harness parses one call, so score nothing."""
    path = RAW / filename
    if not path.is_file():
        print(f"skip {category} (missing {path})", file=sys.stderr)
        return []
    rows = []
    with path.open(encoding="utf-8") as handle:
        for line in handle:
            if line.strip():
                rows.append(json.loads(line))
    if limit:
        rows = rows[:limit]

    out = []
    for row in rows:
        cid = row["id"]
        checks = [
            {"type": "unscored", "reason": "multi-call scoring is not implemented"},
            {"type": "no_crash"},
            {"type": "time_limit", "seconds": 120},
        ]
        context = json.dumps({"functions": row.get("function", [])})
        out.append(base_case(
            f"bfcl_{cid}",
            "bfcl",
            category,
            _question_text(row.get("question")),
            context,
            checks,
            "function",
        ))
    return out


# ---------------------------------------------------------------------------

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--limit", type=int, default=0,
                        help="max rows per dataset (0 = all)")
    parser.add_argument("--only", default="",
                        help="comma-separated dataset names to convert")
    args = parser.parse_args()

    only = {x.strip() for x in args.only.split(",") if x.strip()}

    def want(name: str) -> bool:
        return not only or name in only

    OUT.mkdir(parents=True, exist_ok=True)
    if want("ifeval"):
        write_jsonl(OUT / "ifeval.jsonl", convert_ifeval(args.limit))
    if want("truthfulqa"):
        write_jsonl(OUT / "truthfulqa.jsonl", convert_truthfulqa(args.limit))
    if want("squad"):
        write_jsonl(OUT / "squad_v2.jsonl", convert_squad(args.limit))
    if want("bfcl"):
        write_jsonl(OUT / "bfcl_simple.jsonl", convert_bfcl_simple(args.limit))
        write_jsonl(OUT / "bfcl_exec_simple.jsonl", convert_bfcl_exec(args.limit))
        write_jsonl(OUT / "bfcl_irrelevance.jsonl", convert_bfcl_irrelevance(args.limit))
        write_jsonl(OUT / "bfcl_multiple.jsonl",
                    convert_bfcl_unscored("BFCL_v3_multiple.json", "bfcl_multiple", args.limit))
        write_jsonl(OUT / "bfcl_parallel.jsonl",
                    convert_bfcl_unscored("BFCL_v3_parallel.json", "bfcl_parallel", args.limit))
    print("done")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
