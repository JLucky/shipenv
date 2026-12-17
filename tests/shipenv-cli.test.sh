#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLI="$ROOT_DIR/bin/shipenv.mjs"

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

# 1. --help and --version
node "$CLI" --help | grep -Fq "shipenv"
node "$CLI" --version | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'

# 2. update --dry-run honors --pm
node "$CLI" update --pm pnpm --dry-run | grep -Fq "pnpm add -g github:JLucky/shipenv"
node "$CLI" update --pm npm --dry-run | grep -Fq "npm install -g github:JLucky/shipenv"
node "$CLI" update --pm bun --dry-run | grep -Fq "bun add -g github:JLucky/shipenv"

# 3. default init installs into target project (skipping network dep install)
project_dir="$tmpdir/app"
mkdir -p "$project_dir"
cat > "$project_dir/package.json" <<'JSON'
{
  "name": "shipenv-cli-test",
  "version": "1.0.0"
}
JSON
cat > "$project_dir/.dotenvx-sync-files" <<'EOF'
.env.development
.env.waffo
EOF

(cd "$project_dir" && node "$CLI" --no-install-dotenvx >/dev/null)

test -f "$project_dir/scripts/dotenvx-env-sync.sh"
grep -Fq '"env:seal"' "$project_dir/package.json"
grep -Fq '!.env.waffo.encrypted' "$project_dir/.gitignore"

# 4. explicit init <dir> also works
project_dir2="$tmpdir/app2"
mkdir -p "$project_dir2"
cat > "$project_dir2/package.json" <<'JSON'
{
  "name": "shipenv-cli-test-2",
  "version": "1.0.0"
}
JSON
node "$CLI" init "$project_dir2" --no-install-dotenvx >/dev/null
test -f "$project_dir2/scripts/dotenvx-env-sync.sh"

# 5. check subcommand runs in project directory
check_out="$(cd "$project_dir" && node "$CLI" check)"
printf '%s\n' "$check_out" | grep -Fq ".env.waffo"
