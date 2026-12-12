# Squeak

<img src="docs/icon.png" width="96" align="right" alt="Squeak icon">

Menu-bar battery readout for Logitech wireless devices on macOS, without G Hub.
Talks HID++ to Logitech receivers directly via IOKit. No G Hub, no Options+, no daemon.

Lists the first responding device on each matching USB interface, each with its battery `%` and charge state. Click one in the dropdown to favourite it as the menu-bar primary: its level shows as the icon (with a bolt when charging), and stays as a dimmed last-known reading while it's asleep or disconnected.

![Squeak in the menu bar](docs/menu-bar.png)

## Install

    Scripts/install.sh

Builds a release `.app`, copies it to `~/Applications`, and launches it. Re-run to update. Remove with `Scripts/uninstall.sh`.

Launch-at-login is off by default. Turn it on (and choose whether the percentage shows in the menu bar, plus how often the battery is polled) from the app's Settings window: click the menu-bar item and choose "Settings...".

The app is ad-hoc signed, so if Gatekeeper objects, right-click the app in `~/Applications` and choose Open once. No special permissions needed (reading battery over HID++ isn't Input Monitoring).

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
The favourite applies only during the current session.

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
