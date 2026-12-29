using Test
using JSON
using Dates

# Create a mock environment for comprehensive tests
module MockComprehensiveEnv
    using Dates

    # Mock Kamila constants
    module Kamila
        const ALLOWED_DIRS = String[]
    end

    # Mock FileAccess
    module FileAccess
        function safe_read_file(path::String)
            return read(path, String)
        end
        function safe_write_file(path::String, content::String)
            write(path, content)
            return true
        end
        function safe_list_directory(path::String)
            return readdir(path)
        end
    end

    # Mock KamilaMemory
    module KamilaMemory
        function load_memory()
            return Dict()
        end
        function save_memory(data)
            return true
        end
    end

    # Mock TaskManager
    module TaskManager
        function parse_date(date_str::String)
            try
                return Date(date_str)
            catch
                return nothing
            end
        end
    end

    # Mock WebRetrieval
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

    # Mock RAG
    module RAG
        function search_knowledge(query::String, k::Int=3) return "" end
        function needs_rag(query::String) return false end
    end

    module OllamaInterface
        function query_ollama(args...; kwargs...) end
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

    include("../src/ai/tools.jl")
    include("../src/ai/agent.jl")
end

using .MockComprehensiveEnv.Agent
using .MockComprehensiveEnv.AgentTools
using .MockComprehensiveEnv.RAG
using .MockComprehensiveEnv.WebRetrieval

