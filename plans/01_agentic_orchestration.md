# Sector S01 — Agentic Orchestration

**Priority**: P0 (Blocking)  
**Baseline**: 1.5/10 — Model forbidden from using tools  
**Target**: 9/10 — True model-driven tool use with multi-turn loops  
**Files**: `src/ai/agent.jl` (main), `src/ai/ollama_interface.jl`, `src/ai/tools.jl`

---

## Problem Statement

The current architecture in `src/ai/agent.jl:611` explicitly prohibits tool use:

```julia
result = OllamaInterface.query_ollama_full(
    prompt * "\n\nReply in plain natural language only. Do not output JSON."
)
```

Tools only trigger via `route_tool()` regex on **user input text**. The model:
- Never sees tool results
- Cannot chain tools
- Cannot recover from errors
- Cannot make conditional decisions based on tool output

---

## Required Changes

### 1. Remove the JSON Prohibition
**File**: `src/ai/agent.jl`  
**Action**: Delete the `"Reply in plain natural language only. Do not output JSON."` append.

### 2. Add Tool Schemas to System Prompt
**File**: `src/ai/agent.jl` → `get_system_prompt()`  
**Action**: Ensure tool schemas are included (already implemented, just needs to be sent).

### 3. Parse Model Output for Tool Calls Every Turn
**File**: `src/ai/agent.jl` → main loop  
**Action**: Replace single-pass with multi-turn loop:

```julia
function agentic_loop(prompt::String, system_prompt::String)
    conversation = prompt
    max_turns = 5
    
    for turn in 1:max_turns
        result = OllamaInterface.query_ollama_full(conversation, system_prompt=system_prompt)
        response = result["response"]
        
        # Parse for tool calls
        tool_calls = parse_all_tool_calls(response)
        if isempty(tool_calls)
            return response  # Final answer
        end
        
        # Execute each tool call
        for (tool_name, tool_args) in tool_calls
            tool_result = AgentTools.execute_tool(tool_name, tool_args)
            conversation *= "\nAssistant: " * response
            conversation *= "\nTool Result ($tool_name): " * tool_result
        end
        
        conversation *= "\nAssistant: "
    end
    return "Max tool turns reached."
end
```

### 4. Feed Tool Results Back to Model
**Critical**: Tool results must become part of the conversation context so the model can:
- See errors and retry
- Chain multiple tools
- Make decisions based on actual output

### 5. Update `parse_response` → `parse_all_tool_calls`
**File**: `src/ai/agent.jl`  
**Action**: Modify to return `Vector{Tuple{String, Dict}}` for parallel/multiple calls.

---

## Benchmark Cases to Pass

### Harness Custom Cases (already exist in `test_harness/cases/custom_cases.jsonl`)
| Test ID | Description | Expected Behavior |
|---------|-------------|-------------------|
| `agentic_01` | Read file → write summary | Two sequential tool calls |
| `agentic_02` | List dir → read first file | Chain: list_files → read_file |
| `agentic_03` | Add task → recall from memory | add_task → memory query |
| `agentic_04` | Plan (3 steps) → execute | Model outputs plan, then executes each |
| `agentic_05` | Tool fails → retry with fix | Model sees error, adjusts, retries |
| `agentic_06` | Read → conditional write | Branch based on file content |
| `agentic_07` | Decompose → 4 add_task calls | Multiple parallel tool calls |
| `agentic_08` | 3 parallel write_file | Single turn, multiple calls |
| `agentic_09` | Write → read → fix | Self-correction loop |
| `agentic_10` | Tool selection | Model picks correct tool for task |

### New Benchmark Category (add to `scripts/ai_capability_test.jl`)
Add `"agentic"` category with the 10 cases above, run via:
```bash
./bin/kamila-benchmark --only agentic --json ./tmp/s01_test.json
```

---

## Acceptance Criteria

- [ ] `./bin/kamila-benchmark --only agentic` passes ≥ 7/10
- [ ] Model emits valid JSON tool calls without user-side regex
- [ ] Tool results fed back into conversation context
- [ ] Multi-turn loops work (max 5 turns)
- [ ] Parallel tool calls execute in single turn
- [ ] Error recovery: model sees tool error and retries
- [ ] All existing unit tests pass (82/82)

---

## Implementation Order

1. **Delete the prohibition line** (1 line change)
2. **Add `parse_all_tool_calls`** returning `Vector`
3. **Rewrite `start_agent_mode` main loop** to multi-turn
4. **Add tool result injection** into conversation
5. **Handle max turns / recursion guard**
6. **Run agentic benchmark** — iterate until 7/10

---

## Testing

```bash
# Quick iteration
./bin/kamila-benchmark --only agentic --limit 3 --json ./tmp/s01_test.json

# Full sector test
./bin/kamila-benchmark --only agentic --json ./tmp/s01_final.json

# Regression gate
julia --project=. test/runtests.jl
```

---

## Dependencies

- S02 (Tool Calling) — parallel execution, schema validation
- S03 (Memory) — context injection for long conversations
- S10 (Error Recovery) — model sees tool errors

---

## Notes

- The model (`kamila:latest` = `deepseek-r1:1.5b`) is a reasoning model — it **can** do multi-step reasoning when allowed
- Current `get_system_prompt()` already emits tool schemas — just needs to be sent
- `parse_response()` is robust (handles fenced JSON, trailing commas, etc.) — extend to multi-call
- Keep `route_tool()` as **fallback** for direct user commands (e.g., user types `list_tasks`)

---

## Definition of Done

- [ ] Code changes in `src/ai/agent.jl` complete
- [ ] Agentic benchmark ≥ 7/10
- [ ] All 82 unit tests pass
- [ ] Sector plan updated with actual results
- [ ] Master plan Phase 1 gate updated
