#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

Scripts/build_app.sh
dest="$HOME/Applications/Squeak.app"
mkdir -p "$HOME/Applications"
if [[ -e "$dest" || -L "$dest" ]]; then
    Scripts/uninstall.sh --update
fi
ditto .build/Squeak.app "$dest"
codesign --verify --strict "$dest"
open "$dest"
echo "Installed and launched $dest"
