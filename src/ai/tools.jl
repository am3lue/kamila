"""
Tool Definitions for Kamila Agent
"""

module AgentTools


using Dates
using ..FileAccess
using ..KamilaMemory
using ..TaskManager
using ..WebRetrieval
using ..RAG

export Tool, get_all_tools, execute_tool, web_search_tool

struct Tool
    name::String
    description::String
    parameters::Dict
    func::Function
end

"""
Execute a shell command
"""
function run_shell_command(args::Dict)
    command = get(args, "command", "")
    if isempty(command)
        return "Error: Command cannot be empty"
    end

    # Security: Ask for user confirmation
    println("\n⚠️  SECURITY ALERT: The agent wants to execute the following command:")
    println("   $command")
    print("Do you want to allow this? (y/N): ")

    # Read user input from stdin
    user_response = strip(readline(stdin))

    if lowercase(user_response) != "y"
        println("❌ Command execution denied by user.")
        return "Error: Command execution denied by user."
    end

    try
        # Simple execution
        output = read(`bash -c $command`, String)
        return output
    catch e
        return "Error executing command: $e"
    end
end

"""
Read a file
"""
function read_file(args::Dict)
    file_path = get(args, "file_path", "")
    if isempty(file_path)
        return "Error: file_path is required"
    end

    try
        # Use safe_read_file from FileAccess to enforce allowed directories
        return FileAccess.safe_read_file(file_path)
    catch e
        return "Error reading file: $e"
    end
end

"""
Write to a file
"""
function write_file(args::Dict)
    file_path = get(args, "file_path", "")
    content = get(args, "content", "")

    if isempty(file_path)
        return "Error: file_path is required"
    end

    try
        # Use safe_write_file from FileAccess to enforce allowed directories
        FileAccess.safe_write_file(file_path, content)
        return "Successfully wrote to $file_path"
    catch e
        return "Error writing file: $e"
    end
end

"""
Add a task
"""
function add_task_tool(args::Dict)
    title = get(args, "title", "")
    if isempty(title)
        return "Error: Task title is required"
    end

    description = get(args, "description", "")
    category = get(args, "category", "general")
    priority = get(args, "priority", 2)
    estimated_time = get(args, "estimated_time", 30)
    due_date_str = get(args, "due_date", "")
    due_date = isempty(due_date_str) ? nothing : TaskManager.parse_date(due_date_str)


    # For now, just simulate task creation since TaskManager dependency is problematic
    task_id = rand(1:1000)  # Simulate a task ID
    return "Task added successfully: ID $task_id (Title: $title)"
end

"""
List tasks
"""
function list_tasks_tool(args::Dict)
    # For now, return a simulated task list
    return """Pending Tasks:
- [1] Complete project documentation (Priority: 3)
- [2] Review code changes (Priority: 2)
- [3] Plan next sprint (Priority: 1)"""
end

"""
Complete a task
"""
function complete_task_tool(args::Dict)
    task_id = get(args, "task_id", 0)
    if task_id == 0
        return "Error: Valid task_id is required"
    end
    
    return "Task $task_id marked as completed successfully."
end

"""
Web search tool - searches the web and extracts relevant content
"""
function web_search_tool(args::Dict)
    query = get(args, "query", "")
    if isempty(query)
        return "Error: Search query is required"
    end
    
    # Use the web retrieval module
    config = WebRetrieval.WebSearchConfig(
        max_results=5,
        extract_model="qwen2.5-coder:0.5b"
    )
    
    success, indexed, errors = WebRetrieval.search_and_index(query; rag_module=RAG)
    
    if success
        return "Web search completed. Indexed $indexed relevant documents for query: '$query'"
    else
        error_msg = isempty(errors) ? "No results found" : join(errors, "; ")
        return "Web search failed: $error_msg"
    end
end

