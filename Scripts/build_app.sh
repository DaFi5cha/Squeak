#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build --build-system native -c release --product Squeak -debug-info-format none
app=".build/Squeak.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/Squeak "$app/Contents/MacOS/"
cp Info.plist "$app/Contents/"
cp AppIcon.icns LICENSE "$app/Contents/Resources/"

revision="$(git rev-parse --verify HEAD)"
if [[ -n "$(git status --porcelain --untracked-files=normal)" ]]; then
    revision="$revision-dirty"
fi
plutil -insert SqueakRevision -string "$revision" "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
echo "Built $app ($revision)"
