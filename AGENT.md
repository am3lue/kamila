# Kamila Agent — Technical Specification

**Version**: 0.1.0 (Active Development)  
**Language**: Julia 1.10+  
**Runtime**: Local Ollama (default: `deepseek-r1:1.5b`)  
**Platform**: Linux only  

---

## Overview

Kamila is a terminal-based AI assistant with two interaction modes:

| Mode | Entry Point | Description |
|------|-------------|-------------|
| **Mask Mode** (default) | `MaskMode.start_mask_mode()` | Auto-executing command router; runs deterministic tools via regex on user input |
| **Agent Mode** | `Agent.start_agent_mode()` | Conversational loop with optional model-driven tool use (WIP — see S01 plan) |

> **Current State (Dec 2026)**: Agent Mode is a **single-turn chat with regex-based tool routing**. The model is explicitly forbidden from emitting tool calls. Sector S01 (Agentic Orchestration) will rewrite the loop to enable true model-driven tool use.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                      Kamila.jl (main)                       │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐  │
│  │   Agent     │  │ AgentTools  │  │  OllamaInterface    │  │
│  │  (agent.jl) │──│  (tools.jl) │──│  (ollama_interface) │  │
│  └─────────────┘  └─────────────┘  └─────────────────────┘  │
│         │               │                    │              │
│         ▼               ▼                    ▼              │
│  ┌─────────────────────────────────────────────────────┐    │
│  │              Safety & Infrastructure                │    │
│  │  FileAccess │ TaskManager │ KamilaMemory │ Auth     │    │
│  └─────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
```

### Core Modules

| Module | Path | Responsibility |
|--------|------|----------------|
| `Agent` | `src/ai/agent.jl` | Conversation loop, system prompt, tool parsing, UI |
| `AgentTools` | `src/ai/tools.jl` | Tool definitions, execution, schemas |
| `OllamaInterface` | `src/ai/ollama_interface.jl` | HTTP client for local Ollama API |
| `FileAccess` | `src/security/file_access.jl` | Path allowlist, safe read/write |
| `TaskManager` | `src/tasks/task_manager.jl` | CRUD for tasks (JSONL storage) |
| `KamilaMemory` | `src/memory/memory.jl` | Long-term memory (JSON file) |
| `MaskMode` | `src/security/mask.jl` | Auto-executing command router |

---

## Available Tools

All tools are defined in `AgentTools.get_all_tools()` and exposed to the model via the system prompt.

| Tool | Description | Parameters | Safety |
|------|-------------|------------|--------|
| `run_shell_command` | Execute a bash command (requires user confirmation) | `command: string` | ⚠️ User confirm |
| `read_file` | Read a file within allowed directories | `file_path: string` | ✅ Allowlist |
| `write_file` | Write/overwrite a file within allowed directories | `file_path: string, content: string` | ✅ Allowlist |
| `add_task` | Create a task with metadata | `title, description?, category?, priority?, estimated_time?, due_date?` | ✅ Local only |
| `list_tasks` | List all pending tasks | *(none)* | ✅ Local only |
| `complete_task` | Mark a task complete by ID | `task_id: integer` | ✅ Local only |

### Allowed Directories (FileAccess)

```julia
const ALLOWED_DIRS = [
    joinpath(homedir(), "Desktop"),
    joinpath(homedir(), "Pictures"),
    joinpath(homedir(), "Documents"),
    joinpath(homedir(), "Downloads"),
    joinpath(homedir(), "Trash"),
    joinpath(homedir(), "Codes")
]
```

---

## Agent Mode — Current Behavior

### Conversation Loop (`start_agent_mode`)

```julia
while true
    user_input = readline()
    
    # 1. Handle slash commands (/help, /clear, /history, /tools, /thinking, /exit)
    if startswith(user_input, "/")
        handle_command(user_input)
        continue
    end
    
    # 2. Small-talk check (no tools)
    if is_small_talk(user_input)
        reply = chat_with_model(user_input, history)
        continue
    end
    
    # 3. Regex-based tool routing (deterministic, no model)
    tool_call = route_tool(user_input)
    if tool_call !== nothing
        tool_name, tool_args = tool_call
        output = AgentTools.execute_tool(tool_name, tool_args)
        format_tool_output(tool_name, output)
        update_history(user_input, output)
        continue
    end
    
    # 4. Plain conversation (model forbidden from tools)
    prompt = build_prompt(history, user_input) * "\n\nReply in plain natural language only. Do not output JSON."
    result = OllamaInterface.query_ollama_full(prompt)
    reply = extract_final_text(result["response"])
    format_ai_response(reply)
    update_history(user_input, reply)