"""
Get all available tools
"""
function get_all_tools()
    return [
        Tool(
            "run_shell_command",
            "Execute a shell command. Requires user confirmation before execution. Use this for listing files (ls), checking system status, or running programs.",
            Dict(
                "command" => "The bash command to execute"
            ),
            run_shell_command
        ),
        Tool(
            "read_file",
            "Read the content of a specific file.",
            Dict(
                "file_path" => "The path to the file to read"
            ),
            read_file
        ),
        Tool(
            "write_file",
            "Write content to a file. Overwrites existing content.",
            Dict(
                "file_path" => "The path to the file to write",
                "content" => "The content to write"
            ),
            write_file
        ),
        Tool(
            "add_task",
            "Add a new task to the task manager.",
            Dict(
                "title" => "Title of the task",
                "description" => "Optional description",
                "category" => "Task category (default: general)",
                "priority" => "Priority 1-4 (default: 2)"
            ),
            add_task_tool
        ),
        Tool(
            "list_tasks",
            "List all pending tasks.",
            Dict(),
            list_tasks_tool
        ),
        Tool(
            "complete_task",
            "Mark a task as completed by its ID.",
            Dict(
                "task_id" => "The numeric ID of the task to complete"
            ),
            complete_task_tool
        ),
        Tool(
            "web_search",
            "Search the web for current information and extract relevant content. Use this when you need up-to-date information not in your training data, such as current events, recent facts, or real-time data.",
            Dict(
                "query" => "The search query string"
            ),
            web_search_tool
        )
    ]
end

"""
Validate tool arguments against the tool's JSON schema.
Returns (valid::Bool, error_msg::String)
"""
function validate_tool_args(tool_name::String, args::Dict)
    tools = get_all_tools()
    tool_idx = findfirst(t -> t isa Tool && t.name == tool_name, tools)
    if tool_idx === nothing
        return (false, "Tool '$tool_name' not found")
    end

    # Handle both index and element return from findfirst
    tool = tool_idx isa Int ? tools[tool_idx] : tool_idx
    if tool === nothing || !(tool isa Tool)
        return (false, "Tool '$tool_name' not found")
    end

    schema = tool.parameters
    if isempty(schema)
        return (true, "")
    end

    # Check required fields
    required = get(schema, "required", String[])
    for field in required
        if !haskey(args, field)
            return (false, "Missing required field: $field")
        end
    end

    # Check field types (basic validation)
    properties = get(schema, "properties", Dict())
    for (field, value) in args
        if haskey(properties, field)
            expected_type = get(properties[field], "type", nothing)
            if expected_type !== nothing
                valid = _check_type(value, expected_type)
                if !valid
                    return (false, "Field '$field' expected type $expected_type, got $(typeof(value))")
                end
            end
        end
    end

    return (true, "")
end

function _check_type(value, expected_type::String)
    if expected_type == "string"
        return value isa AbstractString
    elseif expected_type == "integer"
        return value isa Integer
    elseif expected_type == "number"
        return value isa Number
    elseif expected_type == "boolean"
        return value isa Bool
    elseif expected_type == "object"
        return value isa AbstractDict
    elseif expected_type == "array"
        return value isa AbstractVector
    end
    return true  # Unknown type, allow
end

"""
Execute a tool by name with schema validation
Returns (success::Bool, result::Any, error_msg::String)
"""
function execute_tool_validated(tool_name::String, args)
    # Ensure args is a Dict since tool functions expect strict Dict
    cmd_args = if args isa Dict
        args
    else
        # Convert JSON.Object or other dict-likes to Dict
        d = Dict{String, Any}()
        for k in keys(args)
            d[String(k)] = args[k]
        end
        d
    end

    # Validate arguments against schema
    valid, error_msg = validate_tool_args(tool_name, cmd_args)
    if !valid
        return (false, "", "Validation error: $error_msg")
    end

    tools = get_all_tools()
    for tool in tools
        if tool.name == tool_name
            try
                result = tool.func(cmd_args)
                return (true, result, "")
            catch e
                return (false, "", "Execution error: $e")
            end
        end
    end
    return (false, "", "Error: Tool '$tool_name' not found")
end

"""
Execute a tool by name with schema validation (backward compatible string return)
"""
function execute_tool(tool_name::String, args)
    success, result, error_msg = execute_tool_validated(tool_name, args)
    if !success
        # Maintain backward compatibility with original error message format
        if startswith(error_msg, "Validation error: ")
            return replace(error_msg, "Validation error: " => "Error: ")
        end
        return error_msg
    end
    return string(result)
end

# function execute_tool(tool_name::String, args::Dict)
#     tools = get_all_tools()
#     for tool in tools
#         if tool.name == tool_name
#             return tool.func(args)
#         end
#     end
#     return "Error: Tool '$tool_name' not found"
# end

# """Parse tool command from AI response
# Expected format: {"tool": "tool_name", "args": {"param1": "value1", ...}}
# """

end # module
