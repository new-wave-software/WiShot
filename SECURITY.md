# Security

WiShot runs with the Screen Recording permission, outside the App Sandbox.

## Reporting a vulnerability

Please don't open a public issue. Use GitHub's
[private vulnerability reporting](../../security/advisories/new) for this
repository, or email **new.wave.software@pm.me**.

Include the WiShot and macOS versions, what an attacker could do, and steps to
reproduce it. You'll get a reply as soon as the report has been read, and credit
in the changelog when the fix ships unless you'd rather not be named.

## What WiShot does and doesn't do

- It makes no network connections.
- It captures the screen only when you start a capture. The image is kept in
  memory until you copy or save it, then written to the clipboard or to the
  file you chose, and nowhere else.
- Settings are stored in
  `~/Library/Preferences/com.new-wave-software.WiShot.plist`.
- The optional right Option hotkey runs `/usr/bin/hidutil` to remap right
  Option to F13 and writes
  `~/Library/LaunchAgents/com.new-wave-software.WiShot.keyremap.plist` so the
  remap survives a reboot. Turning the switch off removes both. WiShot installs
  no event tap and reads no keystrokes outside its own overlay.
- Only the latest release gets fixes.
