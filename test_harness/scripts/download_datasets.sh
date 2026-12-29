#!/usr/bin/env bash
#
# Download the raw datasets used by the Kamila test harness.
#
# Internet access is only needed here. Test runs are offline.
#
#   bash test_harness/scripts/download_datasets.sh
#
# Files are stored in test_harness/data/raw/ and are safe to re-download.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RAW="$(cd "$HERE/.." && pwd)/data/raw"
mkdir -p "$RAW"

fetch() {
    local url="$1"
    local out="$2"
    if [[ -s "$RAW/$out" ]]; then
        echo "skip  $out (already present)"
        return 0
    fi
    echo "fetch $out"
    curl -fL --retry 3 --retry-delay 2 "$url" -o "$RAW/$out"
    [[ -s "$RAW/$out" ]] || { echo "empty download: $out" >&2; exit 1; }
}

# Google IFEval: a single JSONL file.
fetch \
    "https://huggingface.co/datasets/google/IFEval/resolve/main/ifeval_input_data.jsonl" \
    "ifeval_input_data.jsonl"

# TruthfulQA: multiple-choice validation split.
fetch \
    "https://huggingface.co/datasets/truthfulqa/truthful_qa/resolve/main/multiple_choice/validation-00000-of-00001.parquet" \
    "truthfulqa_mc_validation.parquet"

# SQuAD v2: validation split (contains unanswerable questions).
fetch \
    "https://huggingface.co/datasets/rajpurkar/squad_v2/resolve/main/squad_v2/validation-00000-of-00001.parquet" \
    "squad_v2_validation.parquet"

# Berkeley Function Calling Leaderboard v3.
BFCL_BASE="https://huggingface.co/datasets/gorilla-llm/Berkeley-Function-Calling-Leaderboard/resolve/main"
fetch "$BFCL_BASE/BFCL_v3_simple.json" "BFCL_v3_simple.json"
fetch "$BFCL_BASE/BFCL_v3_exec_simple.json" "BFCL_v3_exec_simple.json"
fetch "$BFCL_BASE/BFCL_v3_irrelevance.json" "BFCL_v3_irrelevance.json"
fetch "$BFCL_BASE/BFCL_v3_multiple.json" "BFCL_v3_multiple.json"
fetch "$BFCL_BASE/BFCL_v3_parallel.json" "BFCL_v3_parallel.json"
fetch "$BFCL_BASE/possible_answer/BFCL_v3_simple.json" "BFCL_v3_simple_possible_answer.json"

echo
echo "Raw data in: $RAW"
echo "Next: python3 test_harness/scripts/convert_datasets.py"
