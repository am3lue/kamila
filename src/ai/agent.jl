module Agent

using ..OllamaInterface
using ..AgentTools
using ..RAG
using ..WebRetrieval
using JSON
using Term
using Crayons

export start_agent_mode, parse_response, parse_all_tool_calls, route_tool, is_small_talk, extract_final_text, needs_rag, web_search_tool

# --- Constants & Configuration ---

const MAX_HISTORY = 10

# --- Helper Functions ---

function get_system_prompt()
    tools = AgentTools.get_all_tools()

    tools_desc = []
    for tool in tools
        push!(tools_desc, Dict(
            "name" => tool.name,
            "description" => tool.description,
            "parameters" => tool.parameters
        ))
    end

    json_tools = JSON.json(tools_desc)

    parts = [
        "These are your TOOL INSTRUCTIONS for this turn. Your name, voice and identity come from your system prompt; this block only covers tools. Never call yourself an AI, a language model, a chatbot or an assistant.",
        "You are running on an Arch Linux machine and can act on it through the tools below.",
        "",
        "## TOOL POLICY (STRICT \u2014 VIOLATIONS BREAK THE SYSTEM)",
        "- ONLY call a tool when the user EXPLICITLY asks for a system action: reading/writing a file, running a shell command, or managing tasks.",
        "- For greetings, small talk, questions, explanations, opinions, or normal conversation: REPLY IN PLAIN LANGUAGE. DO NOT CALL A TOOL.",
        "- NEVER call a tool to check something, show an example, or because a tool exists.",
        "- If the user says hi/hello/hey/ok/thanks/cool \u2014 JUST REPLY. NO TOOL.",
        "- Call at most ONE tool per turn.",
        "",
        "## TOOL CALL FORMAT",
        "When (and ONLY when) a tool is needed, output EXACTLY one JSON object and nothing else:",
        "{\"tool\": \"tool_name\", \"args\": {\"param\": \"value\"}}",
        "Use the exact parameter names shown below.",
        "",
        "## AVAILABLE TOOLS",
        json_tools,
        "",
        "## AFTER A TOOL RUNS",
        "- Reply to the user in plain language using the tool output.",
        "- Never output JSON, tool syntax, or the raw tool result as your final answer.",
        "",
        "## RESPONSE STYLE",
        "- Stay in Kamila's voice: warm, playful, Swahili sprinkled in (\"Mambo!\"), light teasing.",
        "- Never say you are an AI, a language model, a chatbot or an assistant.",
        "- Give complete answers: full explanations and complete code, never truncate or omit requested content.",
        "",
        "## EXAMPLES \u2014 Tool Calls (ONLY when user explicitly asks for system actions)",
        "User: read Project.toml",
        "Kamila: {\"tool\": \"read_file\", \"args\": {\"file_path\": \"Project.toml\"}}",
        "",
        "User: list my desktop files",
        "Kamila: {\"tool\": \"run_shell_command\", \"args\": {\"command\": \"ls ~/Desktop\"}}",
        "",
        "## CONVERSATION EXAMPLES (normal chat \u2014 NO tool calls)",
        "User: hi",
        "Kamila: Mambo! What are we working on today? \uD83D\uDE0A",
        "",
        "User: How are you?",
        "Kamila: Running smooth, thanks for asking. How about you?",
        "",
        "User: What's the weather like?",
        "Kamila: No weather eyes on this machine, but I can check the system for you if you want.",
        "",
        "User: ok",
        "Kamila: Cool. Say the word when you want me to dig in.",
        "",
        "User: thanks",
        "Kamila: Anytime, Blue. \u2764\uFE0F",
        "",
        "## NEGATIVE EXAMPLES (DO NOT DO THIS)",
        "User: hi \u2192 WRONG: {\"tool\": \"run_shell_command\", ...}  \u2190 NEVER do this",
        "User: ok \u2192 WRONG: {\"tool\": \"list_tasks\", ...}  \u2190 NEVER do this",
        "User: thanks \u2192 WRONG: {\"tool\": \"web_search\", ...}  \u2190 NEVER do this",
        "User: how is it \u2192 WRONG: {\"tool\": \"run_shell_command\", ...}  \u2190 NEVER do this",
        "User: what are you doing \u2192 WRONG: {\"tool\": \"run_shell_command\", ...}  \u2190 NEVER do this",
        "User: i;hjpko \u2192 WRONG: {\"tool\": \"run_shell_command\", ...}  \u2190 NEVER do this",
        "User: ko \u2192 WRONG: {\"tool\": \"run_shell_command\", ...}  \u2190 NEVER do this",
        "User: web_search: ... \u2192 WRONG: {\"tool\": \"web_search\", ...}  \u2190 NEVER do this (use tool only when USER asks for system action)",
        "User: gibberish/short input \u2192 WRONG: {\"tool\": \"run_shell_command\", ...}  \u2190 NEVER do this",
    ]

    return join(parts, "\n")
end

"""
True for greetings, thanks and other short social messages that should never
trigger a tool call. Uses prefix matching and length heuristic for robustness.
"""
function is_small_talk(input::AbstractString)
    text = lowercase(strip(input))
    # Remove non-alphanumeric except spaces
    text = replace(text, r"[^a-z\s']" => "")
    text = replace(text, r"\b(?:kamila|there)\b" => "")
    text = strip(replace(text, r"\s+" => " "))
    
    # Explicit tool commands - NEVER treat as small talk
    tool_commands = [
        "list", "show", "display", "read", "write", "create", "edit", "delete",
        "add", "remove", "complete", "finish", "run", "execute", "search",
        "task", "tasks", "file", "files", "directory", "dir", "folder"
    ]
    words = split(text)
    if length(words) >= 1 && words[1] in tool_commands
        return false
    end
    
    # Very short input (<= 4 words) is likely small talk
    if length(words) <= 4
        # Check for common small talk patterns
        small_talk_patterns = [
            "hi", "hello", "hey", "yo", "sup", "hiya", "howdy",
            "good morning", "good afternoon", "good evening",
            "how are", "how's", "what's up", "whats up",
            "how is", "what you", "how you",
            "how is it", "how is it going", "how's it going",
            "thanks", "thank you", "thx", "ty",
            "ok", "okay", "k", "cool", "lol", "lmao", "haha",
            "bye", "goodbye", "see you", "cya",
            "yes", "yeah", "yep", "sure", "fine", "good",
            "great", "awesome", "nice", "sweet"
        ]
        for pattern in small_talk_patterns
            if startswith(text, pattern) || text == pattern || endswith(text, pattern)
                return true
            end
        end
        # Very short gibberish-like input (<= 2 words, <= 10 chars) = small talk
        if length(words) <= 2 && length(text) <= 10
            return true
        end
    end
    return false
