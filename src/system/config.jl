"""
Configuration System for Kamila
Loads settings from environment variables with optional .env file support.
"""

module Config

"""
Load configuration from environment variables.
Returns a Dict with all settings.
"""
function load_config()
    config = Dict{String, String}()
    
    # AI / Ollama
    config["ollama_host"] = get(ENV, "OLLAMA_HOST", "http://localhost:11434")
    config["num_ctx"] = get(ENV, "KAMILA_NUM_CTX", "8192")
    config["model"] = get(ENV, "KAMILA_MODEL", "kamila:latest")
    
    # Web Search
    config["serpapi_key"] = get(ENV, "SERPAPI_KEY", "")
    config["serpapi_engine"] = get(ENV, "SERPAPI_ENGINE", "google")
    config["searxng_instance"] = get(ENV, "SEARXNG_INSTANCE", "http://localhost:8888")
    
    # System
    allowed_dirs_str = get(ENV, "KAMILA_ALLOWED_DIRS", "")
    if isempty(allowed_dirs_str)
        home = homedir()
        config["allowed_dirs"] = join([
            joinpath(home, "Desktop"),
            joinpath(home, "Pictures"),
            joinpath(home, "Documents"),
            joinpath(home, "Downloads"),
            joinpath(home, "Trash"),
            joinpath(home, "Codes")
        ], ",")
    else
        config["allowed_dirs"] = allowed_dirs_str
    end
    
    return config
end

"""
Load .env file if it exists (for development convenience).
Call this once at startup before load_config().
"""
function load_dotenv(path::String=".env")
    if isfile(path)
        for line in eachline(path)
            line = strip(line)
            isempty(line) && continue
            startswith(line, "#") && continue
            
            parts = split(line, "=", limit=2)
            length(parts) == 2 || continue
            
            key = strip(parts[1])
            val = strip(parts[2])
            # Remove surrounding quotes if present
            val = replace(val, r"^[\"']|[\"']$" => "")
            
            # Only set if not already in ENV (env vars take precedence)
            if !haskey(ENV, key)
                ENV[key] = val
            end
        end
    end
end

"""
Get config value with type conversion.
"""
function get_config(key::String, default::T) where T
    config = load_config()
    val = get(config, key, "")
    if isempty(val)
        return default
    end
    try
        if T == Int
            return parse(Int, val)
        elseif T == Bool
            return lowercase(val) in ("true", "1", "yes", "on")
        elseif T == Vector{String}
            return split(val, ",", keepempty=false) .|> strip
        else
            return val
        end
    catch
        return default
    end
end

# Convenience getters
ollama_host() = get_config("ollama_host", "http://localhost:11434")
num_ctx() = get_config("num_ctx", 32768)
model_name() = get_config("model", "kamila:latest")
serpapi_key() = get_config("serpapi_key", "")
serpapi_engine() = get_config("serpapi_engine", "google")
searxng_instance() = get_config("searxng_instance", "http://localhost:8888")
function allowed_dirs()
    config = load_config()
    val = get(config, "allowed_dirs", "")
    if isempty(val)
        home = homedir()
        return [joinpath(home, d) for d in ["Desktop", "Pictures", "Documents", "Downloads", "Trash", "Codes"]]
    else
        return split(val, ",", keepempty=false) .|> strip
    end
end

end # module