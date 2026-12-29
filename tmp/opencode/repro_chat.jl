using HTTP, JSON
host = "http://localhost:11434"
model = "kamila:latest"
payload = Dict(
    "model" => model,
    "messages" => [Dict("role" => "user", "content" => "Hello, how are you?")],
    "stream" => false,
    "think" => true,
    "options" => Dict("temperature" => 0.7, "num_predict" => -1, "num_ctx" => 32768),
)
try
    r = HTTP.post("$host/api/chat",
        headers=["Content-Type" => "application/json"],
        body=JSON.json(payload),
        readtimeout=60,
        connect_timeout=10)
    println("status=", r.status)
    println(first(String(r.body), 300))
catch err
    println("EXCEPTION TYPE: ", typeof(err))
    println(sprint(showerror, err))
    for (exc, bt) in Base.catch_stack()
        showerror(stdout, exc, bt); println()
    end
end
