#!/usr/bin/env bash
set -euo pipefail

# Commented env-style lines are encrypted on seal and restored on unseal.
# The restore must be byte-exact: the placeholder stores the original line
# verbatim, so spacing ("# KEY=v" vs "#KEY=v"), alignment padding and
# trailing notes survive a seal/unseal round trip.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC_SCRIPT="$ROOT_DIR/scripts/dotenvx-env-sync.sh"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

project_dir="$tmpdir/project"
mkdir -p "$project_dir"
cd "$project_dir"

cat > .env.development <<'ENV'
# ShipAny-style header comment
#VITE_ROBOTS_NOINDEX=false
# WAFFO_WEBHOOK_PUBLIC_KEY=
# DATABASE_AUTH_TOKEN=                # Turso auth token (required for turso)
# Unset = plaintext storage. Once set, keep it stable
AUTH_SECRET=real-value
ENV

cp .env.development .env.development.expected

bash "$SYNC_SCRIPT" seal --files .env.development
test -f .env.development.encrypted

if grep -Fq 'VITE_ROBOTS_NOINDEX' .env.development.encrypted; then
  echo "commented env line was left in plaintext in the encrypted file" >&2
  exit 1
fi

rm .env.development
bash "$SYNC_SCRIPT" unseal --files .env.development

if ! cmp -s .env.development.expected .env.development; then
  echo "commented lines did not round-trip byte-exactly" >&2
  diff .env.development.expected .env.development >&2 || true
  exit 1
fi

# A second round trip must not drift either.
bash "$SYNC_SCRIPT" seal --files .env.development
rm .env.development
bash "$SYNC_SCRIPT" unseal --files .env.development
cmp -s .env.development.expected .env.development
