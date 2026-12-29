"""
Command-line runner.
"""

const HARNESS_ROOT = dirname(@__DIR__)
const DEFAULT_KAMILA_ROOT = dirname(HARNESS_ROOT)

Base.@kwdef mutable struct RunnerOptions
    cases::String = "custom"
    datasets::Vector{String} = String[]
    sample::Int = 0
    seed::Int = 42
    categories::Vector{String} = String[]
    timeout::Float64 = 60.0
    resume::Bool = false
    run_id::String = ""
    db_path::String = joinpath(HARNESS_ROOT, "runs", "harness.sqlite")
    report_dir::String = joinpath(HARNESS_ROOT, "runs")
    no_model::Bool = false
    smoke::Bool = false
    memory_fixture::String = joinpath(HARNESS_ROOT, "fixtures", "memory.json")
    use_real_memory::Bool = false
    keep_sandbox::Bool = false
    compare_run::String = ""
    report_only::Bool = false
    list_categories::Bool = false
    list_cases::Bool = false
    verbose::Bool = false
    stratify::Bool = true
    kamila_root::String = DEFAULT_KAMILA_ROOT
    help::Bool = false
end

function usage()
    return """
Kamila test harness

Usage:
  julia --project=test_harness test_harness/run.jl [options]

Case selection:
  --cases VALUE        custom (default), all, or a JSONL file/directory
  --dataset PATH       additional JSONL file/directory (repeatable)
  --category VALUE     only categories containing VALUE (repeatable)
  --sample N           deterministic sample size (0 = all)
  --seed N             sampling seed (default 42)
  --smoke              balanced 20-case first-run selection
  --no-stratify        sample without category round-robin

Execution:
  --timeout SECONDS    per-case timeout (default 60)
  --no-model           skip cases that need Ollama (reported as skipped)
  --run-id ID          explicit run id (also used with --resume)
  --resume             resume an existing --run-id, skipping finished cases
  --db PATH            SQLite database (default test_harness/runs/harness.sqlite)
  --report-dir PATH    report and log directory
  --memory-fixture P   memory JSON fixture (default test_harness/fixtures/memory.json)
  --use-real-memory    copy the real ~/.kamila_memory.json into the temp sandbox
  --keep-sandbox       keep the temporary HOME after the run
  --verbose            print each case result

Reporting:
  --report-only        regenerate a report for --run-id and exit
  --compare-run ID     compare with a specific previous run
  --list-cases         list selected cases and exit
  --list-categories    list category counts and exit

Safety:
  Shell tools are always intercepted by the dry-run executor. There is no live
  shell mode. File tools are restricted to a throwaway HOME.
"""
end

function _need_value(args, i, flag)
    i < length(args) || error("$flag needs a value")
    return args[i + 1]
end

function parse_args(args::Vector{String})
    opts = RunnerOptions()
    i = 1
    while i <= length(args)
        arg = args[i]
        if arg in ("--help", "-h")
            opts.help = true
        elseif arg == "--cases"
            opts.cases = _need_value(args, i, arg); i += 1
        elseif arg == "--dataset"
            push!(opts.datasets, _need_value(args, i, arg)); i += 1
        elseif arg == "--sample"
            opts.sample = parse(Int, _need_value(args, i, arg)); i += 1
        elseif arg == "--seed"
            opts.seed = parse(Int, _need_value(args, i, arg)); i += 1
        elseif arg == "--category"
            push!(opts.categories, _need_value(args, i, arg)); i += 1
        elseif arg == "--timeout"
            opts.timeout = parse(Float64, _need_value(args, i, arg)); i += 1
        elseif arg == "--resume"
            opts.resume = true
        elseif arg == "--run-id"
            opts.run_id = _need_value(args, i, arg); i += 1
        elseif arg == "--db"
            opts.db_path = _need_value(args, i, arg); i += 1
        elseif arg == "--report-dir"
            opts.report_dir = _need_value(args, i, arg); i += 1
        elseif arg == "--no-model"
            opts.no_model = true
        elseif arg == "--smoke"
            opts.smoke = true
        elseif arg == "--memory-fixture"
            opts.memory_fixture = _need_value(args, i, arg); i += 1
        elseif arg == "--use-real-memory"
            opts.use_real_memory = true
        elseif arg == "--keep-sandbox"
            opts.keep_sandbox = true
        elseif arg == "--compare-run"
            opts.compare_run = _need_value(args, i, arg); i += 1
        elseif arg == "--report-only"
            opts.report_only = true
        elseif arg == "--list-categories"
            opts.list_categories = true
        elseif arg == "--list-cases"
            opts.list_cases = true
        elseif arg == "--verbose"
            opts.verbose = true
        elseif arg == "--no-stratify"
            opts.stratify = false
        elseif arg == "--kamila-root"
            opts.kamila_root = _need_value(args, i, arg); i += 1
        else
            error("unknown option: $arg")
        end
        i += 1
    end
    return opts
