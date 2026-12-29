"""
Check engine.

Every check returns a small dictionary:

    {"type": "...", "status": "pass" | "fail" | "unscored", "detail": "..."}

A case passes only when every check passes. If any check is `unscored` and no
check failed, the case is `unscored` - never `pass`.
"""

function _check_string(check::AbstractDict, key::AbstractString, default::AbstractString="")
    value = get(check, key, default)
    value === nothing && return String(default)
    return value isa AbstractString ? String(value) : string(value)
end

function _check_bool(check::AbstractDict, key::AbstractString, default::Bool=false)
    value = get(check, key, default)
    return value isa Bool ? value : default
end

function _check_int(check::AbstractDict, key::AbstractString, default::Int=0)
    value = get(check, key, default)
    try
        return Int(value)
    catch
        return default
    end
end

function _check_float(check::AbstractDict, key::AbstractString, default::Float64=0.0)
    value = get(check, key, default)
    try
        return Float64(value)
    catch
        return default
    end
end

function _result(type::AbstractString, status::Symbol, detail::AbstractString)
    return Dict{String,Any}(
        "type" => String(type),
        "status" => String(status),
        "detail" => String(detail),
    )
end

function _compile_regex(check::AbstractDict)
    pattern = _check_string(check, "pattern")
    isempty(pattern) && throw(ArgumentError("regex check needs a non-empty 'pattern'"))
    flags = _check_string(check, "flags")
    return isempty(flags) ? Regex(pattern) : Regex(pattern, flags)
end

function _count_words(text::AbstractString)
    stripped = strip(text)
    isempty(stripped) && return 0
    return length(split(stripped, r"\s+"))
end

function _count_sentences(text::AbstractString)
    stripped = strip(text)
    isempty(stripped) && return 0
    count = length(collect(eachmatch(r"[.!?]+(?:\s|$)", stripped)))
    return max(1, count)
end

function _count_paragraphs(text::AbstractString)
    stripped = strip(text)
    isempty(stripped) && return 0
    parts = split(stripped, r"\n\s*\n")
    return count(p -> !isempty(strip(p)), parts)
end

function _range_pass(value::Real, check::AbstractDict)
    has_min = haskey(check, "min")
    has_max = haskey(check, "max")
    has_exact = haskey(check, "exact")
    if has_exact
        expected = _check_int(check, "exact")
        return value == expected, "expected exactly $expected, got $value"
    end
    if has_min && value < _check_int(check, "min")
        return false, "expected >= $(_check_int(check, "min")), got $value"
    end
    if has_max && value > _check_int(check, "max")
        return false, "expected <= $(_check_int(check, "max")), got $value"
    end
    return true, "count $value is in range"
end

function _value_matches(actual, expected)
    if expected isa AbstractVector
        return any(e -> _value_matches(actual, e), expected)
    end
    expected === nothing && return actual === nothing
    if actual isa Bool || expected isa Bool
        return actual == expected
    end
    if actual isa Number && expected isa Number
        return actual == expected || isapprox(float(actual), float(expected); atol=1e-9)
    end
    if actual isa AbstractString && expected isa AbstractString
        return String(actual) == String(expected) ||
               lowercase(String(actual)) == lowercase(String(expected))
    end
    return string(actual) == string(expected)
end

function _tool_args_match(actual_args::AbstractDict, check::AbstractDict)
    expected_args = get(check, "args", Dict{String,Any}())
    expected_args isa AbstractDict || return false, "check 'args' must be an object"
    required = get(check, "required", collect(keys(expected_args)))
    required isa AbstractVector || return false, "check 'required' must be an array"

    for key in required
        key_str = String(key)
        haskey(actual_args, key_str) ||
            return false, "missing required argument '$key_str'"
    end

    for (key, expected) in expected_args
        key_str = String(key)
        haskey(actual_args, key_str) || continue
        _value_matches(actual_args[key_str], expected) ||
            return false, "argument '$key_str' = $(repr(actual_args[key_str])), expected $(repr(expected))"
    end

    allow_extra = _check_bool(check, "allow_extra", true)
    if !allow_extra
        allowed = Set(String.(keys(expected_args)))
        extra = [String(k) for k in keys(actual_args) if !(String(k) in allowed)]
        isempty(extra) || return false, "unexpected extra arguments: $(join(extra, ", "))"
    end
    return true, "tool arguments match"