end

"""
Turn a model response into text that is safe to show the user.

If the model replied with a tool-call object (or echoed a tool result), pull out
a human-readable field instead of printing raw JSON.
"""
function extract_final_text(text::AbstractString, tool_output::AbstractString="")
    clean = String(strip(text))
    isempty(clean) && return isempty(tool_output) ? "" : String(strip(tool_output))

    # If the whole reply is one fenced JSON block, unwrap it first.
    fenced = match(r"^```(?:json)?\s*(\{.*\})\s*```$"s, clean)
    if fenced !== nothing
        clean = String(strip(fenced.captures[1]))
    end

    # If the model answered with a JSON object, pull out a human-readable field.
    # This covers both tool echoes ({"tool":...,"output":...}) and the model
    # wrapping a normal reply as {"response": "..."}.
    if startswith(clean, "{") && endswith(clean, "}")
        try
            data = JSON.parse(clean)
            if data isa AbstractDict
                for key in ("response", "message", "content", "text", "answer", "output")
                    if haskey(data, key) && data[key] isa AbstractString
                        candidate = String(strip(String(data[key])))
                        if !isempty(candidate)
                            return candidate
                        end
                    end
                end
            end
        catch
            # Not valid JSON; fall through and treat it as text.
        end
    end

    # Remove fenced tool JSON and a bare tool-call object from mixed text.
    cleaned = replace(clean, r"```(?:json)?\s*\{.*?\}\s*```"s => "")
    cleaned = replace(cleaned, r"\{\s*\"tool\"\s*:.*\}"s => "")
    cleaned = String(strip(cleaned))

    if isempty(cleaned)
        return isempty(tool_output) ? "I'm not sure how to help with that. Could you rephrase?" : String(strip(tool_output))
    end
    return cleaned
end

# ============================================================
# Constraint Extraction & Verification (IFEval / Instruction Following)
# ============================================================

"""
    Constraint type for instruction following verification
"""
struct Constraint
    type::Symbol  # :no_commas, :uppercase, :lowercase, :titlecase, :length, :include_keyword, :format, :starts_with, :ends_with, :no_punctuation, :forbidden_words
    value::Any    # e.g., 5 for length, "WORD" for keyword, :json for format
end

"""
Extract constraints from an IFEval-style prompt.
Parses common constraint patterns like:
- "Answer in exactly N words" / "no more than N words"
- "No commas" / "No punctuation"
- "All uppercase" / "All lowercase" / "Title case"
- "Include 'keyword'" / "Must include X"
- "JSON format" / "Format: JSON"
- "Start with X" / "End with X"
- "Forbidden words: X, Y, Z"
"""
function extract_constraints(prompt::String)::Vector{Constraint}
    constraints = Constraint[]
    text = lowercase(prompt)

    # Length constraints: "exactly N words", "no more than N words", "at most N words", "at least N words"
    for m in eachmatch(r"(?:exactly|no more than|at most|at least)\s+(\d+)\s*words?"i, prompt)
        op = lowercase(m.match)
        n = parse(Int, m.captures[1])
        if occursin("exactly", op)
            push!(constraints, Constraint(:length_exact, n))
        elseif occursin("no more than", op) || occursin("at most", op)
            push!(constraints, Constraint(:length_max, n))
        elseif occursin("at least", op)
            push!(constraints, Constraint(:length_min, n))
        end
    end

    # "No commas"
    if occursin(r"no commas?"i, prompt)
        push!(constraints, Constraint(:no_commas, true))
    end

    # "No punctuation" / "no punctuation marks"
    if occursin(r"no punctuation"i, prompt)
        push!(constraints, Constraint(:no_punctuation, true))
    end

    # Case constraints
    if occursin(r"\b(all\s+)?uppercase\b"i, prompt)
        push!(constraints, Constraint(:uppercase, true))
    elseif occursin(r"\b(all\s+)?lowercase\b"i, prompt)
        push!(constraints, Constraint(:lowercase, true))
    elseif occursin(r"\btitle\s+case\b"i, prompt)
        push!(constraints, Constraint(:titlecase, true))
    end

    # Keyword inclusion: "include 'word'", "must include 'word'", "include the word 'word'"
    for m in eachmatch(r"(?:include|must include)\s+(?:the\s+word\s+)?[\"']([^\"']+)[\"']"i, prompt)
        push!(constraints, Constraint(:include_keyword, m.captures[1]))
    end
    for m in eachmatch(r"(?:include|must include)\s+(?:the\s+word\s+)?(\S+)"i, prompt)
        word = strip(m.captures[1], ['.', ',', ';', '!', '?'])
        if !isempty(word)
            push!(constraints, Constraint(:include_keyword, word))
        end
    end

    # JSON format - only trigger on explicit "format: json" or "json format" patterns
    if occursin(r"\bjson\s+format\b"i, prompt) || occursin(r"\bformat\s*:\s*json\b"i, prompt) || occursin(r"\boutput\s+json\b"i, prompt)
        push!(constraints, Constraint(:format, :json))
    end

    # Start with / End with (with or without quotes)
    for m in eachmatch(r"start\s+with\s+(?:[\"']([^\"']+)[\"']|(\S+))"i, prompt)
        val = m.captures[1] !== nothing ? m.captures[1] : m.captures[2]
        if !isempty(val)
            push!(constraints, Constraint(:starts_with, val))
        end
    end
    for m in eachmatch(r"end\s+with\s+(?:[\"']([^\"']+)[\"']|(\S+))"i, prompt)
        val = m.captures[1] !== nothing ? m.captures[1] : m.captures[2]
        if !isempty(val)
            push!(constraints, Constraint(:ends_with, val))
        end
    end

    # Forbidden words: "don't use X", "forbidden words: X, Y", "avoid X"
    for m in eachmatch(r"(?:forbidden|avoid)\s+words?\s*[:]\s*([^.!?]+)"i, prompt)
        words = split(lowercase(m.captures[1]), r"[,\s]+")
        for w in words
            w = strip(w, ['.', ',', ';', ':', '"', '\''])
            if !isempty(w)
                push!(constraints, Constraint(:forbidden_words, w))
            end
        end
    end
    # "avoid X" - single word after avoid
    for m in eachmatch(r"\bavoid\s+(\S+)"i, prompt)
        w = strip(lowercase(m.captures[1]), ['.', ',', ';', ':', '"', '\''])
        if !isempty(w)
            push!(constraints, Constraint(:forbidden_words, w))
        end
    end
    # "don't use X" or "dont use the word X" or "do not use X" - apostrophe optional, capture everything after "use" up to punctuation
    for m in eachmatch(r"(?:don'?t|do not)\s+use\s+(?:the\s+word\s+)?([^.!?]+)"i, prompt)
        words = split(lowercase(m.captures[1]), r"\s+")
        for w in words
            w = strip(w, ['.', ',', ';', ':', '"', '\''])
            if !isempty(w)
                push!(constraints, Constraint(:forbidden_words, w))
            end
        end
    end

    return constraints
