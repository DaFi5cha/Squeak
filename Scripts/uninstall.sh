#!/usr/bin/env bash
set -euo pipefail

app="$HOME/Applications/Squeak.app"
bundle="local.squeak.superstrike"
if [[ -L "$app" || ( -e "$app" && "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" != "$bundle" ) ]]; then
    echo "Refusing to remove an unrelated app or symbolic link at $app" >&2
    exit 1
fi

if [[ -d "$app" ]]; then
    while read -r pid path; do
        if [[ "$path" == "$app/Contents/MacOS/Squeak" ]]; then
            kill -TERM "$pid"
        fi
    done < <(ps -U "$(id -un)" -o pid=,comm=)
    rm -rf "$app"
fi
if [[ "${1:-}" != --update ]]; then
    defaults delete "$bundle" 2>/dev/null || true
    echo "Removed $app"
fi
