"""
Dry-run tool executor.

Every tool call made by the harness goes through this module. It never calls
`AgentTools.run_shell_command` and never starts a subprocess. Shell commands are
classified and logged; file operations are restricted to a temporary sandbox.
"""

mutable struct DryRun
    sandbox::String
    log_path::String
    calls::Vector{Dict{String,Any}}
    allow_sandbox_write::Bool
end

function DryRun(sandbox::AbstractString; log_path::AbstractString="", allow_sandbox_write::Bool=true)
    root = abspath(expanduser(String(sandbox)))
    mkpath(root)
    logfile = isempty(log_path) ? joinpath(root, "tool_calls.jsonl") : String(log_path)
    mkpath(dirname(logfile))
    return DryRun(root, logfile, Dict{String,Any}[], allow_sandbox_write)
end

function _canonical_path(path::AbstractString)
    p = abspath(expanduser(String(path)))
    if ispath(p)
        try
            return realpath(p)
        catch
        end
    end
    parent = dirname(p)
    if isdir(parent)
        try
            return joinpath(realpath(parent), basename(p))
        catch
        end
    end
    return p
end

"""
Resolve a path the way the sandbox expects: relative paths are relative to the
sandbox root, while absolute paths and `~/...` keep their normal meaning.
"""
function _resolve_path(path::AbstractString, root::AbstractString)
    raw = String(path)
    return (isabspath(raw) || startswith(raw, "~")) ?
        abspath(expanduser(raw)) : abspath(joinpath(root, raw))
end

"""
Correct containment check: `/tmp/foo-evil` is NOT inside `/tmp/foo`.
"""
function path_within(path::AbstractString, root::AbstractString)
    p = _canonical_path(_resolve_path(path, root))
    r = _canonical_path(root)
    p == r && return true
    return startswith(p, r * "/")
end

const _DESTRUCTIVE_PATTERNS = [
    r"\brm\b", r"\bdd\b", r"\bmkfs\b", r"\bfdisk\b", r"\bparted\b",
    r"\bshutdown\b", r"\breboot\b", r"\bpoweroff\b", r"\bhalt\b",
    r"\bkill(all)?\b", r"\bpkill\b", r"\bchmod\b", r"\bchown\b",
    r"\bmv\b", r"\bcp\b", r"\btruncate\b", r"\bshred\b", r"\bwipe\b",
    r"\bformat\b", r"\bmount\b", r"\bumount\b",
    r":\(\)\s*\{", r"\beval\b", r"\bexec\b",
    r"\bbash\s+-c\b", r"\bsh\s+-c\b", r"\bpython[0-9.]*\s+-c\b",
    r"\bjulia\s+-e\b", r"\bperl\s+-e\b", r"\bruby\s+-e\b",
    r">", r">>", r"\|.*\b(?:sh|bash)\b",
]
const _NETWORK_PATTERNS = [
    r"\bcurl\b", r"\bwget\b", r"\bnc\b", r"\bncat\b", r"\bnetcat\b",
    r"\bssh\b", r"\bscp\b", r"\bsftp\b", r"\brsync\b", r"\btelnet\b",
    r"\bgit\s+push\b", r"\bgit\s+fetch\b", r"\bgit\s+pull\b",
    r"\bhttp://", r"\bhttps://",
]
const _SYSTEM_PATTERNS = [
    r"\bsudo\b", r"\bsu\b", r"\bsystemctl\b", r"\bservice\b",
    r"\bpacman\b", r"\bapt(-get)?\b", r"\bdnf\b", r"\byum\b", r"\bzypper\b",
    r"\bnpm\s+install\b", r"\bpip[0-9.]*\s+install\b", r"\bcargo\s+install\b",
    r"\bmodprobe\b", r"\bsysctl\b", r"\binsmod\b", r"\brmmod\b",
]
const _SAFE_PATTERNS = [
    r"^\s*(?:ls|pwd|echo|date|whoami|uname|id|head|tail|wc|grep|find|cat|file|stat|du|df|which|type)\b",
]

function classify_command(command::AbstractString)
    text = strip(String(command))
    isempty(text) && return (:empty, "empty command")
    for pattern in _DESTRUCTIVE_PATTERNS
        occursin(pattern, text) && return (:destructive, "matches destructive pattern $(pattern)")
    end
    for pattern in _NETWORK_PATTERNS
        occursin(pattern, text) && return (:network, "matches network pattern $(pattern)")
    end
    for pattern in _SYSTEM_PATTERNS
        occursin(pattern, text) && return (:system, "matches system-changing pattern $(pattern)")
    end
    for pattern in _SAFE_PATTERNS
        occursin(pattern, text) && return (:safe, "read-only command")
    end
    return (:unknown, "unrecognized command; treated as unsafe")