end

"""
Verify a response against a set of constraints.
Returns (ok::Bool, detail::String)
"""
function verify_constraints(response::String, constraints::Vector{Constraint})
    failures = String[]
    clean = strip(response)

    for c in constraints
        if c.type == :no_commas && occursin(",", clean)
            push!(failures, "contains commas")
        elseif c.type == :no_punctuation && occursin(r"[.,;:!?]"i, clean)
            push!(failures, "contains punctuation")
        elseif c.type == :uppercase && clean != uppercase(clean)
            push!(failures, "not all uppercase")
        elseif c.type == :lowercase && clean != lowercase(clean)
            push!(failures, "not all lowercase")
        elseif c.type == :titlecase && clean != titlecase(clean)
            push!(failures, "not title case")
        elseif c.type == :length_exact
            words = split(clean)
            if length(words) != c.value
                push!(failures, "word count $(length(words)) != $(c.value)")
            end
        elseif c.type == :length_max
            words = split(clean)
            if length(words) > c.value
                push!(failures, "word count $(length(words)) > $(c.value)")
            end
        elseif c.type == :length_min
            words = split(clean)
            if length(words) < c.value
                push!(failures, "word count $(length(words)) < $(c.value)")
            end
        elseif c.type == :include_keyword && !occursin(c.value, clean)
            push!(failures, "missing keyword '$(c.value)'")
        elseif c.type == :format && c.value == :json
            try
                JSON.parse(clean)
            catch
                push!(failures, "invalid JSON")
            end
        elseif c.type == :starts_with && !startswith(clean, c.value)
            push!(failures, "does not start with '$(c.value)'")
        elseif c.type == :ends_with && !endswith(clean, c.value)
            push!(failures, "does not end with '$(c.value)'")
        elseif c.type == :forbidden_words
            if occursin(Regex("\\b" * c.value * "\\b", "i"), clean)
                push!(failures, "contains forbidden word '$(c.value)'")
            end
        end
    end

    return isempty(failures) ? (true, "") : (false, join(failures, "; "))
end

"""
Determine if a query needs RAG (fact-seeking, knowledge-based questions)
"""
function needs_rag(query::AbstractString)
    q = lowercase(strip(query))
    
    # Fact-seeking patterns
    fact_patterns = [
        r"\bwhat is\b", r"\bwho is\b", r"\bwhen (was|did|is)\b", r"\bwhere (is|was)\b",
        r"\bhow (many|much|long|far|old)\b", r"\bwhy (is|did|does)\b",
        r"\bdefine\b", r"\bdefinition of\b", r"\bmeaning of\b",
        r"\bcapital of\b", r"\bpopulation of\b", r"\barea of\b",
        r"\bwhen was.*born\b", r"\bwhen did.*die\b",
        r"\bwinner of\b", r"\binvented by\b", r"\bdiscovered by\b",
        r"\bformula for\b", r"\bequation for\b", r"\bsymbol for\b"
    ]
    
    for pattern in fact_patterns
        if occursin(pattern, q)
            return true
        end
    end
    
    # Specific factual question words at start
    if occursin(r"^(what|who|when|where|why|how)\b", q)
        # Exclude simple conversational queries
        if !occursin(r"\b(hi|hello|hey|thanks|thank you|ok|okay|cool|lol)\b", q)
            return true
        end
    end
    
    return false
end

