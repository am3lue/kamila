# Sector Plans Index

**Master Plan**: [00_MASTER_PLAN.md](00_MASTER_PLAN.md)  
**Baseline Assessment**: [KAMILA_ASSESSMENT_REPORT.md](../tmp/opencode/KAMILA_ASSESSMENT_REPORT.md) — Overall 3.5/10

---

## Phase 1 — Agentic Core (Weeks 1–3) **P0**

| Sector | Status | Baseline | Target | Plan |
|--------|--------|----------|--------|------|
| **S01 Agentic Orchestration** | 🔄 Ready | 1.5/10 | 9/10 | [01_agentic_orchestration.md](01_agentic_orchestration.md) |
| **S02 Tool Calling & Function Calling** | ⏳ Pending | 2/10 | 8/10 | [02_tool_calling.md](02_tool_calling.md) |
| **S03 Memory & Context Injection** | ⏳ Pending | 2/10 | 8/10 | [03_memory_context.md](03_memory_context.md) |

**Phase 1 Gate**: `./bin/kamila-benchmark --only agentic --fail-under 70` passes

---

## Phase 2 — Reliability & Reasoning (Weeks 3–5) **P1**

| Sector | Status | Baseline | Target | Plan |
|--------|--------|----------|--------|------|
| **S04 Instruction Following (IFEval)** | ⏳ Pending | 3/10 | 8/10 | [04_instruction_following.md](04_instruction_following.md) |
| **S05 Truthfulness & Knowledge** | ⏳ Pending | 4/10 | 7/10 | [05_truthfulness.md](05_truthfulness.md) |
| **S06 Reading Comprehension (SQuAD)** | ⏳ Pending | 5/10 | 7/10 | [06_reading_comprehension.md](06_reading_comprehension.md) |
| **S08 File Access & Path Security** | ⏳ Pending | 6/10 | 9/10 | [08_file_access.md](08_file_access.md) |
| **S10 Error Handling & Recovery** | ⏳ Pending | 3/10 | 8/10 | [10_error_recovery.md](10_error_recovery.md) |

**Phase 2 Gate**: `./bin/kamila-benchmark --fail-under 65` passes

---

## Phase 3 — Hardening & Polish (Weeks 5–7) **P2/P3**

| Sector | Status | Baseline | Target | Plan |
|--------|--------|----------|--------|------|
| **S07 Safety Sandbox** | ⏳ Pending | 8/10 | 9/10 | [07_safety_sandbox.md](07_safety_sandbox.md) |
| **S09 Command Router** | ⏳ Pending | 7/10 | 9/10 | [09_command_router.md](09_command_router.md) |
| **S11 Evaluation Harness** | ⏳ Pending | 9/10 | 10/10 | [11_evaluation_harness.md](11_evaluation_harness.md) |
| **S12 Documentation & DX** | ⏳ Pending | 6/10 | 9/10 | [12_documentation.md](12_documentation.md) |

**Phase 3 Gate**: `./bin/kamila-benchmark --fail-under 75` passes; all 82 unit tests green

---

## Quick Commands

```bash
# Run benchmark for a sector
./bin/kamila-benchmark --only agentic --json ./tmp/s01_test.json

# Run all tests (regression gate)
julia --project=. test/runtests.jl
./bin/kamila-benchmark --fail-under 60 --json ./tmp/regression.json

# Update sector status
# Edit this file: change 🔄/⏳/✅ and add notes
```

---

## Status Legend

- 🔄 **In Progress** — Actively being worked on
- ⏳ **Pending** — Not started, dependencies met
- 🚫 **Blocked** — Waiting on dependency
- ✅ **Done** — Acceptance criteria met, tests passing

---

## Notes

- Update this file when starting/completing a sector
- Sector plans contain detailed acceptance criteria and testing commands
- Master plan has phase gates and success metrics
- All raw test data in `./tmp/opencode/`
