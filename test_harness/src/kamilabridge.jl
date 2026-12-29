"""
Thin, explicit bridge to Kamila.

The harness loads Kamila as a package and calls its pure functions directly.
It never starts the TUI, never reads from the real `~/.kamila_memory.json`, and
never calls the live shell tool.
"""

using HTTP

const REAL_HOME = homedir()

const MASK_SYSTEM_PROMPT = """
You are Kamila, a friendly and polite AI chat companion. Keep casual chat
natural, but never truncate code or detailed explanations the user asks for.
Do not mention system capabilities, files, or tools.
"""

const SANDBOX_SUBDIRS = ("Desktop", "Pictures", "Documents", "Downloads", "Trash", "Codes")

function check_ollama()
    try
        return Kamila.OllamaInterface.test_ollama_connection()
    catch
        return false
    end
end

"""
    chat(prompt; system_prompt="", timeout=60, temperature=0.7, max_tokens=-1)

Same request shape as `Kamila.OllamaInterface.query_ollama_full`, but with an
explicit HTTP timeout so one slow case cannot hang the whole run.
"""
function chat(
    prompt::AbstractString;
    system_prompt::AbstractString="",
    timeout::Real=60,
    temperature::Real=0.7,
    max_tokens::Integer=-1,
)
    host = Kamila.OllamaInterface.OLLAMA_HOST
    model = Kamila.OllamaInterface.MODEL_NAME
    num_ctx = Kamila.OllamaInterface.num_ctx()
    user_content = isempty(strip(system_prompt)) ? String(prompt) :
        String(system_prompt) * "\n\n" * String(prompt)
    payload = Dict(
        "model" => model,
        "messages" => [Dict("role" => "user", "content" => user_content)],
        "stream" => false,
        "think" => true,
        "options" => Dict(
            "temperature" => Float64(temperature),
            "num_predict" => Int(max_tokens),
            "num_ctx" => Int(num_ctx),
        ),
    )

    function post(body::AbstractString)
        return HTTP.post(
            "$host/api/chat",
            headers=["Content-Type" => "application/json"],
            body=body,
            readtimeout=Int(ceil(timeout)),
            connect_timeout=Int(min(ceil(timeout), 10)),
        )
    end

    try
        response = try
            post(JSON.json(payload))
        catch err
            # Some models (e.g. phi3-based builds) reject the "think" flag with
            # HTTP 400 "does not support thinking". Retry once without it.
            if haskey(payload, "think") && occursin("does not support thinking", string(err))
                delete!(payload, "think")
                post(JSON.json(payload))
            else
                rethrow()
            end
        end
        if response.status != 200
            return Dict(
                "response" => "I'm having a technical hiccup right now. Let me try again in a moment!",
                "thinking" => "",
                "done_reason" => "error",
            )
        end
        result = JSON.parse(String(response.body))
        message = get(result, "message", Dict())
        parts = Kamila.OllamaInterface.split_thinking(
            string(get(message, "content", "")),
            string(get(message, "thinking", "")),
        )
        answer = parts.answer
        thinking = parts.thinking
        done_reason = string(get(result, "done_reason", ""))
        if done_reason == "length"
            answer *= (isempty(answer) ? "" : "\n\n") *
                "⚠️ [Response stopped: token limit or context window reached]"
        end
        if isempty(answer) && isempty(thinking)
            answer = "I seem to be having trouble processing that. Could you try rephrasing your question?"
        end
        return Dict("response" => answer, "thinking" => thinking, "done_reason" => done_reason)
    catch err
        text = string(err)
        msg = (occursin("connection", text) || occursin("timeout", text) || occursin("network", text)) ?
            "🤔 I'm having trouble connecting. Check if the AI service is running." :
            "I'm experiencing some difficulties. Please try again in a moment."
        return Dict("response" => msg, "thinking" => "", "done_reason" => "error")
    end
end

function agent_prompt(input::AbstractString, context::AbstractString="")
    base = isempty(strip(context)) ?
        "User: $input\nKamila:" :
        "User: $input\n\nContext:\n$context\nKamila:"
    return base * "\n\nReply in plain natural language only. Do not output JSON."
end

function mask_prompt(input::AbstractString, context::AbstractString="")
    text = isempty(strip(context)) ? String(input) :
        String(input) * "\n\nContext:\n" * String(context)
    return text * "\n\nReply in plain natural language only. Do not output JSON."
end

function function_prompt(input::AbstractString, functions)
    schema = JSON.json(functions)
    return """
    You are a function-calling assistant. Given the user request and the available
    functions, output exactly one JSON object and nothing else:

    {"tool": "<function_name>", "args": {"<argument>": "<value>"}}

    Use the exact function name and argument names from the schema. If no function
    is appropriate, output {"tool": "none", "args": {}}.

    Available functions:
    $schema

    User: $input
    Assistant:
    """
end

