"""
Ollama AI Interface Module for Kamila
Handles communication with Ollama and provides natural conversational responses
"""

module OllamaInterface

using HTTP
using JSON

export query_ollama, query_ollama_full, split_thinking, test_ollama_connection, get_model_info, explain_file_with_ai,
       generate_productivity_suggestions, generate_ai_daily_report,
       suggest_file_organization, get_ai_status, setup_kamila_model

const OLLAMA_HOST = get(ENV, "OLLAMA_HOST", "http://localhost:11434")
const MODEL_NAME = "kamila:latest"

# Context window used for every request. Raise/lower with KAMILA_NUM_CTX.
# This is sent as the per-request num_ctx, so it overrides the Modelfile.
#
# Do not go below ~6144: config/Modelfile's SYSTEM block is roughly 3k tokens,
# and Ollama drops tokens from the *front* of the window when it runs out. Too
# small a value silently eats the persona instead of erroring, so the old 32768
# default (which allocated ~1.9 GB of KV cache on a 7B) and a naive 4096 are
# both wrong for different reasons. 8192 costs ~230 MB of KV on a 1.5B/3B and
# ~1.9 GB on a 7B.
const DEFAULT_NUM_CTX = 8192

# A Ref, not a plain const: a const computed from ENV at module top level is
# frozen into the precompile cache, so KAMILA_NUM_CTX would appear to work on a
# fresh compile and then be silently ignored. __init__ re-reads it on every load.
const NUM_CTX = Ref(DEFAULT_NUM_CTX)

num_ctx() = NUM_CTX[]

function _env_int(name::String, default::Int)
    try
        return parse(Int, get(ENV, name, string(default)))
    catch
        return default
    end
end

function __init__()
    NUM_CTX[] = _env_int("KAMILA_NUM_CTX", DEFAULT_NUM_CTX)
end

"""
Test connection to Ollama server
"""
function test_ollama_connection()
    try
        response = HTTP.get("$OLLAMA_HOST/api/tags")
        return response.status == 200
    catch
        return false
    end
end

"""
Get available models from Ollama
"""
function get_model_info()
    try
        if !test_ollama_connection()
            return Dict("error" => "Ollama server not available")
        end

        response = HTTP.get("$OLLAMA_HOST/api/tags")
        data = JSON.parse(String(response.body))

        return data
    catch e
        return Dict("error" => "Failed to get model info: $e")
    end
end

"""
Split a response into its visible answer and any reasoning ("thinking") text.
Handles both Ollama's separate `thinking` field and inline `<think>...</think>` tags.
"""
function split_thinking(text::AbstractString, thinking::AbstractString="")
    # strip() returns a SubString, so convert back to String for the callers.
    think_text = String(strip(thinking))
    answer = String(strip(text))

    for m in eachmatch(r"<think(?:ing)?>(.*?)</think(?:ing)?>"s, answer)
        if isempty(think_text)
            think_text = String(strip(m.captures[1]))
        end
    end
    answer = String(strip(replace(answer, r"<think(?:ing)?>.*?</think(?:ing)?>"s => "")))

    # Unclosed thinking block, e.g. the model ran out of context mid-thought
    if isempty(think_text) && occursin(r"^<think(?:ing)?>", answer)
        think_text = String(strip(replace(answer, r"^<think(?:ing)?>" => "")))
        answer = ""
    end

    return (answer=answer, thinking=think_text)
end

