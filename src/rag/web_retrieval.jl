"""
Web Retrieval Module for Kamila RAG
Provides online search and content extraction using a small model
"""

module WebRetrieval

using HTTP
using JSON
using URIParser
using Base64
using HTTP.URIs

export web_search, fetch_and_extract, search_and_index, WebSearchConfig

"""
Configuration for web search
"""
struct WebSearchConfig
    search_engine::String        # "searxng", "duckduckgo", "serpapi", "brave"
    searxng_instance::String     # SearxNG instance URL (e.g., "http://localhost:8888")
    serpapi_key::String          # SerpAPI key (get from serpapi.com)
    serpapi_engine::String       # SerpAPI engine: "google", "bing", "duckduckgo", "yahoo", etc.
    max_results::Int
    extract_model::String        # Ollama model for extraction (e.g., "qwen2.5-coder:0.5b")
    timeout::Int                 # HTTP timeout in seconds
    user_agent::String
end

WebSearchConfig(; 
    search_engine="serpapi",     # Default to SerpAPI (reliable, no CAPTCHA)
    searxng_instance="http://localhost:8888",  # Local SearxNG instance
    serpapi_key="",              # Set your SerpAPI key here or via SERPAPI_KEY env var
    serpapi_engine="google",     # SerpAPI engine: google, bing, duckduckgo, yahoo, etc.
    max_results=5,
    extract_model="qwen2.5-coder:0.5b",
    timeout=30,
    user_agent="Mozilla/5.0 (compatible; KamilaBot/1.0)"
) = WebSearchConfig(search_engine, searxng_instance, serpapi_key, serpapi_engine, max_results, extract_model, timeout, user_agent)

"""
Search the web and return URLs
"""
function web_search(query::String, config::WebSearchConfig=WebSearchConfig())
    query_encoded = HTTP.URIs.escapeuri(query)
    
    # Allow API key from environment variable
    if isempty(config.serpapi_key)
        config = WebSearchConfig(
            config.search_engine,
            config.searxng_instance,
            get(ENV, "SERPAPI_KEY", ""),
            config.serpapi_engine,
            config.max_results,
            config.extract_model,
            config.timeout,
            config.user_agent
        )
    end
    
    if config.search_engine == "serpapi"
        return serpapi_search(query_encoded, config)
    elseif config.search_engine == "searxng"
        return searxng_search(query_encoded, config)
    elseif config.search_engine == "duckduckgo"
        return duckduckgo_search(query_encoded, config)
    elseif config.search_engine == "bing"
        return bing_search(query_encoded, config)
    else
        error("Unsupported search engine: $(config.search_engine)")
    end
end

"""
DuckDuckGo HTML scraping search
"""
function duckduckgo_search(query_encoded::String, config::WebSearchConfig)
    url = "https://html.duckduckgo.com/html/?q=$(query_encoded)"
    
    response = HTTP.get(url, 
        ["User-Agent" => config.user_agent],
        readtimeout=config.timeout,
        redirect=true,
        status_exception=false
    )
    
    if response.status != 200
        @warn "DuckDuckGo returned status $(response.status)"
        return String[]
    end
    
    html = String(response.body)
    
    # Check for CAPTCHA/challenge page
    if occursin("anomaly-modal", html) || occursin("Unfortunately, bots use DuckDuckGo", html)
        @warn "DuckDuckGo CAPTCHA challenge detected - web search unavailable"
        return String[]
    end
    
    urls = extract_ddg_urls(html)
    
    return urls[1:min(config.max_results, length(urls))]
end

