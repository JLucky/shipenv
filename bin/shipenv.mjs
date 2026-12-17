#!/usr/bin/env node
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, realpathSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const REPO_SPEC = 'github:JLucky/shipenv';
const binPath = fileURLToPath(import.meta.url);
const pkgRoot = resolve(dirname(binPath), '..');
const installerScript = join(pkgRoot, 'scripts/install-dotenvx-sync.sh');
const bundledSyncScript = join(pkgRoot, 'scripts/dotenvx-env-sync.sh');
const pkg = JSON.parse(readFileSync(join(pkgRoot, 'package.json'), 'utf8'));

function printHelp() {
  console.log(`shipenv v${pkg.version} — one-command dotenvx encrypted env sync

Usage:
  shipenv [target_dir] [options]        Install sync scripts, gitignore rules & @dotenvx/dotenvx (default: .)
  shipenv init [target_dir] [options]   Same as above
  shipenv seal|unseal|check [args...]   Run dotenvx-env-sync directly
  shipenv update [--pm pnpm|npm|bun]    Update the globally installed shipenv from GitHub

Init options:
  --no-install-dotenvx                  Skip installing @dotenvx/dotenvx devDependency
  --source-url <url>                    Override remote URL for dotenvx-env-sync.sh
  -h, --help                            Show this help
  -v, --version                         Show version

Examples:
  pnpm add -g ${REPO_SPEC}              # install globally once on a machine
  shipenv                               # set up current project in one command
  npx ${REPO_SPEC}                      # zero-install one-off setup
  shipenv update                        # update global shipenv to latest main`);
}

function runCommand(cmd, args) {
  const result = spawnSync(cmd, args, { stdio: 'inherit' });
  if (result.error) {
    console.error(`shipenv: failed to run ${cmd}: ${result.error.message}`);
    process.exit(1);
  }
  process.exit(result.status ?? 1);
}

function detectGlobalPackageManager(invokedPath) {
  let candidate = invokedPath || '';
  try {
    candidate = `${candidate}\n${realpathSync(invokedPath)}`;
  } catch {
    // ignore
  }
  const lower = candidate.toLowerCase();
  if (lower.includes('pnpm')) return 'pnpm';
  if (lower.includes('.bun') || lower.includes('/bun/')) return 'bun';
  if (lower.includes('npm') || lower.includes('nvm') || lower.includes('fnm') || lower.includes('volta')) {
    return 'npm';
  }
  for (const pm of ['pnpm', 'bun', 'npm']) {
    const probe = spawnSync(pm, ['--version'], { stdio: 'ignore' });
    if (!probe.error && probe.status === 0) return pm;
  }
  return 'npm';
}

function buildUpdateCommand(pm) {
  if (pm === 'pnpm') return ['pnpm', ['add', '-g', REPO_SPEC]];
  if (pm === 'bun') return ['bun', ['add', '-g', REPO_SPEC]];
  if (pm === 'npm') return ['npm', ['install', '-g', REPO_SPEC]];
  console.error(`shipenv: unsupported package manager "${pm}" (use pnpm, npm, or bun)`);
  process.exit(1);
}

function handleUpdate(args) {
  let pm = '';
  let dryRun = false;

  for (let i = 0; i < args.length; i += 1) {
    const arg = args[i];
    if (arg === '--pm') {
      pm = args[i + 1] || '';
      if (!pm) {
        console.error('shipenv: --pm requires pnpm, npm, or bun');
        process.exit(1);
      }
      i += 1;
    } else if (arg.startsWith('--pm=')) {
      pm = arg.slice('--pm='.length);
    } else if (arg === '--dry-run') {
      dryRun = true;
    } else if (arg === '-h' || arg === '--help') {
      console.log(`Usage: shipenv update [--pm pnpm|npm|bun] [--dry-run]`);
      process.exit(0);
    } else {
      console.error(`shipenv: unknown option for update: ${arg}`);
      process.exit(1);
    }
  }

  const chosenPm = pm || detectGlobalPackageManager(process.argv[1]);
  const [cmd, cmdArgs] = buildUpdateCommand(chosenPm);
  console.log(`Updating shipenv via: ${cmd} ${cmdArgs.join(' ')}`);
  if (dryRun) {
    process.exit(0);
  }
  runCommand(cmd, cmdArgs);
}

function handleInit(args) {
  let installDotenvx = true;
  let targetDir = null;
  const forwardArgs = [];

  for (let i = 0; i < args.length; i += 1) {
    const arg = args[i];
    if (arg === '--no-install-dotenvx' || arg === '--skip-dotenvx') {
      installDotenvx = false;
    } else if (arg === '--install-dotenvx') {
      installDotenvx = true;
    } else if (arg === '-h' || arg === '--help') {
      printHelp();
      process.exit(0);
    } else if (arg === '--source-url') {
      const value = args[i + 1];
      if (!value) {
        console.error('shipenv: --source-url requires a value');
        process.exit(1);
      }
      forwardArgs.push('--source-url', value);
      i += 1;
    } else if (arg.startsWith('-')) {
      forwardArgs.push(arg);
    } else if (targetDir === null) {
      targetDir = arg;
    } else {
      console.error(`shipenv: unexpected argument: ${arg}`);
      process.exit(1);
    }
  }

  const finalArgs = [targetDir ?? '.', ...forwardArgs];
  if (installDotenvx) {
    finalArgs.push('--install-dotenvx');
  }
  runCommand('bash', [installerScript, ...finalArgs]);
}

function handleSync(subcommand, args) {
  const localScript = resolve(process.cwd(), 'scripts/dotenvx-env-sync.sh');
  const script = existsSync(localScript) ? localScript : bundledSyncScript;
  runCommand('bash', [script, subcommand, ...args]);
}

const argv = process.argv.slice(2);
const first = argv[0];

if (first === '-h' || first === '--help' || first === 'help') {
  printHelp();
  process.exit(0);
}

if (first === '-v' || first === '--version') {
  console.log(pkg.version);
  process.exit(0);
}

if (first === 'update' || first === 'upgrade') {
  handleUpdate(argv.slice(1));
} else if (first === 'seal' || first === 'unseal' || first === 'check') {
  handleSync(first, argv.slice(1));
} else if (first === 'init') {
  handleInit(argv.slice(1));
} else {
  handleInit(argv);
}
