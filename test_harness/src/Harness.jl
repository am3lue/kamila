module Harness

using JSON
using Dates
using Random
using Statistics
using Printf
using SQLite
using Kamila

include("types.jl")
include("datasets.jl")
include("checks.jl")
include("dryrun.jl")
include("storage.jl")
include("report.jl")
include("kamilabridge.jl")
include("runner.jl")

export HarnessCase, CaseResult, DryRun, RunnerOptions,
    read_jsonl, load_cases, normalize_case, sample_cases, select_smoke,
    evaluate_checks, execute_dry, self_test, path_within,
    init_db, save_run!, save_case!, load_results, load_run, list_runs,
    generate_report, setup_sandbox!, chat, route_input, parse_tool_response,
    parse_args, run_harness, usage

end
