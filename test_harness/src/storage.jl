"""
SQLite persistence for harness runs.

The schema is intentionally simple: one row per run and one row per case. Every
case row is written immediately, so `--resume` can skip work that already
finished.
"""

const _DBI = SQLite.DBInterface

function init_db(path::AbstractString)
    mkpath(dirname(abspath(String(path))))
    db = SQLite.DB(String(path))
    _DBI.execute(db, """
        CREATE TABLE IF NOT EXISTS runs (
            run_id TEXT PRIMARY KEY,
            started_at TEXT NOT NULL,
            finished_at TEXT NOT NULL DEFAULT '',
            git_commit TEXT NOT NULL DEFAULT '',
            git_dirty INTEGER NOT NULL DEFAULT 0,
            mode TEXT NOT NULL DEFAULT '',
            seed INTEGER NOT NULL DEFAULT 0,
            sample_size INTEGER NOT NULL DEFAULT 0,
            category TEXT NOT NULL DEFAULT '',
            timeout_s REAL NOT NULL DEFAULT 0,
            dry_run INTEGER NOT NULL DEFAULT 1,
            config_json TEXT NOT NULL DEFAULT '{}',
            dry_run_selftest TEXT NOT NULL DEFAULT '',
            notes TEXT NOT NULL DEFAULT ''
        )
    """)
    _DBI.execute(db, """
        CREATE TABLE IF NOT EXISTS case_results (
            run_id TEXT NOT NULL,
            case_id TEXT NOT NULL,
            source TEXT NOT NULL DEFAULT '',
            category TEXT NOT NULL DEFAULT '',
            mode TEXT NOT NULL DEFAULT '',
            input TEXT NOT NULL DEFAULT '',
            context TEXT NOT NULL DEFAULT '',
            checks_json TEXT NOT NULL DEFAULT '[]',
            status TEXT NOT NULL DEFAULT '',
            output TEXT NOT NULL DEFAULT '',
            tool_calls_json TEXT NOT NULL DEFAULT '[]',
            error TEXT NOT NULL DEFAULT '',
            latency_ms REAL NOT NULL DEFAULT 0,
            timed_out INTEGER NOT NULL DEFAULT 0,
            dry_run_blocked INTEGER NOT NULL DEFAULT 0,
            check_results_json TEXT NOT NULL DEFAULT '[]',
            notes TEXT NOT NULL DEFAULT '',
            created_at TEXT NOT NULL DEFAULT '',
            PRIMARY KEY (run_id, case_id)
        )
    """)
    _DBI.execute(db, """
        CREATE INDEX IF NOT EXISTS idx_case_results_run_status
        ON case_results(run_id, status)
    """)
    return db
end

