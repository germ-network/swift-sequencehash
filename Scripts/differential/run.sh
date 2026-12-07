#!/usr/bin/env bash
# Differential run: one case set, seeded or from a file, through every requested voter.
# Usage: run.sh --seed N --count M [--voters model,py,go,swift] [--detail]
#        run.sh --cases FILE [--voters ...] [--detail]   vote on a fixed case file
# Runs every voter even if one fails, compares those that completed, and exits
# non-zero if any voter failed or any case diverged. Without --detail (public
# CI), output is aggregate only: no voter names, outputs or stderr. --detail
# names failed voters with their stderr and prints each voter's outcome per
# divergent case.
# Peers are fetched with fetch-pinned.sh into a temporary directory, removed on exit.
# Requires Go 1.24.4+ for the pinned sequencehash-go peer (built with GOTOOLCHAIN=local).
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

seed=""
count=""
cases_file=""
voters_csv="model,py,go,swift"
detail=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --seed|--count|--voters|--cases)
            [[ $# -ge 2 ]] || { echo "run.sh: $1 requires a value" >&2; exit 2; }
            case "$1" in
                --seed) seed="$2" ;;
                --count) count="$2" ;;
                --voters) voters_csv="$2" ;;
                --cases) cases_file="$2" ;;
            esac
            shift 2
            ;;
        --detail)
            detail=1
            shift
            ;;
        *)
            echo "run.sh: unknown option '$1'" >&2
            exit 2
            ;;
    esac
done

if [[ -n "$cases_file" ]]; then
    if [[ -n "$seed" || -n "$count" || ! -f "$cases_file" ]]; then
        echo "usage: $0 --cases FILE | --seed N --count M [--voters model,py,go,swift] [--detail]" >&2
        exit 2
    fi
elif [[ -z "$seed" || -z "$count" ]]; then
    echo "usage: $0 --cases FILE | --seed N --count M [--voters model,py,go,swift] [--detail]" >&2
    exit 2
fi

IFS=',' read -r -a voters <<< "$voters_csv"
if [[ ${#voters[@]} -eq 0 ]]; then
    echo "run.sh: no voters specified" >&2
    exit 2
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if [[ -n "$cases_file" ]]; then
    cp "$cases_file" "$work/cases.jsonl"
    summary="case_file=$(basename "$cases_file")"
else
    python3 -I -B "$script_dir/generate_cases.py" --seed "$seed" --count "$count" > "$work/cases.jsonl"
    summary="seed=$seed count=$count"
fi

completed_args=()
failed_names=()
failed_rcs=()

run_voter() {
    local name="$1"
    local out="$work/out_${name}.jsonl"
    local err="$work/err_${name}.log"
    local rc=0
    local bin_dir
    case "$name" in
        model)
            {
                python3 -I -B "$script_dir/py_voter.py" model "$script_dir/../reference-model/sequencehash_model.py" < "$work/cases.jsonl" > "$out"
            } 2> "$err" || rc=$?
            ;;
        py)
            {
                "$script_dir/../fetch-pinned.sh" py "$work/py-peer" \
                    && python3 -I -B "$script_dir/py_voter.py" peer "$work/py-peer/sequencehash.py" < "$work/cases.jsonl" > "$out"
            } 2> "$err" || rc=$?
            ;;
        go)
            {
                "$script_dir/../fetch-pinned.sh" go "$work/go-peer" \
                    && mkdir -p "$work/go-peer/cmd/voter" \
                    && cp "$script_dir/go-voter/main.go" "$work/go-peer/cmd/voter/main.go" \
                    && (cd "$work/go-peer" && env -u GOFLAGS GOENV=off GOWORK=off GOPROXY=off GOTOOLCHAIN=local go build -o "$work/go-voter-bin" ./cmd/voter >&2) \
                    && "$work/go-voter-bin" < "$work/cases.jsonl" > "$out"
            } 2> "$err" || rc=$?
            ;;
        swift)
            {
                swift build -c release --package-path "$script_dir/swift-voter" --scratch-path "$work/swift-build" >&2 \
                    && bin_dir="$(swift build -c release --package-path "$script_dir/swift-voter" --scratch-path "$work/swift-build" --show-bin-path)" \
                    && "$bin_dir/SwiftVoter" < "$work/cases.jsonl" > "$out"
            } 2> "$err" || rc=$?
            rm -f "$script_dir/swift-voter/Package.resolved"
            ;;
        *)
            echo "voter '$name' is not available" > "$err"
            rc=2
            ;;
    esac
    if [[ $rc -eq 0 ]]; then
        completed_args+=("${name}=${out}")
    else
        failed_names+=("$name")
        failed_rcs+=("$rc")
    fi
}

for voter in "${voters[@]}"; do
    run_voter "$voter"
done

echo "$summary completed=${#completed_args[@]} failed=${#failed_names[@]}"

if [[ ${#failed_names[@]} -gt 0 && $detail -eq 1 ]]; then
    for i in "${!failed_names[@]}"; do
        echo "voter ${failed_names[$i]} failed (exit ${failed_rcs[$i]}):" >&2
        tail -n 20 "$work/err_${failed_names[$i]}.log" >&2 || true
    done
fi

cmp_rc=0
if [[ ${#completed_args[@]} -ge 2 ]]; then
    cmp_flags=(--cases "$work/cases.jsonl")
    if [[ $detail -eq 1 ]]; then
        cmp_flags+=(--detail)
    fi
    python3 -I -B "$script_dir/compare.py" "${cmp_flags[@]}" "${completed_args[@]}" || cmp_rc=$?
else
    echo "fewer than two voters completed" >&2
    cmp_rc=1
fi

if [[ ${#failed_names[@]} -ne 0 ]]; then
    exit 1
fi
exit "$cmp_rc"
