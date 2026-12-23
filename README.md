<img src="Resources/AppIcon.png" alt="WiShot icon" width="128" height="128">

# WiShot

[![CI](https://github.com/new-wave-software/WiShot/actions/workflows/ci.yml/badge.svg)](https://github.com/new-wave-software/WiShot/actions/workflows/ci.yml)
[![License: GPL v3](https://img.shields.io/badge/license-GPLv3-blue.svg)](LICENSE)

A screenshot and annotation tool for macOS, written in Swift with no
dependencies beyond the system frameworks.

Press **⇧⌘9**: the screen dims, drag over an area. One icon rail next to the
selection offers Pen, Line, Arrow, Rectangle, Marker and Text, three colors
(red, green, blue), then Undo, Save and Copy. Hover a button to see its name
and hotkey; Esc closes the overlay.

## Requirements

- macOS 14 Sonoma or later
- The **Screen Recording** permission. It's the only permission WiShot asks
  for: macOS requires it to capture the area you select.

## Privacy

WiShot makes no network connections: no uploads, analytics, crash reporting or
accounts. Screenshots go to the clipboard or to the folder you choose, and
nowhere else.

## Install

Download the latest `WiShot-<version>.dmg` from
[Releases](../../releases), open it and drag WiShot to Applications.

If the build isn't notarized, macOS blocks it on first launch. Open
**System Settings → Privacy & Security**, scroll down and click **Open Anyway**
next to the WiShot message. Or run:

```bash
xattr -dr com.apple.quarantine /Applications/WiShot.app
```

On first capture, macOS asks for Screen Recording access. Turn WiShot on in
**System Settings → Privacy & Security → Screen & System Audio Recording**,
then relaunch it once.

## Using WiShot

Change the hotkey, quick-save folder and launch-at-login in **Preferences…**
from the menu-bar icon. A quick tap on the **right Command** key, on its own,
also starts a capture (on by default; right ⌘ keeps working in shortcuts like
⌘C, and WiShot tells you about it on first launch). **Use the right Option key as the hotkey** remaps right
Option to F13 at the system level with `hidutil` (no Accessibility permission
needed) and installs a small LaunchAgent so the remap survives reboots; turn the
switch off to restore the key. `open wishot://capture` starts a capture from the
command line.

| Action | Keys |
| --- | --- |
| Start capture | ⇧⌘9, a tap on right ⌘, or a single tap on right Option (Preferences) |
| Pen / Line / Arrow / Rectangle / Marker / Text | P / L / A / R / M / T (again to drop the tool) |
| Copy | ⌘C or Return |
| Save as… / Quick save | ⌘S / ⇧⌘S |
| Select whole screen | ⌘A |
| Undo / Redo | ⌘Z / ⇧⌘Z |
| Move / resize selection | arrows / ⇧ + arrows (⌥ = 10 px) |
| Cancel | Esc |

Right-click drops the active tool, or closes the overlay when nothing is
selected. While typing with the Text tool, the scroll wheel changes the font
size and Option+Return inserts a new line.

Uploading, sharing links, printing and online editing are intentionally left
out: WiShot keeps your screenshots on your Mac.

## Building from source

You need Xcode 15.3 or later (Swift 5.10+). The tests use XCTest, which ships
with Xcode, not with the standalone Command Line Tools.

```bash
git clone https://github.com/new-wave-software/WiShot.git
cd WiShot

./scripts/bundle.sh            # release build -> build/WiShot.app
open build/WiShot.app

swift test                     # unit and offscreen UI tests

./scripts/make-dmg.sh --dev    # DMG for your own Mac -> build/WiShot-<version>-dev.dmg
```

A fresh clone builds as is, ad-hoc signed. `make-dmg.sh --skip-build` repackages
an existing `build/WiShot.app` (it combines with `--dev`).

Without `--dev` the script makes a release, `build/WiShot-<version>.dmg`, which
is always signed with a Developer ID and notarized. It checks both settings
before building and stops if either is missing or is not the real thing:

```bash
SIGN_ID="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=my-keychain-profile \
./scripts/make-dmg.sh
```

`NOTARY_PROFILE` names credentials saved with
`xcrun notarytool store-credentials <profile>`. Both values can also go in a
git-ignored `Config/Local.env`, as `SIGN_ID=…` and `NOTARY_PROFILE=…` lines;
the environment wins over the file.

An ad-hoc signed build gets a new code signature every time you rebuild, so
macOS may ask for Screen Recording again. Signing with a stable identity
(`SIGN_ID=… ./scripts/bundle.sh`) avoids this.

## Project layout

```
Sources/WiShotCore      Pure logic: geometry, toolbar layout, annotations, renderer, composer, settings (unit-tested)
Sources/WiShot          AppKit app: status item, hotkey, screen grab, overlay, toolbars, preferences
Tests/WiShotCoreTests   Unit tests
Tests/WiShotAppTests    Offscreen overlay UI tests (synthetic mouse and key events)
scripts/                App bundle, DMG packaging and icon generation
```

## Contributing

Bug reports and feature ideas are welcome as [issues](../../issues). Please
don't open pull requests: We do not accept them. See
[CONTRIBUTING.md](CONTRIBUTING.md) for how to report a problem, how the code is
organized and the rules a change has to follow, and
[CHANGELOG.md](CHANGELOG.md) for what's new. To report a security problem
privately, see [SECURITY.md](SECURITY.md).

## License

WiShot is free software, licensed under the [GNU General Public License v3.0](LICENSE).
Copyright © 2026 New Wave Software.
