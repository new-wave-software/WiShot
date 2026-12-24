#!/usr/bin/env bash
# Deploys site/ to Firebase Hosting from this Mac, with your own `firebase login`.
# No credentials live in the repository or in GitHub.
#
# Needs, once:
#   brew install firebase-cli && firebase login
#   FIREBASE_PROJECT=<project id> in the git-ignored Config/Local.env
#   (or in the environment, which wins)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ENV_PROJECT="${FIREBASE_PROJECT:-}"
if [[ -f Config/Local.env ]]; then
  FIREBASE_PROJECT="$(sed -n 's/^FIREBASE_PROJECT=//p' Config/Local.env | tail -1)"
fi
[[ -n "$ENV_PROJECT" ]] && FIREBASE_PROJECT="$ENV_PROJECT"
if [[ -z "${FIREBASE_PROJECT:-}" ]]; then
  echo "Set FIREBASE_PROJECT in Config/Local.env or the environment." >&2
  exit 1
fi
command -v firebase >/dev/null || { echo "firebase CLI not found (brew install firebase-cli)." >&2; exit 1; }

if [[ -n "$(git status --porcelain -- site firebase.json)" ]]; then
  echo "Warning: site/ or firebase.json has uncommitted changes; deploying them as they are." >&2
fi

echo "==> Secret scan (site/)"
"$ROOT/scripts/scan-secrets.sh" --paths site firebase.json

firebase deploy --only hosting --project "$FIREBASE_PROJECT" --non-interactive
