#!/usr/bin/env bash
# Stamps file hashes into each mod's .modinfo and copies the mods into the
# Civ V MODS folder. For macOS and Linux; on Windows use install.ps1.
#
#   ./install.sh
#
# Set CIV5_USER_DIR if your Civ V user folder is somewhere else.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"

candidates=(
  "${CIV5_USER_DIR:-}"
  "$HOME/Documents/Aspyr/Sid Meier's Civilization 5"
  "$HOME/Library/Application Support/Sid Meier's Civilization 5"
  "$HOME/.local/share/Aspyr/Sid Meier's Civilization 5"
)
user_dir=""
for c in "${candidates[@]}"; do
  if [ -n "$c" ] && [ -d "$c" ]; then user_dir="$c"; break; fi
done
if [ -z "$user_dir" ]; then
  echo "Could not find the Civ V user folder. Run the game once, or set CIV5_USER_DIR." >&2
  exit 1
fi

md5_of() {
  if command -v md5 >/dev/null 2>&1; then md5 -q "$1"; else md5sum "$1" | cut -d' ' -f1; fi | tr 'a-f' 'A-F'
}

find "$here" -name '*.modinfo.template' -not -path '*/node_modules/*' | while read -r template; do
  src="$(dirname "$template")"
  name="$(sed -n 's:.*<Name>\([^<]*\)</Name>.*:\1:p' "$template" | head -1)"
  version="$(sed -n 's:.*<Mod [^>]*version="\([0-9]*\)".*:\1:p' "$template" | head -1)"
  mod_name="$name (v $version)"
  dest="$user_dir/MODS/$mod_name"
  mkdir -p "$dest"

  modinfo="$(cat "$template")"
  for f in "$src"/*; do
    case "$f" in *.template) continue ;; esac
    base="$(basename "$f")"
    cp "$f" "$dest/$base"
    modinfo="${modinfo//\{\{MD5:$base\}\}/$(md5_of "$f")}"
  done
  printf '%s\n' "$modinfo" > "$dest/$mod_name.modinfo"
  echo "Installed $mod_name to $dest"
done
