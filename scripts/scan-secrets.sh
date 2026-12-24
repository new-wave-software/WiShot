#!/usr/bin/env bash
# Looks for secrets and private data before they leave this Mac.
#
#   scan-secrets.sh --staged          what `git commit` is about to record (pre-commit hook)
#   scan-secrets.sh --range A..B      lines added and commit emails in A..B (pre-push hook)
#   scan-secrets.sh --all             every tracked file
#   scan-secrets.sh --paths P...      the given files or folders
#
# Flags private keys, tokens, cloud credentials, service-account and personal
# email addresses, home-folder paths and files that must stay local.
# A line containing "scan-secrets: allow" is skipped; further allowed patterns
# (extended regex, one per line) can go in the git-ignored .scan-allow.local.
# Uses gitleaks too when it is installed. Exits 1 on any finding.
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
SELF="scripts/scan-secrets.sh"

MODE="${1:---staged}"; shift || true
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
LINES="$TMP/lines"     # path<TAB>text, one per added line
FILES="$TMP/files"     # paths that are part of the change
: >"$LINES"; : >"$FILES"

# Turns `git diff` output into path<TAB>added-line records.
diff_to_lines() {
  awk '/^\+\+\+ /{p=substr($0,7); next} /^\+/{print p "\t" substr($0,2)}'
}
files_to_lines() {
  while IFS= read -r f; do
    [[ -f "$f" ]] || continue
    grep -Iq . "$f" 2>/dev/null || continue          # skip binary and empty files
    awk -v p="$f" '{print p "\t" $0}' "$f"
  done
}

case "$MODE" in
  --staged)
    git diff --cached --name-only --diff-filter=ACMR >"$FILES"
    git diff --cached -U0 --no-color --diff-filter=ACMR | diff_to_lines >"$LINES" ;;
  --range)
    RANGE="$1"
    git diff --name-only --diff-filter=ACMR "$RANGE" >"$FILES"
    git diff -U0 --no-color --diff-filter=ACMR "$RANGE" | diff_to_lines >"$LINES" ;;
  --all)
    git ls-files >"$FILES"
    files_to_lines <"$FILES" >"$LINES" ;;
  --paths)
    git ls-files --cached --others --exclude-standard -- "$@" >"$FILES"
    files_to_lines <"$FILES" >"$LINES" ;;
  *) echo "usage: $0 [--staged | --range A..B | --all | --paths P...]" >&2; exit 2 ;;
esac

FOUND=0
report() { echo "  $1"; FOUND=1; }

# 1. Files that must never be committed.
BAD_FILES='(^|/)(\.env(\..*)?|\.envrc|Local\.env|\.firebaserc|\.netrc|\.npmrc|id_(rsa|ed25519|ecdsa)|.*service-account.*\.json|.*credentials.*\.json|.*\.(p12|pem|key|cer|mobileprovision|provisionprofile|keychain(-db)?))$'
if grep -Eq "$BAD_FILES" "$FILES"; then
  echo "Files that must stay local:"
  grep -E "$BAD_FILES" "$FILES" | while read -r f; do report "$f"; done
fi

# 2. Secrets and private data in added lines.
ALLOW_LOCAL=".scan-allow.local"
awk -F'\t' -v s="$SELF" '$1 != s' "$LINES" | grep -v -F 'scan-secrets: allow' >"$TMP/scan" || true
if [[ -s "$ALLOW_LOCAL" ]]; then
  grep -v -E -f <(grep -v '^[[:space:]]*\(#\|$\)' "$ALLOW_LOCAL") "$TMP/scan" >"$TMP/scan2" || true
  mv "$TMP/scan2" "$TMP/scan"
fi

check() {   # label, extended regex, [i for case-insensitive]
  local flags=-E; [[ "${3:-}" == i ]] && flags=-Ei
  local hits; hits="$(grep $flags -- "$2" "$TMP/scan" || true)"
  [[ -z "$hits" ]] && return 0
  echo "$1:"
  while IFS=$'\t' read -r path text; do
    report "$path: $(echo "$text" | sed -E 's/^[[:space:]]+//' | cut -c1-120)"
  done <<<"$hits"
}