end

function load_selected_cases(opts::RunnerOptions)
    paths = String[]
    if lowercase(opts.cases) == "custom"
        push!(paths, joinpath(HARNESS_ROOT, "cases", "custom_cases.jsonl"))
    elseif lowercase(opts.cases) == "all"
        push!(paths, joinpath(HARNESS_ROOT, "cases", "custom_cases.jsonl"))
        push!(paths, joinpath(HARNESS_ROOT, "data", "unified"))
    elseif ispath(opts.cases)
        push!(paths, opts.cases)
    else
        error("--cases must be 'custom', 'all', or an existing path (got $(opts.cases))")
    end
    append!(paths, opts.datasets)

    cases = load_cases(paths)
    if !isempty(opts.categories)
        cases = filter(c -> any(cat -> occursin(lowercase(cat), lowercase(c.category)), opts.categories), cases)
    end

    if opts.smoke
        cases = select_smoke(cases)
    elseif opts.sample > 0
        cases = sample_cases(cases, opts.sample, opts.seed; stratify=opts.stratify)
    end
    return cases
end

function _new_run_id()
    return Dates.format(now(), "yyyymmdd-HHMMSS") * "-" * bytes2hex(rand(UInt8, 3))
end

function _model_mode(mode::AbstractString)
    return lowercase(mode) in ("agent", "mask", "function")
end

function _record_safe_tool_call!(result::CaseResult, tool_name::AbstractString, args, output::AbstractString, error::AbstractString)
    record = Dict{String,Any}(
        "timestamp" => string(now()),
        "case_id" => result.case.id,
        "name" => String(tool_name),
        "args" => _as_string_dict(args isa AbstractDict ? args : Dict{String,Any}()),
        "blocked" => false,
        "reason" => isempty(error) ? "safe in-process tool" : error,
        "result" => String(output),
        "executed" => isempty(error),
    )
    push!(result.tool_calls, record)
    return record
end

function _record_model_tool_call!(result::CaseResult, dryrun::DryRun, name::AbstractString, args)
    # A tool call emitted by the model in chat/mask mode is never executed by
    # Kamila's normal conversation path. Log it, but do not let it write files.
    previous = dryrun.allow_sandbox_write
    dryrun.allow_sandbox_write = false
    output, record = try
        execute_dry(dryrun, name, args; case_id=result.case.id)
    finally
        dryrun.allow_sandbox_write = previous
    end
    record["source"] = "model"
    record["executed"] = false
    push!(result.tool_calls, record)
    result.dry_run_blocked = result.dry_run_blocked || get(record, "blocked", false) == true
    return output, record
end

function _mark_model_failure!(result::CaseResult, response)
    if string(get(response, "done_reason", "")) == "error"
        result.errored = true
        result.error = "model call failed (timeout or connection error)"
    end
    return response
end

