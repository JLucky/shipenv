#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC_SCRIPT="$ROOT_DIR/scripts/dotenvx-env-sync.sh"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

project_dir="$tmpdir/project"
mkdir -p "$project_dir/apps/web"
cd "$project_dir"

printf 'NESTED=value\n' > apps/web/.env.production
printf 'ROOT=value\n' > .env.production

bash "$SYNC_SCRIPT" seal --files "apps/web/.env.production,.env.production"

test -f apps/web/.env.production.encrypted
test -f .env.production.encrypted
test -f .env.keys

# Files that share a base name but live in different directories must not
# share a dotenvx key, otherwise one file would overwrite the other.
if grep -Eq '^DOTENV_PRIVATE_KEY_APPS__WEB_PRODUCTION=' .env.keys; then
  :
else
  echo "expected a dedicated key for the nested env file" >&2
  grep -o 'DOTENV_PRIVATE_KEY[A-Z_]*' .env.keys >&2
  exit 1
fi
if grep -Eq '^DOTENV_PRIVATE_KEY_PRODUCTION=' .env.keys; then
  :
else
  echo "expected the historical key for the root env file" >&2
  exit 1
fi

rm apps/web/.env.production .env.production
bash "$SYNC_SCRIPT" unseal --force --files "apps/web/.env.production,.env.production"

grep -Fxq 'NESTED=value' apps/web/.env.production
grep -Fxq 'ROOT=value' .env.production
