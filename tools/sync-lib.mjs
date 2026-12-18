// Reads node_modules, so run `npm ci` first to get the versions pinned in package-lock.json.

import { cpSync, existsSync, readdirSync, renameSync, rmSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const modules = join(root, 'node_modules');
const lib = join(root, 'assets/lib');
// Siblings of lib, so the renames below stay on one filesystem. Jekyll skips names that start with a dot.
const staging = join(root, 'assets/.lib-staging');
const backup = join(root, 'assets/.lib-backup');

const registry = {
  // The topbar's AI search modal, not the theme's. The minified UMD build defines every component in one file and has
  // no license header, so LICENSE ships with it. Its sourceMappingURL points to a map left out (only devtools fetches it).
  '@cloudflare/ai-search-snippet': [
    ['dist/search-snippet.umd.js', 'ai-search-snippet/search-snippet.umd.js'],
    ['LICENSE', 'ai-search-snippet/LICENSE'],
  ],
  '@fortawesome/fontawesome-free': [
    ['css/all.min.css', 'fontawesome-free/css/all.min.css'],
    ['webfonts', 'fontawesome-free/webfonts'],
  ],
  // The newsletter form's widget, not the theme's. The UMD build is minified and is renamed so that
  // GitHub Pages serves it as JavaScript; the dist file has no license header, so LICENSE.txt ships with it.
  altcha: [
    ['dist/altcha.umd.cjs', 'altcha/altcha.min.js'],
    ['LICENSE.txt', 'altcha/LICENSE.txt'],
  ],
  glightbox: [
    ['dist/js/glightbox.min.js', 'glightbox/glightbox.min.js'],
    ['dist/css/glightbox.min.css', 'glightbox/glightbox.min.css'],
  ],
  mermaid: [['dist/mermaid.min.js', 'mermaid/mermaid.min.js']],
  tocbot: [
    ['dist/tocbot.min.js', 'tocbot/tocbot.min.js'],
    ['dist/tocbot.css', 'tocbot/tocbot.min.css'],
  ],
};

const entries = Object.entries(registry).flatMap(([pkg, files]) => files.map(([from, to]) => ({ pkg, from, to })));
const rebuilt = new Set(entries.map(({ to }) => to.split('/')[0]));

if (!existsSync(lib) && existsSync(backup)) renameSync(backup, lib);
rmSync(staging, { recursive: true, force: true });
rmSync(backup, { recursive: true, force: true });

const failures = [];
for (const { pkg, from, to } of entries) {
  try {
    cpSync(join(modules, pkg, from), join(staging, to), { recursive: true });
  } catch (error) {
    failures.push(`  ${pkg}: ${from} (${error.code ?? error.message})`);
  }
}
if (failures.length) {
  rmSync(staging, { recursive: true, force: true });
  console.error(`sync-lib: could not copy from node_modules, assets/lib left unchanged:\n${failures.join('\n')}`);
  process.exit(1);
}

try {
  for (const name of readdirSync(lib)) {
    if (!rebuilt.has(name)) cpSync(join(lib, name), join(staging, name), { recursive: true });
  }
  renameSync(lib, backup);
  try {
    renameSync(staging, lib);
  } catch (error) {
    renameSync(backup, lib);
    throw error;
  }
  rmSync(backup, { recursive: true, force: true });
} finally {
  rmSync(staging, { recursive: true, force: true });
}
