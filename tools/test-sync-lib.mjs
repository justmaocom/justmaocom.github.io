import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import {
  chmodSync,
  cpSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  realpathSync,
  renameSync,
  rmSync,
  statSync,
  symlinkSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const repo = fileURLToPath(new URL('..', import.meta.url));
const root = realpathSync(mkdtempSync(join(tmpdir(), 'sync-lib-')));
process.on('exit', () => rmSync(root, { recursive: true, force: true }));

const assets = join(root, 'assets');
const lib = join(assets, 'lib');
const breakable = join(root, 'node_modules/tocbot');
const css = join(breakable, 'dist/tocbot.css');

cpSync(join(repo, 'tools/sync-lib.mjs'), join(root, 'tools/sync-lib.mjs'));
cpSync(join(repo, 'assets/lib'), lib, { recursive: true });
writeFileSync(join(lib, 'tocbot/stale.js'), '// shipped by an older tocbot\n');
mkdirSync(join(lib, 'extra'));
writeFileSync(join(lib, 'extra/keep.txt'), 'not in the registry\n');
for (const pkg of Object.keys(JSON.parse(readFileSync(join(repo, 'package.json'), 'utf8')).dependencies)) {
  const [from, to] = [join(repo, 'node_modules', pkg), join(root, 'node_modules', pkg)];
  mkdirSync(dirname(to), { recursive: true });
  if (to === breakable) cpSync(from, to, { recursive: true });
  else symlinkSync(from, to);
}

const snapshot = (dir) =>
  Object.fromEntries(
    readdirSync(dir, { recursive: true })
      .sort()
      .filter((path) => statSync(join(dir, path)).isFile())
      .map((path) => [path, createHash('sha256').update(readFileSync(join(dir, path))).digest('hex')]),
  );
const before = snapshot(lib);
let after;

const sync = (...nodeArgs) =>
  spawnSync(process.execPath, [...nodeArgs, join(root, 'tools/sync-lib.mjs')], { encoding: 'utf8' });

function expectUnchanged(result, ...messages) {
  assert.notEqual(result.status, 0, 'sync-lib exited 0');
  assert.deepEqual(snapshot(lib), before, 'assets/lib changed');
  assert.deepEqual(readdirSync(assets), ['lib'], 'temporary files left in assets/');
  for (const message of messages) assert.ok(result.stderr.includes(message), `stderr lacks "${message}":\n${result.stderr}`);
}

function expectSynced(result) {
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(readdirSync(assets), ['lib'], 'temporary files left in assets/');
  return snapshot(lib);
}

test('every missing source is reported and assets/lib is unchanged', () => {
  rmSync(join(breakable, 'dist'), { recursive: true });
  expectUnchanged(sync(), 'tocbot: dist/tocbot.min.js', 'tocbot: dist/tocbot.css');
  cpSync(join(repo, 'node_modules/tocbot/dist'), join(breakable, 'dist'), { recursive: true });
});

test('an unreadable source is reported and assets/lib is unchanged', () => {
  chmodSync(css, 0o000);
  expectUnchanged(sync(), 'tocbot: dist/tocbot.css', 'EACCES');
  chmodSync(css, 0o644);
});

test('a failed move of the new tree into assets/lib restores the old one', () => {
  const failInstall = join(root, 'fail-install.mjs');
  writeFileSync(
    failInstall,
    `import fs from 'node:fs';
import { syncBuiltinESMExports } from 'node:module';
const { renameSync } = fs;
let failed = false;
fs.renameSync = (from, to) => {
  if (!failed && String(to).endsWith('/assets/lib')) {
    failed = true;
    throw Object.assign(new Error('injected rename failure'), { code: 'EIO' });
  }
  return renameSync(from, to);
};
syncBuiltinESMExports();
`,
  );
  expectUnchanged(sync('--import', failInstall), 'injected rename failure');
});

test('a sync drops files an older version shipped and keeps entries the registry does not list', () => {
  const kept = (tree) => Object.entries(tree).filter(([path]) => /^(LICENSE$|fonts\/|extra\/)/.test(path));
  after = expectSynced(sync());
  assert.equal(after['tocbot/stale.js'], undefined, 'stale file kept');
  assert.deepEqual(kept(after), kept(before), 'an entry outside the registry changed');
});

test('a second sync changes nothing', () => {
  assert.deepEqual(expectSynced(sync()), after);
});

test('a sync restores assets/lib from a run killed between its two renames', () => {
  renameSync(lib, join(assets, '.lib-backup'));
  assert.deepEqual(expectSynced(sync()), after);
});