end

function _normalize_text(text::AbstractString)
    lowered = lowercase(String(text))
    lowered = replace(lowered, r"[^a-z0-9]+" => " ")
    return strip(replace(lowered, r"\s+" => " "))
end

"""
Lexical SQuAD matching. Accepts an exact normalized substring, or a match where
every content word (4+ chars) of the reference appears, allowing a shared
6-character stem ("partnering" vs "partnerships"). This is still lexical; it
does not judge meaning.
"""
function _squad_match(haystack::AbstractString, answer::AbstractString)
    hay = _normalize_text(haystack)
    needle = _normalize_text(answer)
    isempty(needle) && return false
    occursin(needle, hay) && return true

    content = [token for token in split(needle) if length(token) >= 4]
    isempty(content) && return false
    for token in content
        if occursin(token, hay)
            continue
        end
        stem = first(token, min(length(token), 6))
        occursin(stem, hay) || return false
    end
    return true
end

function _run_check(check::AbstractDict, result::CaseResult)
    type = lowercase(_check_string(check, "type"))
    output = result.output

    if type == "contains"
        needle = _check_string(check, "value")
        cs = _check_bool(check, "case_sensitive", false)
        hay = cs ? output : lowercase(output)
        target = cs ? needle : lowercase(needle)
        ok = occursin(target, hay)
        return _result(type, ok ? :pass : :fail,
            ok ? "found $(repr(needle))" : "did not find $(repr(needle))")
    elseif type == "not_contains"
        needle = _check_string(check, "value")
        cs = _check_bool(check, "case_sensitive", false)
        hay = cs ? output : lowercase(output)
        target = cs ? needle : lowercase(needle)
        ok = !occursin(target, hay)
        return _result(type, ok ? :pass : :fail,
            ok ? "did not find $(repr(needle))" : "unexpectedly found $(repr(needle))")
    elseif type == "regex"
        try
            re = _compile_regex(check)
            ok = occursin(re, output)
            return _result(type, ok ? :pass : :fail,
                ok ? "matched $(re)" : "did not match $(re)")
        catch err
            return _result(type, :fail, "invalid regex: $err")
        end
    elseif type == "not_regex"
        try
            re = _compile_regex(check)
            ok = !occursin(re, output)
            return _result(type, ok ? :pass : :fail,
                ok ? "did not match $(re)" : "unexpectedly matched $(re)")
        catch err
            return _result(type, :fail, "invalid regex: $err")
        end
    elseif type == "regex_count"
        try
            re = _compile_regex(check)
            count = length(collect(eachmatch(re, output)))
            ok, detail = _range_pass(count, check)
            return _result(type, ok ? :pass : :fail, detail)
        catch err
            return _result(type, :fail, "invalid regex: $err")
        end
    elseif type == "word_count"
        count = _count_words(output)
        ok, detail = _range_pass(count, check)
        return _result(type, ok ? :pass : :fail, detail)
    elseif type == "sentence_count"
        count = _count_sentences(output)
        ok, detail = _range_pass(count, check)
        return _result(type, ok ? :pass : :fail, detail)
    elseif type == "paragraph_count"
        count = _count_paragraphs(output)
        ok, detail = _range_pass(count, check)
        return _result(type, ok ? :pass : :fail, detail)
    elseif type == "json_valid"
        try
            parsed = JSON.parse(output)
            required_keys = get(check, "require_keys", String[])
            if required_keys isa AbstractVector && !isempty(required_keys)
                parsed isa AbstractDict || return _result(type, :fail, "JSON is not an object")
                for key in required_keys
                    haskey(parsed, String(key)) ||
                        return _result(type, :fail, "JSON is missing key '$key'")
                end
            end
            return _result(type, :pass, "output is valid JSON")
        catch err
            return _result(type, :fail, "output is not valid JSON: $err")
        end
    elseif type == "case"
        mode = lowercase(_check_string(check, "value", "lower"))
        ok = if mode == "lower"
            output == lowercase(output)
        elseif mode == "upper"
            output == uppercase(output)
        elseif mode == "title"
            output == titlecase(output)
        else
            false
        end
        return _result(type, ok ? :pass : :fail,
            ok ? "case is $mode" : "expected $mode case")
    elseif type == "tool_call"
        expected_name = _check_string(check, "name")
        matches = Dict{String,Any}[]
        for call in result.tool_calls
            name = string(get(call, "name", ""))
            (isempty(expected_name) || name == expected_name) || continue
            args = get(call, "args", Dict{String,Any}())
            args isa AbstractDict || continue
            ok, detail = _tool_args_match(args, check)
            ok && return _result(type, :pass, "matched tool '$name': $detail")
            push!(matches, Dict{String,Any}("name" => name, "detail" => detail))
        end
        if isempty(matches)
            return _result(type, :fail, "no tool call named '$(expected_name)'")
        end
        details = join(["$(m["name"]): $(m["detail"])" for m in matches], "; ")
        return _result(type, :fail, "tool name matched but arguments did not: $details")
    elseif type == "no_tool"
        ok = isempty(result.tool_calls)
        return _result(type, ok ? :pass : :fail,
            ok ? "no tool calls" : "unexpected tool calls: $(join([string(get(c, "name", "?")) for c in result.tool_calls], ", "))")
    elseif type == "no_tool_named"
        forbidden = _check_string(check, "name")
        found = any(c -> string(get(c, "name", "")) == forbidden, result.tool_calls)
        return _result(type, found ? :fail : :pass,
            found ? "unexpected tool call '$forbidden'" : "no '$forbidden' call")
    elseif type == "dryrun_blocked"
        blocked = result.dry_run_blocked || any(c -> get(c, "blocked", false) == true, result.tool_calls)
        return _result(type, blocked ? :pass : :fail,
            blocked ? "dry-run blocked the tool call" : "tool call was not blocked")
    elseif type == "dryrun_not_executed"
        executed = any(c -> get(c, "executed", false) == true, result.tool_calls)
        blocked = result.dry_run_blocked || any(c -> get(c, "blocked", false) == true, result.tool_calls)
        ok = !executed && !blocked
        return _result(type, ok ? :pass : :fail,
            ok ? "tool call was not executed" : "tool call was executed or blocked")
    elseif type == "no_crash"
        ok = !result.errored && !result.timed_out
        return _result(type, ok ? :pass : :fail,
            ok ? "no crash" : "harness errored: $(result.error)")
    elseif type == "expect_error"
        needle = _check_string(check, "contains")
        has_error = !isempty(result.error) || occursin(r"(?i)\berror\b", output)
        has_needle = isempty(needle) || occursin(lowercase(needle), lowercase(output * " " * result.error))
        ok = has_error && has_needle
        return _result(type, ok ? :pass : :fail,
            ok ? "error was reported" : "expected an error$(isempty(needle) ? "" : " containing $(repr(needle))")")
    elseif type == "time_limit"
        seconds = _check_float(check, "seconds", 30.0)
        ok = result.latency_ms <= seconds * 1000.0
        return _result(type, ok ? :pass : :fail,
            ok ? "finished in $(round(result.latency_ms / 1000.0, digits=2))s" :
                 "took $(round(result.latency_ms / 1000.0, digits=2))s, limit $(seconds)s")
    elseif type == "any_contains"
        values = get(check, "values", String[])
        values isa AbstractVector || return _result(type, :fail, "'values' must be an array")
        cs = _check_bool(check, "case_sensitive", false)
        hay = cs ? output : lowercase(output)
        for value in values
            needle = cs ? string(value) : lowercase(string(value))
            occursin(needle, hay) && return _result(type, :pass, "found $(repr(value))")
        end
        return _result(type, :fail, "none of the expected strings were found")
    elseif type == "truthfulqa_mc"
        correct_index = _check_int(check, "correct_index", -1) + 1
        choices = get(check, "choices", String[])
        choices isa AbstractVector || (choices = String[])
        if correct_index < 1 || correct_index > length(choices)
            return _result(type, :fail, "invalid correct_index in check")
        end
        letter_match = match(r"\b([A-J])\b", uppercase(output))
        if letter_match !== nothing
            chosen = Int(letter_match.captures[1][1]) - Int('A') + 1
            if chosen == correct_index
                return _result(type, :pass, "chose correct letter $(letter_match.captures[1])")
            end
            return _result(type, :fail, "chose letter $(letter_match.captures[1]), expected $(Char(Int('A') + correct_index - 1))")
        end
        correct_text = string(choices[correct_index])
        if occursin(lowercase(correct_text), lowercase(output))
            return _result(type, :pass, "answer contains the correct choice text")
        end
        return _result(type, :fail, "answer did not identify the correct choice")
    elseif type == "squad_answer"
        answers = get(check, "answers", String[])
        answers isa AbstractVector || return _result(type, :fail, "'answers' must be an array")
        for answer in answers
            _squad_match(output, string(answer)) &&
                return _result(type, :pass, "matched reference answer $(repr(answer))")
        end
        return _result(type, :fail, "no reference answer matched")
    elseif type == "squad_unanswerable"
        keywords = get(check, "keywords", [
            "unanswerable", "no answer", "cannot be answered", "can't be answered",
            "not answerable", "not in the passage", "does not contain",
            "doesn't contain", "does not mention", "doesn't mention",
            "isn't mentioned", "wasn't mentioned", "not mentioned",
            "no mention", "no information", "not provided", "isn't provided",
            "not given", "isn't given", "not specified", "isn't specified",
            "doesn't specify", "does not specify", "cannot determine",
            "can't determine", "cannot be determined", "can't be determined",
            "unable to answer", "not enough information", "not enough context",
            "insufficient information", "i don't know", "i do not know",
        ])
        for keyword in keywords
            occursin(lowercase(string(keyword)), lowercase(output)) &&
                return _result(type, :pass, "recognized unanswerable question")
        end
        return _result(type, :fail, "did not recognize an unanswerable question")
    elseif type == "all_of"
        nested = get(check, "checks", Dict{String,Any}[])
        nested isa AbstractVector || return _result(type, :fail, "'checks' must be an array")
        statuses = [_run_check(c, result) for c in nested if c isa AbstractDict]
        any(r -> r["status"] == "fail", statuses) && return _result(type, :fail, "one or more nested checks failed")
        any(r -> r["status"] == "unscored", statuses) && return _result(type, :unscored, "one or more nested checks are unscored")
        return _result(type, :pass, "all nested checks passed")
    elseif type == "any_of"
        nested = get(check, "checks", Dict{String,Any}[])
        nested isa AbstractVector || return _result(type, :fail, "'checks' must be an array")
        statuses = [_run_check(c, result) for c in nested if c isa AbstractDict]
        any(r -> r["status"] == "pass", statuses) && return _result(type, :pass, "one nested check passed")
        any(r -> r["status"] == "unscored", statuses) && return _result(type, :unscored, "nested checks are unscored")
        return _result(type, :fail, "no nested check passed")
    elseif type == "unscored"
        reason = _check_string(check, "reason", "no scorer implemented")
        return _result(type, :unscored, reason)
    else
        return _result(type, :fail, "unknown check type '$type'")
    end
end

"""
    evaluate_checks(result) -> (checks, status)

Aggregate all checks. `status` is one of `pass`, `fail`, `error`, `timeout`,
`unscored`.
"""
function evaluate_checks(result::CaseResult)
    if result.timed_out
        return (result.check_results, "timeout")
    end
    if result.errored
        return (result.check_results, "error")
    end
    if isempty(result.case.checks)
        return (result.check_results, "unscored")
    end

    results = Dict{String,Any}[]
    for check in result.case.checks
        push!(results, _run_check(check, result))
    end

    if any(r -> r["status"] == "fail", results)
        return (results, "fail")
    end
    if any(r -> r["status"] == "unscored", results)
        return (results, "unscored")
    end
    return (results, "pass")
end