"""
Query Ollama and return the answer together with the model's reasoning.

Returns a Dict with:
  "response"    - the visible answer
  "thinking"    - reasoning text, if the model produced any
  "done_reason" - why generation stopped
"""
function query_ollama_full(prompt::String; system_prompt::String="", temperature::Float64=0.7, max_tokens::Int=-1, format::Union{Nothing,String}=nothing)
    try
        if !test_ollama_connection()
            return Dict(
                "response" => "❌ I'm having trouble connecting right now. Make sure the AI service is running and try again!",
                "thinking" => "",
                "done_reason" => "error"
            )
        end

        # Use /api/chat, not /api/generate. The model's Ollama template is a
        # chat template that renders `.Messages`; /api/generate only supplies
        # `.Prompt`, so a generate call silently dropped the user's message and
        # the model answered from the system prompt alone.
        # Do not send a second "system" message. The model already carries its
        # SYSTEM prompt from the Modelfile; adding another system turn makes
        # the small model ignore the actual user text. Extra instructions are
        # therefore folded into the user message.
        user_content = isempty(strip(system_prompt)) ? prompt :
            system_prompt * "\n\n" * prompt
        messages = [Dict("role" => "user", "content" => user_content)]

        # "think" asks Ollama to expose the reasoning trace separately for
        # reasoning-capable models. Set to false for faster responses without thinking tokens.
        payload = Dict(
            "model" => MODEL_NAME,
            "messages" => messages,
            "stream" => false,
            "think" => false,
            "options" => Dict(
                "temperature" => temperature,
                "num_predict" => max_tokens,
                "num_ctx" => num_ctx()
            )
        )

        # Add JSON format constraint if requested
        if format !== nothing
            payload["format"] = format
        end

        # Make the API call
        headers = ["Content-Type" => "application/json"]
        response = HTTP.post("$OLLAMA_HOST/api/chat",
                           headers=headers,
                           body=JSON.json(payload))

        if response.status == 200
            result = JSON.parse(String(response.body))
            message = get(result, "message", Dict())
            parts = split_thinking(get(message, "content", ""), get(message, "thinking", ""))
            ai_response = parts.answer
            ai_thinking = parts.thinking
            done_reason = get(result, "done_reason", "")

            # Surface context exhaustion instead of silently returning a cut answer
            if done_reason == "length"
                limit_msg = max_tokens > 0 ?
                    "⚠️ [Response stopped: $(max_tokens)-token output limit reached]" :
                    "⚠️ [Response stopped: the $(num_ctx())-token context window is full]"
                ai_response *= (isempty(ai_response) ? "" : "\n\n") * limit_msg
            end

            if isempty(ai_response) && isempty(ai_thinking)
                ai_response = "I seem to be having trouble processing that. Could you try rephrasing your question?"
            end

            return Dict(
                "response" => ai_response,
                "thinking" => ai_thinking,
                "done_reason" => done_reason
            )
        else
            return Dict(
                "response" => "I'm having a technical hiccup right now. Let me try again in a moment!",
                "thinking" => "",
                "done_reason" => "error"
            )
        end
    catch e
        error_msg = string(e)
        msg = if occursin("connection", error_msg) || occursin("timeout", error_msg) || occursin("network", error_msg)
            "🤔 I'm having trouble connecting. Check if the AI service is running."
        else
            "I'm experiencing some difficulties. Please try again in a moment."
        end
        return Dict("response" => msg, "thinking" => "", "done_reason" => "error")
    end
end

"""
Query Ollama with a prompt - returns just the conversational response.
Use `query_ollama_full` if you also need the thinking trace.
"""
function query_ollama(prompt::String; kwargs...)
    return query_ollama_full(prompt; kwargs...)["response"]
end

"""
Ask AI to explain file content
"""
function explain_file_with_ai(file_path::String, file_content::String)
    try
        system_prompt = "You are Kamila, a helpful file analysis assistant. Explain this file content in simple terms, focusing on its purpose and key information."

        prompt = """
        Please analyze and explain this file:

        File: $(basename(file_path))
        Path: $file_path

        Content:
        ```
        $file_content
        ```

        Provide a clear, concise explanation of what this file contains and its purpose.
        """

        result = query_ollama(prompt, system_prompt=system_prompt, temperature=0.3, max_tokens=-1)
        return result
    catch e
        return "❌ Error analyzing file: $e"
    end
end

"""
Generate productivity suggestions using AI
"""
function generate_productivity_suggestions(tasks::Vector, stats::Dict)
    try
        system_prompt = "You are Kamila, a productivity assistant. Based on the user's tasks and statistics, provide helpful suggestions to improve their productivity."

        # Format tasks for AI consumption
        task_summary = "Current Tasks:\n"
        for task in tasks
            task_summary *= "- $(task.title) (Priority: $(task.priority), Category: $(task.category))\n"
        end

        prompt = """
        Based on this productivity data, suggest improvements:

        $task_summary

        Current Statistics:
        - Total tasks: $(get(stats, "total_tasks", 0))
        - Completion rate: $(get(stats, "completion_rate", 0))%
        - Pending tasks: $(get(stats, "pending_tasks", 0))

        Provide 3-5 actionable suggestions to help improve productivity and task completion.
        Keep suggestions brief and practical.
        """

        result = query_ollama(prompt, system_prompt=system_prompt, temperature=0.6, max_tokens=-1)
        return result
    catch e
        return "❌ Error generating suggestions: $e"
    end