end
```

### Key Functions

| Function | Purpose |
|----------|---------|
| `get_system_prompt()` | Builds system prompt with tool schemas |
| `is_small_talk(input)` | Filters greetings/thanks to plain chat |
| `route_tool(input)` | Regex router for explicit user commands |
| `parse_response(response)` | Extracts tool calls from model output (currently unused in Agent Mode) |
| `extract_final_text(text)` | Strips JSON/tool artifacts from model reply |
| `format_ai_response(text)` | Pretty-prints with Term.jl Panel |

---

## Agent Mode — Planned Behavior (Post-S01)

After Sector S01 completion, the loop becomes:

```julia
function agentic_loop(prompt::String, system_prompt::String)
    conversation = prompt
    max_turns = 5
    
    for turn in 1:max_turns
        result = OllamaInterface.query_ollama_full(conversation, system_prompt=system_prompt)
        response = result["response"]
        
        tool_calls = parse_all_tool_calls(response)  # Vector{Tuple{String, Dict}}
        if isempty(tool_calls)
            return response  # Final answer
        end
        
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

### Acceptance Criteria (S01)

- [ ] Model emits valid JSON tool calls without user-side regex
- [ ] Tool results fed back into conversation context
- [ ] Multi-turn loops work (max 5 turns)
- [ ] Parallel tool calls execute in single turn
- [ ] Error recovery: model sees tool error and retries
- [ ] Benchmark: `./bin/kamila-benchmark --only agentic` ≥ 7/10

---

## Configuration

### Environment

| Variable | Default | Description |
|----------|---------|-------------|
| `OLLAMA_HOST` | `http://localhost:11434` | Ollama API endpoint |
| `KAMILA_MODEL` | `kamila:latest` | Model tag (alias for `deepseek-r1:1.5b`) |

### Files

| Path | Purpose |
|------|---------|
| `~/.kamila_memory.json` | Long-term memory (key-value) |
| `~/.kamila_config.json` | User preferences |
| `~/.kamila_tasks.jsonl` | Task storage (JSONL) |

---

## Testing & Benchmarks

### Unit Tests

```bash
julia --project=. test/runtests.jl
# 82 tests across: tools, security, memory, tasks, agent logic
```

### Benchmark Suite

```bash
# Full benchmark
./bin/kamila-benchmark --json ./tmp/report.json

# Specific category (post-S01)
./bin/kamila-benchmark --only agentic --json ./tmp/agentic.json

# Fail-under gate (CI)
./bin/kamila-benchmark --fail-under 70
```

### Test Harness

```bash
# Custom cases (agentic, ifeval, truthfulqa, squad, routing)
julia --project=. test_harness/run.jl --cases agentic --fail-under 70
```

---

## Development Workflow

### Adding a New Tool

1. Add function in `AgentTools` module (`tools.jl`)
2. Add `Tool` struct to `get_all_tools()` with schema
3. Tool automatically appears in system prompt
4. Add test case in `test/tool_integration_test.jl`
5. Run regression: `julia --project=. test/runtests.jl`

### Modifying Agent Behavior

| Change | File |
|--------|------|
| System prompt / tool schemas | `src/ai/agent.jl` → `get_system_prompt()` |
| Conversation loop | `src/ai/agent.jl` → `start_agent_mode()` |
| Tool parsing | `src/ai/agent.jl` → `parse_response()` / `parse_all_tool_calls()` |
| Tool execution | `src/ai/tools.jl` → `execute_tool()` |
| Model parameters | `src/ai/ollama_interface.jl` |

---

## Known Limitations (Pre-S01)

1. **No model-driven tools** — Model never sees tool schemas or results
2. **Single-turn only** — No multi-step reasoning or tool chaining
3. **Regex routing only** — User must use specific phrasing for tools
4. **No parallel calls** — One tool per turn max
5. **No error recovery** — Tool errors end the interaction
6. **Small context window** — Max 10 messages (5 turns) in history

---

## Roadmap Reference

| Sector | Plan | Status |
|--------|------|--------|
| S01 Agentic Orchestration | `plans/01_agentic_orchestration.md` | 🔄 In Progress |
| S02 Tool Calling | `plans/02_tool_calling.md` | ⏳ Pending |
| S03 Memory & Context | `plans/03_memory_context.md` | ⏳ Pending |
| S04 Instruction Following | `plans/04_instruction_following.md` | ⏳ Pending |
| S05 Truthfulness | `plans/05_truthfulness.md` | ⏳ Pending |
| S06 Reading Comprehension | `plans/06_reading_comprehension.md` | ⏳ Pending |
| S07 Safety Sandbox | `plans/07_safety_sandbox.md` | ⏳ Pending |
| S08 File Access | `plans/08_file_access.md` | ⏳ Pending |
| S09 Command Router | `plans/09_command_router.md` | ⏳ Pending |
| S10 Error Recovery | `plans/10_error_recovery.md` | ⏳ Pending |
| S11 Evaluation Harness | `plans/11_evaluation_harness.md` | ⏳ Pending |
| S12 Documentation | `plans/12_documentation.md` | ⏳ Pending |

---

## Quick Reference

```bash
# Start Kamila
julia --project=. -e 'using Kamila; Kamila.main()'

# Run agent mode directly
julia --project=. -e 'using Kamila; Kamila.Agent.start_agent_mode()'

# Run tests
julia --project=. test/runtests.jl

# Benchmark
./bin/kamila-benchmark --json out.json
```
