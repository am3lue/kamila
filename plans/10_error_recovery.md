# Sector S10 — Error Handling & Recovery

**Priority**: P1  
**Baseline**: 3/10 — Model blind to tool failures, no retry, user confirmation breaks autonomy  
**Target**: 8/10 — Model sees errors, retries with backoff, escalates  
**Files**: `src/ai/agent.jl`, `src/ai/tools.jl`, `src/ai/ollama_interface.jl`

---

## Problem Statement

From assessment:
- Tool errors printed to user, **model never sees them**
- No retry logic, no model-based recovery
- `run_shell_command` requires **user confirmation** — breaks autonomy
- Model output errors (timeouts, connection) caught but not fed back

Agentic test failures:
| Test | Failure |
|------|---------|
| `agentic_05` Error recovery | Model outputs shell-like text "mkfile..." instead of retrying |
| `agentic_09` Self-correction | Outputs `cp` command as text |

---

## Required Changes

### 1. Feed Tool Errors to Model
**File**: `src/ai/agent.jl` → agentic loop  
**Action**: On tool error, inject error into conversation for model to handle.

```julia
try
    result = AgentTools.execute_tool(tool_name, tool_args)
catch e
    # Inject error into conversation
    conversation *= "\nTool Error ($tool_name): $(sprint(showerror, e))"
    conversation *= "\nPlease analyze the error and retry with corrected arguments, or explain why it cannot be done."
    continue  # Let model decide next action
end
```

### 2. Retry with Backoff (Model-Driven)
**File**: `src/ai/agent.jl` → agentic loop  
**Action**: Model sees error, adjusts arguments, retries. Max 3 retries per tool.

```julia
const MAX_TOOL_RETRIES = 3

function execute_with_retry(tool_name, tool_args, conversation)
    for attempt in 1:MAX_TOOL_RETRIES
        try
            return AgentTools.execute_tool(tool_name, tool_args)
        catch e
            if attempt == MAX_TOOL_RETRIES
                conversation *= "\nTool failed after $MAX_TOOL_RETRIES attempts: $e"
                return "ERROR: $e"
            end
            # Let model fix and retry
            conversation *= "\nAttempt $attempt failed: $e. Please fix and retry."
            # Next loop iteration will re-query model
        end
    end
end
```

### 3. Remove User Confirmation for `run_shell_command` (Autonomy)
**File**: `src/ai/tools.jl` → `run_shell_command`  
**Action**: Make confirmation optional (configurable). Default: off for autonomous mode.

```julia
function run_shell_command(args::Dict; require_confirmation::Bool=true)
    command = get(args, "command", "")
    
    if require_confirmation
        # Current behavior
        println("⚠️  SECURITY ALERT: Execute: $command")
        print("Allow? (y/N): ")
        readline() == "y" || return "Error: Denied by user."
    end
    
    # Autonomous mode: just execute (sandbox still protects)
    return read(`bash -c $command`, String)
end
```

### 4. Connection/Timeout Error Feedback
**File**: `src/ai/ollama_interface.jl` → `query_ollama_full`  
**Action**: Return structured error that agentic loop can parse.

```julia
return Dict(
    "response" => "",
    "thinking" => "",
    "done_reason" => "error",
    "error_type" => "timeout",  # or "connection", "model_error"
    "error_message" => string(e),
)
```

### 5. Escalation Path
**File**: `src/ai/agent.jl`  
**Action**: After max retries, model summarizes failure and suggests manual intervention.

---

## Benchmark Cases to Pass

| Test | Baseline | Target |
|------|----------|--------|
| `agentic_05` Error recovery | 0% | 80% |
| `agentic_09` Self-correction | 0% | 70% |
| Tool timeout handling | N/A | Model sees timeout, retries |
| Connection error handling | N/A | Model sees error, escalates |
| Max retry escalation | N/A | Model summarizes, suggests manual |

---

## Acceptance Criteria

- [ ] Tool errors injected into conversation context
- [ ] Model retries with corrected arguments (max 3)
- [ ] `run_shell_command` has autonomous mode (configurable)
- [ ] Connection/timeouts returned as structured errors
- [ ] Escalation after max retries
- [ ] Agentic error recovery tests pass ≥ 70%
- [ ] No regression on successful tool executions

---

## Implementation Order

1. **Error injection** — feed tool errors to model
2. **Retry loop** — model-driven with backoff
3. **Autonomous shell** — config flag for `run_shell_command`
4. **Structured errors** — from Ollama interface
5. **Escalation** — model summarizes after max retries
6. **Agentic benchmark** — verify recovery tests

---

## Testing

```bash
# Agentic error recovery tests
julia --project=. test_harness/run.jl --cases agentic --filter agentic_05
julia --project=. test_harness/run.jl --cases agentic --filter agentic_09

# Full agentic suite
./bin/kamila-benchmark --only agentic --json ./tmp/s10_test.json

# Regression
julia --project=. test/runtests.jl
```

---

## Dependencies

- S01 (Agentic Orchestration) — multi-turn loop required
- S02 (Tool Calling) — error handling for all tools
- S07 (Safety) — autonomous shell still sandboxed

---

## Notes

- Safety sandbox (S07) still protects even in autonomous mode
- User confirmation can be re-enabled via config for cautious users
- Model is small (1.5B) — error messages must be clear and actionable
- Max 3 retries prevents infinite loops

---

## Definition of Done

- [ ] Tool errors visible to model
- [ ] Model retries with corrections (max 3)
- [ ] Autonomous shell mode works
- [ ] Structured error types from Ollama
- [ ] Escalation after max retries
- [ ] Agentic error recovery ≥ 70%
- [ ] Sector plan updated with actual results
