"""
JSONL loading, schema validation and deterministic sampling.
"""

const REQUIRED_CASE_FIELDS = ("id", "source", "category", "input", "context", "checks")

function _stringify(value)
    value === nothing && return ""
    value isa AbstractString && return String(value)
    return JSON.json(value)
end

function _as_string_dict(value)
    value isa AbstractDict || return Dict{String,Any}()
    out = Dict{String,Any}()
    for (k, v) in value
        out[String(k)] = v
    end
    return out
end

function _as_check_vector(value)
    value isa AbstractVector ||
        throw(ArgumentError("'checks' must be an array, got $(typeof(value))"))
    checks = Dict{String,Any}[]
    for item in value
        item isa AbstractDict ||
            throw(ArgumentError("each check must be a JSON object, got $(typeof(item))"))
        push!(checks, _as_string_dict(item))
    end
    return checks
end

function default_mode(source::AbstractString, category::AbstractString)
    s = lowercase(String(source))
    c = lowercase(String(category))
    if occursin("bfcl", s) || occursin("function", c)
        return "function"
    end
    return "agent"
end

"""
    normalize_case(raw; source_hint="") -> HarnessCase

Validate one JSON object and return a typed case. This never evaluates any
string from the dataset; it only parses JSON data.
"""
function normalize_case(raw::AbstractDict; source_hint::AbstractString="")
    for field in REQUIRED_CASE_FIELDS
        haskey(raw, field) ||
            throw(ArgumentError("missing required field '$field' (source hint: $source_hint)"))
    end

    id = strip(string(raw["id"]))
    isempty(id) && throw(ArgumentError("case 'id' must not be empty"))
    source = string(raw["source"])
    category = string(raw["category"])
    input = _stringify(raw["input"])
    context = _stringify(raw["context"])
    checks = _as_check_vector(raw["checks"])
    mode = haskey(raw, "mode") ? string(raw["mode"]) : default_mode(source, category)
    mode = isempty(strip(mode)) ? default_mode(source, category) : strip(mode)

    return HarnessCase(
        id,
        source,
        category,
        input,
        context,
        checks,
        mode,
        _as_string_dict(raw),
    )
end

"""
    read_jsonl(path) -> Vector{HarnessCase}

Read a JSONL file. Blank lines are ignored. A malformed line raises an error
that includes the file name and line number.
"""
function read_jsonl(path::AbstractString)
    isfile(path) || throw(ArgumentError("JSONL file not found: $path"))
    cases = HarnessCase[]
    open(path, "r") do io
        for (lineno, line) in enumerate(eachline(io))
            text = strip(line)
            isempty(text) && continue
            raw = try
                JSON.parse(text)
            catch err
                throw(ArgumentError("invalid JSON in $path:$lineno: $err"))
            end
            raw isa AbstractDict ||
                throw(ArgumentError("$path:$lineno is not a JSON object"))
            push!(cases, normalize_case(raw; source_hint=basename(path)))
        end
    end
    return cases
end

"""
    load_cases(paths; category=nothing, source=nothing) -> Vector{HarnessCase}

Load and concatenate JSONL files (or every `.jsonl` file in a directory).
Optional category/source filters are case-insensitive substring matches.
"""
function load_cases(
    paths::Vector{String};
    category::Union{Nothing,String}=nothing,
    source::Union{Nothing,String}=nothing,
)
    cases = HarnessCase[]
    for path in paths
        if isdir(path)
            for file in sort(filter(f -> endswith(lowercase(f), ".jsonl"), readdir(path; join=true)))
                append!(cases, read_jsonl(file))
            end
        else
            append!(cases, read_jsonl(path))
        end
    end

    if category !== nothing && !isempty(category)
        needle = lowercase(category)
        cases = filter(c -> occursin(needle, lowercase(c.category)), cases)
    end
    if source !== nothing && !isempty(source)
        needle = lowercase(source)
        cases = filter(c -> occursin(needle, lowercase(c.source)), cases)
    end
    return cases
