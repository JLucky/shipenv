#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC_SCRIPT="$ROOT_DIR/scripts/dotenvx-env-sync.sh"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

project_dir="$tmpdir/project"
mkdir -p "$project_dir"
cd "$project_dir"

# A file name with a dash makes dotenvx derive a key name that contains a
# dash as well. Sealing twice must not rotate that key, otherwise every
# other machine loses access to the file.
printf 'A=1\n' > .env.my-config

bash "$SYNC_SCRIPT" seal --files .env.my-config

private_key_before="$(grep '^DOTENV_PRIVATE_KEY_MY' .env.keys)"
public_key_before="$(grep '^DOTENV_PUBLIC_KEY' .env.my-config.encrypted)"

printf 'A=2\n' > .env.my-config
bash "$SYNC_SCRIPT" seal --files .env.my-config

private_key_after="$(grep '^DOTENV_PRIVATE_KEY_MY' .env.keys)"
public_key_after="$(grep '^DOTENV_PUBLIC_KEY' .env.my-config.encrypted)"

[ "$private_key_before" = "$private_key_after" ] || { echo "private key was rotated" >&2; exit 1; }
[ "$public_key_before" = "$public_key_after" ] || { echo "public key was rotated" >&2; exit 1; }
[ "$(grep -c '^DOTENV_PRIVATE_KEY_MY' .env.keys)" -eq 1 ] || { echo "duplicate key entries" >&2; exit 1; }
