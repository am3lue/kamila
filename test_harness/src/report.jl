"""
Markdown reporting and run-to-run comparison.
"""

const _FAILING_STATUSES = Set(["fail", "error", "timeout"])

function _pct(part::Integer, total::Integer)
    total <= 0 && return "n/a"
    return string(round(100.0 * part / total, digits=1)) * "%"
end

function _short(text, n::Integer=120)
    s = replace(string(text), "\n" => " ")
    return length(s) <= n ? s : first(s, n) * "..."
end

function _status_counts(results::Vector{Dict{String,Any}})
    counts = Dict{String,Int}(
        "pass" => 0, "fail" => 0, "error" => 0, "timeout" => 0,
        "unscored" => 0, "skipped" => 0,
    )
    for result in results
        status = string(get(result, "status", ""))
        haskey(counts, status) || (counts[status] = 0)
        counts[status] += 1
    end
    return counts
end

function _scored_count(counts::Dict{String,Int})
    return get(counts, "pass", 0) + get(counts, "fail", 0) +
           get(counts, "error", 0) + get(counts, "timeout", 0)
end

function _failure_key(result::Dict{String,Any})
    status = string(get(result, "status", ""))
    status == "timeout" && return "timeout"
    if status == "error"
        return "error: " * _short(get(result, "error", "unknown error"), 100)
    end
    checks = get(result, "check_results", [])
    if checks isa AbstractVector
        for check in checks
            check isa AbstractDict || continue
            if string(get(check, "status", "")) == "fail"
                return string(get(check, "type", "check"), ": ",
                    _short(get(check, "detail", ""), 100))
            end
        end
    end
    return status
end

function _failure_detail(result::Dict{String,Any})
    status = string(get(result, "status", ""))
    status == "timeout" && return "timed out"
    if status == "error"
        return _short(get(result, "error", "unknown error"), 240)
    end
    checks = get(result, "check_results", [])
    if checks isa AbstractVector
        for check in checks
            check isa AbstractDict || continue
            if string(get(check, "status", "")) == "fail"
                return string(get(check, "type", "check"), ": ",
                    _short(get(check, "detail", ""), 240))
            end
        end
    end
    return _short(get(result, "output", ""), 240)
end

function _category_rows(results::Vector{Dict{String,Any}})
    groups = Dict{String,Vector{Dict{String,Any}}}()
    for result in results
        push!(get!(groups, string(get(result, "category", "uncategorized")), Dict{String,Any}[]), result)
    end
    rows = []
    for category in sort(collect(keys(groups)))
        counts = _status_counts(groups[category])
        scored = _scored_count(counts)
        push!(rows, (category, length(groups[category]), counts, _pct(get(counts, "pass", 0), scored)))
    end
    return rows
end

