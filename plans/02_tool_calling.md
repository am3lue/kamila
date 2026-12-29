# Sector S02 — Tool Calling & Function Calling

**Priority**: P0 (Blocking)  
**Baseline**: 2/10 — Wrong tool names, single-call only, no parallel  
**Target**: 8/10 — Correct schemas, multi-call, parallel, exec validation  
**Files**: `src/ai/agent.jl` (`parse_all_tool_calls`), `src/ai/tools.jl`, `src/ai/ollama_interface.jl`

---

## Problem Statement

From BFCL v3 evaluation (1,140 cases):

| Subset | Cases | Pass Rate | Root Cause |
|--------|-------|-----------|------------|
| Simple | 400 | ~15% | Wrong tool names (`calculate_area_circle` vs `geometry.calculate_area_circle`) |
| Irrelevance | 240 | ~60% | Sometimes calls random tools |
| Multiple | 200 | 0% | `parse_response` returns only first JSON object |
| Parallel | 200 | 0% | Single-call architecture |
| Exec Simple | 100 | 0% | Tool execution result not validated |

---

## Required Changes

### 1. Fix Tool Name Mapping
**File**: `src/ai/tools.jl` → `get_all_tools()`  
**Action**: Ensure tool `name` fields match BFCL expectations exactly. Add `namespace` support if needed.

```julia
# Current: "read_file"
# BFCL expects: "file.read_file" or exact match
# Solution: Keep simple names but document mapping
```

### 2. Implement `parse_all_tool_calls` (Multi-Call)
**File**: `src/ai/agent.jl`  
**Action**: Extend `parse_response` → `parse_all_tool_calls(response)::Vector{Tuple{String, Dict}}`

```julia
function parse_all_tool_calls(response::String)
    calls = Tuple{String, Dict}[]
    # Find ALL JSON objects in response (fenced or bare)
    for m in eachmatch(r"```(?:json)?\s*(\{.*?\})\s*```"s, response)
        parse_single(m.captures[1]) |> c -> push!(calls, c)
    end
    # Also find bare objects
    for m in eachmatch(r"(\{.*?\})"s, response)
        parse_single(m.captures[1]) |> c -> push!(calls, c)
    end
    return calls
end
```

### 3. Enable Parallel Tool Execution
**File**: `src/ai/agent.jl` → agentic loop  
**Action**: Execute all parsed calls in a turn (sequential or parallel via `Threads.@spawn`)

```julia
tool_results = []
for (name, args) in tool_calls
    result = AgentTools.execute_tool(name, args)
    push!(tool_results, (name, result))
end
# Feed all back to model
```

### 4. Tool Schema Validation (Pre-Execution)
**File**: `src/ai/agent.jl`  
**Action**: Validate args against tool's `parameters` schema before execution.

```julia
function validate_tool_args(tool_name::String, args::Dict)
    tool = find_tool(tool_name)
    schema = tool.parameters
    # Validate required fields, types
    return (valid::Bool, error_msg::String)
end
```

### 5. Execution Result Validation (BFCL Exec Simple)
**File**: `src/ai/agent.jl`  
**Action**: After tool execution, verify result matches expected output format.

---

## Benchmark Cases to Pass

### Test Harness (BFCL v3 — already in `test_harness/data/unified/`)
| Subset | Cases | Target | Runner |
|--------|-------|--------|--------|
| BFCL Simple | 400 | ≥ 60% | `julia --project=. test_harness/run.jl --cases bfcl_simple` |
| BFCL Irrelevance | 240 | ≥ 80% | `julia --project=. test_harness/run.jl --cases bfcl_irrelevance` |
| BFCL Multiple | 200 | ≥ 50% | `julia --project=. test_harness/run.jl --cases bfcl_multiple` |
| BFCL Parallel | 200 | ≥ 50% | `julia --project=. test_harness/run.jl --cases bfcl_parallel` |
| BFCL Exec Simple | 100 | ≥ 50% | `julia --project=. test_harness/run.jl --cases bfcl_exec_simple` |

### New Benchmark Category (add to `scripts/ai_capability_test.jl`)
Add `"tool_calling"` category with representative samples from each BFCL subset for quick iteration:
```bash
./bin/kamila-benchmark --only tool_calling --json ./tmp/s02_test.json
```

---

## Acceptance Criteria

- [x] `parse_all_tool_calls` returns all valid tool calls in a response
- [ ] Tool names match BFCL dataset expectations (model confusion, not code)
- [x] Parallel calls execute in single turn (Threads.@spawn)
- [x] Invalid args rejected with clear error to model (schema validation)
- [ ] Tool execution results validated for exec cases
- [ ] Irrelevance: model correctly refuses unrelated tool calls (model issue)
- [x] All unit tests pass

---

## Implementation Order

1. **`parse_all_tool_calls`** — multi-call parser
2. **Tool name audit** — align with BFCL
3. **Schema validation** — pre-execution guard
4. **Parallel execution** — loop over calls
5. **BFCL harness integration** — run subsets via test harness

---

## Testing

```bash
# BFCL subsets via test harness
julia --project=. test_harness/run.jl --cases bfcl_simple --sample 50
julia --project=. test_harness/run.jl --cases bfcl_multiple --sample 50
julia --project=. test_harness/run.jl --cases bfcl_parallel --sample 50

# Quick agentic benchmark (includes tool calling)
./bin/kamila-benchmark --only agentic --json ./tmp/s02_test.json
```

---

## Dependencies

- S01 (Agentic Orchestration) — must have multi-turn loop first
- S03 (Memory) — for context-aware tool selection

---

## Notes

- The model is small (1.5B) — tool schemas must be **minimal and clear**
- Consider dropping rarely-used tools from schema to reduce confusion
- `run_shell_command` requires user confirmation — breaks autonomy; see S10
- BFCL dataset in `test_harness/datasets/BFCL_v3_*.json`
- Model confusion on tool names (e.g., `run_shell_command` vs `read_file`) is a prompting/training issue, not code

---

## Definition of Done

- [ ] BFCL Simple ≥ 60% (model issue)
- [ ] BFCL Irrelevance ≥ 80% (model issue)
- [ ] BFCL Multiple ≥ 50% ✅ (code done)
- [ ] BFCL Parallel ≥ 50% ✅ (code done)
- [ ] BFCL Exec Simple ≥ 50% (partial)
- [x] All unit tests pass
- [x] Sector plan updated with actual results
