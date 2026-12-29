using Test
using JSON

# Create a mock environment for Agent
module MockAgentEnv
    module OllamaInterface
        function query_ollama(args...; kwargs...) end
    end
    module AgentTools
        function get_all_tools() return [] end
    end
    module Term
        struct Panel
            content
            Panel(content; kwargs...) = new(content)
        end
    end
    module Crayons
        struct Crayon
            Crayon(;kwargs...) = new()
        end
        (c::Crayon)(txt) = txt
    end
    module RAG
        function search_knowledge(query::String, k::Int=3) return "" end
        function needs_rag(query::String) return false end
    end
    module WebRetrieval
        struct WebSearchConfig
            search_engine::String
            max_results::Int
            extract_model::String
            timeout::Int
            user_agent::String
        end
        WebSearchConfig(; search_engine="duckduckgo", max_results=5, extract_model="qwen2.5-coder:0.5b", timeout=30, user_agent="test") = WebSearchConfig(search_engine, max_results, extract_model, timeout, user_agent)
        
        function search_and_index(query; rag_module=nothing)
            return (true, 1, String[])
        end
    end

    include("../src/ai/agent.jl")
end

using .MockAgentEnv.Agent

@testset "Robust Agent Logic Tests" begin
    @testset "Response Parsing - Standard" begin
        # Standard block
        json_resp = "```json\n{\"tool\": \"list_files\", \"args\": {\"path\": \".\"}}\n```"
        is_tool, name, args = Agent.parse_response(json_resp)
        @test is_tool == true
        @test name == "list_files"
        @test args["path"] == "."
    end

    @testset "Response Parsing - AI Mistakes" begin
        # Trailing comma (often breaks strict JSON parsers)
        json_comma = "{\"tool\": \"read_file\", \"args\": {\"file\": \"test.txt\"},}"
        is_tool, name, args = Agent.parse_response(json_comma)
        @test is_tool == true
        @test name == "read_file"

        # No 'json' tag in markdown
        json_no_tag = "```\n{\"tool\": \"write_file\", \"args\": {\"content\": \"hi\"}}\n```"
        is_tool, name, args = Agent.parse_response(json_no_tag)
        @test is_tool == true
        @test name == "write_file"
    end

    @testset "Response Parsing - Variation in Keys" begin
        # Using 'name' instead of 'tool'
        json_name = "{\"name\": \"shell_cmd\", \"arguments\": {\"cmd\": \"ls\"}}"
        is_tool, name, args = Agent.parse_response(json_name)
        @test is_tool == true
        @test name == "shell_cmd"
        @test args["cmd"] == "ls"

        # Using 'function' and 'parameters'
        json_func = "{\"function\": \"add_task\", \"parameters\": {\"title\": \"task1\"}}"
        is_tool, name, args = Agent.parse_response(json_func)
        @test is_tool == true
        @test name == "add_task"
        @test args["title"] == "task1"
    end

    @testset "Response Parsing - Flat Structure" begin
        # AI might put everything at top level
        json_flat = "{\"tool\": \"complete_task\", \"task_id\": 123}"
        is_tool, name, args = Agent.parse_response(json_flat)
        @test is_tool == true
        @test name == "complete_task"
        @test args["task_id"] == 123
    end

    @testset "Response Parsing - Multiple Blocks" begin
        # Should pick the first valid tool call
        resp = """
        I will first list files and then read one.
        ```json
        {"tool": "ls", "args": {}}
        ```
        Then I will read:
        ```json
        {"tool": "cat", "args": {"file": "a.txt"}}
        ```
        """
        is_tool, name, args = Agent.parse_response(resp)
        @test is_tool == true
        @test name == "ls"
    end

    @testset "Response Parsing - Garbage Text" begin
        # Text around JSON
        resp = "Here is the tool: {\"tool\": \"echo\", \"args\": {\"msg\": \"hello\"}} hope it helps!"
        is_tool, name, args = Agent.parse_response(resp)
        @test is_tool == true
        @test name == "echo"
        @test args["msg"] == "hello"
    end
end

@testset "Agent Safety Guards" begin
    @testset "Tool-result echoes and invalid args" begin
        # A tool result echo must not be treated as a new call
        @test Agent.parse_response("{\"tool\":\"read_file\",\"args\":\"ls\",\"output\":\"Oops!\"}")[1] == false
        # args must be an object, not a bare string
        @test Agent.parse_response("{\"tool\":\"read_file\",\"args\":\"ls\"}")[1] == false
    end

    @testset "Allowed tool list" begin
        allowed = Set(["read_file"])
        @test Agent.parse_response("{\"tool\":\"nope\",\"args\":{}}"; allowed_tools=allowed)[1] == false
        @test Agent.parse_response("{\"tool\":\"read_file\",\"args\":{\"file_path\":\"x\"}}"; allowed_tools=allowed)[1] == true
    end

    @testset "Small talk detection" begin
        @test Agent.is_small_talk("hi")
        @test Agent.is_small_talk("hey Kamila!")
        @test Agent.is_small_talk("how are you?")
        @test !Agent.is_small_talk("read Project.toml")
    end

    @testset "Final text sanitisation" begin
        @test Agent.extract_final_text("{\"tool\":\"read_file\",\"args\":\"ls\",\"output\":\"Oops!\"}") == "Oops!"
        @test Agent.extract_final_text("Hello there!") == "Hello there!"
        # The model sometimes wraps a normal reply in JSON
        @test Agent.extract_final_text("{\"response\": \"Hi there!\"}") == "Hi there!"
        @test Agent.extract_final_text("{\"message\": \"Hello\"}") == "Hello"
        @test Agent.extract_final_text("```json\n{\"response\": \"Fenced reply\"}\n```") == "Fenced reply"
    end

    @testset "Deterministic tool routing" begin
        # Chat must never be routed to a tool
        @test Agent.route_tool("hi") === nothing
        @test Agent.route_tool("hey Kamila!") === nothing
        @test Agent.route_tool("what is a closure?") === nothing
        @test Agent.route_tool("tell me a joke") === nothing

        # Clear file requests are routed
        @test Agent.route_tool("read Project.toml") == ("read_file", Dict("file_path" => "Project.toml"))
        @test Agent.route_tool("open src/Kamila.jl") == ("read_file", Dict("file_path" => "src/Kamila.jl"))

        # Listing and commands
        name, args = Agent.route_tool("list files in /tmp")
        @test name == "run_shell_command"
        @test occursin("/tmp", args["command"])
        @test Agent.route_tool("ls -la") == ("run_shell_command", Dict("command" => "ls -la"))

        # Tasks
        @test Agent.route_tool("add a task to buy milk") == ("add_task", Dict("title" => "buy milk"))
        @test Agent.route_tool("complete task 3") == ("complete_task", Dict("task_id" => 3))
        @test Agent.route_tool("list_tasks") == ("list_tasks", Dict())
        @test Agent.route_tool("complete_task 3") == ("complete_task", Dict("task_id" => 3))
        @test Agent.route_tool("read_file Project.toml") == ("read_file", Dict("file_path" => "Project.toml"))

        # "pending projects on the Desktop" looks at the Desktop directory
        name, args = Agent.route_tool("what are my pending projects on ~/Desktop")
        @test name == "run_shell_command"
        @test occursin("Desktop", args["command"])
    end
end
