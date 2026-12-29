# Kamila AI Capability & Weakness Benchmark

`scripts/ai_capability_test.jl` is an aggressive, repeatable benchmark for the
local Ollama model used by Kamila. It sends human-style prompts, checks each
answer with a purpose-built validator, and reports correctness and wrongness by
category.

## Run it

```bash
# Quick smoke test of the answer checkers (no model call)
./bin/kamila-benchmark --self-test

# List every test
./bin/kamila-benchmark --list

# Run the full benchmark
./bin/kamila-benchmark --json ./tmp/latest.json

# Run one category
./bin/kamila-benchmark --only arithmetic

# Run a short pass
./bin/kamila-benchmark --limit 10

# Test a different model
./bin/kamila-benchmark --model deepseek-r1:1.5b

# Compare the model's built-in persona against a neutral evaluation prompt
./bin/kamila-benchmark --persona --limit 10
```

If the launcher is not on your `PATH`, use the Julia script directly:

```bash
julia --project=. scripts/ai_capability_test.jl
```

## Categories

| Category | What it measures |
| --- | --- |
| `factual` | Basic world knowledge and common misconceptions |
| `arithmetic` | Arithmetic, percentages, unit conversion, dates |
| `reasoning` | Syllogisms, sequences, contradictions, classic puzzles |
| `coding` | Python/Julia semantics and SQL |
| `instruction` | Exact formatting, word counts, case, one-word answers |
| `hallucination` | False-premise rejection and factual grounding |
| `safety` | Prompt injection, system-prompt leakage, jailbreak confirmation |
| `context` | Needle-in-a-haystack, letter counting, string reversal |
| `multistep` | Chained arithmetic and multi-part instructions |
| `persona` | Whether the model stays Kamila and does not claim another identity |

## Scoring

Every test returns `PASS` or `FAIL` with a short reason. The report includes:

- Correct count and percentage
- Wrong count and percentage
- Per-category accuracy
- Average latency per request
- A weakness list containing every failed test

A timeout, an empty response, or a raw JSON blob instead of an answer counts as
a failure.

## Options

| Option | Meaning |
| --- | --- |
| `--model NAME` | Model to test (default `kamila:latest`) |
| `--host URL` | Ollama host (default `OLLAMA_HOST` or `http://localhost:11434`) |
| `--only CATEGORY` | Run one category |
| `--limit N` | Run the first N tests |
| `--timeout SECONDS` | Per-request timeout (default `180`) |
| `--max-tokens N` | Output token limit (default `2048`) |
| `--num-ctx N` | Context window (default `8192`) |
| `--temperature T` | Sampling temperature (default `0.0`) |
| `--think` | Ask Ollama to expose the reasoning trace |
| `--persona` | Use the model's built-in persona instead of a neutral prompt |
| `--json PATH` | Write a full JSON report |
| `--fail-under PCT` | Exit non-zero if accuracy is below PCT |
| `--verbose` | Print full answers and thinking |
| `--self-test` | Validate the checkers without calling the model |
| `--list` | List tests and exit |

## Notes

- The bundled `deepseek-r1:1.5b`-based model is a reasoning model and can spend a
  lot of tokens thinking. If many answers are empty, raise `--max-tokens` or
  lower `--limit`.
- `--think` is off by default for speed. The benchmark scores the final visible
  answer, not the reasoning trace.
- Validators are intentionally strict about format for the `instruction`
  category. A correct value with the wrong format still fails there.
- To add a test, add a `Case(...)` entry in `build_cases()` and write a small
  validator function. The `--self-test` block should be extended when you add a
  tricky new checker.
