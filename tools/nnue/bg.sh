#!/usr/bin/env bash
# Low-impact background data generation.   tools/nnue/bg.sh start [procs] | set N | stop | status
# Runs N single-threaded `chess --datagen` at nice 19 / idle IO, so the desktop stays responsive. Default 4.
# `set N` changes the count while running (0 = same as stop). Data goes to $OUT (default ~/chess-data-bg), one
# file per process; new processes use fresh seeds. $OUT/pids holds "pid datafile" lines.
# `resume` (run from `@reboot` in crontab) restarts the last count; after `stop` it starts nothing.
set -euo pipefail
OUT="${OUT:-$HOME/chess-data-bg}"
BIN="$(realpath "$(dirname "$0")/../../build-release/chess")"
mkdir -p "$OUT"; touch "$OUT/pids"

live() { # drop dead pids from the list, print the live count
    local tmp; tmp=$(mktemp)
    while read -r pid f; do kill -0 "$pid" 2>/dev/null && echo "$pid $f"; done < "$OUT/pids" > "$tmp" || true
    mv "$tmp" "$OUT/pids"; wc -l < "$OUT/pids"
}
trim() { for f in "$@"; do [ -f "$f" ] && truncate -s $(( $(stat -c %s "$f") / 32 * 32 )) "$f"; done; true; }  # whole 32-byte records
# After a reboot every listed pid is stale (and may now belong to another program), and files may end in half a record.
boot=$(cat /proc/sys/kernel/random/boot_id)
if [ -f "$OUT/boot" ] && [ "$(cat "$OUT/boot")" != "$boot" ]; then : > "$OUT/pids"; trim "$OUT"/data-*.bin; fi
echo "$boot" > "$OUT/boot"
spawn() {
    local seed; seed="$(date +%s)$RANDOM"
    setsid nice -n 19 ionice -c3 "$BIN" --datagen --out "$OUT/data-$seed.bin" --games 1000000000 --nodes 5000 --seed "$((seed % 2000000000))" \
        > "$OUT/log-$seed.txt" 2>&1 < /dev/null &
    echo "$! $OUT/data-$seed.bin" >> "$OUT/pids"
}
setn() {
    local want=$1 have; have=$(live)
    echo "$want" > "$OUT/want"   # what `resume` brings back after a reboot; stop writes 0
    while [ "$have" -lt "$want" ]; do spawn; have=$((have + 1)); done
    if [ "$have" -gt "$want" ]; then   # stop the newest ones; a killed writer may leave half a record, so trim its file
        local drop=$((have - want)) victims
        victims=$(tail -n "$drop" "$OUT/pids")
        head -n "$((have - drop))" "$OUT/pids" > "$OUT/pids.new"; mv "$OUT/pids.new" "$OUT/pids"
        echo "$victims" | while read -r pid f; do kill "$pid" 2>/dev/null || true; done
        sleep 1; echo "$victims" | while read -r pid f; do trim "$f"; done
    fi
    echo "running: $(live)"
}
case "${1:-status}" in
start|set) setn "${2:-4}" ;;
stop) setn 0; trim "$OUT"/data-*.bin; echo "stopped; $(du -ch "$OUT"/data-*.bin 2>/dev/null | tail -1)" ;;
status) echo "$(live) running; $(cat "$OUT"/data-*.bin 2>/dev/null | wc -c | awk '{printf "%d positions", $1/32}') in $OUT" ;;
resume) setn "$(cat "$OUT/want" 2>/dev/null || echo 0)" ;;
*) echo "usage: $0 start [procs] | set N | stop | status | resume"; exit 1 ;;
esac