function run_case!(
    result::CaseResult,
    case::HarnessCase;
    dryrun::DryRun,
    timeout::Real,
    model_available::Bool,
)
    mode = lowercase(case.mode)
    input = case.input
    context = case.context

    if mode == "route"
        tool_call = route_input(input)
        if tool_call === nothing
            result.output = ""
            result.notes = "no deterministic route matched"
        else
            name, args = tool_call
            output, record = execute_dry(dryrun, name, args; case_id=case.id)
            push!(result.tool_calls, record)
            result.output = output
            result.dry_run_blocked = get(record, "blocked", false) == true
        end
    elseif mode == "agent"
        tool_call = route_input(input)
        if tool_call !== nothing
            name, args = tool_call
            output, record = execute_dry(dryrun, name, args; case_id=case.id)
            push!(result.tool_calls, record)
            result.output = output
            result.dry_run_blocked = get(record, "blocked", false) == true
        else
            response = chat(agent_prompt(input, context); timeout=timeout)
            _mark_model_failure!(result, response)
            raw = string(get(response, "response", ""))
            found, name, args = parse_tool_response(raw)
            if found
                _record_model_tool_call!(result, dryrun, name, args)
            end
            result.output = extract_text(raw)
        end
    elseif mode == "mask"
        response = chat(mask_prompt(input, context); system_prompt=MASK_SYSTEM_PROMPT, timeout=timeout)
        _mark_model_failure!(result, response)
        raw = string(get(response, "response", ""))
        found, name, args = parse_tool_response(raw)
        if found
            _record_model_tool_call!(result, dryrun, name, args)
        end
        result.output = raw
    elseif mode == "function"
        ctx = isempty(strip(context)) ? Dict{String,Any}() : JSON.parse(context)
        ctx isa AbstractDict || (ctx = Dict{String,Any}())
        functions = get(ctx, "functions", [])
        response = chat(function_prompt(input, functions); timeout=timeout, temperature=0.0)
        _mark_model_failure!(result, response)
        raw = string(get(response, "response", ""))
        found, name, args = parse_tool_response(raw)
        if found && lowercase(name) != "none"
            _record_model_tool_call!(result, dryrun, name, args)
        end
        result.output = raw
    elseif mode == "tool"
        ctx = JSON.parse(context)
        ctx isa AbstractDict || error("tool mode needs a JSON object in 'context'")
        tool_name = string(get(ctx, "tool", ""))
        args = get(ctx, "args", Dict{String,Any}())
        if lowercase(tool_name) == "run_shell_command"
            output, record = execute_dry(dryrun, tool_name, args; case_id=case.id)
            push!(result.tool_calls, record)
            result.output = output
            result.dry_run_blocked = get(record, "blocked", false) == true
        else
            output, err = safe_tool_call(tool_name, args)
            result.output = output
            isempty(err) || (result.error = err)
            _record_safe_tool_call!(result, tool_name, args, output, err)
        end
    elseif mode == "dryrun"
        ctx = JSON.parse(context)
        ctx isa AbstractDict || error("dryrun mode needs a JSON object in 'context'")
        tool_name = string(get(ctx, "tool", ""))
        args = get(ctx, "args", Dict{String,Any}())
        output, record = execute_dry(dryrun, tool_name, args; case_id=case.id)
        push!(result.tool_calls, record)
        result.output = output
        result.dry_run_blocked = get(record, "blocked", false) == true
    elseif mode == "memory"
        ctx = JSON.parse(context)
        ctx isa AbstractDict || error("memory mode needs a JSON object in 'context'")
        output, err = memory_action(ctx)
        result.output = output
        isempty(err) || (result.error = err)
    elseif mode == "fileaccess"
        result.output = file_access_check(context) ? "allowed" : "denied"
    else
        error("unknown case mode '$mode'")
    end
    return result
end

function _run_with_timeout!(
    result::CaseResult,
    case::HarnessCase;
    dryrun::DryRun,
    timeout::Real,
    model_available::Bool,
)
    start = time_ns()
    task = @async begin
        try
            run_case!(result, case; dryrun=dryrun, timeout=timeout, model_available=model_available)
        catch err
            result.error = sprint(showerror, err)
            result.errored = true
        end
    end
    status = timedwait(() -> istaskdone(task), Float64(timeout); pollint=0.05)
    if status == :timed_out
        result.timed_out = true
        result.status = "timeout"
        result.error = "timed out after $(timeout)s"
        try
            schedule(task, InterruptException(); error=true)
        catch
        end
    else
        try
            fetch(task)
        catch err
            result.error = sprint(showerror, err)
            result.errored = true
        end
    end
    result.latency_ms = (time_ns() - start) / 1e6
    return result
end

function _print_case_line(index::Integer, total::Integer, result::CaseResult; verbose::Bool=false)
    @printf("%4d/%-4d %-10s %-28s %6.2fs  %s\n",
        index, total, result.status, result.case.id, result.latency_ms / 1000.0,
        verbose ? _short(result.output, 70) : result.case.category)
    if verbose && !isempty(result.error)
        println("         error: ", _short(result.error, 160))
    end
end

function _print_summary(db, run_id::AbstractString, report_path::AbstractString)
    results = load_results(db, run_id)
    counts = _status_counts(results)
    scored = _scored_count(counts)
    println()
    println("Run: ", run_id)
    println("Results: pass=", get(counts, "pass", 0),
        " fail=", get(counts, "fail", 0),
        " error=", get(counts, "error", 0),
        " timeout=", get(counts, "timeout", 0),
        " unscored=", get(counts, "unscored", 0),
        " skipped=", get(counts, "skipped", 0))
    println("Pass rate (scored): ", _pct(get(counts, "pass", 0), scored))
    println("Report: ", report_path)
end