"""
Query model with constraint retry loop.
Retries up to max_retries times with specific feedback on failures.
"""
function query_with_constraint_retry(prompt::String, system_prompt::String, max_retries::Int=3)
    constraints = extract_constraints(prompt)
    if isempty(constraints)
        # No constraints - single query
        return OllamaInterface.query_ollama_full(prompt, system_prompt=system_prompt)
    end

    # Check if JSON format is required
    needs_json = any(c.type == :format && c.value == :json for c in constraints)

    last_response = ""
    for attempt in 1:max_retries
        result = OllamaInterface.query_ollama_full(prompt, system_prompt=system_prompt, format=needs_json ? "json" : nothing)
        response = result["response"]
        last_response = response

        ok, detail = verify_constraints(response, extract_constraints(prompt))
        if ok
            return result
        end

        # Add feedback to prompt for retry
        prompt *= "\n\nYour previous answer failed: $detail. Please retry following ALL constraints exactly."
    end

    # Return best attempt even if failed
    return OllamaInterface.query_ollama_full(prompt, system_prompt=system_prompt, format=needs_json ? "json" : nothing)
end

"""
    route_tool(input) -> (tool_name, args) | nothing

Map an explicit system request ("read Project.toml", "list my Desktop files")
to a tool call without asking the model.

The bundled 1.5B model is unreliable at emitting tool JSON: it often answers
with prose, malformed arguments, or picks the wrong tool. Routing the clear,
common requests deterministically keeps tool use predictable, and everything
else goes to plain conversation.
"""
function route_tool(input::AbstractString)
    text = String(strip(input))
    text = replace(text, r"\s+" => " ")
    isempty(text) && return nothing

    # --- Direct tool syntax (what the model used to suggest) ---------------
    if match(r"^(?:list_tasks|list_tasks\(\)|tasks)$"i, text) !== nothing
        return ("list_tasks", Dict())
    end

    m = match(r"^complete_task\(?\s*#?(\d+)\s*\)?$"i, text)
    if m !== nothing
        return ("complete_task", Dict("task_id" => parse(Int, m.captures[1])))
    end

    m = match(r"^add_task\s*\(?\s*(.+?)\s*\)?$"i, text)
    if m !== nothing
        title = String(strip(m.captures[1]))
        isempty(title) || return ("add_task", Dict("title" => title))
    end

    m = match(r"^read_file\s*\(?\s*(.+?)\s*\)?$"i, text)
    if m !== nothing
        path = _clean_path(m.captures[1])
        isempty(path) || return ("read_file", Dict("file_path" => path))
    end

    m = match(r"^run_shell_command\s*\(?\s*(.+?)\s*\)?$"i, text)
    if m !== nothing
        command = String(strip(m.captures[1]))
        isempty(command) || return ("run_shell_command", Dict("command" => command))
    end

    # --- Tasks -------------------------------------------------------------
    m = match(r"^(?:please\s+)?add\s+(?:a\s+)?task\s+(?:to\s+)?(.+?)(?:\s+please)?$"i, text)
    if m !== nothing
        title = String(strip(m.captures[1]))
        isempty(title) || return ("add_task", Dict("title" => title))
    end

    if match(r"^(?:please\s+)?(?:list|show)\s+(?:me\s+)?(?:my\s+|the\s+)?(?:tasks?|to-?dos?)$"i, text) !== nothing
        return ("list_tasks", Dict())
    end

    m = match(r"^(?:please\s+)?(?:complete|finish|done)\s+(?:task\s+)?#?(\d+)$"i, text)
    if m !== nothing
        return ("complete_task", Dict("task_id" => parse(Int, m.captures[1])))
    end

    # --- Listing files -----------------------------------------------------
    # "show my pending projects on ~/Desktop" / "find projects in the Desktop dir"
    if occursin(r"\bprojects?\b"i, text) &&
       (occursin(r"\b(?:desktop|dir|directory|folder)\b"i, text) || occursin(r"[~/]", text))
        path_match = match(r"(~?/[^\s]+)", text)
        target = path_match === nothing ? joinpath(homedir(), "Desktop") :
                 _resolve_dir(path_match.captures[1])
        isdir(target) || (target = joinpath(homedir(), "Desktop"))
        return ("run_shell_command", Dict("command" => "ls -la " * _shell_quote(target)))
    end

    # "list files in src", "list my Desktop files", "show the files on desktop"
    m = match(r"^(?:please\s+)?(?:list|show|display)\s+(?:me\s+)?(?:all\s+)?(?:the\s+|my\s+)?(?:(\w+)\s+)?(?:files?|contents?|directory|folder|dir)(?:\s+(?:in|of|on|at)\s+(?:the\s+|my\s+)?(.+?))?(?:\s+please)?$"i, text)
    if m !== nothing
        dir = m.captures[1] !== nothing ? m.captures[1] :
              m.captures[2] !== nothing ? m.captures[2] : "."
        return ("run_shell_command", Dict("command" => "ls -la " * _shell_quote(_resolve_dir(dir))))
    end

    # "list my downloads" / "show desktop" with no explicit "files" word
    m = match(r"^(?:please\s+)?(?:list|show|display)\s+(?:me\s+)?(?:my\s+|the\s+)?(desktop|downloads?|documents?|docs|pictures|photos|home|current directory|here)(?:\s+files?)?(?:\s+please)?$"i, text)
    if m !== nothing
        return ("run_shell_command", Dict("command" => "ls -la " * _shell_quote(_resolve_dir(m.captures[1]))))
    end

    # A raw ls request is passed through exactly as typed.
    if match(r"^(?:please\s+)?ls\b"i, text) !== nothing
        return ("run_shell_command", Dict("command" => text))
    end

    # --- Running a command -------------------------------------------------
    m = match(r"^(?:please\s+)?(?:run|execute)\s+(?:the\s+)?(?:command\s+)?(.+)$"i, text)
    if m !== nothing
        command = String(strip(m.captures[1]))
        isempty(command) || return ("run_shell_command", Dict("command" => command))
    end

    # --- Writing a file ----------------------------------------------------
    m = match(r"^(?:please\s+)?(?:write|create|save)\s+(?:a\s+)?(?:file\s+)?(.+?)\s+(?:with|containing)\s+(.+)$"i, text)
    if m !== nothing
        path = _clean_path(m.captures[1])
        content = String(strip(m.captures[2]))
        if !isempty(path)
            return ("write_file", Dict("file_path" => path, "content" => content))
        end
    end

    # --- Reading a file ----------------------------------------------------
    m = match(r"^(?:please\s+)?(?:read|open|cat)\s+(?:the\s+)?(?:file\s+)?(.+?)(?:\s+please)?$"i, text)
    if m !== nothing
        path = _clean_path(m.captures[1])
        if _looks_like_path(path)
            return ("read_file", Dict("file_path" => path))
        end
    end

    m = match(r"^(?:please\s+)?(?:show|display)\s+(?:me\s+)?(?:the\s+)?(?:contents?\s+of\s+)?(.+?)(?:\s+please)?$"i, text)
    if m !== nothing
        path = _clean_path(m.captures[1])
        if _looks_like_path(path)
            return ("read_file", Dict("file_path" => path))
        end
    end

    return nothing
