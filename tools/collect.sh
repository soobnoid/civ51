#!/usr/bin/env bash
# Copies only the probe and version lines out of the Civ V logs into results/,
# so they can be compared or committed without the rest of the log.
#
#   tools/collect.sh <label>        e.g.  tools/collect.sh mac-step1
#
# Works on macOS, Linux and Git Bash on Windows. Set CIV5_USER_DIR if the
# Civ V user folder is somewhere else.
set -euo pipefail

label="${1:?usage: tools/collect.sh <label>}"
here="$(cd "$(dirname "$0")/.." && pwd)"

candidates=(
  "${CIV5_USER_DIR:-}"
  "$HOME/Documents/Aspyr/Sid Meier's Civilization 5"
  "$HOME/Library/Application Support/Sid Meier's Civilization 5"
  "$HOME/.local/share/Aspyr/Sid Meier's Civilization 5"
  "${USERPROFILE:-$HOME}/Documents/My Games/Sid Meier's Civilization 5"
)
logs=""
for c in "${candidates[@]}"; do
  if [ -n "$c" ] && [ -d "$c/Logs" ]; then logs="$c/Logs"; break; fi
done
if [ -z "$logs" ]; then
  echo "Could not find the Civ V Logs folder. Enable logging and run the game, or set CIV5_USER_DIR." >&2
  exit 1
fi

mkdir -p "$here/results"
probe="$here/results/$label.probe.txt"
net="$here/results/$label.net.txt"

if [ -f "$logs/Lua.log" ]; then
  grep -a -o -E '(FPPROBE|SYNCPROBE|CIV51PACK) .*' "$logs/Lua.log" | tr -d '\r' > "$probe" || true
else
  : > "$probe"
fi
if [ -f "$logs/net_message_debug.log" ]; then
  grep -a -o -E '(NetRegister : Version=[^,]*, My Version=[^,]*|Version mismatch\. My Version = .*Version = .*|Game Random Number Generators are out of sync.*)' \
    "$logs/net_message_debug.log" | sed -E 's/Remote \([^)]*\)/Remote (name removed)/' | tr -d '\r' | sort | uniq -c > "$net" || true
else
  : > "$net"
fi

echo "Logs folder: $logs"
echo "$(wc -l < "$probe" | tr -d ' ') probe lines   -> results/$label.probe.txt"
echo "$(wc -l < "$net" | tr -d ' ') version lines -> results/$label.net.txt"
