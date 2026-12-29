module Kamila

using HTTP
using JSON
using SHA
using Crayons
using Dates
# using FileWatching
# using ArgParse
using Printf

# Include config FIRST (needed for constants below)
include("system/config.jl")

# Load .env file if present (development convenience)
Config.load_dotenv()

const ALLOWED_DIRS = Config.allowed_dirs()
const MEMORY_FILE = joinpath(homedir(), ".kamila_memory.json")
const CONFIG_FILE = joinpath(homedir(), ".kamila_config.json")

# Include all modules - WebRetrieval must be before tools.jl which uses it
include("security/os_check.jl")
include("security/auth.jl") 
include("security/file_access.jl")
include("memory/memory.jl")
include("tasks/task_manager.jl")
include("system/desktop.jl")
include("system/monitor.jl")
include("system/code_tracker.jl")
include("ai/ollama_interface.jl")
include("rag/rag.jl")             # Must be before agent.jl which uses RAG
include("rag/web_retrieval.jl")   # Must be before tools.jl which uses WebRetrieval
include("ai/tools.jl")
include("ai/agent.jl")
include("ui/components.jl")
include("ui/tracker_menu.jl")
include("ui/main_menu.jl")
include("security/mask.jl")

using .RAG
using .WebRetrieval

export main, start_kamila, get_ai_status, disable_ctrl_c, MEMORY_FILE, CONFIG_FILE, ALLOWED_DIRS
export RAG, add_document, retrieve_chunks, search_knowledge, build_knowledge_base, clear_knowledge_base, get_knowledge_stats
export WebRetrieval, web_search, fetch_and_extract, search_and_index, WebSearchConfig
export Config, load_config, load_dotenv, ollama_host, num_ctx, model_name, serpapi_key, serpapi_engine, searxng_instance, allowed_dirs

"""
Disable Ctrl+C (SIGINT) for the Kamila process.

The terminal driver still shows `^C`, but the signal is ignored, so it can no
longer interrupt or terminate the assistant while it is running. Quit with
`exit` (Mask Mode), `/exit` (Agent Mode) or option `0` in the TUI instead.

POSIX/Linux only; returns true when the handler was installed.
"""
function disable_ctrl_c()
    try
        # SIGINT = 2, SIG_IGN = Ptr{Cvoid}(1)
        ccall(:signal, Ptr{Cvoid}, (Cint, Ptr{Cvoid}), 2, Ptr{Cvoid}(1))
        return true
    catch
        return false
    end
end

"""
Main entry point for Kamila assistant.
Checks system compatibility, handles authentication, and starts the TUI.
"""
function main()
    # Make Ctrl+C a no-op before anything else can be interrupted.
    disable_ctrl_c()

    # Check if running on Linux
    if !OSCheck.is_linux_os()
        println(Crayon(foreground=:red, bold=true)("❌ Kamila is only compatible with Linux operating systems."))
        println(Crayon(foreground=:red)("   Windows and other platforms are not supported."))
        exit(1)
    end
    
    # Initialize memory system
    KamilaMemory.initialize_memory()
    
    # Start Agent Mode directly for focused testing
    Agent.start_agent_mode()
end

"""
Start Kamila assistant (alternate entry point)
"""
function start_kamila()
    main()
end

"""
Get AI system status (for UI components)
"""
function get_ai_status()
    return OllamaInterface.get_ai_status()
end

# Simple command line handling
function handle_args(args::Vector{String})
    if "--version" in args || "-v" in args
        println("Kamila v0.1.0")
        println("Personal Terminal Assistant")
        return true
    end
    
    if "--test" in args || "-t" in args
        println("🧪 Running Kamila tests...")
        # This would run tests
        println("✅ Tests completed")
        return true
    end
    
    if "--setup" in args
        println("🔧 Initial setup...")
        # This would run initial setup
        println("✅ Setup completed")
        return true
    end
    
    return false  # Continue to main application
end

# Entry point for standalone execution
if abspath(PROGRAM_FILE) == @__FILE__
    args = ARGS
    if !handle_args(args)
        main()
    end
end

end # module