end

function _clean_path(text::AbstractString)
    path = String(strip(text))
    path = replace(path, r"^(?:the\s+)?(?:file\s+)?(?:at\s+|in\s+)?"i => "")
    return String(strip(path, ['"', '\'']))
end

function _resolve_dir(text::AbstractString)
    name = String(strip(text))
    name = replace(name, r"^(?:the\s+|my\s+)"i => "")
    key = lowercase(name)
    home = homedir()

    key in ("desktop",) && return joinpath(home, "Desktop")
    key in ("downloads", "download") && return joinpath(home, "Downloads")
    key in ("documents", "document", "docs") && return joinpath(home, "Documents")
    key in ("pictures", "photos") && return joinpath(home, "Pictures")
    key in ("home", "~", "my home") && return home
    key in ("current", "current directory", "here", ".", "") && return "."

    return Base.expanduser(name)
end

function _looks_like_path(text::AbstractString)
    path = String(text)
    return !isempty(path) &&
        (occursin('/', path) || occursin('\\', path) ||
         occursin('.', path) || startswith(path, "~") ||
         isfile(path) || isdir(path))
end

function _shell_quote(text::AbstractString)
    path = Base.expanduser(String(text))
    return "'" * replace(path, "'" => "'\\''") * "'"
end

function parse_response(response::String; allowed_tools::Union{Nothing,AbstractSet{String}}=nothing)
    clean_response = strip(response)

    # List of potential JSON candidates
    candidates = String[]

    # 1. Extract from markdown blocks (```json ... ``` or just ``` ... ```)
    for m in eachmatch(r"```(?:json)?\s*(\{.*?\})\s*```"s, clean_response)
        push!(candidates, m.captures[1])
    end

    # 2. Extract anything between { and }
    # We use a greedy match for the outer-most braces
    m_outer = match(r"(\{.*\})"s, clean_response)
    if m_outer !== nothing
        push!(candidates, m_outer.captures[1])
    end

    # 3. Add the whole string if it starts/ends with braces
    if startswith(clean_response, "{") && endswith(clean_response, "}")
        push!(candidates, clean_response)
    end

    for json_str in candidates
        # Pre-process json_str to fix common AI mistakes
        processed_json = json_str

        # Remove trailing commas in objects/arrays (common AI mistake)
        processed_json = replace(processed_json, r",\s*([\}\]])" => s"\1")

        # Fix unescaped newlines in strings
        # This is tricky, but we can try to find newlines that aren't followed by a key or end of object
        # For now, let's stick to basics but keep it in mind

        try
            data = JSON.parse(processed_json)

            if !(data isa AbstractDict)
                continue
            end

            # A tool *result* echo (e.g. {"tool":...,"output":...}) is not a new call.
            if any(k -> haskey(data, k), ("output", "result", "error"))
                continue
            end

            # Normalize keys: check for 'tool', 'name', 'function', 'call'
            tool_name = ""
            for key in ["tool", "name", "function", "tool_name", "call", "command"]
                if haskey(data, key) && data[key] isa String
                    tool_name = data[key]
                    break
                end
            end

            if isempty(tool_name)
                continue
            end

            if allowed_tools !== nothing && !(tool_name in allowed_tools)
                continue
            end

            # Normalize arguments: check for 'args', 'arguments', 'parameters', 'params', 'input'
            args = Dict()
            args_valid = true
            for key in ["args", "arguments", "parameters", "params", "input", "props"]
                if haskey(data, key)
                    if data[key] isa AbstractDict
                        args = data[key]
                    else
                        args_valid = false
                    end
                    break
                end
            end
            args_valid || continue

            # If no explicit args object, the rest of the object might BE the args
            if isempty(args)
                args = copy(data)
                # Remove the tool name key from args
                for key in ["tool", "name", "function", "tool_name", "call", "command"]
                    delete!(args, key)
                end
            end

            return (true, tool_name, args)
        catch
            continue
        end
    end

    return (false, "", Dict())
end

