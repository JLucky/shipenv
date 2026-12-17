# [中文](README.md) | [English](README.en.md)

# shipenv

`shipenv` provides reusable scripts to quickly enable a `dotenvx` workflow in any project: keep plaintext files local and sync encrypted files through Git. By default it manages `.env.development`, `.env.production`, `wrangler.toml`, and `wrangler.jsonc`.

## Repository Contents

- `bin/shipenv.mjs`: global / `npx` CLI entrypoint (enables `--install-dotenvx` by default)
- `scripts/install-dotenvx-sync.sh`: one-command installer (copies script, updates `package.json`, updates `.gitignore`)
- `scripts/dotenvx-env-sync.sh`: encrypt / decrypt / status checks

## Quick Install (Recommended: CLI)

**Option A: Install globally once per machine, then one word in any project**

```bash
# Once per machine (npm install -g / bun add -g also work)
pnpm add -g github:JLucky/shipenv

# In any project root:
shipenv

# Update global shipenv when upstream changes:
shipenv update
```

**Option B: Zero-install one-off**

```bash
npx github:JLucky/shipenv
```

> The CLI installs `@dotenvx/dotenvx` into devDependencies by default; pass `--no-install-dotenvx` to skip. You can also run `shipenv seal`, `shipenv unseal`, or `shipenv check` directly.

## Alternative: `curl | bash` Install

```bash
curl --retry 3 --connect-timeout 10 --max-time 60 -fsSL \
  https://raw.githubusercontent.com/JLucky/shipenv/main/scripts/install-dotenvx-sync.sh | bash -s -- .
```

Optional: install `@dotenvx/dotenvx` into your current project as dev dependency during setup:

```bash
curl --retry 3 --connect-timeout 10 --max-time 60 -fsSL \
  https://raw.githubusercontent.com/JLucky/shipenv/main/scripts/install-dotenvx-sync.sh | bash -s -- . --install-dotenvx
```

The installer now bundles `dotenvx-env-sync.sh`, so `curl | bash` only needs this single remote download.

## What gets added automatically

- Script: `scripts/dotenvx-env-sync.sh`
- `package.json` scripts:
  - `env:check`
  - `env:check:all`
  - `env:seal`
  - `env:seal:all`
  - `env:unseal`
  - `env:unseal:force`
  - `env:unseal:all`
  - `env:unseal:all:force`
- `.gitignore` rules for dotenvx sync (allow encrypted files, exclude `.env.keys`)

## Daily Workflow

```bash
# 1) Update local plaintext env / wrangler files on your machine

# 2) Generate/update encrypted files
bun run env:seal

# 3) Commit encrypted files
git add *.encrypted
git commit -m "chore: update encrypted env files"

# 4) On another machine, restore local plaintext after pulling
bun run env:unseal
```

Overwrite existing local plaintext files if needed:

```bash
bun run env:unseal:force
```

## Choosing Which Files to Manage

`dotenvx-env-sync.sh` supports 5-level precedence:

1. `--all-env` (all local `.env` / `.env.*`, while skipping `*.encrypted`, `*.example`, `.env.keys`)
2. `--files`
3. `DOTENVX_SYNC_FILES` environment variable
4. project-root `.dotenvx-sync-files`
5. defaults: `.env.development`, `.env.production`, `wrangler.toml`, `wrangler.jsonc`

### Example: explicit file names

```bash
bun run env:seal -- --files ".env,.env.dev,.env.prod,wrangler.toml,wrangler.jsonc"
bun run env:unseal -- --files ".env,.env.dev,.env.prod,wrangler.toml,wrangler.jsonc"
```

### Files in subdirectories

Both `--files` and `.dotenvx-sync-files` accept paths:

```bash
bun run env:seal -- --files "apps/web/.env.production,apps/api/.env.production"
```

Files that share a base name but live in different directories get their own
key (for example `DOTENV_PRIVATE_KEY_APPS__WEB_PRODUCTION`), so they never
overwrite each other.

Note that `--all-env` only scans the project root and does not recurse into
subdirectories. Nested files have to be listed explicitly.

### Example: team-wide fixed config

Create `.dotenvx-sync-files`:

```txt
.env
.env.dev
.env.prod
wrangler.toml
wrangler.jsonc
```

Then your team can just run:

```bash
bun run env:seal
bun run env:unseal
```

### Compatibility Notes

- Older projects that previously synced only `.env*` files will now also treat `wrangler.toml` and `wrangler.jsonc` as default managed files
- If a project does not have `wrangler.toml` / `wrangler.jsonc`, `seal` / `unseal` / `check` will just skip them and leave existing `.env*.encrypted` behavior unchanged
- If plaintext `wrangler.toml` or `wrangler.jsonc` exists locally, the next `seal` will generate the matching `*.encrypted` file by default
- If `wrangler.toml.encrypted` or `wrangler.jsonc.encrypted` already exists in Git, the next `unseal` will restore the plaintext file by default

## Security Notes

- Commit: `*.encrypted`
- Do not commit: `.env.keys`, any plaintext `.env*`, plaintext `wrangler.toml`, or plaintext `wrangler.jsonc`
- `seal` generates/updates `.env.keys` for any existing managed file, including projects that only have `wrangler.toml` or `wrangler.jsonc`
- Store `.env.keys` in 1Password / Bitwarden or another password manager
- You can also inject private keys through env vars (for example `DOTENV_PRIVATE_KEY`, `DOTENV_PRIVATE_KEY_PROD`)
- Commented config lines in env style (for example `#API_KEY=xxx` and `# API_KEY = xxx`) are encrypted on `seal` and restored byte-for-byte on `unseal` (spacing after `#`, padding and trailing notes included)
- `wrangler.toml` content round-trips through `seal` / `unseal`, but `dotenvx` may normalize TOML spacing on restore
- `wrangler.jsonc` is encrypted as a full file, so JSON property values are not left in the encrypted file and restore does not insert a JSONC-breaking `#` header

## Troubleshooting

- Check status:

```bash
bun run env:check
bun run env:check:all
```

- Show script help directly:

```bash
bash scripts/dotenvx-env-sync.sh --help
bash scripts/install-dotenvx-sync.sh --help
```

## Running the Tests

Every test is a shell script that builds a throwaway project in a temp
directory, so no test framework is required:

```bash
for test_file in tests/*.test.sh; do
  bash "$test_file" || echo "FAILED: $test_file"
done
```
