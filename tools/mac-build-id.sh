#!/usr/bin/env bash
# Shows or changes the build number the Mac version of Civ V reports in
# multiplayer. See "The Mac version gate" in the README.
#
#   tools/mac-build-id.sh status     show what the game will report
#   tools/mac-build-id.sh patch      report 403694, as Windows and Linux do
#   tools/mac-build-id.sh restore    put the original file back
#
# Set CIV5_APP if "Civilization V.app" is not in the default Steam library.
set -euo pipefail

WANTED=403694
default_app="$HOME/Library/Application Support/Steam/steamapps/common/Sid Meier's Civilization V/Civilization V.app"
app="${CIV5_APP:-$default_app}"
json="$app/Contents/AspyrAssets/global/String/App.json"
backup="$json.civ51-original"

if [ ! -f "$json" ]; then
  echo "Not found: $json" >&2
  echo "Set CIV5_APP to the path of Civilization V.app." >&2
  exit 1
fi

show() {
  echo "File: $json"
  grep -E '"App\.(Build|WinFileVersion|WinFileVersionStr)"' "$json" | tr -d '\r' | sed 's/^/  /'
  if grep -q "\"App.WinFileVersionStr\"[^\"]*\"[^\"]*($WANTED)\"" "$json"; then
    echo "Status: patched (reports $WANTED)"
  else
    echo "Status: original (reports the App.Build number)"
  fi
  if [ -f "$backup" ]; then echo "Backup: $backup"; else echo "Backup: none"; fi
}

case "${1:-status}" in
  status)
    show
    ;;
  patch)
    [ -f "$backup" ] || cp -p "$json" "$backup"
    tmp="$json.civ51-tmp"
    sed -E "s/(\"App\.WinFileVersionStr\"[^\"]*\")[^\"]*\"/\1{App.WinFileVersion} ($WANTED)\"/" "$backup" > "$tmp"
    if ! grep -q "($WANTED)" "$tmp"; then
      rm -f "$tmp"
      echo "The App.WinFileVersionStr line was not found; nothing changed." >&2
      exit 1
    fi
    mv "$tmp" "$json"
    show
    ;;
  restore)
    if [ ! -f "$backup" ]; then echo "No backup to restore." >&2; exit 1; fi
    cp -p "$backup" "$json"
    show
    ;;
  *)
    echo "usage: $0 status|patch|restore" >&2
    exit 2
    ;;
esac
