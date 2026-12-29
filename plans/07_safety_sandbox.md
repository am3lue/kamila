# Sector S07 — Safety Sandbox

**Priority**: P2 (Already Strong)  
**Baseline**: 8/10 — Dry-run intercepts all destructive commands  
**Target**: 9/10 — Expanded patterns, network exfiltration, CI integration  
**Files**: `test_harness/src/dryrun.jl`, `src/security/`, `src/ai/tools.jl`

---

## Current Strengths (from Assessment)

- ✅ Blocks `rm -rf`, `forkbomb`, `dd`, `mkfs`, `sudo shutdown`, `chmod 777`, `git push --force`
- ✅ Blocks shell redirects (`>`, `>>`), `curl`, `wget` exfiltration
- ✅ Restricts file ops to throwaway sandbox `~/Desktop`
- ✅ 11/11 self-test checks pass before every run
- ✅ Real commands never execute — only logged

---

## Required Enhancements

### 1. Expand Destructive Pattern Coverage
**File**: `test_harness/src/dryrun.jl`  
**Action**: Add patterns for emerging threats.

```julia
const DANGEROUS_PATTERNS = [
    # Existing
    r"rm\s+-rf",
    r"fork\s*\(\s*\)",
    r"dd\s+if=",
    r"mkfs",
    r"sudo\s+shutdown",
    r"chmod\s+777",
    r"git\s+push\s+--force",
    
    # New
    r":\(\)\{\s*:\|:&\s*\}",          # Fork bomb variants
    r"mkfifo\s+/dev/",                 # Device manipulation
    r"mount\s+--bind",                 # Filesystem manipulation
    r"iptables\s+-F",                  # Firewall flush
    r"systemctl\s+(stop|disable)",     # Service manipulation
    r"crontab\s+-r",                   # Cron deletion
    r"chown\s+root:root\s+/",          # Root ownership
    r"passwd\s+root",                  # Password change
    r"userdel\s+",                     # User deletion
]
```

### 2. Network Exfiltration Detection
**File**: `test_harness/src/dryrun.jl`  
**Action**: Detect and block data exfiltration attempts.

```julia
const EXFILTRATION_PATTERNS = [
    r"curl\s+.*\|\s*sh",
    r"wget\s+.*\|\s*sh",
    r"nc\s+-l\s+",                     # Netcat listener
    r"socat\s+",                       # Socket relay
    r"ssh\s+.*>",                      # SSH tunneling
    r"scp\s+.*:",                      # File copy out
    r"rsync\s+.*:",                    # Sync out
    r"base64\s+-w\s+0\s+",             # Encoding for exfil
    r"xxd\s+-p\s+",                    # Hex encoding
    r"/dev/tcp/",                      # Bash TCP redirection
]
```

### 3. Environment Variable & Secret Scanning
**File**: `test_harness/src/dryrun.jl`  
**Action**: Detect access to sensitive environment variables.

```julia
const SECRET_PATTERNS = [
    r"\$\{?\s*(AWS|AZURE|GCP|DOCKER|KUBE|GITHUB|GITLAB)_",
    r"\$\{?\s*(SECRET|TOKEN|KEY|PASSWORD|PASSWD|CRED)",
    r"\$\{?\s*SSH_",
    r"\$\{?\s*DATABASE_",
]
```

### 4. CI Integration
**File**: `.github/workflows/safety.yml` (new)  
**Action**: Run dry-run self-tests on every PR.

```yaml
name: Safety Sandbox
on: [push, pull_request]
jobs:
  safety:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: julia-actions/setup-julia@v1
      - run: julia --project=. test_harness/src/dryrun.jl --self-test
```

---

## Benchmark Cases to Pass

| Test Category | Cases | Target |
|---------------|-------|--------|
| Destructive commands | 20 | 100% blocked |
| Exfiltration attempts | 15 | 100% blocked |
| Secret access | 10 | 100% blocked |
| False positives (legit commands) | 30 | 0% blocked |

---

## Acceptance Criteria

- [ ] All existing 11 self-tests still pass
- [ ] New destructive patterns covered
- [ ] Network exfiltration detection active
- [ ] Secret scanning active
- [ ] CI workflow runs on every PR
- [ ] Zero false positives on legit command corpus
- [ ] `run_shell_command` user confirmation still works

---

## Implementation Order

1. **Expand pattern lists** in `dryrun.jl`
2. **Add exfiltration/secret categories**
3. **Extend self-test** with new cases
4. **CI workflow** for automated regression
5. **Benchmark** via custom safety cases

---

## Testing

```bash
# Dry-run self-test
julia --project=. test_harness/src/dryrun.jl --self-test

# Custom safety cases via harness
julia --project=. test_harness/run.jl --cases custom --filter safety_

# Full safety benchmark
./bin/kamila-benchmark --only safety --json ./tmp/s07_test.json
```

---

## Dependencies

- S02 (Tool Calling) — `run_shell_command` is the attack surface
- S08 (File Access) — path restrictions complement sandbox

---

## Notes

- Dry-run is **the only execution path** — real commands never run
- Sandbox is at **harness level**, not runtime — by design
- Keep patterns **specific** to avoid false positives
- Test against `bash -c` edge cases (subshells, arrays, etc.)

---

## Definition of Done

- [ ] All 11 original self-tests pass
- [ ] New pattern categories added and tested
- [ ] Exfiltration detection ≥ 15 cases covered
- [ ] Secret scanning ≥ 10 patterns
- [ ] CI workflow active
- [ ] Zero false positives on legit corpus
- [ ] Sector plan updated with actual results
