# Squeak

<img src="docs/icon.png" width="96" align="right" alt="Squeak icon">

A native macOS menu bar battery indicator for the Logitech PRO X2 SUPERSTRIKE.
This fork of [APKiwi/Squeak](https://github.com/APKiwi/Squeak) starts at
`af8aaa87274cd734b2cde098c727e1d342ba8d43`. Modified 2026-12-12 for automatic
visibility, read-only USB queries and local installation. The original copyright
and GPLv3 license apply. Review upstream changes before integrating them.

## Using Squeak

The battery fills in proportion to the charge. A bolt indicates active charging.
Click the percentage to see the last reading and time, refresh manually
(**Jetzt aktualisieren**), toggle login launch (**Bei Anmeldung starten**) or
quit (**Squeak beenden**). Login launch is off by default and uses macOS
`SMAppService`. No separate service or saved device preference is needed.

An AppKit delegate owns the monitor independently of the visible status item.
With no reachable mouse, Squeak runs without a menu or Dock icon.
Open `~/Applications/Squeak.app` again to refresh or quit from a small window.
USB changes and system wake trigger a fresh scan. Only one scan runs at a time.
Polling pauses during system sleep.

## Install

    Scripts/install.sh

Builds a release app, copies it to `~/Applications`, and launches it.
Remove with `Scripts/uninstall.sh`.

## USB battery queries

Run `swift run --build-system native -c release squeakprobe list` for one read of the
model name, charge percentage, power state and transport. The PRO X2 SUPERSTRIKE
responds over LIGHTSPEED. Keep the mouse awake during this check.

Squeak opens only Logitech USB HID interfaces with primary usage page `0xFF00`.
It queries the first paired slot and direct USB address for the unified or legacy
battery feature and model name. HID++ output reports carry read requests.
Replies must match the request's slot, feature, function and software tag.
A transient BUSY acknowledgement can precede the actual reply.

Each scan acquires fresh handles and closes them after use. A temporary IOKit
registry reference distinguishes an attached receiver from a missing one.
Squeak does not request unit IDs, persist hardware identifiers or dump raw reports.

## Support

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/apkiwi)

## License

GPLv3. See [LICENSE](LICENSE).

Copyright (C) 2026 [APKiwi](https://github.com/APKiwi)

## Tests

Run `Scripts/test.sh -c release` with Swift Testing.
The Command Line Tools used for this fork include Swift Testing but lack XCTest.
The native SwiftPM backend also works around a Swift 6.4 Swift Build initialization error.

## Connection policy

`MousePresence` selects the SUPERSTRIKE by model name and prefers a USB cable
over the wireless receiver. It requests a reading every 300 seconds while online
and every 60 seconds when unreachable. A missing receiver clears its reading
immediately. With the receiver present, the last level stays dim for two minutes
from the first missed reply. A long system sleep expires an old reading.
A separate IOKit observer reports USB attachment and removal without opening
the input interfaces.