function save_run!(db, run::AbstractDict)
    _DBI.execute(db, """
        INSERT OR REPLACE INTO runs (
            run_id, started_at, finished_at, git_commit, git_dirty, mode, seed,
            sample_size, category, timeout_s, dry_run, config_json,
            dry_run_selftest, notes
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, (
        string(get(run, "run_id", "")),
        string(get(run, "started_at", "")),
        string(get(run, "finished_at", "")),
        string(get(run, "git_commit", "")),
        Int(get(run, "git_dirty", 0)),
        string(get(run, "mode", "")),
        Int(get(run, "seed", 0)),
        Int(get(run, "sample_size", 0)),
        string(get(run, "category", "")),
        Float64(get(run, "timeout_s", 0.0)),
        Int(get(run, "dry_run", 1)),
        string(get(run, "config_json", "{}")),
        string(get(run, "dry_run_selftest", "")),
        string(get(run, "notes", "")),
    ))
    return true
end

function finish_run!(db, run_id::AbstractString; finished_at=string(now()))
    _DBI.execute(db, "UPDATE runs SET finished_at = ? WHERE run_id = ?",
        (String(finished_at), String(run_id)))
    return true
end

function save_case!(db, run_id::AbstractString, result::CaseResult)
    _DBI.execute(db, """
        INSERT OR REPLACE INTO case_results (
            run_id, case_id, source, category, mode, input, context, checks_json,
            status, output, tool_calls_json, error, latency_ms, timed_out,
            dry_run_blocked, check_results_json, notes, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, (
        String(run_id),
        result.case.id,
        result.case.source,
        result.case.category,
        result.case.mode,
        result.case.input,
        result.case.context,
        JSON.json(result.case.checks),
        result.status,
        result.output,
        JSON.json(result.tool_calls),
        result.error,
        result.latency_ms,
        Int(result.timed_out),
        Int(result.dry_run_blocked),
        JSON.json(result.check_results),
        result.notes,
        string(now()),
    ))
    return true
end

function load_completed_ids(db, run_id::AbstractString)
    ids = Set{String}()
    for row in _DBI.execute(db, "SELECT case_id FROM case_results WHERE run_id = ?", (String(run_id),))
        push!(ids, String(row[1]))
    end
    return ids
end

function _parse_json_field(value, default)
    text = value === nothing ? "" : string(value)
    isempty(text) && return default
    try
        return JSON.parse(text)
    catch
        return default
    end
end

function load_run(db, run_id::AbstractString)
    for row in _DBI.execute(db, "SELECT * FROM runs WHERE run_id = ?", (String(run_id),))
        return Dict{String,Any}(
            "run_id" => String(row[1]),
            "started_at" => String(row[2]),
            "finished_at" => String(row[3]),
            "git_commit" => String(row[4]),
            "git_dirty" => Int(row[5]),
            "mode" => String(row[6]),
            "seed" => Int(row[7]),
            "sample_size" => Int(row[8]),
            "category" => String(row[9]),
            "timeout_s" => Float64(row[10]),
            "dry_run" => Int(row[11]),
            "config_json" => String(row[12]),
            "dry_run_selftest" => String(row[13]),
            "notes" => String(row[14]),
        )
    end
    return nothing
end

function load_results(db, run_id::AbstractString)
    results = Dict{String,Any}[]
    for row in _DBI.execute(db, "SELECT * FROM case_results WHERE run_id = ? ORDER BY created_at", (String(run_id),))
        push!(results, Dict{String,Any}(
            "run_id" => String(row[1]),
            "case_id" => String(row[2]),
            "source" => String(row[3]),
            "category" => String(row[4]),
            "mode" => String(row[5]),
            "input" => String(row[6]),
            "context" => String(row[7]),
            "checks" => _parse_json_field(row[8], Dict{String,Any}[]),
            "status" => String(row[9]),
            "output" => String(row[10]),
            "tool_calls" => _parse_json_field(row[11], Dict{String,Any}[]),
            "error" => String(row[12]),
            "latency_ms" => Float64(row[13]),
            "timed_out" => Int(row[14]),
            "dry_run_blocked" => Int(row[15]),
            "check_results" => _parse_json_field(row[16], Dict{String,Any}[]),
            "notes" => String(row[17]),
            "created_at" => String(row[18]),
        ))
    end
    return results
end

function list_runs(db)
    runs = Dict{String,Any}[]
    for row in _DBI.execute(db, "SELECT run_id, started_at, finished_at, mode, seed, sample_size FROM runs ORDER BY started_at DESC")
        push!(runs, Dict{String,Any}(
            "run_id" => String(row[1]),
            "started_at" => String(row[2]),
            "finished_at" => String(row[3]),
            "mode" => String(row[4]),
            "seed" => Int(row[5]),
            "sample_size" => Int(row[6]),
        ))
    end
    return runs
end

function find_previous_run(db, current_run_id::AbstractString; mode::Union{Nothing,String}=nothing)
    if mode !== nothing && !isempty(mode)
        for row in _DBI.execute(db, """
            SELECT r.run_id FROM runs r
            WHERE r.run_id != ?
              AND r.finished_at != ''
              AND r.mode = ?
              AND EXISTS (SELECT 1 FROM case_results c WHERE c.run_id = r.run_id)
            ORDER BY r.started_at DESC
            LIMIT 1
        """, (String(current_run_id), String(mode)))
            return String(row[1])
        end
    else
        for row in _DBI.execute(db, """
            SELECT r.run_id FROM runs r
            WHERE r.run_id != ?
              AND r.finished_at != ''
              AND EXISTS (SELECT 1 FROM case_results c WHERE c.run_id = r.run_id)
            ORDER BY r.started_at DESC
            LIMIT 1
        """, (String(current_run_id),))
            return String(row[1])
        end
    end
    return nothing
end
