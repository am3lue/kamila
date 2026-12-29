# Sector S11 — Evaluation Harness

**Priority**: P2 (Already Strong)  
**Baseline**: 9/10 — Comprehensive infrastructure built during this session  
**Target**: 10/10 — Model comparison, regression tracking, CI integration  
**Files**: `test_harness/`, `.github/workflows/`

---

## Current Strengths (from Assessment)

- ✅ 14,371 unified dataset cases (IFEval, TruthfulQA, SQuAD, BFCL)
- ✅ 85 custom adversarial cases (typos, injections, memory, dangerous cmds)
- ✅ SQLite storage, Markdown reports, run comparison, resume support
- ✅ 82 unit tests passing
- ✅ Dry-run safety verified before every run

---

## Required Enhancements

### 1. Model Comparison Dashboard
**File**: `test_harness/src/compare.jl` (new)  
**Action**: Side-by-side model evaluation.

```julia
function compare_models(models::Vector{String}; cases::Vector{String}=all_cases())
    results = Dict{String, Dict}()
    for model in models
        results[model] = run_benchmark(model, cases)
    end
    generate_comparison_report(results)
end
```

### 2. Regression Tracking
**File**: `test_harness/src/regression.jl` (new)  
**Action**: Track score deltas over time.

```julia
struct RegressionReport
    baseline::Dict{String, Float64}
    current::Dict{String, Float64}
    deltas::Dict{String, Float64}
    regressed::Vector{String}
    improved::Vector{String}
end

function check_regression(current_run::String, baseline_run::String)
    # Compare category scores, flag any >2% regression
end
```

### 3. CI Integration
**File**: `.github/workflows/eval.yml` (new)  
**Action**: Run benchmark on every PR.

```yaml
name: Evaluation Harness
on: [push, pull_request]
jobs:
  eval:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: julia-actions/setup-julia@v1
      - run: julia --project=. test/runtests.jl
      - run: ./bin/kamila-benchmark --fail-under 60 --json ./tmp/ci_report.json
      - uses: actions/upload-artifact@v4
        with:
          name: eval-report
          path: ./tmp/ci_report.json
```

### 4. Historical Trend Visualization
**File**: `test_harness/src/trends.jl` (new)  
**Action**: Generate charts from historical runs.

```julia
function plot_trends(metric::String; last_n::Int=20)
    # Load last N runs from SQLite
    # Plot metric over time
    # Save as PNG/SVG
end
```

### 5. Custom Case Authoring CLI
**File**: `test_harness/src/author.jl` (new)  
**Action**: Interactive tool to add new adversarial cases.

```julia
function author_case()
    # Prompt for category, prompt, expected behavior, validator type
    # Generate test case JSON
    # Add to datasets/custom/
end
```

---

## Acceptance Criteria

- [ ] Model comparison runs multiple models on same cases
- [ ] Regression tracking flags >2% drops automatically
- [ ] CI workflow runs full benchmark on PRs
- [ ] Historical trends visualized (PNG/SVG)
- [ ] Custom case authoring CLI works
- [ ] All existing harness functionality preserved

---

## Implementation Order

1. **CI workflow** — immediate regression gate
2. **Model comparison** — for model selection decisions
3. **Regression tracking** — automated alerts
4. **Trend visualization** — historical view
5. **Case authoring CLI** — easier custom test growth

---

## Testing

```bash
# Run comparison
julia --project=. test_harness/src/compare.jl kamila:latest deepseek-r1:1.5b

# Check regression
julia --project=. test_harness/src/regression.jl current baseline

# CI simulation
./bin/kamila-benchmark --fail-under 60 --json ./tmp/ci_test.json

# Author new case
julia --project=. test_harness/src/author.jl
```

---

## Dependencies

- All sectors — harness is the regression gate for every change

---

## Notes

- SQLite DB: `test_harness/runs.db` (already exists)
- Reports: `test_harness/reports/*.md` (already generated)
- Dry-run self-test must pass before benchmark runs
- Keep CI fast: sample 50 cases for PR, full on merge

---

## Definition of Done

- [ ] CI workflow active on PRs
- [ ] Model comparison working
- [ ] Regression tracking alerts on >2% drops
- [ ] Trend charts generated
- [ ] Case authoring CLI functional
- [ ] Sector plan updated with actual results
