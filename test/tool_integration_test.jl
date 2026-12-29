using Test
using JSON

# Create mock modules at the top level
module MockWebRetrieval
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

module MockRAG
    function search_knowledge(query::String, k::Int=3) return "" end
    function needs_rag(query::String) return false end
end

module MockOllamaInterface
    function query_ollama(args...; kwargs...) end
end

module MockTerm
    struct Panel
        Panel(args...; kwargs...) = new()
    end
end

module MockCrayons
    struct Crayon
        Crayon(;kwargs...) = new()
    end
    (c::Crayon)(txt) = txt
end

module MockFileAccess
    function safe_read_file(path::String) return "File content of $path" end
    function safe_write_file(path::String, content::String) return true end
end

module MockKamilaMemory
    function load_memory() return Dict() end
    function save_memory(d) return true end
end

module MockTaskManager
    function parse_date(d::String) return d end
end

# Create a mock Kamila module to hold the mocks
module MockKamila
    using .MockFileAccess
    using .MockKamilaMemory
    using .MockTaskManager
    using .MockWebRetrieval
    using .MockRAG
    using .MockOllamaInterface
    using .MockTerm
    using .MockCrayons
    using .MockKamilaMemory
    using .MockTaskManager
    
    # Include the actual modules with mocks in place
    include("../src/ai/tools.jl")
    include("../src/ai/agent.jl")
end

# Export for testing
const AgentTools = MockKamila.AgentTools
const Agent = MockKamila.Agent

@testset "Tool Integration Flow" begin

@testset "Tool Integration Flow" begin
    A = Agent
    AT = AgentTools
    
    @testset "End-to-End: AI Response -> Parse -> Execute" begin
        ai_response = """
        I will help you read that file.
        ```json
        {
            "tool": "read_file",
            "args": {
                "file_path": "example.txt"
            }
        }
        """
        """

        is_tool, tool_name, tool_args = A.parse_response(ai_response)
        
        @test is_tool == true
        @test tool_name == "read_file"
        @test tool_args["file_path"] == "example.txt"

        if is_tool
            output = AT.execute_tool(tool_name, tool_args)
            @test output == "File content of example.txt"
        end
    end

    @testset "Integration: Task Addition Flow" begin
        ai_response = "{\"tool\": \"add_task\", \"args\": {\"title\": \"Integration Test\", \"priority\": 1}}"
        
        is_tool, tool_name, tool_args = A.parse_response(ai_response)
        @test is_tool == true
        
        if is_tool
            output = AT.execute_tool(tool_name, tool_args)
            @test contains(output, "Task added successfully")
            @test contains(output, "Integration Test")
        end
    end

    @testset "Integration: Non-tool Response" begin
        ai_response = "I am a helpful assistant, no tools needed here."
        
        is_tool, tool_name, tool_args = A.parse_response(ai_response)
        @test is_tool == false
        @test tool_name == ""
    end

    @testset "UI Formatting Regression" begin
        tool_name = "test_tool"
        try
            part1 = Crayons.Crayon()("Using tool: ")
            part2 = Crayons.Crayon()(tool_name)
            
            @test typeof(part1) <: AbstractString
            @test typeof(part2) <: AbstractString
        catch e
            @test false "UI formatting should not throw: $e"
        end
    end
end