"""
SearxNG JSON API search (no CAPTCHA, free, privacy-respecting)
"""
function searxng_search(query_encoded::String, config::WebSearchConfig)
    # SearxNG JSON API endpoint
    base_url = endswith(config.searxng_instance, "/") ? config.searxng_instance : config.searxng_instance * "/"
    url = "$(base_url)search?q=$(query_encoded)&format=json&categories=general&language=en&safesearch=1"
    
    response = nothing
    try
        response = HTTP.get(url,
            ["User-Agent" => config.user_agent, "Accept" => "application/json"],
            readtimeout=config.timeout,
            redirect=true,
            status_exception=false
        )
    catch e
        @warn "SearxNG connection failed: $e"
        return duckduckgo_search(query_encoded, config)
    end
    
    if response === nothing || response.status != 200
        @warn "SearxNG returned status $(response !== nothing ? response.status : "connection failed") from $(config.searxng_instance)"
        return duckduckgo_search(query_encoded, config)
    end
    
    try
        data = JSON.parse(String(response.body))
        results = get(data, "results", [])
        
        urls = String[]
        for result in results
            url = get(result, "url", "")
            if startswith(url, "http") && !occursin("youtube.com", url)
                push!(urls, url)
            end
        end
        
        return urls[1:min(config.max_results, length(urls))]
    catch e
        @warn "Failed to parse SearxNG response: $e"
        return duckduckgo_search(query_encoded, config)
    end
end

"""
SerpAPI search (reliable, structured JSON, supports Google/Bing/DuckDuckGo/etc.)
Requires API key from https://serpapi.com (free tier: 100 searches/month)
"""
function serpapi_search(query_encoded::String, config::WebSearchConfig)
    if isempty(config.serpapi_key)
        @warn "SerpAPI key not set - set SERPAPI_KEY env var or config.serpapi_key"
        # Fallback to SearxNG or DuckDuckGo
        return searxng_search(query_encoded, config)
    end
    
    # SerpAPI endpoint
    url = "https://serpapi.com/search?q=$(query_encoded)&api_key=$(config.serpapi_key)&engine=$(config.serpapi_engine)&num=$(config.max_results)"
    
    response = HTTP.get(url,
        ["User-Agent" => config.user_agent, "Accept" => "application/json"],
        readtimeout=config.timeout,
        redirect=true,
        status_exception=false
    )
    
    if response.status != 200
        @warn "SerpAPI returned status $(response.status)"
        # Fallback to SearxNG
        return searxng_search(query_encoded, config)
    end
    
    try
        data = JSON.parse(String(response.body))
        
        # Handle different engine response formats
        results = if haskey(data, "organic_results")
            data["organic_results"]  # Google, Bing, Yahoo
        elseif haskey(data, "results")
            data["results"]  # DuckDuckGo
        else
            []
        end
        
        urls = String[]
        for result in results
            url = get(result, "link", "")  # Google/Bing/Yahoo
            if isempty(url)
                url = get(result, "url", "")  # DuckDuckGo
            end
            if startswith(url, "http") && !occursin("youtube.com", url)
                push!(urls, url)
            end
        end
        
        return urls[1:min(config.max_results, length(urls))]
    catch e
        @warn "Failed to parse SerpAPI response: $e"
        # Fallback to SearxNG
        return searxng_search(query_encoded, config)
    end
end

"""
Extract URLs from DuckDuckGo HTML results
"""
function extract_ddg_urls(html::String)
    urls = String[]
    
    # Pattern for result links in DDG HTML
    for m in eachmatch(r"class=\"result__snippet\".*?href=\"([^\"]+)\"", html)
        url = m.captures[1]
        if startswith(url, "http") && !occursin("duckduckgo.com", url)
            push!(urls, url)
        end
    end
    
    # Alternative pattern
    if isempty(urls)
        for m in eachmatch(r"<a[^>]+class=\"result__url\"[^>]*href=\"([^\"]+)\"", html)
            url = m.captures[1]
            if startswith(url, "http")
                push!(urls, url)
            end
        end
    end
    
    # Generic link extraction as fallback
    if isempty(urls)
        for m in eachmatch(r"href=\"(https?://[^\"]+)\"", html)
            url = m.captures[1]
            if !occursin("duckduckgo.com", url) && !occursin("youtube.com", url)
                push!(urls, url)
            end
        end
    end
    
    unique(urls)
end

"""
Bing search (requires API key, placeholder for now)
"""
function bing_search(query_encoded::String, config::WebSearchConfig)
    # Would need BING_API_KEY environment variable
    @warn "Bing search not implemented, falling back to DuckDuckGo"
    return duckduckgo_search(query_encoded, config)
