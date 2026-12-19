#!/usr/bin/env bash
# tools/clean.sh -- remove gitignored build and scratch directories.
#
# Removes:
#   .sprt-work/     SPRT/smoke-test scratch (comparison binaries, game logs, PGNs)
#   dist/           packaging output (tools/package.sh)
#   build-windows/  cross-compilation scratch
#   build*/         CMake build directories, except build-release/ (the tree
#                   the ctest gates run against; rebuild it only on purpose)
#
# Usage:
#   tools/clean.sh          dry run: list what would be removed and its size
#   tools/clean.sh --yes    remove them
#
# Never touches tracked files, branches, or build-release/.
set -euo pipefail
cd "$(dirname "$0")/.."

yes=0
case "${1:-}" in
    --yes|-y) yes=1 ;;
    "") ;;
    *) echo "usage: tools/clean.sh [--yes]" >&2; exit 2 ;;
esac

targets=()
for d in .sprt-work dist; do
    [ -d "$d" ] && targets+=("$d")
done
# Every build* directory (build-windows included) except the one the gates use.
for d in build*/; do
    d="${d%/}"
    [ "$d" = "build-release" ] && continue
    [ -d "$d" ] && targets+=("$d")
done

if [ ${#targets[@]} -eq 0 ]; then
    echo "nothing to clean"
    exit 0
fi

total=0
echo "would remove:"
for t in "${targets[@]}"; do
    size=$(du -sk "$t" | cut -f1)
    total=$((total + size))
    awk -v s="$size" -v t="$t" 'BEGIN { printf "  %8.1f MB  %s\n", s / 1024, t }'
done
awk -v s="$total" 'BEGIN { printf "  %8.1f MB  total\n", s / 1024 }'

if [ "$yes" -ne 1 ]; then
    echo
    echo "dry run only; re-run with --yes to remove"
    exit 0
fi

for t in "${targets[@]}"; do
    rm -rf -- "$t"
    echo "removed $t"
done