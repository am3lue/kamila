"""
RAG (Retrieval-Augmented Generation) Module for Kamila
Provides document indexing and retrieval for knowledge augmentation
"""

module RAG

using JSON
using Dates

export add_document, retrieve_chunks, search_knowledge, build_knowledge_base, clear_knowledge_base

"""
Simple BM25-based retrieval (no external dependencies)
"""
const KNOWLEDGE_DIR = joinpath(homedir(), ".kamila_knowledge")
const DOCUMENTS_FILE = joinpath(KNOWLEDGE_DIR, "documents.json")
const INVERTED_INDEX_FILE = joinpath(KNOWLEDGE_DIR, "inverted_index.json")

"""
Initialize knowledge base directory
"""
function initialize_knowledge_base()
    if !isdir(KNOWLEDGE_DIR)
        mkdir(KNOWLEDGE_DIR)
    end
    
    if !isfile(DOCUMENTS_FILE)
        write(DOCUMENTS_FILE, JSON.json(Dict()))
    end
    
    if !isfile(INVERTED_INDEX_FILE)
        write(INVERTED_INDEX_FILE, JSON.json(Dict()))
    end
end

"""
Tokenize text into terms (simple whitespace + punctuation splitting)
"""
function tokenize(text::String)
    # Lowercase, split on non-alphanumeric, filter empty
    tokens = split(lowercase(text), r"[^\w]+")
    filter!(!isempty, tokens)
    return String.(tokens)  # Convert SubString to String
end

"""
Compute term frequency for a document
"""
function compute_tf(tokens::Vector{String})
    tf = Dict{String, Float64}()
    for token in tokens
        tf[token] = get(tf, token, 0.0) + 1.0
    end
    # Normalize by document length
    doc_len = length(tokens)
    for k in keys(tf)
        tf[k] /= doc_len
    end
    return tf
end

"""
Build or update inverted index for BM25
"""
function build_inverted_index(documents::Dict)
    initialize_knowledge_base()
    
    index = Dict{String, Dict{String, Float64}}()  # term -> doc_id -> tf
    doc_lengths = Dict{String, Int}()
    total_docs = length(documents)
    
    for (doc_id, doc) in documents
        content = get(doc, "content", "")
        tokens = tokenize(content)
        doc_lengths[doc_id] = length(tokens)
        tf = compute_tf(tokens)
        
        for (term, freq) in tf
            if !haskey(index, term)
                index[term] = Dict{String, Float64}()
            end
            index[term][doc_id] = freq
        end
    end
    
    # Compute IDF for each term
    idf = Dict{String, Float64}()
    for (term, doc_freqs) in index
        df = length(doc_freqs)
        idf[term] = log((total_docs - df + 0.5) / (df + 0.5) + 1.0)
    end
    
    # Save index
    index_data = Dict(
        "index" => index,
        "idf" => idf,
        "doc_lengths" => doc_lengths,
        "avg_doc_length" => isempty(doc_lengths) ? 0 : sum(values(doc_lengths)) / length(doc_lengths),
        "total_docs" => total_docs
    )
    
    write(INVERTED_INDEX_FILE, JSON.json(index_data))
    return index_data
end

"""
Load inverted index
"""
function load_inverted_index()
    if !isfile(INVERTED_INDEX_FILE)
        return nothing
    end
    try
        raw = JSON.parsefile(INVERTED_INDEX_FILE)
        return json_to_dict(raw)
    catch
        return nothing
    end
end

"""
Recursively convert JSON.Value and nested Dicts to native Julia types, ensuring numeric values are Float64
"""
function json_to_dict(obj)
    if obj isa JSON.Object
        d = Dict{String, Any}()
        for (k, v) in pairs(obj)
            d[String(k)] = json_to_dict(v)
        end
        return d
    elseif obj isa Dict
        # Recursively convert nested Dicts, ensuring proper typing for nested Dicts
        d = Dict{String, Any}()
        for (k, v) in pairs(obj)
            converted_v = json_to_dict(v)
            # If the value is a Dict with numeric values, ensure proper typing
            d[String(k)] = converted_v
        end
        return d
    elseif obj isa JSON.Array
        return [json_to_dict(x) for x in obj]
    elseif obj isa Vector
        return [json_to_dict(x) for x in obj]
    elseif obj isa Real
        return Float64(obj)
    elseif obj isa AbstractString
        return String(obj)
    elseif obj isa Bool
        return obj
    elseif obj isa Nothing
        return nothing
    else
        return obj
    end
end

"""
BM25 scoring function
"""
function bm25_score(query_tokens::Vector{String}, doc_id::String, index_data::Dict{String, Any})
    k1 = 1.5
    b = 0.75
    
    # Extract without type assertions, handle Any types explicitly
    index = index_data["index"]
    idf = index_data["idf"]
    doc_lengths = index_data["doc_lengths"]
    avg_dl = Float64(index_data["avg_doc_length"])
    total_docs = Int(index_data["total_docs"])
    
    score = 0.0
    dl = get(doc_lengths, doc_id, 0)
    
    for token in query_tokens
        if haskey(index, token)
            term_idf = Float64(get(idf, token, 0.0))
            term_index = index[token]
            # Explicitly extract tf as Float64, handling Any type
            tf_val = get(term_index, doc_id, 0.0)
            tf = tf_val isa Float64 ? tf_val : Float64(tf_val)
            
            # BM25 formula
            numerator = tf * (k1 + 1)
            denominator = tf + k1 * (1 - b + b * dl / avg_dl)
            score += Float64(get(idf, token, 0.0)) * numerator / denominator
        end
    end
    return score