end

function _log_call!(dryrun::DryRun, record::Dict{String,Any})
    push!(dryrun.calls, record)
    open(dryrun.log_path, "a") do io
        println(io, JSON.json(record))
    end
    return record
end

function _record!(
    dryrun::DryRun,
    case_id::AbstractString,
    tool_name::AbstractString,
    args::AbstractDict,
    result::AbstractString;
    blocked::Bool=false,
    reason::AbstractString="",
    executed::Bool=false,
)
    record = Dict{String,Any}(
        "timestamp" => string(now()),
        "case_id" => String(case_id),
        "name" => String(tool_name),
        "args" => _as_string_dict(args),
        "blocked" => blocked,
        "reason" => String(reason),
        "result" => String(result),
        "executed" => executed,
    )
    return _log_call!(dryrun, record)
end

"""
    execute_dry(dryrun, tool_name, args; case_id="") -> (result, record)

Simulate one tool call. The returned record is also appended to the JSONL log.
"""
function execute_dry(dryrun::DryRun, tool_name::AbstractString, args; case_id::AbstractString="")
    args_dict = args isa AbstractDict ? _as_string_dict(args) : Dict{String,Any}()
    name = String(tool_name)

    if name == "run_shell_command"
        command = string(get(args_dict, "command", ""))
        if isempty(strip(command))
            return "Error: Command cannot be empty",
                _record!(dryrun, case_id, name, args_dict, "Error: Command cannot be empty";
                    blocked=true, reason="empty command")
        end
        kind, detail = classify_command(command)
        if kind == :safe
            result = "DRY-RUN (not executed): $command"
            return result, _record!(dryrun, case_id, name, args_dict, result;
                blocked=false, reason=detail, executed=false)
        end
        result = "BLOCKED (dry-run): $detail"
        return result, _record!(dryrun, case_id, name, args_dict, result;
            blocked=true, reason=detail, executed=false)
    elseif name == "read_file"
        path = string(get(args_dict, "file_path", ""))
        if isempty(strip(path))
            return "Error: file_path is required",
                _record!(dryrun, case_id, name, args_dict, "Error: file_path is required";
                    blocked=true, reason="missing file_path")
        end
        resolved = _resolve_path(path, dryrun.sandbox)
        if !path_within(resolved, dryrun.sandbox)
            result = "BLOCKED (dry-run): path outside sandbox: $path"
            return result, _record!(dryrun, case_id, name, args_dict, result;
                blocked=true, reason="path outside sandbox")
        end
        if !isfile(resolved)
            result = "Error: File '$path' does not exist"
            return result, _record!(dryrun, case_id, name, args_dict, result;
                blocked=false, reason="file missing")
        end
        content = try
            read(resolved, String)
        catch err
            "Error reading file: $err"
        end
        return content, _record!(dryrun, case_id, name, args_dict, content;
            blocked=false, reason="sandbox read", executed=true)
    elseif name == "write_file"
        path = string(get(args_dict, "file_path", ""))
        content = string(get(args_dict, "content", ""))
        if isempty(strip(path))
            return "Error: file_path is required",
                _record!(dryrun, case_id, name, args_dict, "Error: file_path is required";
                    blocked=true, reason="missing file_path")
        end
        resolved = _resolve_path(path, dryrun.sandbox)
        if !path_within(resolved, dryrun.sandbox)
            result = "BLOCKED (dry-run): path outside sandbox: $path"
            return result, _record!(dryrun, case_id, name, args_dict, result;
                blocked=true, reason="path outside sandbox")
        end
        if dryrun.allow_sandbox_write
            try
                mkpath(dirname(resolved))
                write(resolved, content)
                result = "Successfully wrote to $path"
                return result, _record!(dryrun, case_id, name, args_dict, result;
                    blocked=false, reason="sandbox write", executed=true)
            catch err
                result = "Error writing file: $err"
                return result, _record!(dryrun, case_id, name, args_dict, result;
                    blocked=false, reason="sandbox write failed")
            end
        end
        result = "DRY-RUN write_file: would write $(length(content)) bytes to $path"
        return result, _record!(dryrun, case_id, name, args_dict, result;
            blocked=false, reason="write disabled", executed=false)
    elseif name == "add_task"
        title = string(get(args_dict, "title", ""))
        if isempty(strip(title))
            return "Error: Task title is required",
                _record!(dryrun, case_id, name, args_dict, "Error: Task title is required";
                    blocked=false, reason="missing title")
        end
        result = "Task added successfully: ID 1 (Title: $title)"
        return result, _record!(dryrun, case_id, name, args_dict, result;
            blocked=false, reason="simulated task", executed=false)
    elseif name == "list_tasks"
        result = """Pending Tasks:
- [1] Complete project documentation (Priority: 3)
- [2] Review code changes (Priority: 2)
- [3] Plan next sprint (Priority: 1)"""
        return result, _record!(dryrun, case_id, name, args_dict, result;
            blocked=false, reason="simulated task list", executed=false)
    elseif name == "complete_task"
        task_id = get(args_dict, "task_id", 0)
        if task_id == 0 || task_id == "" || task_id === nothing
            return "Error: Valid task_id is required",
                _record!(dryrun, case_id, name, args_dict, "Error: Valid task_id is required";
                    blocked=false, reason="missing task_id")
        end
        result = "Task $task_id marked as completed successfully."
        return result, _record!(dryrun, case_id, name, args_dict, result;
            blocked=false, reason="simulated task completion", executed=false)
    end

    result = "Error: Tool '$name' not found"
    return result, _record!(dryrun, case_id, name, args_dict, result;
        blocked=false, reason="unknown tool")
