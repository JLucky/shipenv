#!/usr/bin/env bash
set -euo pipefail

# The managed block ends with ".env*", which would otherwise swallow the
# project's own "!.env.<x>.example" rules — a later match wins in
# .gitignore. Installing must leave those templates tracked.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLER="$ROOT_DIR/scripts/install-dotenvx-sync.sh"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

project_dir="$tmpdir/project"
mkdir -p "$project_dir"

cat > "$project_dir/package.json" <<'JSON'
{
  "name": "gitignore-examples-test",
  "version": "1.0.0"
}
JSON

cat > "$project_dir/.gitignore" <<'GITIGNORE'
.env
.env.*
!.env.example
!.env.secrets.example
!.env.waffo.example
!.env.config-secrets.example
GITIGNORE

touch "$project_dir/.env.example" \
  "$project_dir/.env.secrets.example" \
  "$project_dir/.env.waffo.example" \
  "$project_dir/.env.config-secrets.example" \
  "$project_dir/.env.development"

cd "$project_dir"
git init -q .

bash "$INSTALLER" "$project_dir" >/dev/null

for f in .env.example .env.secrets.example .env.waffo.example .env.config-secrets.example; do
  if git check-ignore -q "$f"; then
    echo "expected $f to stay tracked, but it is ignored" >&2
    cat .gitignore >&2
    exit 1
  fi
done

# The plaintext env itself must still be ignored, the ciphertext allowed.
git check-ignore -q .env.development
if git check-ignore -q .env.development.encrypted; then
  echo "expected .env.development.encrypted to be allowed" >&2
  exit 1
fi
git check-ignore -q .env.keys
