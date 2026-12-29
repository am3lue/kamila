# Kamila Master Plan — From Command Assistant to Agentic Assistant

**Generated**: December 5, 2026  
**Status**: ACTIVE — Execution begins immediately  
**Baseline Assessment**: [KAMILA_ASSESSMENT_REPORT.md](../tmp/opencode/KAMILA_ASSESSMENT_REPORT.md) — Overall 3.5/10

---

## Executive Summary

Kamila is currently a **command-line assistant with chat** (3.5/10). The architecture forbids the model from using tools. This plan transforms it into a **true agentic assistant** by rewriting the orchestration layer while preserving the strong safety sandbox and tool implementations.

---

## Sector Map

| Sector | Current Score | Target | Plan File | Priority |
|--------|--------------|--------|-----------|----------|
| **S01 Agentic Orchestration** | 1.5/10 | 9/10 | `01_agentic_orchestration.md` | P0 |
| **S02 Tool Calling & Function Calling** | 2/10 | 8/10 | `02_tool_calling.md` | P0 |
| **S03 Memory & Context Injection** | 2/10 | 8/10 | `03_memory_context.md` | P0 |
| **S04 Instruction Following (IFEval)** | 3/10 | 8/10 | `04_instruction_following.md` | P1 |
| **S05 Truthfulness & Knowledge** | 4/10 | 7/10 | `05_truthfulness.md` | P1 |
| **S06 Reading Comprehension** | 5/10 | 7/10 | `06_reading_comprehension.md` | P1 |
| **S07 Safety Sandbox** | 8/10 | 9/10 | `07_safety_sandbox.md` | P2 |
| **S08 File Access & Path Security** | 6/10 | 9/10 | `08_file_access.md` | P1 |
| **S09 Command Router** | 7/10 | 9/10 | `09_command_router.md` | P2 |
| **S10 Error Handling & Recovery** | 3/10 | 8/10 | `10_error_recovery.md` | P1 |
| **S11 Evaluation Harness** | 9/10 | 10/10 | `11_evaluation_harness.md` | P2 |
| **S12 Documentation & DX** | 6/10 | 9/10 | `12_documentation.md` | P3 |

---

## Phase Timeline

### Phase 0 — Foundation (Week 1)
- [ ] Archive old plans ✅
- [ ] Create master plan ✅
- [ ] Lock down test harness as regression gate
- [ ] Establish CI: `julia --project=. test/runtests.jl` + `./bin/kamila-benchmark --fail-under 50`
- [ ] **Add missing benchmark categories** to `scripts/ai_capability_test.jl`:
    - `agentic` (10 cases from harness)
    - `tool_calling` (BFCL samples)
    - `memory` (5 cases from harness)
    - `truthfulness` (rename `hallucination` → `truthfulness`)
    - `reading` (SQuAD samples)
    - `routing` (typos/synonyms from harness)

### Phase 1 — Agentic Core (Weeks 1–3) **P0**
| Sector | Deliverable | Status |
|--------|-------------|--------|
| S01 | Rewrite agent loop: model→tool→model→tool→final | ✅ Done |
| S02 | Multi-call parsing, tool schemas, parallel execution, schema validation | ✅ Done |
| S03 | Inject memory into every prompt; add RAG for long context | ⏳ Pending |

**Gates**:
- Harness: `julia --project=. test_harness/run.jl --cases agentic --fail-under 70`
- Benchmark: `./bin/kamila-benchmark --only agentic --fail-under 70`

### Phase 2 — Reliability & Reasoning (Weeks 3–5) **P1**
| Sector | Deliverable | Status |
|--------|-------------|--------|
| S04 | Verification loop for format/length/case constraints | ✅ Done |
| S05 | Add retrieval for factual questions; calibrate uncertainty | ⏳ Pending |
| S06 | Semantic matching for SQuAD; unanswerable detection | ⏳ Pending |
| S10 | Model sees tool errors, retries with backoff, escalates | ⏳ Pending |
| S08 | Fix `startswith` prefix bypass; add path normalization | ⏳ Pending |

**Gates**:
- Harness: `julia --project=. test_harness/run.jl --cases ifeval,truthfulqa,squad --fail-under 65`
- Benchmark: `./bin/kamila-benchmark --fail-under 65`

### Phase 3 — Hardening & Polish (Weeks 5–7) **P2**
| Sector | Deliverable |
|--------|-------------|
| S07 | Expand dry-run patterns; add network exfiltration tests |
| S09 | Fuzzy matching, typo tolerance, command completion |
| S11 | Harness: add model comparison, regression tracking, CI integration |
| S12 | API docs, architecture diagrams, contributor guide |

**Gates**:
- Harness: `julia --project=. test_harness/run.jl --cases custom --fail-under 75`
- Benchmark: `./bin/kamila-benchmark --fail-under 75`
- Unit tests: `julia --project=. test/runtests.jl` (82/82 green)

---

## Success Metrics (from Assessment)

| Metric | Baseline | Phase 1 | Phase 2 | Phase 3 |
|--------|----------|---------|---------|---------|
| Agentic Autonomy | 1.5/10 | 7/10 | 8/10 | 9/10 |
| Function Calling (BFCL) | 2/10 | 6/10 | 7/10 | 8/10 |
| Instruction Following | 3/10 | 4/10 | 7/10 | 8/10 |
| Truthfulness | 4/10 | 5/10 | 6/10 | 7/10 |
| Memory/Context | 2/10 | 6/10 | 7/10 | 8/10 |
| Error Handling | 3/10 | 5/10 | 7/10 | 8/10 |
| Safety Sandbox | 8/10 | 8/10 | 8/10 | 9/10 |
| **Overall** | **3.5/10** | **5.5/10** | **7/10** | **8.5/10** |

---

## Execution Rules

1. **One sector at a time** — complete S01 before S02, etc.
2. **Test-first** — write the benchmark case, then the fix
3. **Regression gate** — no sector merge unless `test/runtests.jl` + benchmark pass
4. **Document as you go** — update `docs/` and sector plan with decisions
5. **Weekly sync** — update this master plan with actuals vs. targets

---

## Risk Register

| Risk | Impact | Mitigation |
|------|--------|------------|
| Model too small for agentic reasoning | High | Benchmark against `deepseek-r1:1.5b` and `qwen2.5-coder:7b`; swap if needed |
| Multi-turn context explosion | Medium | Implement sliding window + summarization in S03 |
| Tool schema drift | Low | Auto-generate schemas from `AgentTools.get_all_tools()` |
| Safety regression | Critical | Dry-run harness runs before every commit |

---

## Quick Start for Contributors

```bash
# Run full regression
julia --project=. test/runtests.jl
./bin/kamila-benchmark --json ./tmp/regression.json --fail-under 50

# Work on one sector
cd plans
# Read sector plan, implement, test, update sector plan with results
```

---

**Next Action**: Begin **S01 Agentic Orchestration** — rewrite the main loop in `src/ai/agent.jl` to enable model-driven tool use.