check "Private key"            '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----'
check "AWS access key"         'AKIA[0-9A-Z]{16}'
check "Google API key"         'AIza[0-9A-Za-z_-]{35}'
check "GitHub token"           '(gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{20,})'
check "Slack token"            'xox[abprs]-[A-Za-z0-9-]{10,}'
check "API secret key"         '(sk-(ant-)?[A-Za-z0-9_-]{20,}|sk_live_[A-Za-z0-9]{20,})'
check "Service-account key"    '"(private_key|private_key_id|client_secret)"[[:space:]]*:'
check "Cloud service account"  '[A-Za-z0-9-]+@[A-Za-z0-9-]+\.iam\.gserviceaccount\.com'
check "Cloud project number"   'projects/[0-9]{6,}/'
check "Hard-coded credential"  '(password|passwd|secret|token|api[_-]?key)[A-Za-z_]*["'"'"']?[[:space:]]*[:=][[:space:]]*["'"'"'][^"'"'"'[:space:]$]{8,}["'"'"']' i
check "Home-folder path"       '/(Users|home)/[A-Za-z0-9._-]+/'

# Email addresses: only the repository's own commit identity and no-reply ones.
SELF_EMAIL="$(git config user.email || true)"
EMAIL_RE='[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}'
OK_EMAIL='(noreply@(github|anthropic)\.com|@users\.noreply\.github\.com|@example\.(com|org|net)|\.iam\.gserviceaccount\.com|@[0-9]+x\.(png|jpg|jpeg|gif|svg|webp|pdf))$'
emails="$( (grep -oE "$EMAIL_RE" "$TMP/scan" 2>/dev/null || true) | sort -u)"
bad_emails=""
while IFS= read -r e; do
  [[ -z "$e" ]] && continue
  [[ -n "$SELF_EMAIL" && "$e" == "$SELF_EMAIL" ]] && continue
  echo "$e" | grep -Eq "$OK_EMAIL" && continue
  bad_emails+="$e"$'\n'
done <<<"$emails"
if [[ -n "$bad_emails" ]]; then
  echo "Email addresses (only $SELF_EMAIL and no-reply ones are allowed):"
  while IFS= read -r e; do [[ -n "$e" ]] && report "$e"; done <<<"$bad_emails"
fi

# 3. Identities on the commits being pushed.
if [[ "$MODE" == --range ]]; then
  ids="$(git log --format='%an <%ae>%n%cn <%ce>' "$RANGE" | sort -u)"
  bad_ids=""
  while IFS= read -r id; do
    e="${id##*<}"; e="${e%>}"
    [[ -n "$SELF_EMAIL" && "$e" == "$SELF_EMAIL" ]] && continue
    echo "$e" | grep -Eq '^noreply@github\.com$|@users\.noreply\.github\.com$' && continue
    bad_ids+="$id"$'\n'
  done <<<"$ids"
  if [[ -n "$bad_ids" ]]; then
    echo "Commits with an unexpected author or committer:"
    while IFS= read -r id; do [[ -n "$id" ]] && report "$id"; done <<<"$bad_ids"
  fi
fi

# 4. gitleaks, when installed, for the patterns above miss.
if command -v gitleaks >/dev/null; then
  case "$MODE" in
    --staged) gitleaks git --staged --no-banner --redact -v >/dev/null 2>"$TMP/gl" || { cat "$TMP/gl"; FOUND=1; } ;;
    --range)  gitleaks git --log-opts="$RANGE" --no-banner --redact >/dev/null 2>"$TMP/gl" || { cat "$TMP/gl"; FOUND=1; } ;;
    *)        gitleaks dir --no-banner --redact . >/dev/null 2>"$TMP/gl" || { cat "$TMP/gl"; FOUND=1; } ;;
  esac
fi

if [[ "$FOUND" == 1 ]]; then
  cat >&2 <<'EOF'

Blocked: the change above may expose secrets or private data.
Remove it, move it to a git-ignored file (Config/Local.env), or, if it is
meant to be public, add "scan-secrets: allow" to the line.
EOF
  exit 1
fi
echo "Secret scan: clean."