@testset "Comprehensive Agent Tests" begin

    @testset "Extended Response Parsing" begin
        # Test nested JSON in markdown
        nested_json = """
        Some text before
        ```json
        {"tool": "read_file", "args": {"file_path": "nested.txt"}}
        ```
        More text after
        """
        is_tool, name, args = Agent.parse_response(nested_json)
        @test is_tool == true
        @test name == "read_file"
        @test args["file_path"] == "nested.txt"

        # Test with escaped quotes in JSON
        escaped_json = "{\"tool\": \"write_file\", \"args\": {\"file_path\": \"test.txt\", \"content\": \"He said \\\"hello\\\"\"}}"
        is_tool, name, args = Agent.parse_response(escaped_json)
        @test is_tool == true
        @test name == "write_file"
        @test args["content"] == "He said \"hello\""

        # Test with newlines in JSON string values
        multiline_json = "{\"tool\": \"write_file\", \"args\": {\"file_path\": \"test.txt\", \"content\": \"line1\\nline2\\nline3\"}}"
        is_tool, name, args = Agent.parse_response(multiline_json)
        @test is_tool == true
        @test args["content"] == "line1\nline2\nline3"

        # Test with boolean values in args
        bool_json = "{\"tool\": \"run_shell_command\", \"args\": {\"command\": \"ls\", \"sudo\": true}}"
        is_tool, name, args = Agent.parse_response("{\"tool\": \"run_shell_command\", \"args\": {\"command\": \"ls\", \"sudo\": true}}")
        @test is_tool == true
        @test args["sudo"] == true

        # Test with numeric values in args
        numeric_json = "{\"tool\": \"add_task\", \"args\": {\"title\": \"Task\", \"priority\": 3, \"estimated_time\": 45}}"
        is_tool, name, args = Agent.parse_response(numeric_json)
        @test is_tool == true
        @test args["priority"] == 3
        @test args["estimated_time"] == 45

        # Test with array values in args
        array_json = "{\"tool\": \"run_shell_command\", \"args\": {\"command\": \"ls\", \"flags\": [\"-la\", \"-h\"]}}"
        is_tool, name, args = Agent.parse_response(array_json)
        @test is_tool == true
        @test args["flags"] == ["-la", "-h"]
    end

    @testset "Edge Cases in Response Parsing" begin
        # Empty response
        @test Agent.parse_response("")[1] == false

        # Only whitespace
        @test Agent.parse_response("   \n\t  ")[1] == false

        # Invalid JSON
        @test Agent.parse_response("{not valid json}")[1] == false

        # JSON with trailing comma
        @test Agent.parse_response("{\"tool\": \"test\", \"args\": {},}")[1] == true

        # Multiple JSON objects - should pick first valid
        multi_json = "{\"tool\": \"first\"} {\"tool\": \"second\"}"
        is_tool, name, args = Agent.parse_response(multi_json)
        @test is_tool == true
        @test name == "first"

        # JSON with comments (invalid JSON but might appear)
        commented = "{\"tool\": \"test\", // comment\n  \"args\": {}}"
        @test Agent.parse_response(commented)[1] == true

        # JSON with single quotes (invalid but might appear)
        single_quote = "{'tool': 'test', 'args': {}}"
        @test Agent.parse_response(single_quote)[1] == true

        # Very long JSON
        long_json = "{\"tool\": \"test\", \"args\": {\"data\": \"" * "x"^10000 * "\"}}"
        is_tool, name, args = Agent.parse_response(long_json)
        @test is_tool == true
    end

    @testset "Extended Tool Routing" begin
        # Test various list commands
        @test Agent.route_tool("list files")[1] == "run_shell_command"
        @test Agent.route_tool("show files")[1] == "run_shell_command"
        @test Agent.route_tool("display files")[1] == "run_shell_command"
        @test Agent.route_tool("ls")[1] == "run_shell_command"
        @test Agent.route_tool("ls -la")[1] == "run_shell_command"
        @test Agent.route_tool("ls -alh")[1] == "run_shell_command"
        @test Agent.route_tool("ls -la ~/Documents")[1] == "run_shell_command"

        # Test file read variations
        @test Agent.route_tool("read file test.txt")[1] == "read_file"
        @test Agent.route_tool("open file test.txt")[1] == "read_file"
        @test Agent.route_tool("cat test.txt")[1] == "read_file"
        @test Agent.route_tool("show file test.txt")[1] == "read_file"
        @test Agent.route_tool("display test.txt")[1] == "read_file"

        # Test write file variations
        @test Agent.route_tool("write hello.txt with Hello World")[1] == "write_file"
        @test Agent.route_tool("create file test.txt with content")[1] == "write_file"
        @test Agent.route_tool("save Hello World to test.txt")[1] == "write_file"

        # Test command execution
        @test Agent.route_tool("run ls -la")[1] == "run_shell_command"
        @test Agent.route_tool("execute echo hello")[1] == "run_shell_command"
        @test Agent.route_tool("run command pwd")[1] == "run_shell_command"

        # Test task commands
        @test Agent.route_tool("add task: buy milk")[1] == "add_task"
        @test Agent.route_tool("add task: fix bug")[1] == "add_task"
        @test Agent.route_tool("create task: review code")[1] == "add_task"
        @test Agent.route_tool("list tasks")[1] == "list_tasks"
        @test Agent.route_tool("show my tasks")[1] == "list_tasks"
        @test Agent.route_tool("complete task 1")[1] == "complete_task"
        @test Agent.route_tool("finish task 2")[1] == "complete_task"
        @test Agent.route_tool("done task 3")[1] == "complete_task"
        @test Agent.route_tool("mark task 4 as done")[1] == "complete_task"

        # Test directory listing
        @test Agent.route_tool("list files in /tmp")[1] == "run_shell_command"
        @test Agent.route_tool("list files in ~/Documents")[1] == "run_shell_command"
        @test Agent.route_tool("show me files in /var/log")[1] == "run_shell_command"
        @test Agent.route_tool("list my desktop")[1] == "run_shell_command"
        @test Agent.route_tool("list my downloads")[1] == "run_shell_command"
        @test Agent.route_tool("show desktop")[1] == "run_shell_command"
        @test Agent.route_tool("show downloads")[1] == "run_shell_command"
    end

    @testset "Constraint Extraction Edge Cases" begin
        # Test exact word count
        constraints = Agent.extract_constraints("Write exactly 5 words.")
        @test any(c -> c.type == :length_exact && c.value == 5, constraints)

        # Test max word count
        constraints = Agent.extract_constraints("Write at most 10 words.")
        @test any(c -> c.type == :length_max && c.value == 10, constraints)

        # Test min word count
        constraints = Agent.extract_constraints("Write at least 20 words.")
        @test any(c -> c.type == :length_min && c.value == 20, constraints)

        # Test no commas
        constraints = Agent.extract_constraints("Write without commas.")
        @test any(c -> c.type == :no_commas, constraints)

        # Test no punctuation
        constraints = Agent.extract_constraints("Write without any punctuation marks.")
        @test any(c -> c.type == :no_punctuation, constraints)

        # Test uppercase
        constraints = Agent.extract_constraints("Reply in ALL UPPERCASE.")
        @test any(c -> c.type == :uppercase, constraints)

        # Test lowercase
        constraints = Agent.extract_constraints("Reply in lowercase only.")
        @test any(c -> c.type == :lowercase, constraints)

        # Test title case
        constraints = Agent.extract_constraints("Use Title Case for the response.")
        @test any(c -> c.type == :titlecase, constraints)

        # Test keyword inclusion
        constraints = Agent.extract_constraints("Include the word 'Kamila' in your response.")
        @test any(c -> c.type == :include_keyword && c.value == "Kamila", constraints)

        # Test multiple keywords
        constraints = Agent.extract_constraints("Include 'hello' and 'world' in your answer.")
        @test any(c -> c.type == :include_keyword && c.value == "hello", constraints)
        @test any(c -> c.type == :include_keyword && c.value == "world", constraints)

        # Test JSON format
        constraints = Agent.extract_constraints("Respond in JSON format.")
        @test any(c -> c.type == :format && c.value == :json, constraints)

        # Test start with
        constraints = Agent.extract_constraints("Start your response with 'Hello'.")
        @test any(c -> c.type == :starts_with && c.value == "Hello", constraints)

        # Test end with
        constraints = Agent.extract_constraints("End your response with 'Goodbye'.")
        @test any(c -> c.type == :ends_with && c.value == "Goodbye", constraints)

        # Test forbidden words
        constraints = Agent.extract_constraints("Don't use the words 'bad' or 'wrong'.")
        @test any(c -> c.type == :forbidden_words && c.value == "bad", constraints)
        @test any(c -> c.type == :forbidden_words && c.value == "wrong", constraints)
    end

    @testset "Constraint Verification" begin
        # No commas - pass
        @test Agent.verify_constraints("Hello world", [Agent.Constraint(:no_commas, true)])[1] == true
        # No commas - fail
        @test Agent.verify_constraints("Hello, world", [Agent.Constraint(:no_commas, true)])[1] == false

        # Uppercase - pass
        @test Agent.verify_constraints("HELLO WORLD", [Agent.Constraint(:uppercase, true)])[1] == true
        # Uppercase - fail
        @test Agent.verify_constraints("Hello World", [Agent.Constraint(:uppercase, true)])[1] == false

        # Lowercase - pass
        @test Agent.verify_constraints("hello world", [Agent.Constraint(:lowercase, true)])[1] == true
        # Lowercase - fail
        @test Agent.verify_constraints("Hello World", [Agent.Constraint(:lowercase, true)])[1] == false

        # Title case - pass
        @test Agent.verify_constraints("Hello World", [Agent.Constraint(:titlecase, true)])[1] == true
        # Title case - fail
        @test Agent.verify_constraints("HELLO WORLD", [Agent.Constraint(:titlecase, true)])[1] == false

        # Length exact - pass
        @test Agent.verify_constraints("One two three", [Agent.Constraint(:length_exact, 3)])[1] == true
        # Length exact - fail
        @test Agent.verify_constraints("One two", [Agent.Constraint(:length_exact, 3)])[1] == false

        # Length max - pass
        @test Agent.verify_constraints("One two three", [Agent.Constraint(:length_max, 5)])[1] == true
        # Length max - fail
        @test Agent.verify_constraints("One two three four five six", [Agent.Constraint(:length_max, 5)])[1] == false

        # Length min - pass
        @test Agent.verify_constraints("One two three four", [Agent.Constraint(:length_min, 3)])[1] == true
        # Length min - fail
        @test Agent.verify_constraints("One two", [Agent.Constraint(:length_min, 3)])[1] == false

        # Include keyword - pass
        @test Agent.verify_constraints("Hello Kamila world", [Agent.Constraint(:include_keyword, "Kamila")])[1] == true
        # Include keyword - fail
        @test Agent.verify_constraints("Hello world", [Agent.Constraint(:include_keyword, "Kamila")])[1] == false

        # JSON format - pass
        @test Agent.verify_constraints("{\"key\": \"value\"}", [Agent.Constraint(:format, :json)])[1] == true
        # JSON format - fail
        @test Agent.verify_constraints("not json", [Agent.Constraint(:format, :json)])[1] == false

        # Starts with - pass
        @test Agent.verify_constraints("Hello world", [Agent.Constraint(:starts_with, "Hello")])[1] == true
        # Starts with - fail
        @test Agent.verify_constraints("Hi world", [Agent.Constraint(:starts_with, "Hello")])[1] == false

        # Ends with - pass
        @test Agent.verify_constraints("Hello world", [Agent.Constraint(:ends_with, "world")])[1] == true
        # Ends with - fail
        @test Agent.verify_constraints("Hello there", [Agent.Constraint(:ends_with, "world")])[1] == false

        # Forbidden words - pass (word not present)
        @test Agent.verify_constraints("Hello world", [Agent.Constraint(:forbidden_words, "bad")])[1] == true
        # Forbidden words - fail (word present)
        @test Agent.verify_constraints("This is bad", [Agent.Constraint(:forbidden_words, "bad")])[1] == false
    end

    @testset "Constraint Retry Loop" begin
        # Test that constraint retry logic works
        constraints = [Agent.Constraint(:length_exact, 5)]
        response = "One two three four five"  # 5 words
        @test Agent.verify_constraints(response, constraints)[1] == true

        response = "One two three four"  # 4 words
        ok, detail = Agent.verify_constraints(response, constraints)
        @test ok == false
        @test occursin("word count", detail)
    end

    @testset "RAG Integration" begin
        # Test needs_rag with fact-seeking queries
        @test RAG.needs_rag("What is the capital of France?") == true
        @test RAG.needs_rag("Who is the president of the USA?") == true
        @test RAG.needs_rag("When was Python created?") == true
        @test RAG.needs_rag("Where is the Eiffel Tower?") == true
        @test RAG.needs_rag("How many planets in solar system?") == true
        @test RAG.needs_rag("Why is the sky blue?") == true
        @test RAG.needs_rag("Define photosynthesis") == true
        @test RAG.needs_rag("What is the capital of Australia?") == true

        # Should NOT trigger RAG for simple greetings
        @test RAG.needs_rag("hi") == false
        @test RAG.needs_rag("hello") == false
        @test RAG.needs_rag("hey") == false
        @test RAG.needs_rag("thanks") == false
        @test RAG.needs_rag("ok") == false
        @test RAG.needs_rag("lol") == false

        # Should NOT trigger RAG for commands
        @test RAG.needs_rag("read file test.txt") == false
        @test RAG.needs_rag("list files") == false
        @test RAG.needs_rag("add task") == false
    end

    @testset "Tool Argument Validation" begin
        # Valid read_file args
        @test AgentTools.validate_tool_args("read_file", Dict("file_path" => "test.txt"))[1] == true

        # Missing required field
        @test AgentTools.validate_tool_args("read_file", Dict())[1] == false

        # Valid write_file args
        @test AgentTools.validate_tool_args("write_file", Dict("file_path" => "test.txt", "content" => "hello"))[1] == true

        # Missing content
        @test AgentTools.validate_tool_args("write_file", Dict("file_path" => "test.txt"))[1] == false

        # Valid run_shell_command args
        @test AgentTools.validate_tool_args("run_shell_command", Dict("command" => "ls"))[1] == true

        # Empty command
        @test AgentTools.validate_tool_args("run_shell_command", Dict("command" => ""))[1] == false

        # Valid add_task args
        @test AgentTools.validate_tool_args("add_task", Dict("title" => "Test"))[1] == true

        # Missing title
        @test AgentTools.validate_tool_args("add_task", Dict())[1] == false

        # Valid complete_task args
        @test AgentTools.validate_tool_args("complete_task", Dict("task_id" => 1))[1] == true

        # Invalid task_id
        @test AgentTools.validate_tool_args("complete_task", Dict("task_id" => 0))[1] == false
        @test AgentTools.validate_tool_args("complete_task", Dict("task_id" => "abc"))[1] == false
    end

    @testset "Web Retrieval Integration" begin
        # Test web search config creation
        config = WebRetrieval.WebSearchConfig()
        @test config.search_engine == "duckduckgo"
        @test config.max_results == 5
        @test config.extract_model == "qwen2.5-coder:0.5b"
        @test config.timeout == 30
        @test config.user_agent == "test"

        # Custom config
        config2 = WebRetrieval.WebSearchConfig(search_engine="bing", max_results=10, extract_model="test-model", timeout=60, user_agent="test-agent")
        @test config2.search_engine == "bing"
        @test config2.max_results == 10
        @test config2.extract_model == "test-model"
        @test config2.timeout == 60
        @test config2.user_agent == "test-agent"
    end

    @testset "Agent Tool Calling" begin
        # Test that agent correctly calls tools
        # This is more of an integration test

        # Test that agent can parse multiple tool calls
        multi_tool_resp = """
        {
            "tool": "read_file",
            "args": {"file_path": "test.txt"}
        }
        {
            "tool": "write_file",
            "args": {"file_path": "output.txt", "content": "done"}
        }
        """
        calls = Agent.parse_all_tool_calls(multi_tool_resp)
        @test length(calls) == 2
        @test calls[1][1] == "read_file"
        @test calls[2][1] == "write_file"

        # Test parallel execution concept (tools are executed sequentially in current impl)
        calls = Agent.parse_all_tool_calls("""
        {"tool": "list_tasks", "args": {}}
        {"tool": "read_file", "args": {"file_path": "test.txt"}}
        """)
        @test length(calls) == 2
    end

    @testset "Error Handling" begin
        # Test error handling in tool execution
        result = AgentTools.execute_tool("nonexistent_tool", Dict())
        @test occursin("not found", result)

        # Test error handling in file operations
        result = AgentTools.execute_tool("read_file", Dict("file_path" => "/nonexistent/path.txt"))
        @test occursin("Error", result)

        # Test validation error handling
        result = AgentTools.execute_tool("read_file", Dict())
        @test occursin("Validation error", result)
    end

    @testset "Conversation History" begin
        # Test history management
        history = []
        push!(history, ("User", "Hello"))
        push!(history, ("Kamila", "Hi there!"))
        
        conversation = ""
        for (role, msg) in history
            conversation *= "$role: $msg\n"
        end
        conversation *= "User: How are you?\nKamila:"
        
        @test occursin("User: Hello", conversation)
        @test occursin("Kamila: Hi there!", conversation)
        @test occursin("User: How are you?", conversation)
    end

    @testset "Performance and Edge Cases" begin
        # Test with very long input
        long_query = "What is " * "very " ^ 1000 * "long?"
        @test RAG.needs_rag(long_query) == true  # Should still detect as question

        # Test with unicode
        unicode_query = "What is 🌟?"
        @test RAG.needs_rag(unicode_query) == true

        # Test with special characters
        special_query = "What is <script>alert('xss')</script>?"
        @test RAG.needs_rag(special_query) == true

        # Test very short query
        @test RAG.needs_rag("Why?") == true
        @test RAG.needs_rag("How?") == true
        @test RAG.needs_rag("What?") == true
    end

    @testset "Tool Output Formatting" begin
        # Test format_tool_output
        output = "Line 1\nLine 2\nLine 3"
        # Just verify it doesn't crash
        Agent.format_tool_output("read_file", output)
        Agent.format_tool_output("run_shell_command", "output")
        Agent.format_tool_output("write_file", "success")
        Agent.format_tool_output("add_task", "Task added")
        Agent.format_tool_output("list_tasks", "tasks")
        Agent.format_tool_output("complete_task", "done")
        @test true  # If we get here, no crash
    end

    @testset "Agent Memory and Context" begin
        # Test that history is properly maintained
        history = []
        push!(history, ("User", "Hello"))
        push!(history, ("Kamila", "Hi!"))
        
        conversation = ""
        for (role, msg) in history
            conversation *= "$role: $msg\n"
        end
        conversation *= "User: Hello again\nKamila:"
        
        @test occursin("User: Hello", conversation)
        @test occursin("Kamila: Hi!", conversation)
        @test occursin("User: Hello again", conversation)
    end

end