#!/usr/bin/env bash
set -euo pipefail

experiment_dir=$(cd -- "$(dirname -- "$0")" && pwd -P)
repo_root=$(cd -- "$experiment_dir/../.." && pwd -P)
experiment_cache="$HOME/.cache/alt-icons-experiment"
export PATH="$experiment_cache/tools/bin:$HOME/.cargo/bin:$PATH"
export XDG_CACHE_HOME="$experiment_cache/xdg"
gorust="${GORUST_BIN:-$HOME/go-rust/bin/gorust}"

results_root="$repo_root/target/ico-layout-experiment"
mkdir -p "$results_root"
results=$(mktemp -d "$results_root/run.XXXXXX")
printf 'Resultados em %s\n' "$results"

printf '\nExecutando primeiro com o gorust\n'
"$gorust" version 2> "$results/gorust-version.err" | tee "$results/versions.txt" || true
gorust_status=0
"$gorust" run --edition 2021 "$experiment_dir/compare.rs" \
    > "$results/gorust.txt" 2> "$results/gorust.err" || gorust_status=$?
printf '%s\n' "$gorust_status" > "$results/gorust-exit.txt"

printf '\nComparando com o rustc\n'
rustc --version | tee -a "$results/versions.txt"
rustc_build_status=0
rustc --edition 2021 -C overflow-checks=yes "$experiment_dir/compare.rs" \
    -o "$results/compare-rustc" 2> "$results/rustc-build.err" || rustc_build_status=$?
cat "$results/rustc-build.err" >&2
if [[ "$rustc_build_status" != 0 ]]; then
    exit "$rustc_build_status"
fi

rustc_status=0
"$results/compare-rustc" > "$results/rustc.txt" 2> "$results/rustc.err" || rustc_status=$?
cat "$results/rustc.err" >&2
if [[ "$rustc_status" != 0 ]]; then
    exit "$rustc_status"
fi
cat "$results/rustc.txt"

diff_status=0
diff -u "$results/rustc.txt" "$results/gorust.txt" > "$results/gorust-vs-rustc.diff" || diff_status=$?
if [[ "$gorust_status" == 0 && "$diff_status" == 0 ]]; then
    printf 'O gorust reproduziu a saída do rustc.\n'
else
    printf 'O gorust divergiu da referência (código de saída %s). Consulte os arquivos gorust em %s.\n' \
        "$gorust_status" "$results" >&2
fi

ohmyrust --version | tee -a "$results/versions.txt"
cargo anneal --version | tee -a "$results/versions.txt"

audit_status=0
ohmyrust audit --cwd "$repo_root/alt-icons" --json > "$results/ohmyrust.json" || audit_status=$?
printf '%s\n' "$audit_status" > "$results/ohmyrust-exit.txt"
printf 'Código de saída do ohmyrust audit: %s\n' "$audit_status"
if [[ "$audit_status" != 0 && "$audit_status" != 2 ]]; then
    exit "$audit_status"
fi

cargo anneal verify --receipt-out "$results/anneal.json" \
    rustc "$repo_root/alt-icons/src/ico_layout.rs" \
    --crate-name ico_layout --edition 2021 \
    --select file_entry_offset --select group_entry_offset --select image_end \
    --select resource_id --select resource_size_is_valid \
    --select decode_le_u16 --select decode_le_u32 \
    --spec-file "Spec=$experiment_dir/Spec.lean" \
    --proof-file "Proof=$experiment_dir/Proof.lean"

cargo anneal verify --receipt-out "$results/anneal-resource-name.json" \
    rustc "$repo_root/alt-icons/src/resource_name.rs" \
    --crate-name resource_name --edition 2021 --panic abort --select int_resource \
    --spec-file "Spec=$experiment_dir/resource-name/Spec.lean" \
    --proof-file "Proof=$experiment_dir/resource-name/Proof.lean"
