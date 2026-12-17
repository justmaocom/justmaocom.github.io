// 拍下兩份建置成品的整頁截圖並逐檔比對，證明改樣式前後畫面完全相同。
//
// shoot：在本機伺服這份成品，每個語系 x 頁面開一個新的 headless Chrome profile，擋掉分析工具、
// 預設 site-lang 與 theme，在每個視窗寬度 x 深淺色下停掉動畫、等圖片、Mermaid 與字型，再截整頁。
// compare：比對兩次 shoot 的頁面事實、只出現在第二次的 console 錯誤，以及每張 PNG 的位元組。
// 位元組相同就是像素相同；位元組不同只會多報差異，不會漏報。
//
// 兩份成品都要以 JEKYLL_ENV=production 建置，否則樣式表不含 Bootstrap，改從 CDN 載入。
// 同一份成品拍兩次再 compare 應該全部相同，可用來確認這台機器拍得穩定。
//
// Usage: node tools/screenshot-diff.mjs shoot <site-dir> <out-dir> [網址過濾字串]
//        node tools/screenshot-diff.mjs compare <out-dir-a> <out-dir-b>
//   結束碼：0 全部相同，1 有差異，2 用法錯誤
import { spawn } from 'node:child_process';
import { mkdtempSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { extname, join, resolve, sep } from 'node:path';

const CHROME = process.env.CHROME || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const LANGS = { 'zh-TW': '', 'zh-CN': '/zh-CN', en: '/en' };
// 這篇文章同時有程式碼、表格、提示框、Mermaid 與圖片
const PAGES = ['/', '/blog/', '/posts/mattpocock-skills-series-guide/', '/archives/', '/categories/', '/tags/claude-code/', '/about/', '/404.html'];
// 1700px 超過 Chirpy 最大的斷點 1650px
const VIEWPORTS = { w1440: [1440, 900, false], w375: [375, 812, true], w1700: [1700, 1000, false] };
const THEMES = ['light', 'dark'];
const CHUNK = 8000; // Chrome 截超過約 16000px 高的圖會出錯
const MIME = {
  '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.json': 'application/json', '.map': 'application/json', '.xml': 'application/xml', '.txt': 'text/plain',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp',
  '.gif': 'image/gif', '.ico': 'image/x-icon', '.woff2': 'font/woff2', '.woff': 'font/woff',
};
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const usage = () => {
  console.error('Usage: node tools/screenshot-diff.mjs shoot <site-dir> <out-dir> [filter] | compare <out-dir-a> <out-dir-b>');
  process.exit(2);
};

function serve(root) {
  const server = createServer((req, res) => {
    const pathname = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    let path = resolve(root, '.' + pathname);
    if (path !== root && !path.startsWith(root + sep)) { res.writeHead(403).end(); return; }
    if (pathname.endsWith('/')) path = join(path, 'index.html');
    try {
      const body = readFileSync(path);
      // 與 GitHub Pages 一樣讓瀏覽器快取：不送快取標頭時，同一份成品的 Mermaid 圖節點寬度偶爾不同
      res.writeHead(200, { 'Content-Type': MIME[extname(path)] || 'application/octet-stream', 'Cache-Control': 'max-age=600' }).end(body);
    } catch {
      res.writeHead(404).end();
    }
  });
  return new Promise((r) => server.listen(0, '127.0.0.1', () => r(server)));
}

async function withChrome(fn) {
  const profile = mkdtempSync(join(tmpdir(), 'cdp-'));
  // 這三個旗標讓圖片取樣與點陣化每次都一樣，否則封面縮圖偶爾差幾個像素
  const proc = spawn(CHROME, ['--headless=new', `--user-data-dir=${profile}`, '--remote-debugging-port=0',
    '--no-first-run', '--no-default-browser-check', '--hide-scrollbars', '--font-render-hinting=none',
    '--disable-checker-imaging', '--disable-partial-raster', '--disable-gpu', 'about:blank'], { stdio: 'ignore' });
  try {
    // port 0 讓 Chrome 自己挑空的 port，寫進 profile 的 DevToolsActivePort，同時拍好幾份也不會撞
    let targets;
    for (let i = 0; i < 100 && !targets; i++) {
      try {
        const port = readFileSync(join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0];
        targets = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
      } catch { await sleep(100); }
    }
    if (!targets) throw new Error(`Chrome 沒有啟動：${CHROME}`);
    const ws = new WebSocket(targets.find((t) => t.type === 'page').webSocketDebuggerUrl);
    await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
    let id = 0;
    const pending = new Map();
    const listeners = [];
    ws.onmessage = (m) => {
      const msg = JSON.parse(m.data);
      if (msg.id && pending.has(msg.id)) { pending.get(msg.id)(msg); pending.delete(msg.id); }
      else listeners.forEach((l) => l(msg));
    };
    const send = (method, params = {}) => new Promise((r) => { const i = ++id; pending.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
    return await fn(send, (l) => listeners.push(l));
  } finally {
    proc.kill('SIGKILL');
    await sleep(300);
    rmSync(profile, { recursive: true, force: true });
  }
}

const SETTLE = `(async () => {
  const style = document.createElement('style');
  style.textContent = '*,*::before,*::after{animation:none!important;transition:none!important;caret-color:transparent!important}';
  document.head.append(style);
  document.querySelectorAll('img[loading="lazy"]').forEach((img) => { img.loading = 'eager'; });
  const deadline = Date.now() + 15000;
  while (Date.now() < deadline) {
    const imgs = [...document.images].every((i) => i.complete);
    const mermaid = [...document.querySelectorAll('pre.mermaid')].every((p) => p.querySelector('svg'));
    if (imgs && mermaid && document.fonts.status === 'loaded') break;
    await new Promise((r) => setTimeout(r, 200));
  }
  await Promise.all([...document.images].map((i) => i.decode().catch(() => {})));
  // tocbot 只在初始化與捲動時算「目前位置」，初始化時版面可能還沒排好，這裡讓它照最後的版面重算
  document.dispatchEvent(new Event('scroll'));
  await new Promise((r) => setTimeout(r, 500));
  return { path: location.pathname, theme: document.documentElement.getAttribute('data-bs-theme'),
    pending: [...document.images].filter((i) => !i.complete).length,
    mermaid: document.querySelectorAll('pre.mermaid svg').length, shimmer: document.querySelectorAll('.shimmer').length };
})()`;

async function shoot(site, outdir, only) {
  mkdirSync(outdir, { recursive: true });
  const server = await serve(resolve(site));
  const origin = `http://127.0.0.1:${server.address().port}`;
  const results = [];
  for (const [lang, prefix] of Object.entries(LANGS)) {
    for (const path of PAGES.filter((p) => !only || (prefix + p).includes(only))) {
      const url = origin + prefix + path;
      const res = await withChrome(async (send, on) => {
        const errors = [];
        on((m) => {
          if (m.method === 'Runtime.exceptionThrown') errors.push('exception: ' + (m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text).split('\n')[0]);
          if (m.method === 'Log.entryAdded' && m.params.entry.level === 'error' && !/ERR_BLOCKED_BY_CLIENT/.test(m.params.entry.text))
            errors.push(`log: ${m.params.entry.text.slice(0, 200)} ${m.params.entry.url || ''}`);
        });
        for (const d of ['Runtime', 'Log', 'Page', 'Network']) await send(`${d}.enable`);
        await send('Network.setBlockedURLs', { urls: ['*googletagmanager.com*', '*google-analytics.com*', '*clarity.ms*'] });
        await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: 'light' }] });
        // 暖機：新 profile 第一次載入時，頂欄頭像偶爾以不同品質取樣，先載一次丟掉
        const warm = new Promise((r) => on((m) => m.method === 'Page.loadEventFired' && r()));
        await send('Page.navigate', { url });
        await warm;
        await send('Runtime.evaluate', { awaitPromise: true, expression: SETTLE });
        const out = [];
        for (const theme of THEMES) {
          const script = await send('Page.addScriptToEvaluateOnNewDocument', { source:
            `localStorage.setItem('site-lang', ${JSON.stringify(lang)}); localStorage.setItem('theme', ${JSON.stringify(theme)});` });
          for (const [vp, [w, h, mobile]] of Object.entries(VIEWPORTS)) {
            await send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile });
            const loaded = new Promise((r) => on((m) => m.method === 'Page.loadEventFired' && r()));
            const before = errors.length;
            await send('Page.navigate', { url });
            await loaded;
            await sleep(1000);
            const facts = (await send('Runtime.evaluate', { returnByValue: true, awaitPromise: true, expression: SETTLE })).result.result.value;
            const { width, height } = (await send('Page.getLayoutMetrics')).result.cssContentSize;
            const captureAll = async () => {
              const shots = [];
              for (let y = 0; y < height; y += CHUNK) {
                const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: true,
                  clip: { x: 0, y, width, height: Math.min(CHUNK, height - y), scale: 1 } });
                shots.push(shot.result.data);
              }
              return shots;
            };
            // 截圖時視窗會暫時拉長，tocbot 的「目前位置」可能在那之後才更新，所以重拍到連續兩次相同為止
            let shots = await captureAll();
            let attempts = 1;
            for (; attempts < 5; attempts++) {
              await sleep(500);
              const again = await captureAll();
              const same = again.join() === shots.join();
              shots = again;
              if (same) break;
            }
            const files = shots.map((data, n) => {
              const file = `${lang}${path.replace(/\W+/g, '_')}${vp}-${theme}-${n}.png`;
              writeFileSync(join(outdir, file), Buffer.from(data, 'base64'));
              return file;
            });
            out.push({ vp, theme, ...facts, width, height, files, stable: attempts < 5, errors: errors.slice(before) });
          }
          await send('Page.removeScriptToEvaluateOnNewDocument', { identifier: script.result.identifier });
        }
        return out;
      });
      for (const r of res) results.push({ lang, url: prefix + path, ...r });
      process.stdout.write('.');
    }
  }
  server.close();
  writeFileSync(join(outdir, 'results.json'), JSON.stringify(results, null, 1));
  console.log(`\n${results.length} page/viewport/theme sets -> ${outdir}`);
}

