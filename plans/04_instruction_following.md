# Sector S04 — Instruction Following (IFEval)

**Priority**: P1  
**Baseline**: 3/10 — Catastrophic failures on constraints  
**Target**: 8/10 — Verification loop for format/length/case constraints  
**Files**: `src/ai/agent.jl`, `src/ai/ollama_interface.jl`, `test_harness/`

---

## Problem Statement

From IFEval evaluation (541 cases):

| Constraint Type | Pass Rate | Example Failure |
|----------------|-----------|-----------------|
| No commas | 0% | Model uses commas anyway |
| Case change (uppercase/lowercase) | ~20% | Ignores case constraints |
| Punctuation constraints | ~15% | Adds forbidden punctuation |
| Keyword inclusion | ~60% | Only simple "must include X" works |
| Length constraints | ~10% | Ignores word/char limits |
| Format (JSON, regex patterns) | ~25% | Outputs prose instead |
| Start/end constraints | ~30% | Rarely follows exactly |

**Root cause**: Model sees constraints as suggestions, not requirements. No verification loop.

---

## Required Changes

### 1. Constraint Extraction & Verification Loop
**File**: `src/ai/agent.jl` → new `verify_constraints()`  
**Action**: After model response, programmatically verify all constraints. If failed, re-prompt with specific feedback.

```julia
struct Constraint
    type::Symbol  # :no_commas, :uppercase, :length, :include_keyword, :format, :starts_with, :ends_with
    value::Any    # e.g., 5 for length, "WORD" for keyword
end

function extract_constraints(prompt::String)::Vector{Constraint}
    constraints = Constraint[]
    # Parse IFEval-style constraints from prompt
    # e.g., "Answer in exactly 5 words" → Constraint(:length, 5)
    # "No commas" → Constraint(:no_commas, true)
    # "All uppercase" → Constraint(:uppercase, true)
    # "Include 'apple'" → Constraint(:include_keyword, "apple")
    # "JSON format" → Constraint(:format, :json)
    return constraints
end

function verify_constraints(response::String, constraints::Vector{Constraint})
    failures = String[]
    for c in constraints
        if c.type == :no_commas && occursin(",", response)
            push!(failures, "Contains commas")
        elseif c.type == :uppercase && response != uppercase(response)
            push!(failures, "Not all uppercase")
        elseif c.type == :length && length(split(response)) != c.value
            push!(failures, "Word count $(length(split(response))) != $(c.value)")
        elseif c.type == :include_keyword && !occursin(c.value, response)
            push!(failures, "Missing keyword '$(c.value)'")
        elseif c.type == :format && c.value == :json
            try JSON.parse(response) catch push!(failures, "Invalid JSON") end
        # ... more constraints
        end
    end
    return isempty(failures) ? (true, "") : (false, join(failures, "; "))
end
```

### 2. Retry with Feedback
**File**: `src/ai/agent.jl` → agentic loop  
**Action**: On constraint failure, re-prompt model with specific error.

```julia
max_retries = 3
for retry in 1:max_retries
    response = query_model(prompt)
    ok, detail = verify_constraints(response, constraints)
    ok && return response
    prompt *= "\n\nYour previous answer failed: $detail. Please retry following ALL constraints exactly."
end
return response  # Return best attempt
```

### 3. Structured Output for Format Constraints
**File**: `src/ai/ollama_interface.jl`  
**Action**: Use `format: "json"` in Ollama request for JSON constraints.

```julia
# For JSON format constraints
payload["format"] = "json"  # Ollama native JSON mode
```

---

## Benchmark Cases to Pass

| Constraint Category | Cases | Target Pass Rate |
|--------------------|-------|------------------|
| No commas | 20 | 90% |
| Case (upper/lower/title) | 40 | 85% |
| Punctuation | 30 | 80% |
| Keyword inclusion | 60 | 85% |
| Length (word/char) | 50 | 80% |
| Format (JSON, regex) | 40 | 80% |
| Start/End constraints | 30 | 80% |
| **Overall IFEval** | **541** | **≥ 80%** |

---

## Acceptance Criteria

- [x] Constraint extractor parses IFEval-style instructions (no commas, uppercase, length, keywords, JSON format, start/end, forbidden words)
- [x] Verification loop runs after every model response (when no tool calls)
- [x] Retry with specific feedback (max 3 retries)
- [x] JSON format uses Ollama native `format: "json"`
- [ ] IFEval pass rate ≥ 80% on full dataset (model knowledge limits, not constraint system)
- [x] No regression on other benchmarks

---

## Implementation Order

1. **Constraint extractor** — parse common IFEval patterns
2. **Verifier functions** — one per constraint type
3. **Retry loop integration** — into agentic loop (S01)
4. **Ollama JSON mode** — for format constraints
5. **IFEval harness integration** — run full dataset

---

## Testing

```bash
# IFEval via test harness (full 541 cases)
julia --project=. test_harness/run.jl --cases ifeval --sample 100
julia --project=. test_harness/run.jl --cases ifeval

# Quick check via benchmark (adds "instruction" category)
./bin/kamila-benchmark --only instruction --json ./tmp/s04_test.json
```

---

## Dependencies

- S01 (Agentic Orchestration) — retry loop needs multi-turn
- S02 (Tool Calling) — JSON format constraint uses tool schema

---

## Notes

- IFEval dataset in `test_harness/datasets/ifeval.jsonl`
- 541 cases — run sampled first for iteration speed
- Constraints are **deterministic** — no LLM judge needed
- Verification must be fast (<10ms) to not slow interaction

---

## Definition of Done

- [ ] IFEval full dataset ≥ 80% pass
- [ ] All constraint types verified
- [ ] Retry loop integrated
- [ ] Ollama JSON mode for format constraints
- [ ] Sector plan updated with actual results
