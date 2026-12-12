# Squeak

<img src="docs/icon.png" width="96" align="right" alt="Squeak icon">

A native macOS menu bar battery indicator for the Logitech PRO X2 SUPERSTRIKE.
This fork of [APKiwi/Squeak](https://github.com/APKiwi/Squeak) starts at
`af8aaa87274cd734b2cde098c727e1d342ba8d43`. Modified 2026-12-12 for automatic
visibility, read-only USB queries and local installation. The original copyright
and GPLv3 license apply. Review upstream changes before integrating them.

## Using Squeak

The menu bar shows a mouse silhouette and the battery percentage. The mouse
fills from the bottom up, with a clear gap around the scroll wheel even at
100%. A bolt appears beside the mouse during active charging. AppKit adapts
the monochrome icon to light and dark menu bars.

Click the percentage to see the last reading and time, refresh manually
(**Jetzt aktualisieren**), toggle login launch (**Bei Anmeldung starten**) or
quit (**Squeak beenden**). Login launch is off by default and uses macOS
`SMAppService`. No separate service or saved device preference is needed.

An AppKit delegate owns the monitor independently of the visible status item.
With no reachable mouse, Squeak runs without a menu or Dock icon.
Open `~/Applications/Squeak.app` again to refresh or quit from a small window.
USB changes and system wake trigger a fresh scan. When a receiver has enumerated
before the wireless link is ready, Squeak retries once after two seconds.
Only one scan runs at a time. Polling pauses during system sleep.

## Connection policy

`MousePresence` selects the SUPERSTRIKE by model name and prefers a USB cable
over the wireless receiver. It requests a reading every 300 seconds while online
and every 60 seconds when unreachable. A missing receiver clears its reading
immediately. With the receiver present, the last level stays dim for two minutes
from the first missed reply. A long system sleep expires an old reading.
A separate IOKit observer reports USB attachment and removal without opening
the input interfaces.

## Build and install

Use macOS 14 or newer and Swift 6 with Swift Testing. This fork was built on
Apple silicon with macOS 27.0.1, the macOS 27.0 SDK and Swift 6.4
(`swiftlang-6.4.0.34.1`). The standalone Command Line Tools suffice.
The scripts use the native SwiftPM backend because the default Swift Build
backend failed to initialize here. Swift 6.4 warns that the native backend
is deprecated. The test script supplies the path to the bundled Testing framework.

```sh
git clone --branch v1.0.1-custom https://github.com/DaFi5cha/Squeak.git
cd Squeak
git remote add upstream https://github.com/APKiwi/Squeak.git
git remote set-url --push upstream DISABLED
Scripts/test.sh -c release
Scripts/install.sh
```

`Scripts/build_app.sh` alone builds and ad-hoc signs `.build/Squeak.app`.
The installer builds, verifies, copies to `~/Applications/Squeak.app` and
launches the copy. The app runs independently of the checkout. The signed
property list records the Git revision and marks uncommitted builds with
`-dirty`. Compare the first two outputs below for a clean installation.

```sh
git rev-parse HEAD
plutil -extract SqueakRevision raw ~/Applications/Squeak.app/Contents/Info.plist
codesign --verify --strict --verbose=2 ~/Applications/Squeak.app
```

The tag pins source and scripts. Release builds omit debug records containing local paths
and object file timestamps. Compare builds with the same toolchain and architecture.
No certificate, administrator privileges, notarization,
Gatekeeper changes or third-party Swift packages are needed for this local build.
The app has no sandbox entitlement, network client, telemetry or update service.
The build and install scripts never invoke the optional upstream certificate script.

## Uninstall

If enabled, turn off **Bei Anmeldung starten** in the menu first. Run
`Scripts/uninstall.sh` to stop the installed app and remove the bundle and its
preferences. Without a checkout, quit Squeak and move `~/Applications/Squeak.app`
to the Trash. The app installs no launch agent or daemon.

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

## License

GPLv3. See [LICENSE](LICENSE). The app bundle includes a copy.
The complete modified source and build scripts are available in
[this fork](https://github.com/DaFi5cha/Squeak).

Copyright (C) 2026 [APKiwi](https://github.com/APKiwi)
[Support the original author](https://ko-fi.com/apkiwi)
