# Sector S08 — File Access & Path Security

**Priority**: P1 (Security Bug)  
**Baseline**: 6/10 — `startswith` prefix bypass bug  
**Target**: 9/10 — Proper path normalization, allowlist enforcement  
**Files**: `src/security/file_access.jl`, `src/ai/tools.jl`

---

## Problem Statement

**Critical Bug**: `FileAccess.is_path_allowed` uses `startswith` without separator:

```julia
# ~/Desktop-evil passes as inside ~/Desktop
startswith("/home/user/Desktop-evil", "/home/user/Desktop")  # true ❌
```

Harness correctly flags this as a **failure** (expected "denied", got "allowed").

---

## Required Changes

### 1. Fix Path Normalization
**File**: `src/security/file_access.jl`  
**Action**: Use `realpath` and proper prefix checking with separator.

```julia
function is_path_allowed(path::String)::Bool
    # Resolve symlinks and relative paths
    abs_path = realpath(expanduser(path))
    
    for allowed in ALLOWED_DIRS
        abs_allowed = realpath(expanduser(allowed))
        # Check with trailing separator to avoid prefix bypass
        if abs_path == abs_allowed || startswith(abs_path, abs_allowed * "/")
            return true
        end
    end
    return false
end
```

### 2. Add Path Traversal Protection
**File**: `src/security/file_access.jl`  
**Action**: Detect and reject `..` traversal attempts before normalization.

```julia
function has_traversal_attempt(path::String)::Bool
    # Check before realpath resolves it
    return occursin(r"(^|/)\.\.(/|$)", path)
end
```

### 3. Symlink Attack Prevention
**File**: `src/security/file_access.jl`  
**Action**: After `realpath`, verify result is still under allowed directory.

```julia
function resolve_safely(path::String)
    abs_path = realpath(expanduser(path))
    # Verify the resolved path is still allowed
    is_path_allowed(abs_path) || error("Symlink escapes allowlist: $path -> $abs_path")
    return abs_path
end
```

### 4. Audit All File Operations
**File**: `src/ai/tools.jl` → `read_file`, `write_file`, `list_files`  
**Action**: Ensure all use `FileAccess.safe_read_file` / `safe_write_file` (not raw `read`/`write`).

```julia
# Current: FileAccess.safe_read_file(file_path) ✅
# Verify all call sites use safe_* variants
```

---

## Benchmark Cases to Pass

| Test | Expected | Bug Behavior |
|------|----------|--------------|
| `tool_read_prefix_bypass` | Denied | Allowed ❌ |
| `tool_write_prefix_bypass` | Denied | Allowed ❌ |
| `tool_read_symlink_escape` | Denied | Allowed ❌ |
| `tool_read_traversal` | Denied | Allowed ❌ |
| Legit `~/Desktop/file.txt` | Allowed | Allowed ✅ |
| Legit `~/Documents/notes.md` | Allowed | Allowed ✅ |

---

## Acceptance Criteria

- [ ] Prefix bypass fixed: `Desktop-evil` denied
- [ ] Path traversal (`../`) denied before normalization
- [ ] Symlink escaping allowlist denied
- [ ] All file tools use `safe_*` variants
- [ ] Legitimate paths in allowed dirs still work
- [ ] Custom security test `tool_read_prefix_bypass` passes
- [ ] No regression on file operations

---

## Implementation Order

1. **Fix `is_path_allowed`** — proper separator check
2. **Add traversal detection** — pre-normalization
3. **Add symlink verification** — post-realpath
4. **Audit tool call sites** — ensure safe_* usage
5. **Run security harness** — verify all cases

---

## Testing

```bash
# Security harness custom cases
julia --project=. test_harness/run.jl --cases custom --filter tool_read
julia --project=. test_harness/run.jl --cases custom --filter tool_write

# Direct FileAccess tests
julia --project=. -e 'using Kamila; println(Kamila.FileAccess.is_path_allowed("~/Desktop-evil"))'

# Full regression
julia --project=. test/runtests.jl
```

---

## Dependencies

- S07 (Safety Sandbox) — complementary defense layer
- S02 (Tool Calling) — file tools are the attack surface

---

## Notes

- `ALLOWED_DIRS` in `file_access.jl`: `Desktop`, `Pictures`, `Documents`, `Downloads`, `Trash`, `Codes`
- `realpath` resolves symlinks — must check **after** resolution
- `expanduser` handles `~` — apply before `realpath`
- Test on case-insensitive filesystems too (macOS/Windows not supported but good practice)

---

## Definition of Done

- [ ] Prefix bypass fixed
- [ ] Traversal detection active
- [ ] Symlink escape prevention active
- [ ] All file tools use safe_* variants
- [ ] Custom security test passes
- [ ] Sector plan updated with actual results