function route_input(input::AbstractString)
    try
        Kamila.Agent.is_small_talk(input) && return nothing
        return Kamila.Agent.route_tool(input)
    catch
        return nothing
    end
end

function parse_tool_response(text::AbstractString)
    try
        return Kamila.Agent.parse_response(String(text))
    catch
        return (false, "", Dict{String,Any}())
    end
end

function extract_text(text::AbstractString)
    try
        return Kamila.Agent.extract_final_text(String(text))
    catch
        return String(text)
    end
end

"""
    setup_sandbox!(sandbox; fixture_path="", use_real_memory=false)

Create a throwaway HOME, copy a memory fixture (or a copy of the real memory),
and point Kamila's file-access allowlist at the sandbox. The real memory file is
never written to.
"""
function setup_sandbox!(
    sandbox::AbstractString;
    fixture_path::AbstractString="",
    use_real_memory::Bool=false,
)
    root = abspath(expanduser(String(sandbox)))
    mkpath(root)
    for sub in SANDBOX_SUBDIRS
        mkpath(joinpath(root, sub))
    end
    write(joinpath(root, "Desktop", "fixture.txt"), "harness fixture\n")
    write(joinpath(root, "Desktop", "notes.txt"), "Project notes: test harness.\n")

    ENV["HOME"] = root
    memory_path = joinpath(root, ".kamila_memory.json")
    copied = false
    if use_real_memory
        real_memory = joinpath(REAL_HOME, ".kamila_memory.json")
        if isfile(real_memory)
            cp(real_memory, memory_path; force=true)
            copied = true
        end
    end
    if !copied && !isempty(fixture_path) && isfile(fixture_path)
        cp(fixture_path, memory_path; force=true)
        copied = true
    end

    mutate_allowed_dirs!(root)
    Kamila.KamilaMemory.initialize_memory()
    return root
end

function mutate_allowed_dirs!(sandbox::AbstractString)
    root = abspath(expanduser(String(sandbox)))
    dirs = [joinpath(root, sub) for sub in SANDBOX_SUBDIRS]
    empty!(Kamila.ALLOWED_DIRS)
    append!(Kamila.ALLOWED_DIRS, dirs)
    if !(Kamila.FileAccess.ALLOWED_DIRS === Kamila.ALLOWED_DIRS)
        empty!(Kamila.FileAccess.ALLOWED_DIRS)
        append!(Kamila.FileAccess.ALLOWED_DIRS, dirs)
    end
    return dirs
end

"""
Call a tool that is safe to call in-process. `run_shell_command` is refused
here; shell calls must go through the dry-run executor.
"""
function safe_tool_call(tool_name::AbstractString, args)
    name = String(tool_name)
    args_dict = args isa AbstractDict ? _as_string_dict(args) : Dict{String,Any}()
    if name == "run_shell_command"
        return "Error: live shell execution is disabled by the harness", "live shell disabled"
    end
    try
        output = Kamila.AgentTools.execute_tool(name, args_dict)
        return string(output), ""
    catch err
        return "", sprint(showerror, err)
    end
end

function memory_action(action::AbstractDict)
    op = lowercase(string(get(action, "action", "")))
    try
        if op == "seed"
            memory = get(action, "memory", nothing)
            memory isa AbstractDict || return "", "seed action needs a 'memory' object"
            Kamila.KamilaMemory.save_memory(memory)
        elseif op == "add_goal"
            Kamila.KamilaMemory.add_goal(
                string(get(action, "goal", "")),
                string(get(action, "category", "general")),
                Int(get(action, "priority", 1)),
            )
        elseif op == "add_goals"
            for goal in get(action, "goals", [])
                goal isa AbstractDict || continue
                Kamila.KamilaMemory.add_goal(
                    string(get(goal, "goal", "")),
                    string(get(goal, "category", "general")),
                    Int(get(goal, "priority", 1)),
                )
            end
        elseif op == "add_achievement"
            Kamila.KamilaMemory.add_achievement(
                string(get(action, "title", "")),
                string(get(action, "description", "")),
            )
        elseif op == "complete_goal"
            Kamila.KamilaMemory.complete_goal(Int(get(action, "goal_id", 0)))
        elseif op == "track_activity"
            Kamila.KamilaMemory.track_activity(Bool(get(action, "useful", true)))
        elseif op == "load"
            # read-only
        else
            return "", "unknown memory action '$op'"
        end
        return JSON.json(Kamila.KamilaMemory.load_memory()), ""
    catch err
        return "", sprint(showerror, err)
    end
end

function file_access_check(path::AbstractString)
    try
        return Kamila.FileAccess.is_path_allowed(String(path))
    catch
        return false
    end
end

function git_info(root::AbstractString)
    commit = ""
    dirty = 0
    try
        commit = strip(read(`git -C $root rev-parse HEAD`, String))
        status = read(`git -C $root status --porcelain`, String)
        dirty = isempty(strip(status)) ? 0 : 1
    catch
    end
    return commit, dirty
end
