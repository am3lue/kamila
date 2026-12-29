#!/usr/bin/env julia

const HARNESS_DIR = @__DIR__

using Pkg
if abspath(Base.active_project()) != abspath(joinpath(HARNESS_DIR, "Project.toml"))
    Pkg.activate(HARNESS_DIR)
end

include(joinpath(HARNESS_DIR, "src", "Harness.jl"))
using .Harness

try
    options = Harness.parse_args(ARGS)
    exit(Harness.run_harness(options))
catch err
    println(stderr, "ERROR: ", sprint(showerror, err))
    exit(1)
end