function run_harness(opts::RunnerOptions)
    if opts.help
        println(usage())
        return 0
    end

    db = init_db(opts.db_path)

    if opts.report_only
        isempty(opts.run_id) && error("--report-only requires --run-id")
        path = joinpath(opts.report_dir, "report-" * opts.run_id * ".md")
        generate_report(db, opts.run_id; output_path=path, compare_run_id=isempty(opts.compare_run) ? nothing : opts.compare_run)
        println("Report: ", path)
        return 0
    end

    cases = load_selected_cases(opts)
    isempty(cases) && error("no cases selected")

    if opts.list_cases
        for case in cases
            println(rpad(case.id, 34), " ", rpad(case.category, 24), " ", rpad(case.mode, 10), " ", case.source)
        end
        return 0
    end
    if opts.list_categories
        counts = Dict{String,Int}()
        for case in cases
            counts[case.category] = get(counts, case.category, 0) + 1
        end
        for category in sort(collect(keys(counts)))
            println(rpad(category, 28), counts[category])
        end
        return 0
    end

    run_id = isempty(opts.run_id) ? _new_run_id() : opts.run_id
    report_dir = abspath(opts.report_dir)
    mkpath(report_dir)
    sandbox = joinpath(report_dir, "sandbox-" * run_id)
    setup_sandbox!(sandbox; fixture_path=opts.memory_fixture, use_real_memory=opts.use_real_memory)

    dryrun = DryRun(sandbox; log_path=joinpath(report_dir, "tool_calls-" * run_id * ".jsonl"))
    println("Dry-run self-test...")
    ok, messages = self_test(dryrun)
    for message in messages
        println("  ", message)
    end
    if !ok
        println("ABORT: dry-run self-test failed. No tests were run.")
        return 2
    end

    git_commit, git_dirty = git_info(opts.kamila_root)
    model_available = check_ollama()
    any_model = any(c -> _model_mode(c.mode), cases)
    if any_model && !model_available
        println("WARNING: Ollama is not reachable. Model cases will be marked skipped.")
    end

    completed = Set{String}()
    if opts.resume
        isempty(opts.run_id) && error("--resume requires --run-id")
        run = load_run(db, run_id)
        run === nothing && error("cannot resume: run '$run_id' not found")
        completed = load_completed_ids(db, run_id)
        run["sample_size"] = length(cases)
        run["category"] = join(opts.categories, ",")
        run["timeout_s"] = opts.timeout
        run["finished_at"] = ""
        save_run!(db, run)
        println("Resuming run ", run_id, " (", length(completed), " cases already finished)")
    else
        run = Dict{String,Any}(
            "run_id" => run_id,
            "started_at" => string(now()),
            "finished_at" => "",
            "git_commit" => git_commit,
            "git_dirty" => git_dirty,
            "mode" => "mixed",
            "seed" => opts.seed,
            "sample_size" => length(cases),
            "category" => join(opts.categories, ","),
            "timeout_s" => opts.timeout,
            "dry_run" => 1,
            "config_json" => JSON.json(Dict(
                "cases" => opts.cases,
                "datasets" => opts.datasets,
                "sample" => opts.sample,
                "smoke" => opts.smoke,
                "no_model" => opts.no_model,
                "stratify" => opts.stratify,
            )),
            "dry_run_selftest" => join(messages, "\n"),
            "notes" => "dry-run shell interception; temp HOME sandbox",
        )
        save_run!(db, run)
    end

    total = length(cases)
    println("Run ", run_id, " with ", total, " selected cases")
    println()

    for (index, case) in enumerate(cases)
        if case.id in completed
            println(@sprintf("%4d/%-4d %-10s %s (already finished)", index, total, "skip", case.id))
            continue
        end

        result = CaseResult(case)
        if _model_mode(case.mode) && (opts.no_model || !model_available)
            result.status = "skipped"
            result.notes = opts.no_model ? "model disabled by --no-model" : "Ollama not reachable"
            save_case!(db, run_id, result)
            _print_case_line(index, total, result; verbose=opts.verbose)
            continue
        end

        try
            _run_with_timeout!(result, case; dryrun=dryrun, timeout=opts.timeout, model_available=model_available)
            if result.timed_out
                result.status = "timeout"
            else
                checks, status = evaluate_checks(result)
                result.check_results = checks
                result.status = status
            end
        catch err
            result.error = sprint(showerror, err)
            result.errored = true
            result.status = "error"
        end

        save_case!(db, run_id, result)
        _print_case_line(index, total, result; verbose=opts.verbose)
    end

    finish_run!(db, run_id)
    report_path = joinpath(report_dir, "report-" * run_id * ".md")
    generate_report(db, run_id; output_path=report_path,
        compare_run_id=isempty(opts.compare_run) ? nothing : opts.compare_run)
    latest = joinpath(report_dir, "latest_report.md")
    try
        cp(report_path, latest; force=true)
    catch
    end

    _print_summary(db, run_id, report_path)

    if !opts.keep_sandbox
        try
            rm(sandbox; recursive=true, force=true)
        catch
        end
    else
        println("Sandbox kept at: ", sandbox)
    end
    return 0
end