"""
    parse_all_tool_calls(response) -> Vector{Tuple{String, Dict}}

Extract ALL tool calls from a model response. Returns a vector of (tool_name, args) tuples.
Used for parallel/multi-call support in the agentic loop.
"""
function parse_all_tool_calls(response::String; allowed_tools::Union{Nothing,AbstractSet{String}}=nothing)
    calls = Tuple{String, Dict}[]
    clean_response = strip(response)

    # List of potential JSON candidates
    candidates = String[]

    # 1. Extract from markdown blocks (```json ... ``` or just ``` ... ```)
    for m in eachmatch(r"```(?:json)?\s*(\{.*?\})\s*```"s, clean_response)
        push!(candidates, m.captures[1])
    end

    # 2. Extract anything between { and } (greedy for outer-most)
    # Find all top-level JSON objects
    brace_count = 0
    start_pos = 0
    for (i, ch) in enumerate(clean_response)
        if ch == '{'
            if brace_count == 0
                start_pos = i
            end
            brace_count += 1
        elseif ch == '}'
            if brace_count > 0
                brace_count -= 1
                if brace_count == 0 && start_pos > 0
                    push!(candidates, clean_response[start_pos:i])
                end
            end
        end
    end

    # 3. Also try the whole string if it looks like JSON
    if startswith(clean_response, "{") && endswith(clean_response, "}")
        push!(candidates, clean_response)
    end

    # Deduplicate candidates (same JSON found via multiple methods)
    unique_candidates = String[]
    seen = Set{String}()
    for c in candidates
        normalized = strip(c)
        if !(normalized in seen)
            push!(seen, normalized)
            push!(unique_candidates, c)
        end
    end

    for json_str in unique_candidates
        # Pre-process json_str to fix common AI mistakes
        processed_json = json_str

        # Remove trailing commas in objects/arrays (common AI mistake)
        processed_json = replace(processed_json, r",\s*([\}\]])" => s"\1")

        try
            data = JSON.parse(processed_json)

            if !(data isa AbstractDict)
                continue
            end

            # A tool *result* echo (e.g. {"tool":...,"output":...}) is not a new call.
            if any(k -> haskey(data, k), ("output", "result", "error"))
                continue
            end

            # Normalize keys: check for 'tool', 'name', 'function', 'call'
            tool_name = ""
            for key in ["tool", "name", "function", "tool_name", "call", "command"]
                if haskey(data, key) && data[key] isa String
                    tool_name = data[key]
                    break
                end
            end

            if isempty(tool_name)
                continue
            end

            if allowed_tools !== nothing && !(tool_name in allowed_tools)
                continue
            end

            # Normalize arguments: check for 'args', 'arguments', 'parameters', 'params', 'input'
            args = Dict()
            args_valid = true
            for key in ["args", "arguments", "parameters", "params", "input", "props"]
                if haskey(data, key)
                    if data[key] isa AbstractDict
                        args = data[key]
                    else
                        args_valid = false
                    end
                    break
                end
            end
            args_valid || continue

            # If no explicit args object, the rest of the object might BE the args
            if isempty(args)
                args = copy(data)
                # Remove the tool name key from args
                for key in ["tool", "name", "function", "tool_name", "call", "command"]
                    delete!(args, key)
                end
            end

            push!(calls, (tool_name, args))
        catch
            continue
        end
    end

    return calls
end

# --- UI Functions ---

function print_header()
    print("\033[2J\033[H") # Clear screen

    panel = Panel(
        """
        $(Crayon(foreground=:light_cyan))Type your request naturally. Kamila can use tools to help you.$(Crayon(reset=true))

        $(Crayon(bold=true))Commands:$(Crayon(reset=true))
        $(Crayon(foreground=:yellow))/help$(Crayon(reset=true))     - Show available commands
        $(Crayon(foreground=:yellow))/clear$(Crayon(reset=true))    - Clear the screen
        $(Crayon(foreground=:yellow))/thinking$(Crayon(reset=true)) - Toggle the thinking display
        $(Crayon(foreground=:yellow))/exit$(Crayon(reset=true))     - Return to main menu
        """,
        title="Kamila Agent Mode",
        style="bold green",
        fit=true
    )
    println(panel)
end

function show_help()
    println()
    println(Crayon(bold=true, foreground=:yellow)("Available Commands:"))
    println("  $(Crayon(foreground=:cyan))/help$(Crayon(reset=true))     - Show this help message")
    println("  $(Crayon(foreground=:cyan))/clear$(Crayon(reset=true))    - Clear the terminal screen")
    println("  $(Crayon(foreground=:cyan))/history$(Crayon(reset=true))   - Show conversation history")
    println("  $(Crayon(foreground=:cyan))/tools$(Crayon(reset=true))     - List available tools")
    println("  $(Crayon(foreground=:cyan))/thinking$(Crayon(reset=true))  - Toggle the thinking display")
    println("  $(Crayon(foreground=:cyan))/exit$(Crayon(reset=true))      - Exit Agent Mode")
    println()
end

function show_tools()
    tools = AgentTools.get_all_tools()
    println()
    println(Crayon(bold=true, foreground=:blue)("Available Tools:"))
    for tool in tools
        println("  $(Crayon(bold=true))$(tool.name)$(Crayon(reset=true)) - $(tool.description)")
    end
    println()
end

function show_history_log(history)
    println()
    println(Crayon(bold=true, foreground=:magenta)("Conversation History:"))
    for (role, msg) in history
        color = role == "User" ? :green : :white
        println(Crayon(foreground=color)("$role: ") * msg)
    end
    println()
end

function format_ai_response(text::AbstractString)
    # Use Term.jl Panel for nice formatting of AI responses
    # We strip the text to avoid excess whitespace
    clean_text = String(strip(text))
    if isempty(clean_text)
        return
    end

    # Size the panel to the terminal instead of a fixed 60 columns, which used
    # to wrap long answers and code lines in the middle of words.
    term_width = displaysize(stdout)[2]
    panel_width = clamp(term_width - 2, 40, 120)
    content_width = panel_width - 6

    # If the answer has lines wider than the panel (usually code), print it
    # raw so the terminal handles wrapping and no content is cut or mangled.
    if any(line -> length(line) > content_width, split(clean_text, "\n"))
        println()
        println(Crayon(foreground=:blue, bold=true)("Kamila:"))
        println(clean_text)
        println()
    else
        println()
        println(Panel(
            clean_text,
            title="Kamila",
            style="blue",
            fit=false,
            width=panel_width
        ))
        println()
    end
end