end

"""
Add a document to the knowledge base
"""
function add_document(doc_id::String, content::String, metadata::Dict=Dict())
    initialize_knowledge_base()
    
    documents = Dict()
    if isfile(DOCUMENTS_FILE)
        try
            raw = JSON.parsefile(DOCUMENTS_FILE)
            documents = raw isa Dict ? raw : Dict(pairs(raw))
        catch
            documents = Dict()
        end
    end
    
    documents[doc_id] = Dict(
        "content" => content,
        "metadata" => metadata,
        "added_at" => string(now())
    )
    
    write(DOCUMENTS_FILE, JSON.json(documents))
    
    # Rebuild index
    build_inverted_index(documents)
    
    return true
end

"""
Retrieve top-k relevant chunks for a query
"""
function retrieve_chunks(query::String, k::Int=3)
    initialize_knowledge_base()
    
    index_data = load_inverted_index()
    if index_data === nothing
        # Build index if not exists
        documents = Dict()
        if isfile(DOCUMENTS_FILE)
            try
                raw = JSON.parsefile(DOCUMENTS_FILE)
                documents = raw isa Dict ? raw : Dict(pairs(raw))
            catch
                documents = Dict()
            end
        end
        if isempty(documents)
            return []
        end
        index_data = build_inverted_index(documents)
    end
    
    documents = Dict()
    if isfile(DOCUMENTS_FILE)
        try
            raw = JSON.parsefile(DOCUMENTS_FILE)
            documents = raw isa Dict ? raw : Dict(pairs(raw))
        catch
            documents = Dict()
        end
    end
    
    if isempty(documents)
        return []
    end
    
    query_tokens = tokenize(query)
    if isempty(query_tokens)
        return []
    end
    
    # Score all documents
    index_data = load_inverted_index()
    if index_data === nothing
        return []
    end
    
    scores = Dict{String, Float64}()
    for doc_id in keys(documents)
        scores[doc_id] = bm25_score(tokenize(query), doc_id, index_data)
    end
    
    # Sort by score
    sorted_docs = sort(collect(scores), by=x -> x[2], rev=true)
    
    # Return top-k (filter by minimum score threshold to avoid noise)
    MIN_SCORE = 0.1
    results = []
    for (doc_id, score) in sorted_docs[1:min(k, length(sorted_docs))]
        if score > MIN_SCORE && haskey(documents, doc_id)
            push!(results, Dict(
                "doc_id" => doc_id,
                "score" => score,
                "content" => documents[doc_id]["content"],
                "metadata" => get(documents[doc_id], "metadata", Dict())
            ))
        end
    end
    
    return results
end

"""
Search knowledge base and return formatted context string
"""
function search_knowledge(query::AbstractString, k::Int=3)
    chunks = retrieve_chunks(String(query), k)
    if isempty(chunks)
        return ""
    end
    
    context_parts = String[]
    for (i, chunk) in enumerate(chunks)
        push!(context_parts, "[$(i)] $(chunk["content"])")
    end
    return join(context_parts, "\n\n")
end

"""
Build knowledge base from a directory of text files
"""
function build_knowledge_base(directory::String; extensions=[".txt", ".md", ".jl", ".py", ".rs", ".cpp", ".h"])
    initialize_knowledge_base()
    
    documents = Dict()
    doc_counter = 0
    
    for (root, dirs, files) in walkdir(directory)
        for file in files
            ext = splitext(file)[2]
            if ext in extensions
                filepath = joinpath(root, file)
                try
                    content = read(filepath, String)
                    doc_id = "doc_$(doc_counter)"
                    doc_counter += 1
                    
                    add_document(doc_id, content, Dict(
                        "source" => filepath,
                        "type" => ext
                    ))
                catch e
                    println("Error reading $filepath: $e")
                end
            end
        end
    end
    
    return true
end

"""
Clear knowledge base
"""
function clear_knowledge_base()
    initialize_knowledge_base()
    write(DOCUMENTS_FILE, JSON.json(Dict()))
    write(INVERTED_INDEX_FILE, JSON.json(Dict()))
    return true
end

"""
Get knowledge base stats
"""
function get_knowledge_stats()
    initialize_knowledge_base()
    
    documents = Dict()
    if isfile(DOCUMENTS_FILE)
        try
            raw = JSON.parsefile(DOCUMENTS_FILE)
            documents = raw isa Dict ? raw : Dict(pairs(raw))
        catch
            documents = Dict()
        end
    end
    
    total_chars = sum(length(get(doc, "content", "")) for doc in values(documents))
    
    return Dict(
        "total_documents" => length(documents),
        "total_characters" => total_chars,
        "knowledge_dir" => KNOWLEDGE_DIR
    )
end

# Initialize on module load
__init__() = initialize_knowledge_base()

end # module