function compare(aDir, bDir) {
  const load = (dir) => new Map(JSON.parse(readFileSync(join(dir, 'results.json'), 'utf8')).map((r) => [`${r.url} ${r.vp} ${r.theme}`, r]));
  const a = load(aDir);
  const b = load(bDir);
  let bad = 0;
  let shots = 0;
  for (const [key, ra] of a) {
    const rb = b.get(key);
    if (!rb) { console.log(`MISSING ${key}`); bad++; continue; }
    const notes = [];
    if (rb.path !== ra.url) notes.push(`landed on ${rb.path}`);
    for (const f of ['theme', 'pending', 'mermaid', 'shimmer', 'width', 'height', 'files', 'stable']) {
      if (JSON.stringify(ra[f]) !== JSON.stringify(rb[f])) notes.push(`${f}: ${JSON.stringify(ra[f])} -> ${JSON.stringify(rb[f])}`);
    }
    const onlyB = rb.errors.filter((e) => !ra.errors.includes(e));
    if (onlyB.length) notes.push(`errors only in b: ${JSON.stringify(onlyB)}`);
    ra.files.forEach((fa, n) => {
      const fb = rb.files[n];
      if (!fb) return;
      shots++;
      if (!readFileSync(join(aDir, fa)).equals(readFileSync(join(bDir, fb)))) notes.push(`${fa}: PNG differs`);
    });
    if (notes.length) bad++;
    console.log(`${notes.length ? 'DIFF' : 'SAME'} ${key} h=${rb.height} mermaid=${rb.mermaid} pending=${rb.pending} errors=${rb.errors.length}`);
    notes.forEach((n) => console.log(`     ${n}`));
  }
  console.log(`${a.size} page/viewport/theme sets, ${shots} screenshots, ${bad} sets differ`);
  process.exit(bad ? 1 : 0);
}

const [cmd, ...args] = process.argv.slice(2);
if (cmd === 'shoot' && args.length >= 2 && args.length <= 3) await shoot(...args);
else if (cmd === 'compare' && args.length === 2) compare(...args);
else usage();