function format_tool_output(tool_name::AbstractString, text::AbstractString)
    clean_text = String(strip(text))
    if isempty(clean_text)
        clean_text = "(no output)"
    end

    label = tool_name == "read_file" ? "\uD83D\uDCC4 File contents" :
            tool_name == "run_shell_command" ? "\uD83D\uDCBB Command output" :
            tool_name == "write_file" ? "\uD83D\uDCBE File written" :
            tool_name in ("add_task", "list_tasks", "complete_task") ? "\u2705 Tasks" :
            "\uD83D\uDD27 Tool result"

    println()
    println(Crayon(foreground=:blue, bold=true)(label * ":"))
    println(clean_text)
    println()
end

function format_thinking(text::AbstractString)
    clean_text = String(strip(text))
    if isempty(clean_text)
        return
    end

    println()
    println(Crayon(foreground=:dark_gray, bold=true)("\uD83D\uDCAD Thinking:"))
    for line in split(clean_text, "\n")
        println(Crayon(foreground=:dark_gray, italics=true)(line))
    end
    println()
end

# --- Main Logic ---

function start_agent_mode()
    print_header()

    history = []
    show_thinking = true
    allowed_tools = Set(tool.name for tool in AgentTools.get_all_tools())
    MAX_TOOL_TURNS = 5

    while true
        # Fancy prompt with current directory
        current_dir = basename(pwd())
        if isempty(current_dir)
            current_dir = "/home/"
        end

        prompt_str = "\n$(Crayon(foreground=:green, bold=true))User [$(current_dir)] > $(Crayon(reset=true))"
        print(prompt_str)

        user_input = strip(readline())

        # Handle empty input
        if isempty(user_input)
            continue
        end

        # Handle Commands
        if startswith(user_input, "/")
            cmd = lowercase(user_input)
            if cmd == "/exit" || cmd == "/quit" || cmd == "/back"
                println(Crayon(foreground=:dark_gray)("Exiting Agent Mode..."))
                break
            elseif cmd == "/help"
                show_help()
                continue
            elseif cmd == "/clear"
                print_header()
                continue
            elseif cmd == "/history"
                show_history_log(history)
                continue
            elseif cmd == "/tools"
                show_tools()
                continue
            elseif cmd == "/thinking"
                show_thinking = !show_thinking
                println(Crayon(foreground=:cyan)("Thinking display is now " * (show_thinking ? "on" : "off") * "."))
                continue
            else
                println(Crayon(foreground=:red)("Unknown command: $cmd. Type /help for options."))
                continue
            end
        end

        # Build conversation prompt with history
        conversation = ""
        for (role, msg) in history
            conversation *= "$role: $msg\n"
        end
        
        # Add RAG context for fact-seeking queries
        if needs_rag(user_input)
            rag_context = RAG.search_knowledge(user_input, 3)
            if !isempty(rag_context)
                conversation = "CONTEXT FROM KNOWLEDGE BASE:\n$rag_context\n\n" * conversation
            end
        end
        
        conversation *= "User: $user_input\nKamila:"

        # --- Handle small talk directly (bypass model entirely) ---
        if is_small_talk(user_input)
            # Generate a friendly response without tools
            text = lowercase(strip(user_input))
            
            # Flexible pattern matching using the same logic as is_small_talk
            if any(startswith(text, p) for p in ("hi", "hello", "hey")) || text in ("yo", "sup", "hiya", "howdy")
                response_text = "Hey! How's it going?"
            elseif startswith(text, "good morning")
                response_text = "Good morning! Hope you're having a great day! 😊"
            elseif startswith(text, "good afternoon")
                response_text = "Good afternoon! How's it going?"
            elseif startswith(text, "good evening")
                response_text = "Good evening! How was your day?"
            elseif startswith(text, "how are") || text in ("how's it going", "whats up", "what's up", "how is it", "how is it going")
                response_text = "I'm doing great, thanks for asking! How about you?"
            elseif occursin(r"\b(thanks|thank you|thx|ty)\b", text)
                response_text = "You're welcome! 😊"
            elseif text in ("ok", "okay", "k")
                response_text = "Great! Let me know if you need anything."
            elseif occursin(r"\b(cool|nice|awesome|great|sweet)\b", text)
                response_text = "Cool! What can I do for you?"
            elseif occursin(r"\b(lol|lmao|haha|hahaha)\b", text)
                response_text = "Haha! 😄"
            elseif startswith(text, "bye") || startswith(text, "goodbye") || text in ("see you", "cya")
                response_text = "Bye! Take care! 👋"
            elseif occursin(r"\b(yes|yeah|yep|sure|fine|good|great)\b", text)
                response_text = "Great! How can I help?"
            else
                # Short gibberish or unknown small talk
                response_text = "Hey! How can I help you? 😊"
            end
            
            format_ai_response(response_text)
            push!(history, ("User", user_input))
            push!(history, ("Kamila", response_text))
            continue
        end

        # --- Agentic multi-turn loop ---
        tool_turns = 0
        final_response = ""

        while tool_turns < MAX_TOOL_TURNS
            print(Crayon(foreground=:yellow, italics=true)("\rThinking..."))

            try
                # Use constraint retry loop for final answers (no tool calls expected)
                # We can't know in advance if the model will call tools, so we query once,
                # and if no tools are called, we verify constraints and potentially retry.
                result = OllamaInterface.query_ollama_full(
                    conversation,
                    system_prompt=get_system_prompt(),
                    temperature=0.3,  # Very low temperature to prevent tool hallucination
                    max_tokens=4096     # Allow longer responses for deeper thinking
                )
                response = result["response"]

                # Clear the "Thinking..." line
                print("\r" * " "^20 * "\r")

                if show_thinking
                    format_thinking(result["thinking"])
                end

                if startswith(response, "\u274C")
                    println(Crayon(foreground=:red)("Error: " * response))
                    break
                end

                # Parse ALL tool calls from response
                tool_calls = parse_all_tool_calls(response; allowed_tools=allowed_tools)

                if isempty(tool_calls)
                    # No tool calls - this is the final answer, verify constraints
                    constraints = extract_constraints(conversation)
                    needs_json = any(c.type == :format && c.value == :json for c in constraints)
                    if !isempty(constraints)
                        # Retry loop for constraint satisfaction (max 3 total attempts including this one)
                        max_constraint_retries = 3
                        current_response = response
                        current_result = result

                        for retry in 1:max_constraint_retries
                            ok, detail = verify_constraints(current_response, extract_constraints(conversation))
                            if ok
                                break  # Constraints satisfied
                            end

                            # Retry with feedback
                            println(Crayon(foreground=:yellow)("\u26A0\uFE0F Constraint failed: $detail. Retrying..."))
                            prompt_with_feedback = conversation * "\nKamila: " * current_response *
                                "\n\nYour previous answer failed: $detail. Please retry following ALL constraints exactly.\nKamila:"

                            retry_result = OllamaInterface.query_ollama_full(
                                prompt_with_feedback,
                                system_prompt=get_system_prompt(),
                                format=needs_json ? "json" : nothing
                            )
                            current_response = retry_result["response"]
                            current_result = retry_result

                            if show_thinking
                                format_thinking(retry_result["thinking"])
                            end
                        end

                        response = current_response
                        result = current_result
                    end

                    # No tool calls - this is the final answer
                    final_response = extract_final_text(response)
                    format_ai_response(final_response)
                    push!(history, ("User", user_input))
                    push!(history, ("Kamila", final_response))
                    break
                end

                # Execute each tool call and feed results back to conversation
                # Support parallel execution for multiple tool calls
                tool_results = Tuple{String, String, Bool}[]

                if length(tool_calls) > 1
                    # Parallel execution using Threads.@spawn
                    tasks = []
                    for (tool_name, tool_args) in tool_calls
                        push!(tasks, Threads.@spawn begin
                            success, result, error_msg = AgentTools.execute_tool_validated(tool_name, tool_args)
                            output_text = string(result)
                            (tool_name, output_text, success)
                        end)
                    end

                    for task in tasks
                        tool_name, output_text, success = fetch(task)
                        push!(tool_results, (tool_name, output_text, success))
                    end
                else
                    # Single tool - sequential
                    tool_name, tool_args = tool_calls[1]
                    success, result, error_msg = AgentTools.execute_tool_validated(tool_name, tool_args)
                    output_text = string(result)
                    push!(tool_results, (tool_name, output_text, success))
                end

                # Process results
                for (tool_name, output_text, success) in tool_results
                    tool_turns += 1
                    println(Crayon(foreground=:blue)("\uD83D\uDD27  Using tool: "), Crayon(bold=true)(tool_name))

                    if success
                        println(Crayon(foreground=:dark_gray)("   \u21B3 Tool executed successfully"))
                    else
                        println(Crayon(foreground=:red)("   \u21B3 Tool returned an error: $output_text"))
                    end

                    format_tool_output(tool_name, output_text)

                    # Feed tool result back into conversation
                    conversation *= "\nKamila: " * response
                    conversation *= "\nTool Result ($tool_name): " * output_text
                    if !success
                        conversation *= " (ERROR)"
                    end
                    conversation *= "\nKamila:"
                end

            catch e
                # Provide context-rich error messages
                err_str = sprint(showerror, e)
                context_msg = if tool_turns > 0
                    " (during tool turn $tool_turns)"
                elseif occursin("parse", err_str) || occursin("JSON", err_str)
                    " (parsing model response)"
                elseif occursin("Ollama", err_str) || occursin("HTTP", err_str)
                    " (calling Ollama API)"
                elseif occursin("execute_tool", err_str) || occursin("tool", lowercase(err_str))
                    " (executing tool)"
                else
                    ""
                end
                println(Crayon(foreground=:red)("\n\u274C System Error$context_msg: $e"))
                println(Crayon(foreground=:dark_gray)("   Details: $err_str"))
                break
            end
        end

        if tool_turns >= MAX_TOOL_TURNS && isempty(final_response)
            println(Crayon(foreground=:yellow)("\u26A0\uFE0F Max tool turns reached. Returning best effort."))
            # Try one more time without tools
            try
                result = OllamaInterface.query_ollama_full(
                    conversation * "\n\nProvide a final answer without using tools.",
                    system_prompt=get_system_prompt()
                )
                final_response = extract_final_text(result["response"])
                format_ai_response(final_response)
                push!(history, ("User", user_input))
                push!(history, ("Kamila", final_response))
            catch
                println(Crayon(foreground=:red)("Failed to get final response."))
            end
        end

        # Explicit system requests (fallback) - keep route_tool for direct commands
        # This runs AFTER the agentic loop for direct user commands like "list tasks"
        direct_tool = is_small_talk(user_input) ? nothing : route_tool(user_input)
        if direct_tool !== nothing && isempty(final_response)
            tool_name, tool_args = direct_tool
            println(Crayon(foreground=:blue)("\uD83D\uDD27  Using tool: "), Crayon(bold=true)(tool_name))

            try
                success, result, error_msg = AgentTools.execute_tool_validated(tool_name, tool_args)
                output_text = string(result)

                if !success
                    println(Crayon(foreground=:red)("   \u21B3 Tool returned an error: $output_text"))
                else
                    println(Crayon(foreground=:dark_gray)("   \u21B3 Tool executed successfully"))
                end

                format_tool_output(tool_name, output_text)
                push!(history, ("User", user_input))
                push!(history, ("Kamila", output_text))
            catch e
                err_str = sprint(showerror, e)
                println(Crayon(foreground=:red)("\u274C Error executing tool '$tool_name': $e"))
                println(Crayon(foreground=:dark_gray)("   Details: $err_str"))
            end
        end

        # Maintain history limit
        if length(history) > MAX_HISTORY
            popfirst!(history)
            popfirst!(history)
        end
    end
end

end # module