end

"""
Generate daily report with AI insights
"""
function generate_ai_daily_report(tasks::Vector, memory_stats::Dict, system_info::Dict)
    try
        system_prompt = "You are Kamila, a helpful daily assistant. Provide encouraging and insightful commentary on the user's day and progress."

        prompt = """
        Generate a daily report with insights:

        Task Summary:
        - Tasks completed: $(length(filter(t -> t.completed, tasks)))
        - Tasks pending: $(length(filter(t -> !t.completed, tasks)))
        - Productivity percentage: $(get(memory_stats, "productivity_percentage", 0))%

        Memory Stats:
        - Achievements: $(length(get(memory_stats, "achievements", [])))
        - Goals active: $(get(memory_stats, "active_goals", 0))

        System Info:
        - Memory usage: $(round(get(system_info, "free_memory_gb", 0) / get(system_info, "total_memory_gb", 1) * 100, digits=1))% free

        Provide an encouraging daily summary with 2-3 key insights and suggestions.
        """

        result = query_ollama(prompt, system_prompt=system_prompt, temperature=0.8, max_tokens=-1)
        return result
    catch e
        return "❌ Error generating daily report: $e"
    end
end

"""
Get AI assistance for file organization suggestions
"""
function suggest_file_organization(directory::String, files::Vector{String})
    try
        system_prompt = "You are Kamila, a file organization assistant. Suggest how to organize files logically."

        # Categorize files by extension
        file_categories = Dict{String, Vector{String}}()
        for file in files
            ext = lowercase(splitext(file)[2])
            if !haskey(file_categories, ext)
                file_categories[ext] = String[]
            end
            push!(file_categories[ext], file)
        end

        prompt = """
        Analyze this directory contents and suggest organization:

        Directory: $directory

        Files by type:
        """

        for (ext, files_list) in file_categories
            prompt *= "- $ext files: $(join(files_list, ", "))\n"
        end

        prompt *= "\nSuggest a logical folder organization for these files. Keep suggestions practical and simple."

        result = query_ollama(prompt, system_prompt=system_prompt, temperature=0.5, max_tokens=-1)
        return result
    catch e
        return "❌ Error generating organization suggestions: $e"
    end
end

"""
Check if the Kamila model is available
"""
function is_kamila_model_available()
    try
        models = get_model_info()
        if haskey(models, "models")
            for model in models["models"]
                if get(model, "name", "") == MODEL_NAME
                    return true
                end
            end
        end
        return false
    catch
        return false
    end
end

"""
Create or update the Kamila model using Modelfile
"""
function setup_kamila_model()
    try
        if !test_ollama_connection()
            return Dict("success" => false, "error" => "Ollama server not available")
        end

        # Check if Modelfile exists
        modelfile_path = joinpath(pwd(), "config/Modelfile")
        if !isfile(modelfile_path)
            return Dict("success" => false, "error" => "Modelfile not found")
        end

        # Create the model
        cmd = `ollama create $MODEL_NAME -f $modelfile_path`
        result = read(cmd, String)

        return Dict("success" => true, "message" => "Kamila model created/updated successfully")
    catch e
        return Dict("success" => false, "error" => "Failed to setup model: $e")
    end
end

"""
Generate AI status report
"""
function get_ai_status()
    connection_ok = test_ollama_connection()
    model_available = is_kamila_model_available()

    status = Dict(
        "ollama_running" => connection_ok,
        "kamila_model_available" => model_available,
        "host" => OLLAMA_HOST,
        "model_name" => MODEL_NAME
    )

    if connection_ok
        model_info = get_model_info()
        if haskey(model_info, "models")
            status["available_models"] = [get(m, "name", "") for m in model_info["models"]]
        end
    end

    return status
end

end # module