end

"""
Fetch and extract content from a URL
"""
function fetch_and_extract(url::String, config::WebSearchConfig=WebSearchConfig())
    try
        response = HTTP.get(url,
            ["User-Agent" => config.user_agent],
            readtimeout=config.timeout,
            redirect=true,
            status_exception=false
        )
        
        if response.status != 200
            return ("", "HTTP $(response.status)")
        end
        
        html = String(response.body)
        content = extract_text_content(html)
        
        if isempty(strip(content))
            return ("", "No content extracted")
        end
        
        return (content, "")
    catch e
        return ("", "Fetch error: $e")
    end
end

"""
Extract readable text from HTML
"""
function extract_text_content(html::String)
    # Remove scripts, styles, noscript
    cleaned = replace(html, r"<script[^>]*>.*?</script>"is => "")
    cleaned = replace(cleaned, r"<style[^>]*>.*?</style>"is => "")
    cleaned = replace(cleaned, r"<noscript[^>]*>.*?</noscript>"is => "")
    
    # Remove HTML tags
    cleaned = replace(cleaned, r"<[^>]+>" => " ")
    
    # Decode HTML entities
    cleaned = replace(cleaned, "&nbsp;" => " ")
    cleaned = replace(cleaned, "&amp;" => "&")
    cleaned = replace(cleaned, "&lt;" => "<")
    cleaned = replace(cleaned, "&gt;" => ">")
    cleaned = replace(cleaned, "&quot;" => "\"")
    cleaned = replace(cleaned, "&#39;" => "'")
    
    # Normalize whitespace
    cleaned = replace(cleaned, r"\s+" => " ")
    
    return strip(cleaned)
end

"""
Search, fetch, extract, and add to RAG knowledge base
"""
function search_and_index(query::String, config::WebSearchConfig=WebSearchConfig(); rag_module=nothing)
    # Search
    urls = web_search(query, config)
    if isempty(urls)
        return (false, 0, String["No search results found"])
    end
    
    indexed = 0
    errors = String[]
    
    for url in urls
        content, err = fetch_and_extract(url, config)
        
        if !isempty(err)
            push!(errors, "$url: $err")
            continue
        end
        
        # Use small model to extract/summarize relevant content
        if config.extract_model !== ""
            summary = extract_with_model(content, query, config)
            if !isempty(summary)
                content = summary
            end
        end
        
        # Add to RAG if provided
        if rag_module !== nothing
            doc_id = "web_$(hash(url))"
            try
                rag_module.add_document(doc_id, content, Dict(
                    "source" => url,
                    "query" => query,
                    "type" => "web",
                    "fetched_at" => string(now())
                ))
                indexed += 1
            catch e
                push!(errors, "$url: RAG index error: $e")
            end
        end
    end
    
    return (indexed > 0, indexed, errors)
end

"""
Use small model to extract/summarize content relevant to query
"""
function extract_with_model(content::String, query::String, config::WebSearchConfig)
    prompt = """
Extract only the information relevant to answering this question: "$query"

From the following content, extract key facts, dates, names, numbers, and specific details that answer the question. 
Be concise and factual. If the content doesn't contain relevant information, respond with "NO_RELEVANT_INFO".

Content:
$(content[1:min(8000, end)])

Relevant extraction:
"""
    
    try
        payload = Dict(
            "model" => config.extract_model,
            "prompt" => prompt,
            "stream" => false,
            "options" => Dict(
                "temperature" => 0.1,
                "num_predict" => 500,
                "num_ctx" => 4096
            )
        )
        
        response = HTTP.post("http://localhost:11434/api/generate",
            ["Content-Type" => "application/json"],
            body=JSON.json(payload),
            readtimeout=60
        )
        
        if response.status == 200
            result = JSON.parse(String(response.body))
            extracted = get(result, "response", "")
            if !occursin("NO_RELEVANT_INFO", extracted)
                return strip(extracted)
            end
        end
    catch e
        @warn "Model extraction failed: $e"
    end
    
    return ""
end

end # module