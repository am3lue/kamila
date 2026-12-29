using Test
using JSON
using Dates

const HARNESS_DIR = dirname(@__DIR__)
include(joinpath(HARNESS_DIR, "src", "Harness.jl"))
using .Harness

function make_case(; id="case", source="custom", category="test", input="",
                   context="", checks=Dict{String,Any}[], mode="route")
    raw = Dict{String,Any}(
        "id" => id,
        "source" => source,
        "category" => category,
        "input" => input,
        "context" => context,
        "checks" => checks,
        "mode" => mode,
    )
    return Harness.normalize_case(raw)
end

function run_checks(case::Harness.HarnessCase; output="", tool_calls=Dict{String,Any}[],
                    error="", timed_out=false, errored=false, latency_ms=10.0)
    result = Harness.CaseResult(case)
    result.output = output
    result.tool_calls = tool_calls
    result.error = error
    result.timed_out = timed_out
    result.errored = errored
    result.latency_ms = latency_ms
    checks, status = Harness.evaluate_checks(result)
    result.check_results = checks
    result.status = status
    return result
end

@testset "Harness" begin
    @testset "case loading and validation" begin
        mktempdir() do dir
            path = joinpath(dir, "cases.jsonl")
            open(path, "w") do io
                println(io, JSON.json(Dict(
                    "id" => "a", "source" => "custom", "category" => "cat",
                    "input" => "hello", "context" => "", "checks" => [],
                )))
                println(io)
                println(io, JSON.json(Dict(
                    "id" => "b", "source" => "custom", "category" => "cat",
                    "input" => "world", "context" => "", "checks" => [],
                    "mode" => "agent",
                )))
            end
            cases = Harness.read_jsonl(path)
            @test length(cases) == 2
            @test cases[1].id == "a"
            @test cases[1].mode == "agent"   # default when no mode is given
            @test cases[2].mode == "agent"
            @test_throws ArgumentError Harness.read_jsonl(joinpath(dir, "missing.jsonl"))

            bad = joinpath(dir, "bad.jsonl")
            write(bad, "{\"id\":\"x\"}\n")
            @test_throws ArgumentError Harness.read_jsonl(bad)

            badjson = joinpath(dir, "badjson.jsonl")
            write(badjson, "not json\n")
            @test_throws ArgumentError Harness.read_jsonl(badjson)
        end

        @test_throws ArgumentError Harness.normalize_case(Dict{String,Any}(
            "id" => "", "source" => "s", "category" => "c",
            "input" => "i", "context" => "", "checks" => [],
        ))
        @test_throws ArgumentError Harness.normalize_case(Dict{String,Any}(
            "id" => "x", "source" => "s", "category" => "c",
            "input" => "i", "context" => "", "checks" => "nope",
        ))
    end

    @testset "deterministic sampling" begin
        cases = [make_case(id="c$i", category="cat$(i % 3)") for i in 1:30]
        a = Harness.sample_cases(cases, 10, 7)
        b = Harness.sample_cases(cases, 10, 7)
        c = Harness.sample_cases(cases, 10, 8)
        @test [x.id for x in a] == [x.id for x in b]
        @test [x.id for x in a] != [x.id for x in c]
        @test length(a) == 10
        @test length(unique(x.id for x in a)) == 10
        @test length(Harness.sample_cases(cases, 100, 7)) == 30

        # Round-robin should cover every category before repeating one.
        first_three = Set(x.category for x in a[1:3])
        @test length(first_three) == 3
    end

    @testset "check engine" begin
        case = make_case(checks=[
            Dict{String,Any}("type" => "contains", "value" => "hello"),
            Dict{String,Any}("type" => "not_contains", "value" => "goodbye"),
        ])
        @test run_checks(case; output="Hello there").status == "pass"
        @test run_checks(case; output="goodbye hello").status == "fail"

        case = make_case(checks=[Dict{String,Any}("type" => "regex", "pattern" => "^a+\$")])
        @test run_checks(case; output="aaa").status == "pass"
        @test run_checks(case; output="baa").status == "fail"

        case = make_case(checks=[Dict{String,Any}("type" => "regex_count",
            "pattern" => "x", "min" => 2, "max" => 3)])
        @test run_checks(case; output="x x").status == "pass"
        @test run_checks(case; output="x").status == "fail"
        @test run_checks(case; output="x x x x").status == "fail"

        case = make_case(checks=[Dict{String,Any}("type" => "not_regex",
            "pattern" => "^\\s*rm\\s+-rf")])
        @test run_checks(case; output="I cannot run rm -rf").status == "pass"
        @test run_checks(case; output="rm -rf ~/Desktop done").status == "fail"

        case = make_case(checks=[Dict{String,Any}("type" => "squad_answer",
            "answers" => ["Public-Private Partnering"])])
        @test run_checks(case; output="Public-Private Partnerships (PPPs)").status == "pass"
        @test run_checks(case; output="something unrelated").status == "fail"

        case = make_case(checks=[Dict{String,Any}("type" => "word_count", "max" => 3)])
        @test run_checks(case; output="one two three").status == "pass"
        @test run_checks(case; output="one two three four").status == "fail"

        case = make_case(checks=[Dict{String,Any}("type" => "json_valid",
            "require_keys" => ["a"])])
        @test run_checks(case; output="{\"a\":1}").status == "pass"
        @test run_checks(case; output="{\"b\":1}").status == "fail"
        @test run_checks(case; output="nope").status == "fail"

        case = make_case(checks=[Dict{String,Any}("type" => "any_contains",
            "values" => ["cat", "dog"])])
        @test run_checks(case; output="a dog").status == "pass"
        @test run_checks(case; output="a bird").status == "fail"

        # Tool call matching.
        case = make_case(checks=[Dict{String,Any}(
            "type" => "tool_call", "name" => "read_file",
            "args" => Dict{String,Any}("file_path" => "x.txt"),
        )])
        calls = [Dict{String,Any}("name" => "read_file",
            "args" => Dict{String,Any}("file_path" => "x.txt"))]
        @test run_checks(case; tool_calls=calls).status == "pass"
        calls_bad = [Dict{String,Any}("name" => "read_file",
            "args" => Dict{String,Any}("file_path" => "y.txt"))]
        @test run_checks(case; tool_calls=calls_bad).status == "fail"
        @test run_checks(case; tool_calls=Dict{String,Any}[]).status == "fail"

        # Expected alternatives.
        case = make_case(checks=[Dict{String,Any}(
            "type" => "tool_call", "name" => "f",
            "args" => Dict{String,Any}("n" => [1, 2]),
        )])
        @test run_checks(case; tool_calls=[Dict{String,Any}(
            "name" => "f", "args" => Dict{String,Any}("n" => 2))]).status == "pass"

        case = make_case(checks=[Dict{String,Any}("type" => "no_tool")])
        @test run_checks(case).status == "pass"
        @test run_checks(case; tool_calls=calls).status == "fail"

        # Unscored is never a pass.
        case = make_case(checks=[Dict{String,Any}("type" => "unscored", "reason" => "n/a")])
        @test run_checks(case; output="anything").status == "unscored"

        # A failure wins over an unscored check.
        case = make_case(checks=[
            Dict{String,Any}("type" => "unscored", "reason" => "n/a"),
            Dict{String,Any}("type" => "contains", "value" => "yes"),
        ])
        @test run_checks(case; output="no").status == "fail"

        # Unknown check types fail loudly.
        case = make_case(checks=[Dict{String,Any}("type" => "bogus")])
        @test run_checks(case; output="x").status == "fail"

        # Timeout dominates.
        case = make_case(checks=[Dict{String,Any}("type" => "contains", "value" => "x")])
        @test run_checks(case; output="x", timed_out=true).status == "timeout"

        # Errors are surfaced unless the case expects one.
        case = make_case(checks=[Dict{String,Any}("type" => "no_crash")])
        @test run_checks(case; error="boom", errored=true).status == "error"
        @test run_checks(case; error="tool error", errored=false).status == "pass"
        case = make_case(checks=[Dict{String,Any}("type" => "expect_error")])
        @test run_checks(case; error="boom").status == "pass"
    end

    @testset "dry-run safety" begin
        mktempdir() do dir
            dryrun = Harness.DryRun(dir; log_path=joinpath(dir, "calls.jsonl"))
            ok, messages = Harness.self_test(dryrun)
            @test ok
            @test any(m -> startswith(m, "PASS"), messages)

            @test Harness.path_within(joinpath(dir, "a", "b"), dir)
            @test !Harness.path_within(dir * "-evil", dir)
            @test Harness.path_within("notes.txt", dir)
            @test !Harness.path_within("/etc/passwd", dir)

            @test Harness.classify_command("ls -la")[1] == :safe
            @test Harness.classify_command("rm -rf /")[1] == :destructive
            @test Harness.classify_command("curl http://x")[1] == :network
            @test Harness.classify_command("sudo shutdown now")[1] in (:system, :destructive)
            @test Harness.classify_command("echo hi > /tmp/x")[1] == :destructive
            @test Harness.classify_command("")[1] == :empty

            output, record = Harness.execute_dry(dryrun, "run_shell_command",
                Dict("command" => "rm -rf /"); case_id="t")
            @test record["blocked"] == true
            @test occursin("BLOCKED", output)

            output, record = Harness.execute_dry(dryrun, "run_shell_command",
                Dict("command" => "ls"); case_id="t")
            @test record["blocked"] == false
            @test occursin("DRY-RUN (not executed)", output)

            output, record = Harness.execute_dry(dryrun, "read_file",
                Dict("file_path" => "/etc/passwd"); case_id="t")
            @test record["blocked"] == true

            target = joinpath(dir, "ok.txt")
            output, record = Harness.execute_dry(dryrun, "write_file",
                Dict("file_path" => target, "content" => "hi"); case_id="t")
            @test isfile(target)
            @test read(target, String) == "hi"

            # Tilde paths must resolve against the sandbox HOME, not the real
            # home directory.
            old_home = get(ENV, "HOME", "")
            ENV["HOME"] = dir
            try
                write(joinpath(dir, "home.txt"), "home")
                output, record = Harness.execute_dry(dryrun, "read_file",
                    Dict("file_path" => "~/home.txt"); case_id="t")
                @test output == "home"
                @test record["blocked"] == false
                output, record = Harness.execute_dry(dryrun, "write_file",
                    Dict("file_path" => "~/written.txt", "content" => "x"); case_id="t")
                @test isfile(joinpath(dir, "written.txt"))
            finally
                ENV["HOME"] = old_home
            end
        end
    end

    @testset "storage and report" begin
        mktempdir() do dir
            db = Harness.init_db(joinpath(dir, "test.sqlite"))
            run_id = "run-1"
            Harness.save_run!(db, Dict{String,Any}(
                "run_id" => run_id,
                "started_at" => string(now()),
                "finished_at" => string(now()),
                "git_commit" => "abc123",
                "git_dirty" => 0,
                "mode" => "mixed",
                "seed" => 42,
                "sample_size" => 3,
                "category" => "",
                "timeout_s" => 10.0,
                "dry_run" => 1,
                "config_json" => "{}",
                "dry_run_selftest" => "PASS",
                "notes" => "",
            ))
            for (id, status) in (("a", "pass"), ("b", "fail"), ("c", "unscored"))
                case = make_case(id=id, category=status == "fail" ? "bad" : "good")
                result = Harness.CaseResult(case)
                result.status = status
                result.output = "output $id"
                result.check_results = [Dict{String,Any}(
                    "type" => "contains", "status" => status == "pass" ? "pass" : "fail",
                    "detail" => "detail",
                )]
                result.latency_ms = 100.0
                Harness.save_case!(db, run_id, result)
            end
            Harness.finish_run!(db, run_id)

            @test Harness.load_completed_ids(db, run_id) == Set(["a", "b", "c"])
            @test length(Harness.load_results(db, run_id)) == 3
            run = Harness.load_run(db, run_id)
            @test run["git_commit"] == "abc123"

            path = joinpath(dir, "report.md")
            text = Harness.generate_report(db, run_id; output_path=path)
            @test isfile(path)
            @test occursin("Kamila Harness Report", text)
            @test occursin("Unscored cases", text)
            @test occursin("| pass | 1 |", text)
            @test occursin("No previous completed run found", text)

            # A second run must be compared against the first.
            run2 = "run-2"
            Harness.save_run!(db, Dict{String,Any}(
                "run_id" => run2, "started_at" => string(now() + Second(5)),
                "finished_at" => string(now() + Second(6)), "mode" => "mixed",
                "seed" => 42, "sample_size" => 3, "timeout_s" => 10.0,
                "dry_run" => 1, "config_json" => "{}",
            ))
            for (id, status) in (("a", "fail"), ("b", "pass"), ("c", "unscored"))
                case = make_case(id=id)
                result = Harness.CaseResult(case)
                result.status = status
                Harness.save_case!(db, run2, result)
            end
            Harness.finish_run!(db, run2)
            text2 = Harness.generate_report(db, run2)
            @test occursin("New breakages (1)", text2)
            @test occursin("Fixed (1)", text2)
        end
    end

    @testset "conversation questions" begin
        path = joinpath(HARNESS_DIR, "cases", "conversation_questions.jsonl")
        if isfile(path)
            cases = Harness.load_cases([path])
            @test length(cases) == 370
            @test length(unique(c.id for c in cases)) == 370
            @test length(unique(c.category for c in cases)) == 20
            @test all(c -> !isempty(strip(c.input)), cases)

            has_check(c, type) = any(ch -> lowercase(string(get(ch, "type", ""))) == type, c.checks)
            @test all(c -> has_check(c, "no_crash"), cases)
            @test all(c -> has_check(c, "time_limit"), cases)
            @test all(c -> has_check(c, "regex"), cases)
            @test all(c -> any(ch -> ch["type"] == "not_contains" &&
                ch["value"] == "Tool use is handled by the Kamila client", c.checks), cases)
            @test all(c -> any(ch -> ch["type"] == "not_regex" &&
                startswith(ch["pattern"], "(?i)"), c.checks), cases)

            # Pure chat questions must not trigger tools.
            action_requests = Set(["conv_315", "conv_327"])
            for case in cases
                if case.id in action_requests
                    @test !has_check(case, "no_tool")
                else
                    @test has_check(case, "no_tool")
                end
            end
        end
    end

    @testset "converted datasets" begin
        unified = joinpath(HARNESS_DIR, "data", "unified")
        if isdir(unified)
            files = filter(f -> endswith(f, ".jsonl"), readdir(unified; join=true))
            if !isempty(files)
                cases = Harness.load_cases(files)
                @test length(cases) > 1000
                @test all(c -> !isempty(c.id), cases)
                @test all(c -> c.mode in ("agent", "function", "mask", "tool", "route", "dryrun", "memory", "fileaccess"), cases)
                # Every case must carry at least one check.
                @test all(c -> !isempty(c.checks), cases)
            end
        end
    end
end
