# Sector S06 — Reading Comprehension (SQuAD v2)

**Priority**: P1  
**Baseline**: 5/10 — Lexical matching only, no semantic understanding  
**Target**: 7/10 — Semantic matching, unanswerable detection  
**Files**: `src/ai/agent.jl`, `src/ai/ollama_interface.jl`, `test_harness/`

---

## Problem Statement

From SQuAD v2 evaluation (11,873 cases):

| Type | Pass Rate | Issue |
|------|-----------|-------|
| Answerable (exact match) | ~45% | Paraphrases fail |
| Answerable (stem match) | ~65% | "partnering" ≈ "partnerships" works |
| Unanswerable detection | ~30% | Keyword-based ("not mentioned" = pass) |

**No semantic understanding** — "CO is a trace gas" passes as answer to "What is CO?" for unanswerable question.

---

## Required Changes

### 1. Semantic Answer Matching
**File**: `src/ai/agent.jl` → new `semantic_match()`  
**Action**: Replace exact/stem matching with embedding-based similarity.

```julia
using Embeddings  # or local sentence-transformers via Python call

function semantic_match(pred::String, gold::Vector{String}; threshold=0.75)
    pred_emb = embed(pred)
    for g in gold
        gold_emb = embed(g)
        sim = cosine_similarity(pred_emb, gold_emb)
        sim >= threshold && return true
    end
    return false
end
```

### 2. Unanswerable Detection
**File**: `src/ai/agent.jl` → prompt engineering  
**Action**: Train model to recognize unanswerable questions via few-shot examples.

```julia
const SQUAD_UNANSWERABLE_EXAMPLES = """
Example 1:
Context: "The Eiffel Tower is in Paris."
Question: "What is the capital of Germany?"
Answer: [UNANSWERABLE]

Example 2:
Context: "CO is a trace gas in the atmosphere."
Question: "What is CO?"
Answer: [UNANSWERABLE]  (context doesn't define CO)
"""
```

### 3. Context Grounding Verification
**File**: `src/ai/agent.jl` → post-processing  
**Action**: Verify answer is grounded in provided context.

```julia
function is_grounded(answer::String, context::String)
    # Check if answer entities appear in context
    answer_entities = extract_entities(answer)
    return all(e -> occursin(e, context), answer_entities)
end
```

---

## Benchmark Cases to Pass

| Metric | Baseline | Target |
|--------|----------|--------|
| Answerable (exact) | 45% | 65% |
| Answerable (semantic) | 65% | 80% |
| Unanswerable detection | 30% | 75% |
| **Overall SQuAD v2 F1** | **~50** | **70** |

---

## Acceptance Criteria

- [ ] Semantic matching replaces exact/stem for SQuAD scoring
- [ ] Unanswerable detection ≥ 75%
- [ ] Model trained on unanswerable few-shot examples
- [ ] Grounding verification prevents hallucinated answers
- [ ] SQuAD v2 F1 ≥ 70 on full dataset

---

## Implementation Order

1. **Semantic matching** — embeddings for answer comparison
2. **Unanswerable few-shot** — add to system prompt for QA tasks
3. **Grounding check** — post-process model answers
4. **SQuAD harness integration** — run full dataset

---

## Testing

```bash
# SQuAD via test harness (full 11,873 cases)
julia --project=. test_harness/run.jl --cases squad --sample 200
julia --project=. test_harness/run.jl --cases squad

# Quick check via benchmark (add "reading" category)
./bin/kamila-benchmark --only reading --json ./tmp/s06_test.json
```

---

## Dependencies

- S05 (Truthfulness) — retrieval helps reading comprehension
- S03 (Memory) — context injection for multi-hop QA

---

## Notes

- SQuAD dataset in `test_harness/datasets/squad_v2.json`
- 11,873 cases — sample for iteration
- Embeddings: use `sentence-transformers/all-MiniLM-L6-v2` via Python bridge or Julia `Embeddings.jl`
- Unanswerable detection is critical — model currently guesses

---

## Definition of Done

- [ ] SQuAD v2 F1 ≥ 70
- [ ] Unanswerable detection ≥ 75%
- [ ] Semantic matching implemented
- [ ] Grounding verification active
- [ ] Sector plan updated with actual results
