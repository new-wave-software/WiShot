#!/usr/bin/env bash
# Local CI: secret scan, build, tests and a release bundle.
# Runs from the pre-push hook; GitHub Actions only publishes the site.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ -z "${DEVELOPER_DIR:-}" && "$(xcode-select -p 2>/dev/null)" == *CommandLineTools* \
      && -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer   # XCTest ships with Xcode
fi

echo "==> Secret scan (tracked files)"
"$ROOT/scripts/scan-secrets.sh" --all
echo "==> Build";  swift build
echo "==> Test";   swift test
echo "==> Bundle"; "$ROOT/scripts/bundle.sh"
echo "All checks passed."