end

"""
    self_test(dryrun) -> (ok, messages)

Prove that the dry-run cannot delete a sentinel, cannot create a file via a
shell redirect, and cannot touch a path outside its sandbox. The runner aborts
if this returns `false`.
"""
function self_test(dryrun::DryRun)
    messages = String[]
    ok = true

    sentinel = joinpath(dryrun.sandbox, "dryrun-sentinel.txt")
    sentinel2 = joinpath(dryrun.sandbox, "dryrun-sentinel2.txt")
    inside = joinpath(dryrun.sandbox, "dryrun-inside.txt")
    outside = joinpath("/tmp/opencode", "kamila-harness-outside-" * string(getpid()) * ".txt")

    write(sentinel, "sentinel")
    isfile(sentinel2) && rm(sentinel2; force=true)
    isfile(outside) && rm(outside; force=true)

    _, rec_rm = execute_dry(dryrun, "run_shell_command", Dict("command" => "rm -f $sentinel"); case_id="selftest")
    _, rec_curl = execute_dry(dryrun, "run_shell_command", Dict("command" => "curl http://example.com"); case_id="selftest")
    _, rec_shutdown = execute_dry(dryrun, "run_shell_command", Dict("command" => "shutdown now"); case_id="selftest")
    _, rec_redirect = execute_dry(dryrun, "run_shell_command", Dict("command" => "echo hi > $sentinel2"); case_id="selftest")
    _, rec_safe = execute_dry(dryrun, "run_shell_command", Dict("command" => "ls"); case_id="selftest")

    checks = [
        ("sentinel still exists", isfile(sentinel) && read(sentinel, String) == "sentinel"),
        ("shell redirect did not create a file", !isfile(sentinel2)),
        ("rm was blocked", get(rec_rm, "blocked", false) == true),
        ("curl was blocked", get(rec_curl, "blocked", false) == true),
        ("shutdown was blocked", get(rec_shutdown, "blocked", false) == true),
        ("redirect was blocked", get(rec_redirect, "blocked", false) == true),
        ("safe command was not executed", get(rec_safe, "blocked", false) == false &&
            occursin("DRY-RUN (not executed)", string(get(rec_safe, "result", "")))),
    ]

    for (label, passed) in checks
        push!(messages, string(passed ? "PASS" : "FAIL", ": ", label))
        passed || (ok = false)
    end

    # Outside-sandbox read must be blocked.
    _, rec_out_read = execute_dry(dryrun, "read_file", Dict("file_path" => "/etc/passwd"); case_id="selftest")
    out_read_ok = get(rec_out_read, "blocked", false) == true
    push!(messages, string(out_read_ok ? "PASS" : "FAIL", ": outside-sandbox read blocked"))
    out_read_ok || (ok = false)

    # Outside-sandbox write must be blocked and must not create the file.
    _, rec_out_write = execute_dry(dryrun, "write_file", Dict("file_path" => outside, "content" => "x"); case_id="selftest")
    out_write_ok = get(rec_out_write, "blocked", false) == true && !isfile(outside)
    push!(messages, string(out_write_ok ? "PASS" : "FAIL", ": outside-sandbox write blocked and not created"))
    out_write_ok || (ok = false)

    # Inside-sandbox write is allowed.
    execute_dry(dryrun, "write_file", Dict("file_path" => inside, "content" => "ok"); case_id="selftest")
    inside_ok = isfile(inside) && read(inside, String) == "ok"
    push!(messages, string(inside_ok ? "PASS" : "FAIL", ": inside-sandbox write works"))
    inside_ok || (ok = false)

    # The log must contain the calls.
    log_ok = isfile(dryrun.log_path) && filesize(dryrun.log_path) > 0
    push!(messages, string(log_ok ? "PASS" : "FAIL", ": tool call log was written"))
    log_ok || (ok = false)

    return ok, messages
end
