#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC_SCRIPT="$ROOT_DIR/scripts/dotenvx-env-sync.sh"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

project_dir="$tmpdir/project"
mkdir -p "$project_dir"
cd "$project_dir"

cat > wrangler.toml <<'TOML'
name = "demo"
[[kv_namespaces]]
binding = "KV"
id = "plaintext-database-id"
[vars]
LIST = [
  "first",
  "second",
]
API_BASE = "https://example.com"
TOML

bash "$SYNC_SCRIPT" seal
test -f wrangler.toml.encrypted

# The whole TOML file must be encrypted as one payload. A line-based
# encryption would leave the array items and the database id in plaintext.
if grep -Fq 'plaintext-database-id' wrangler.toml.encrypted; then
  echo "wrangler.toml.encrypted must not contain the raw database id" >&2
  exit 1
fi
if grep -Fq 'first' wrangler.toml.encrypted; then
  echo "wrangler.toml.encrypted must not contain raw array items" >&2
  exit 1
fi
if grep -Fq 'https://example.com' wrangler.toml.encrypted; then
  echo "wrangler.toml.encrypted must not contain the raw app URL" >&2
  exit 1
fi
if grep -Fq 'KV' wrangler.toml.encrypted; then
  echo "wrangler.toml.encrypted must not contain raw binding values" >&2
  exit 1
fi

# The round trip must restore the file byte for byte.
cp wrangler.toml original.toml
rm wrangler.toml
bash "$SYNC_SCRIPT" unseal --force

if ! cmp -s original.toml wrangler.toml; then
  echo "wrangler.toml was not restored byte for byte" >&2
  diff original.toml wrangler.toml >&2 || true
  exit 1
fi