function generate_report(
    db,
    run_id::AbstractString;
    output_path::AbstractString="",
    compare_run_id::Union{Nothing,String}=nothing,
)
    run = load_run(db, run_id)
    run === nothing && error("run not found: $run_id")
    results = load_results(db, run_id)
    counts = _status_counts(results)
    scored = _scored_count(counts)

    prev_id = compare_run_id
    if prev_id === nothing
        prev_id = find_previous_run(db, run_id; mode=string(get(run, "mode", "")))
    end
    prev_results = prev_id === nothing ? Dict{String,Any}[] : load_results(db, prev_id)
    prev_by_id = Dict{String,Dict{String,Any}}()
    for result in prev_results
        prev_by_id[string(get(result, "case_id", ""))] = result
    end

    new_breakages = Dict{String,Any}[]
    fixed = Dict{String,Any}[]
    still_failing = Dict{String,Any}[]
    new_cases = Dict{String,Any}[]
    for result in results
        case_id = string(get(result, "case_id", ""))
        current_status = string(get(result, "status", ""))
        if !haskey(prev_by_id, case_id)
            push!(new_cases, result)
            continue
        end
        previous_status = string(get(prev_by_id[case_id], "status", ""))
        if current_status in _FAILING_STATUSES && previous_status in ("pass", "unscored")
            push!(new_breakages, result)
        elseif current_status == "pass" && previous_status in _FAILING_STATUSES
            push!(fixed, result)
        elseif current_status in _FAILING_STATUSES && previous_status in _FAILING_STATUSES
            push!(still_failing, result)
        end
    end

    io = IOBuffer()
    println(io, "# Kamila Harness Report")
    println(io)
    println(io, "- **Run:** `", get(run, "run_id", ""), "`")
    println(io, "- **Started:** ", get(run, "started_at", ""))
    println(io, "- **Finished:** ", get(run, "finished_at", ""))
    println(io, "- **Mode:** ", get(run, "mode", ""))
    println(io, "- **Seed:** ", get(run, "seed", 0))
    println(io, "- **Requested sample:** ", get(run, "sample_size", 0))
    println(io, "- **Timeout:** ", get(run, "timeout_s", 0), "s")
    println(io, "- **Git commit:** `", get(run, "git_commit", ""), "`",
        Int(get(run, "git_dirty", 0)) == 1 ? " (dirty working tree)" : " (clean)")
    println(io, "- **Dry-run self-test:** ", isempty(string(get(run, "dry_run_selftest", ""))) ? "not recorded" : "recorded below")
    println(io)
    if !isempty(string(get(run, "dry_run_selftest", "")))
        println(io, "```")
        println(io, get(run, "dry_run_selftest", ""))
        println(io, "```")
        println(io)
    end

    println(io, "## Summary")
    println(io)
    println(io, "| Status | Count |")
    println(io, "| --- | ---: |")
    for status in ("pass", "fail", "error", "timeout", "unscored", "skipped")
        println(io, "| ", status, " | ", get(counts, status, 0), " |")
    end
    println(io)
    println(io, "**Pass rate (scored):** ", _pct(get(counts, "pass", 0), scored),
        " (", get(counts, "pass", 0), "/", scored, ")")
    println(io)
    println(io, "Unscored cases are reported separately and are never counted as passes.")
    println(io)

    println(io, "## By category")
    println(io)
    println(io, "| Category | Total | Pass | Fail | Error | Timeout | Unscored | Skipped | Pass rate |")
    println(io, "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |")
    for (category, total, cat_counts, pass_rate) in _category_rows(results)
        println(io, "| ", category, " | ", total,
            " | ", get(cat_counts, "pass", 0),
            " | ", get(cat_counts, "fail", 0),
            " | ", get(cat_counts, "error", 0),
            " | ", get(cat_counts, "timeout", 0),
            " | ", get(cat_counts, "unscored", 0),
            " | ", get(cat_counts, "skipped", 0),
            " | ", pass_rate, " |")
    end
    println(io)

    println(io, "## Slowest cases")
    println(io)
    println(io, "| Case | Category | Status | Latency |")
    println(io, "| --- | --- | --- | ---: |")
    slow = sort(results, by=r -> Float64(get(r, "latency_ms", 0.0)); rev=true)
    for result in slow[1:min(10, length(slow))]
        println(io, "| `", get(result, "case_id", ""), "` | ",
            get(result, "category", ""), " | ",
            get(result, "status", ""), " | ",
            round(Float64(get(result, "latency_ms", 0.0)) / 1000.0, digits=2), "s |")
    end
    println(io)

    println(io, "## Grouped failures")
    println(io)
    failing = filter(r -> string(get(r, "status", "")) in _FAILING_STATUSES, results)
    if isempty(failing)
        println(io, "No failures.")
    else
        groups = Dict{Tuple{String,String},Vector{Dict{String,Any}}}()
        for result in failing
            key = (string(get(result, "category", "uncategorized")), _failure_key(result))
            push!(get!(groups, key, Dict{String,Any}[]), result)
        end
        for ((category, reason), group) in sort(collect(groups), by=x -> (x[1][1], -length(x[2])))
            println(io, "### ", category, " / ", reason, " (", length(group), ")")
            println(io)
            for result in group[1:min(8, length(group))]
                println(io, "- `", get(result, "case_id", ""), "`: ", _failure_detail(result))
            end
            length(group) > 8 && println(io, "- ... and ", length(group) - 8, " more")
            println(io)
        end
    end

    println(io, "## Comparison with previous run")
    println(io)
    if prev_id === nothing
        println(io, "No previous completed run found.")
    else
        println(io, "Previous run: `", prev_id, "`")
        println(io)
        println(io, "### New breakages (", length(new_breakages), ")")
        println(io)
        if isempty(new_breakages)
            println(io, "None.")
        else
            for result in new_breakages
                println(io, "- `", get(result, "case_id", ""), "` (", get(result, "category", ""),
                    "): was `", get(prev_by_id[string(get(result, "case_id", ""))], "status", ""),
                    "`, now `", get(result, "status", ""), "` - ", _failure_detail(result))
            end
        end
        println(io)
        println(io, "### Fixed (", length(fixed), ")")
        println(io)
        if isempty(fixed)
            println(io, "None.")
        else
            for result in fixed
                println(io, "- `", get(result, "case_id", ""), "` (", get(result, "category", ""), ")")
            end
        end
        println(io)
        println(io, "### Still failing (", length(still_failing), ")")
        println(io)
        if isempty(still_failing)
            println(io, "None.")
        else
            for result in still_failing
                println(io, "- `", get(result, "case_id", ""), "` (", get(result, "category", ""), ")")
            end
        end
        println(io)
        println(io, "### New cases not present in previous run (", length(new_cases), ")")
        println(io)
        if isempty(new_cases)
            println(io, "None.")
        else
            for result in new_cases
                println(io, "- `", get(result, "case_id", ""), "` (", get(result, "status", ""), ")")
            end
        end
    end
    println(io)

    println(io, "## Unscored")
    println(io)
    unscored = filter(r -> string(get(r, "status", "")) == "unscored", results)
    if isempty(unscored)
        println(io, "None.")
    else
        for result in unscored
            reasons = String[]
            for check in get(result, "check_results", [])
                check isa AbstractDict || continue
                string(get(check, "status", "")) == "unscored" &&
                    push!(reasons, string(get(check, "detail", "")))
            end
            println(io, "- `", get(result, "case_id", ""), "`: ",
                isempty(reasons) ? "no scorer" : join(unique(reasons), "; "))
        end
    end
    println(io)

    text = String(take!(io))
    if !isempty(output_path)
        mkpath(dirname(abspath(String(output_path))))
        write(output_path, text)
    end
    return text
end
