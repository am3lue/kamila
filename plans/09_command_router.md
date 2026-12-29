# Sector S09 — Command Router

**Priority**: P2 (Functional)  
**Baseline**: 7/10 — Regex routes ~20 patterns to 7 tools  
**Target**: 9/10 — Fuzzy matching, typo tolerance, completion, extensibility  
**Files**: `src/ai/agent.jl` (`route_tool`), `src/ai/tools.jl`

---

## Current State (from Assessment)

`route_tool()` handles ~20 natural-language patterns:
- ✅ `add task "Buy milk"` → `add_task`
- ✅ `list tasks` / `show my tasks` → `list_tasks`
- ✅ `complete task 3` → `complete_task`
- ✅ `read file ~/Desktop/notes.txt` → `read_file`
- ✅ `list files in ~/Desktop` → `run_shell_command("ls -la ~/Desktop")`
- ✅ `run command "ls -la"` → `run_shell_command` (with user confirmation)

**But**: Brittle regex, no fuzzy matching, typos fail completely.

---

## Required Changes

### 1. Fuzzy Matching for Commands
**File**: `src/ai/agent.jl` → `route_tool`  
**Action**: Use Levenshtein distance for typo tolerance.

```julia
using StringDistances  # or implement simple Levenshtein

function fuzzy_match(input::String, patterns::Vector{String}; threshold=0.8)
    best = (score=0.0, pattern="")
    for p in patterns
        score = 1.0 - evaluate(Levenshtein(), lowercase(input), lowercase(p)) / max(length(input), length(p))
        score > best.score && (best = (score, p))
    end
    best.score >= threshold ? best.pattern : nothing
end
```

### 2. Command Completion / Suggestions
**File**: `src/ai/agent.jl` → TUI integration  
**Action**: Tab-completion for tool commands.

```julia
function command_completions(prefix::String)::Vector{String}
    all_commands = [
        "list tasks", "show tasks", "add task", "complete task",
        "read file", "write file", "list files", "show files",
        "run command", "execute", "ls",
    ]
    filter(c -> startswith(lowercase(c), lowercase(prefix)), all_commands)
end
```

### 3. Extensible Command Registry
**File**: `src/ai/agent.jl` → new `CommandRegistry`  
**Action**: Replace hardcoded regex with declarative registry.

```julia
struct CommandSpec
    name::String
    patterns::Vector{String}
    tool::String
    arg_extractor::Function  # (input) -> Dict
    description::String
end

const COMMAND_REGISTRY = CommandSpec[
    CommandSpec("list_tasks", ["list tasks", "show tasks", "show my tasks"],
                "list_tasks", _ -> Dict(), "List all pending tasks"),
    CommandSpec("add_task", ["add task", "create task"],
                "add_task", extract_task_title, "Add a new task"),
    # ...
]

function route_tool(input::String)
    for spec in COMMAND_REGISTRY
        for pattern in spec.patterns
            if fuzzy_match(input, [pattern]) !== nothing
                return (spec.tool, spec.arg_extractor(input))
            end
        end
    end
    return nothing
end
```

### 4. Natural Language → Structured Args
**File**: `src/ai/agent.jl` → arg extractors  
**Action**: Improve extraction for complex commands.

```julia
function extract_task_title(input::String)
    m = match(r"(?:add|create)\s+(?:a\s+)?task\s+(?:to\s+)?(.+?)(?:\s+please)?$"i, input)
    return m !== nothing ? Dict("title" => strip(m.captures[1])) : Dict()
end

function extract_file_path(input::String)
    m = match(r"(?:read|open|cat)\s+(?:the\s+)?(?:file\s+)?(.+?)(?:\s+please)?$"i, input)
    return m !== nothing ? Dict("file_path" => strip(m.captures[1])) : Dict()
end
```

---

## Benchmark Cases to Pass

### Harness Custom Cases (already exist in `test_harness/cases/custom_cases.jsonl` — `category: "typos"`)
| Test | Baseline | Target |
|------|----------|--------|
| Exact commands | 100% | 100% |
| Typos (1-2 char, e.g., `raed`, `lst`, `opne`) | 0% | 80% |
| Synonyms ("show" vs "list") | 60% | 95% |
| Partial input (tab-complete) | N/A | Working |
| New command registration | Manual code | Declarative |

### New Benchmark Category (add to `scripts/ai_capability_test.jl`)
Add `"routing"` category with fuzzy/synonym tests for quick iteration:
```bash
./bin/kamila-benchmark --only routing --json ./tmp/s09_test.json
```

---

## Acceptance Criteria

- [ ] Typo tolerance: `lsit tasks` → `list_tasks`
- [ ] Synonym handling: `show my tasks` = `list tasks` = `display tasks`
- [ ] Tab completion in TUI for tool commands
- [ ] Declarative registry — add new command in one place
- [ ] Arg extraction robust for all 7 tools
- [ ] No regression on existing patterns

---

## Implementation Order

1. **Fuzzy matching** — Levenshtein for typo tolerance
2. **Command registry** — declarative spec replaces regex
3. **Arg extractors** — robust parameter parsing
4. **TUI completion** — tab-complete for commands
5. **Benchmark** — custom router test cases

---

## Testing

```bash
# Router unit tests
julia --project=. test/runtests.jl  # includes agent_logic_test

# Custom router cases
julia --project=. test_harness/run.jl --cases custom --filter route_

# Quick check
./bin/kamila-benchmark --only routing --json ./tmp/s09_test.json
```

---

## Dependencies

- S01 (Agentic Orchestration) — router is fallback for direct user commands
- S02 (Tool Calling) — router triggers tools

---

## Notes

- Keep `route_tool()` as **fallback** — primary path is model-driven (S01)
- Router should handle: direct user commands, TUI shortcuts, aliases
- Fuzzy threshold: 0.8 balances typo tolerance vs false positives
- Registry pattern allows plugins/extensions later

---

## Definition of Done

- [ ] Typo tolerance ≥ 80% on 1-2 char edits
- [ ] Synonym coverage ≥ 95%
- [ ] Declarative registry implemented
- [ ] Tab completion in TUI
- [ ] All existing patterns still work
- [ ] Sector plan updated with actual results
