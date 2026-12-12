#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# With standalone Command Line Tools, native SwiftPM omits the Testing framework path.
dev="$(xcode-select -p)/Library/Developer"
if [[ -d "$dev/Frameworks/Testing.framework" ]]; then
    set -- -Xswiftc "-F$dev/Frameworks" -Xswiftc "-L$dev/usr/lib" \
        -Xlinker -rpath -Xlinker "$dev/Frameworks" -Xlinker -rpath -Xlinker "$dev/usr/lib" "$@"
fi
swift test --build-system native --disable-xctest "$@"
