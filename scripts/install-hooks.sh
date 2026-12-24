#!/usr/bin/env bash
# Points git at the repository's hooks in .githooks (secret scan on commit,
# secret scan and local CI on push). Run once per clone.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
chmod +x .githooks/* scripts/*.sh
git config core.hooksPath .githooks
echo "Hooks installed: $(git config core.hooksPath)"
command -v gitleaks >/dev/null || echo "Tip: brew install gitleaks for a deeper scan."
