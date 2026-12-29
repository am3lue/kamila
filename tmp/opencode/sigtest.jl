# Ignore SIGINT (Ctrl+C) for this process.
# SIGINT = 2, SIG_IGN = Ptr{Cvoid}(1) on Linux.
ccall(:signal, Ptr{Cvoid}, (Cint, Ptr{Cvoid}), 2, Ptr{Cvoid}(1))

for i in 1:8
    println("alive $i")
    flush(stdout)
    sleep(1)
end
println("finished normally")
