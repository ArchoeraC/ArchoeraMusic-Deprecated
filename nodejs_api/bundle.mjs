import esbuild from 'esbuild';
import { createRequire } from 'module';
import { writeFileSync, copyFileSync, mkdirSync, existsSync } from 'fs';
import { join, dirname } from 'path';
import { fileURLToPath } from 'url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const outDir = join(__dirname, 'bundle');

// Ensure output directory
if (!existsSync(outDir)) mkdirSync(outDir, { recursive: true });

// Bundle with esbuild
await esbuild.build({
  entryPoints: [join(__dirname, 'src/index.ts')],
  bundle: true,
  platform: 'node',
  target: 'node18',
  format: 'esm',
  outfile: join(outDir, 'archoera-api.mjs'),
  banner: {
    js: `import { createRequire } from 'module'; const require = createRequire(import.meta.url);`,
  },
  external: [
    // These need native binaries, bundle cannot include them
  ],
  minify: true,
  treeShaking: true,
  logLevel: 'info',
});

// Create a launcher script for Windows
const launcherContent = `@echo off
setlocal
set "SCRIPT_DIR=%~dp0"
node --max-old-space-size=2048 "%SCRIPT_DIR%archoera-api.mjs" %*
`;

writeFileSync(join(outDir, 'archoera-api.bat'), launcherContent);

// Also create a simple shell script for development
const shellLauncher = `#!/usr/bin/env sh
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
exec node --max-old-space-size=2048 "$SCRIPT_DIR/archoera-api.mjs" "$@"
`;

writeFileSync(join(outDir, 'archoera-api.sh'), shellLauncher);

console.log('Bundle complete!');
console.log(`Output: ${outDir}`);
