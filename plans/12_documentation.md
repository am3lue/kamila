# Sector S12 — Documentation & Developer Experience

**Priority**: P3  
**Baseline**: 6/10 — Scattered docs, no API reference, no contributor guide  
**Target**: 9/10 — Complete API docs, architecture diagrams, contributor guide, DX polish  
**Files**: `docs/`, `README.md`, `CONTRIBUTING.md` (new)

---

## Current State

- `docs/README.md` — User guide (13K lines)
- `docs/AI_BENCHMARK.md` — Benchmark usage (new)
- `docs/archived/` — Old plans
- No API reference, no architecture diagrams, no contributor guide
- Sector plans now in `plans/` but not linked from main docs

---

## Required Changes

### 1. API Reference (Auto-Generated)
**File**: `docs/api/` (new)  
**Action**: Generate from docstrings using `Documenter.jl`.

```julia
# docs/make.jl
using Documenter, Kamila
makedocs(modules=[Kamila], sitename="Kamila API", pages=[
    "Home" => "index.md",
    "Agent" => "agent.md",
    "Tools" => "tools.md",
    "Memory" => "memory.md",
    "Security" => "security.md",
])
deploydocs(repo="github.com/.../kamila.git")
```

### 2. Architecture Documentation
**File**: `docs/architecture.md` (new)  
**Action**: System diagram, data flow, module responsibilities.

```markdown
# Architecture Overview

## Module Diagram
```mermaid
graph TD
    User[User Input] --> Router[route_tool]
    Router -->|Tool| Tools[AgentTools]
    Router -->|Chat| Agent[Agent Loop]
    Agent --> Ollama[OllamaInterface]
    Tools --> FS[FileAccess]
    Tools --> Tasks[TaskManager]
    Tools --> Mem[KamilaMemory]
    Agent --> Mem
```

## Data Flow
1. User input → `route_tool()` (regex fallback)
2. If tool: execute → result → user
3. If chat: build prompt + memory context → Ollama → response
4. Response → verify constraints (S04) → display
```

### 3. Contributor Guide
**File**: `CONTRIBUTING.md` (new, repo root)  
**Action**: Setup, testing, PR process, sector plan workflow.

```markdown
# Contributing to Kamila

## Quick Start
```bash
git clone ...
cd kamila
julia --project=. -e 'using Pkg; Pkg.instantiate()'
./bin/kamila --setup
```

## Running Tests
```bash
# Unit tests
julia --project=. test/runtests.jl

# Benchmark (regression gate)
./bin/kamila-benchmark --fail-under 60 --json ./tmp/report.json
```

## Sector Plan Workflow
1. Read `plans/00_MASTER_PLAN.md` for current phase
2. Pick next unstarted sector
3. Read sector plan in `plans/XX_sector.md`
4. Implement → test → update sector plan with results
4. Update master plan gate status
5. PR with sector plan changes
```

### 4. Architecture Decision Records (ADRs)
**File**: `docs/adr/` (new)  
**Action**: Document key decisions.

```
docs/adr/
├── 0001-agentic-orchestration.md
├── 0002-tool-calling-multi-call.md
├── 0003-memory-injection.md
├── 0004-constraint-verification.md
├── 0005-file-access-security.md
└── ...
```

### 5. User Guide Refresh
**File**: `docs/README.md`  
**Action**: Update with agentic features, new commands, benchmark usage.

### 6. Sector Plan Index
**File**: `plans/README.md` (new)  
**Action**: Link all sectors with status badges.

```markdown
# Sector Plans

| Sector | Status | Score | Plan |
|--------|--------|-------|------|
| S01 Agentic Orchestration | 🔄 In Progress | 1.5→9 | [Plan](01_agentic_orchestration.md) |
| S02 Tool Calling | ⏳ Pending | 2→8 | [Plan](02_tool_calling.md) |
| ...
```

---

## Acceptance Criteria

- [ ] API reference auto-generated and deployed
- [ ] Architecture diagram with Mermaid
- [ ] CONTRIBUTING.md with sector workflow
- [ ] ADR template and first 3 ADRs
- [ ] README reflects agentic capabilities
- [ ] Sector plan index with status
- [ ] All docs in `docs/` (no root markdown except README/CONTRIBUTING)

---

## Implementation Order

1. **CONTRIBUTING.md** — immediate DX win
2. **Architecture diagram** — visual understanding
3. **API reference** — Documenter.jl setup
4. **ADR template** — decision tracking
5. **Sector index** — plan visibility
6. **README refresh** — user-facing

---

## Testing

```bash
# Build docs locally
julia --project=docs -e 'using Pkg; Pkg.instantiate(); include("docs/make.jl")'

# Check links
julia --project=docs -e 'using Documenter; Documenter.doctest(Kamila)'
```

---

## Dependencies

- All sectors — docs reflect implementation

---

## Notes

- Use `Documenter.jl` + `DocumenterMermaid` for diagrams
- Deploy to GitHub Pages via `deploydocs`
- Keep `docs/` clean — only generated + hand-written markdown
- Archive old docs in `docs/archived/` (already done)

---

## Definition of Done

- [ ] CONTRIBUTING.md exists with sector workflow
- [ ] Architecture diagram renders
- [ ] API reference builds and deploys
- [ ] ADR template + 3 ADRs
- [ ] Sector index with live status
- [ ] README updated for agentic features
- [ ] Sector plan updated with actual results
