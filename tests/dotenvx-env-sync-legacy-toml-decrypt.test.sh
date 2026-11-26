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
[vars]
API_BASE = "https://example.com"
TOML

# Reproduce the legacy line-based ciphertext: before wrangler.toml switched
# to full-file encryption the file content was encrypted as if it was a .env
# file. dotenvx therefore still has to be able to decrypt it.
cp wrangler.toml .env.WRANGLER_TOML
npx -y @dotenvx/dotenvx@latest encrypt -f .env.WRANGLER_TOML -fk .env.keys >/dev/null 2>&1
mv .env.WRANGLER_TOML wrangler.toml.encrypted
rm wrangler.toml

# The legacy ciphertext must be line based, not a full-file payload.
if grep -Fq 'DOTENVX_SYNC_FILE__' wrangler.toml.encrypted; then
  echo "expected a legacy line-based ciphertext" >&2
  exit 1
fi

# The current script must still decrypt a legacy line-based ciphertext.
bash "$SYNC_SCRIPT" unseal --force --files wrangler.toml

test -f wrangler.toml
grep -Eq '^name *= *"demo"$' wrangler.toml
grep -Eq '^API_BASE *= *"https://example.com"$' wrangler.toml

# Sealing again must upgrade the ciphertext to the full-file format without
# rotating the key.
public_key_before="$(grep -o 'DOTENV_PUBLIC_KEY_WRANGLER_TOML=.*' wrangler.toml.encrypted)"
private_key_before="$(grep -o 'DOTENV_PRIVATE_KEY_WRANGLER_TOML=.*' .env.keys)"

bash "$SYNC_SCRIPT" seal --files wrangler.toml

public_key_after="$(grep -o 'DOTENV_PUBLIC_KEY_WRANGLER_TOML=.*' wrangler.toml.encrypted)"
private_key_after="$(grep -o 'DOTENV_PRIVATE_KEY_WRANGLER_TOML=.*' .env.keys)"

[ "$public_key_before" = "$public_key_after" ] || { echo "public key was rotated" >&2; exit 1; }
[ "$private_key_before" = "$private_key_after" ] || { echo "private key was rotated" >&2; exit 1; }
[ "$(grep -c 'DOTENV_PRIVATE_KEY_WRANGLER_TOML=' .env.keys)" -eq 1 ] || { echo "duplicate key entries" >&2; exit 1; }

if ! grep -Fq 'DOTENVX_SYNC_FILE__' wrangler.toml.encrypted; then
  echo "expected the ciphertext to be upgraded to the full-file format" >&2
  exit 1
fi