end

# ---------------------------------------------------------------------------
# Deterministic sampling
# ---------------------------------------------------------------------------

"""
FNV-1a hash. We do not use `hash()` here because its value is not guaranteed to
be stable across Julia versions; this keeps sampling reproducible.
"""
function _fnv1a(text::AbstractString, seed::Integer)
    h = UInt64(0xcbf29ce484222325) ⊻ UInt64(seed)
    for byte in codeunits(text)
        h ⊻= UInt64(byte)
        h *= UInt64(0x100000001b3)
    end
    return h
end

function _stable_order(cases::Vector{HarnessCase}, seed::Integer)
    return sort(cases, by=c -> (_fnv1a(c.id, seed), c.id))
end

"""
    sample_cases(cases, n, seed; stratify=true)

Deterministic sample. With `stratify=true`, categories are visited round-robin
so a small smoke sample still covers many categories.
"""
function sample_cases(cases::Vector{HarnessCase}, n::Integer, seed::Integer; stratify::Bool=true)
    n <= 0 && return copy(cases)
    n >= length(cases) && return _stable_order(cases, seed)
    stratify || return _stable_order(cases, seed)[1:n]

    groups = Dict{String,Vector{HarnessCase}}()
    for case in cases
        push!(get!(groups, case.category, HarnessCase[]), case)
    end
    for group in values(groups)
        sort!(group, by=c -> (_fnv1a(c.id, seed), c.id))
    end

    category_order = sort(collect(keys(groups)), by=k -> (_fnv1a(k, seed), k))
    chosen = HarnessCase[]
    index = 1
    while length(chosen) < n
        added = false
        for key in category_order
            index > length(groups[key]) && continue
            push!(chosen, groups[key][index])
            added = true
            length(chosen) >= n && break
        end
        added || break
        index += 1
    end
    return chosen
end

# ---------------------------------------------------------------------------
# Smoke selection
# ---------------------------------------------------------------------------

"""
    select_smoke(cases; per_source=2, custom=12) -> Vector{HarnessCase}

A balanced first-run selection: a spread of custom cases plus a few short
examples from each downloaded dataset. It never invents cases.
"""
function select_smoke(cases::Vector{HarnessCase}; per_source::Integer=2, custom::Integer=12)
    custom_cases = filter(c -> lowercase(c.source) == "custom", cases)
    chosen = HarnessCase[]

    if !isempty(custom_cases)
        append!(chosen, sample_cases(custom_cases, min(custom, length(custom_cases)), 42; stratify=true))
    end

    for needle in ("ifeval", "truthfulqa", "squad", "bfcl")
        group = filter(c -> occursin(needle, lowercase(c.source)), cases)
        isempty(group) && continue

        # Prefer a spread across subcategories (e.g. SQuAD answerable vs
        # unanswerable, BFCL simple vs irrelevance) and short inputs.
        by_category = Dict{String,Vector{HarnessCase}}()
        for case in group
            push!(get!(by_category, case.category, HarnessCase[]), case)
        end
        for bucket in values(by_category)
            sort!(bucket, by=c -> (length(c.input), c.id))
        end
        category_order = sort(collect(keys(by_category)),
            by=k -> (length(by_category[k][1].input), k))

        picked = 0
        index = 1
        while picked < per_source
            added = false
            for category in category_order
                index > length(by_category[category]) && continue
                case = by_category[category][index]
                if !any(x -> x.id == case.id, chosen)
                    push!(chosen, case)
                    picked += 1
                    added = true
                end
                picked >= per_source && break
            end
            added || break
            index += 1
        end
    end

    if length(chosen) < 20
        remaining = filter(c -> !any(x -> x.id == c.id, chosen), cases)
        append!(chosen, _stable_order(remaining, 42)[1:min(20 - length(chosen), length(remaining))])
    end
    return chosen
end
