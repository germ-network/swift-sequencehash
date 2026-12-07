#!/usr/bin/env bash
# Differential run: one seeded case set through every requested voter.
# Usage: run.sh --seed N --count M [--voters model,py,go,swift] [--detail]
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
voters_csv="model,py,go,swift"
detail=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --seed)
            [[ $# -ge 2 ]] || { echo "run.sh: --seed requires a value" >&2; exit 2; }
            seed="$2"
            shift 2
            ;;
        --count)
            [[ $# -ge 2 ]] || { echo "run.sh: --count requires a value" >&2; exit 2; }
            count="$2"
            shift 2
            ;;
        --voters)
            [[ $# -ge 2 ]] || { echo "run.sh: --voters requires a value" >&2; exit 2; }
            voters_csv="$2"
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

if [[ -z "$seed" || -z "$count" ]]; then
    echo "usage: $0 --seed N --count M [--voters model,py,go,swift] [--detail]" >&2
    exit 2
fi

IFS=',' read -r -a voters <<< "$voters_csv"
if [[ ${#voters[@]} -eq 0 ]]; then
    echo "run.sh: no voters specified" >&2
    exit 2
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

python3 -I -B "$script_dir/generate_cases.py" --seed "$seed" --count "$count" > "$work/cases.jsonl"

completed_args=()
failed_count=0
failed_names=()
failed_rcs=()
failed_logs=()

run_voter() {
    local name="$1"
    local out="$work/out_${name}.jsonl"
    local err="$work/err_${name}.log"
    local rc=0
    case "$name" in
        model)
            python3 -I -B "$script_dir/py_voter.py" model "$script_dir/../reference-model/sequencehash_model.py" < "$work/cases.jsonl" > "$out" 2> "$err" || rc=$?
            ;;
        py)
            (
                "$script_dir/../fetch-pinned.sh" py "$work/py-peer" \
                    && python3 -I -B "$script_dir/py_voter.py" peer "$work/py-peer/sequencehash.py" < "$work/cases.jsonl" > "$out"
            ) 2> "$err" || rc=$?
            ;;
        go)
            (
                "$script_dir/../fetch-pinned.sh" go "$work/go-peer" \
                    && mkdir -p "$work/go-peer/cmd/voter" \
                    && cp "$script_dir/go-voter/main.go" "$work/go-peer/cmd/voter/main.go" \
                    && (cd "$work/go-peer" && env -u GOFLAGS GOENV=off GOWORK=off GOPROXY=off GOTOOLCHAIN=local go build -o "$work/go-voter-bin" ./cmd/voter >&2) \
                    && "$work/go-voter-bin" < "$work/cases.jsonl" > "$out"
            ) 2> "$err" || rc=$?
            ;;
        swift)
            (
                swift build -c release --package-path "$script_dir/swift-voter" --scratch-path "$work/swift-build" >&2 \
                    && bin_dir="$(swift build -c release --package-path "$script_dir/swift-voter" --scratch-path "$work/swift-build" --show-bin-path)" \
                    && "$bin_dir/SwiftVoter" < "$work/cases.jsonl" > "$out"
            ) 2> "$err" || rc=$?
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
        failed_count=$((failed_count + 1))
        failed_names+=("$name")
        failed_rcs+=("$rc")
        failed_logs+=("$err")
    fi
}

for voter in "${voters[@]}"; do
    run_voter "$voter"
done

echo "seed=$seed count=$count completed=${#completed_args[@]} failed=$failed_count"

if [[ $failed_count -gt 0 && $detail -eq 1 ]]; then
    for i in "${!failed_names[@]}"; do
        echo "voter ${failed_names[$i]} failed (exit ${failed_rcs[$i]}):" >&2
        tail -n 20 "${failed_logs[$i]}" >&2 || true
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

if [[ $failed_count -ne 0 ]]; then
    exit 1
fi
exit "$cmp_rc"
