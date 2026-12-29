using Kamila

ok = Kamila.disable_ctrl_c()
println("installed: ", ok)
flush(stdout)

for i in 1:8
    println("alive $i")
    flush(stdout)
    sleep(1)
end
println("finished normally")
