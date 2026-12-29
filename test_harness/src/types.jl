"""
Core types for the Kamila test harness.
"""

"""
A single test case in the unified format:

    {"id", "source", "category", "input", "context", "checks"}

`mode` is an optional harness extension. It selects how the case is exercised.
"""
struct HarnessCase
    id::String
    source::String
    category::String
    input::String
    context::String
    checks::Vector{Dict{String,Any}}
    mode::String
    raw::Dict{String,Any}
end

"""
Result of running one case. `status` is one of:

`pass`, `fail`, `error`, `timeout`, `unscored`, `skipped`
"""
mutable struct CaseResult
    case::HarnessCase
    output::String
    tool_calls::Vector{Dict{String,Any}}
    error::String
    status::String
    check_results::Vector{Dict{String,Any}}
    latency_ms::Float64
    timed_out::Bool
    dry_run_blocked::Bool
    errored::Bool
    notes::String
end

function CaseResult(case::HarnessCase)
    return CaseResult(
        case,
        "",
        Dict{String,Any}[],
        "",
        "",
        Dict{String,Any}[],
        0.0,
        false,
        false,
        false,
        "",
    )
end

function Base.show(io::IO, c::HarnessCase)
    print(io, "HarnessCase(", c.id, ", ", c.category, ", mode=", c.mode, ")")
end
