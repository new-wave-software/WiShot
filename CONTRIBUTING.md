# Contributing to WiShot

Bug reports and feature ideas are welcome. Please send them as
[issues](../../issues), not pull requests: We do not accept pull requests,
and ones that are opened will be closed without review. If you've already
worked out a fix, describe it in the issue (a link to your fork or a patch is
fine) and it will be picked up from there.

## Reporting a bug

Open an [issue](../../issues) and include:

- what you were doing and what went wrong
- what you expected instead
- steps to reproduce, and whether it happens every time
- the WiShot version (menu-bar icon → About WiShot), the macOS version, your Mac
  model, and how many displays you use and their scaling

A screenshot or short screen recording helps for anything visual. Check that it
shows nothing you'd rather keep private.

## Suggesting a feature or a change

Open an [issue](../../issues) describing what you'd like WiShot to do and the
problem it solves for you. Suggestions have to fit the
[rules below](#rules-a-change-has-to-follow); for example, anything that needs a
second permission or a network call won't be taken.

## Building and testing

The source is here to read, build and fork.

You need Xcode 15.3 or later and macOS 14 or later. Run everything from the
repository root:

```bash
swift build                # debug build
swift test                 # unit and offscreen UI tests
./scripts/bundle.sh        # release build -> build/WiShot.app
./scripts/make-dmg.sh --dev  # DMG for your own Mac -> build/WiShot-<version>-dev.dmg
```

`swift test` needs XCTest, which ships with Xcode. If `xcode-select -p` points
at the Command Line Tools, run
`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test`.

GitHub Actions only publishes `site/` to GitHub Pages. Everything else runs
on the maintainer's Mac:

```bash
./scripts/install-hooks.sh     # once per clone: secret scan on commit, scan + checks on push
./scripts/check.sh             # local CI: secret scan, build, tests, bundle
./scripts/scan-secrets.sh --all  # scan every tracked file for secrets and private data
./scripts/deploy-firebase.sh   # deploy site/ to Firebase Hosting with your own `firebase login`
```

Signing identities, the notary profile and the Firebase project id live in the
git-ignored `Config/Local.env`, never in the repository or in GitHub.

A fresh clone builds ad-hoc signed with no setup. `make-dmg.sh` without
`--dev` makes a release, which is always Developer ID signed and notarized; the
README explains the two settings it needs.

## How the code is organized

- `Sources/WiShotCore/` holds pure value types and logic: selection geometry,
  toolbar layout, the annotation document with undo/redo, rendering, image
  composition, key commands and settings. It has unit tests in
  `Tests/WiShotCoreTests/`.
- `Sources/WiShot/` is the AppKit app: status item, global hotkey, screen
  capture, the overlay window and view, toolbars and Preferences.
  `Tests/WiShotAppTests/` drives the overlay offscreen with synthetic mouse and
  key events.

When you add behavior, put the decision in `WiShotCore` with tests and keep the
AppKit code that applies it thin.

## Rules a change has to follow

- **One permission.** WiShot asks for Screen Recording and nothing else. The
  right Option hotkey uses `hidutil` so that it needs neither Accessibility nor
  Input Monitoring.
- **No network calls.** No uploads, analytics, crash reporting or update checks.
- **No dependencies.** System frameworks only; `Package.swift` lists no
  packages.
- **No private APIs.**
- **Logic in `WiShotCore`, with tests.** `WiShotCore` must not depend on the
  app target.

## License

WiShot is licensed under the [GNU General Public License v3.0](LICENSE).
