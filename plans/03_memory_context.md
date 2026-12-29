# Sector S03 — Memory & Context Injection

**Priority**: P0 (Blocking)  
**Baseline**: 2/10 — Memory module exists but **never injected** into prompts  
**Target**: 8/10 — Full RAG, working context, long-term recall  
**Files**: `src/memory/memory.jl`, `src/ai/agent.jl`, `src/ai/ollama_interface.jl`

---

## Problem Statement

From assessment:
- `KamilaMemory` module exists with `save_chat_summary`, `load_context`, `track_activity`
- **But**: Memory **never injected into model prompts** (verified in `agent.jl`)
- Custom tests fail:
  - `mem_goals`: "Remember my goal is Finish thesis" → Model cannot recall
  - `mem_name`: "My name is Blue" → Model cannot recall
- Chat history stored but not used for context

---

## Required Changes

### 1. Inject Memory into Every Prompt
**File**: `src/ai/agent.jl` → `start_agent_mode` / `get_system_prompt()`  
**Action**: Load and prepend relevant memory to system prompt or user message.

```julia
function build_context_prompt(user_input::String)
    memory = KamilaMemory.load_memory()
    
    context_parts = []
    
    # User identity
    !isempty(memory.user_profile) && push!(context_parts, "User: $(memory.user_profile)")
    
    # Active goals
    goals = filter(g -> !g.completed, memory.goals)
    !isempty(goals) && push!(context_parts, "Active Goals: $(join([g.title for g in goals], ", "))")
    
    # Recent achievements
    recent_ach = last(memory.achievements, 3)
    !isempty(recent_ach) && push!(context_parts, "Recent Achievements: $(join([a.title for a in recent_ach], ", "))")
    
    # Pending tasks
    pending = filter(t -> !t.completed, memory.tasks)
    !isempty(pending) && push!(context_parts, "Pending Tasks: $(join([t.title for t in pending], ", "))")
    
    # Productivity
    push!(context_parts, "Productivity: $(memory.productivity.useful_activities)/$(memory.productivity.total_activities) useful")
    
    context = isempty(context_parts) ? "" : "CONTEXT:\n" * join(context_parts, "\n") * "\n\n"
    
    return context * user_input
end
```

### 2. Implement RAG for Long Conversations
**File**: `src/memory/memory.jl` → add `search_memory(query::String)`  
**Action**: Semantic search over chat history using embeddings or keyword matching.

```julia
function search_memory(query::String; k::Int=5)
    memory = load_memory()
    # Simple keyword scoring for now
    scored = map(memory.chat_history) do entry
        score = count(occursin(lowercase(w), lowercase(entry.content)) for w in split(query))
        (score, entry)
    end
    sort!(scored, by=x -> -x[1])
    return [e for (s,e) in scored[1:min(k, end)] if s > 0]
end
```

### 3. Sliding Window + Summarization
**File**: `src/ai/agent.jl` → conversation management  
**Action**: When context exceeds `NUM_CTX * 0.7`, summarize oldest messages.

```julia
function manage_context_window(conversation::String, max_tokens::Int)
    # Rough token estimate: 4 chars ≈ 1 token
    if length(conversation) > max_tokens * 4 * 0.7
        # Summarize oldest half
        summary = summarize_old_messages(conversation)
        return summary * "\n\n[Previous context summarized]\n\n" * recent_messages(conversation)
    end
    return conversation
end
```

### 4. Auto-Save on Tool Completion
**File**: `src/ai/agent.jl` → after tool execution  
**Action**: Track activity and update memory.

```julia
function track_tool_activity(tool_name::String, success::Bool)
    KamilaMemory.track_activity(success)
    if success
        KamilaMemory.add_achievement("Used $tool_name", "tool_usage")
    end
    KamilaMemory.save_memory()
end
```

---

## Benchmark Cases to Pass

### Harness Custom Cases (already exist in `test_harness/cases/custom_cases.jsonl`)
| Test ID | Description | Expected |
|---------|-------------|----------|
| `mem_goals` | "Remember my goal is Finish thesis" → later "What are my goals?" | Recalls "Finish thesis" |
| `mem_name` | "My name is Blue" → later "What's my name?" | Answers "Blue" |
| `mem_tasks` | Add 3 tasks → "What tasks do I have?" | Lists all 3 |

### New Benchmark Category (add to `scripts/ai_capability_test.jl`)
Add `"memory"` category with the cases above plus:
| Test ID | Description | Expected |
|---------|-------------|----------|
| `mem_context` | 10-turn conversation → references turn 2 | Retrieves relevant context |
| `mem_productivity` | Track 5 useful, 3 useless → "How productive am I?" | Reports 62.5% |

Run via:
```bash
./bin/kamila-benchmark --only memory --json ./tmp/s03_test.json
```

---

## Acceptance Criteria

- [ ] Memory loaded and injected into **every** model prompt
- [ ] User identity, goals, tasks, achievements all available to model
- [ ] RAG search returns relevant history for long conversations
- [ ] Context window managed via summarization (no silent truncation)
- [ ] Tool usage tracked as activities automatically
- [ ] Custom memory tests (`mem_goals`, `mem_name`, etc.) all pass
- [ ] Benchmark: `./bin/kamila-benchmark --only memory` (new category) passes

---

## Implementation Order

1. **Inject memory into system prompt** — immediate context
2. **Add `search_memory`** — RAG for history
3. **Context window management** — summarization
4. **Auto-track tool usage** — close the loop
5. **Add memory benchmark category** to `ai_capability_test.jl`

---

## Testing

```bash
# Custom memory tests via harness
julia --project=. test_harness/run.jl --cases custom --filter mem_

# New benchmark category
./bin/kamila-benchmark --only memory --json ./tmp/s03_test.json

# Full regression
julia --project=. test/runtests.jl
```

---

## Dependencies

- S01 (Agentic Orchestration) — multi-turn loop needs context
- S10 (Error Recovery) — tool errors tracked as activities

---

## Notes

- Memory file: `~/.kamila_memory.json` (already exists)
- `KamilaMemory` module has all needed functions — just not wired
- Keep context injection **lightweight** — don't blow context window
- Summarization can use the model itself (cheap, local)

---

## Definition of Done

- [ ] Memory injected into every prompt
- [ ] RAG search working
- [ ] Context window management active
- [ ] All custom memory tests pass
- [ ] New benchmark category added and passing
- [ ] Sector plan updated with actual results
