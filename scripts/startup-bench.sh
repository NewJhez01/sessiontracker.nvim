#!/bin/sh
# SC-004 / FR-015: the plugin may add less than 5 ms to Neovim's startup.
# Compares the median of N runs with and without the plugin on the runtimepath.
cd "$(dirname "$0")/.." || exit 1
root=$(pwd)
runs=${RUNS:-40}
export XDG_DATA_HOME=$(mktemp -d) XDG_STATE_HOME=$(mktemp -d) XDG_CACHE_HOME=$(mktemp -d)

median() {
  sort -n | awk '{a[NR]=$1} END {print a[int((NR+1)/2)]}'
}

measure() {
  i=0
  while [ "$i" -lt "$runs" ]; do
    start=$(python3 -c 'import time; print(time.time_ns())')
    "$@" >/dev/null 2>&1
    end=$(python3 -c 'import time; print(time.time_ns())')
    echo $(( (end - start) / 1000 ))
    i=$((i + 1))
  done | median
}

base=$(measure nvim --headless -u NONE -i NONE -c qa)
with=$(measure nvim --headless -u NONE -i NONE --cmd "set rtp+=$root" -c "runtime plugin/session_tracker.lua" -c qa)
rm -rf "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME"

diff=$(( with - base ))
echo "without: ${base} us, with: ${with} us, added: ${diff} us (limit 5000 us)"
if [ "$diff" -ge 5000 ]; then
  echo "FAIL: startup cost is 5 ms or more"
  exit 1
fi
echo "OK"
