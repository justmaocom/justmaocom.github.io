// 每個 spec 都從這裡 import test 與 expect，不直接用 @playwright/test，才會套上下面的攔截與檢查
import fs from 'node:fs';
import path from 'node:path';
import { test as base, expect } from '@playwright/test';

export { expect };

export const BASEURL = process.env.SITE_BASEURL || '';
export const ROOT = path.resolve(import.meta.dirname, '../..');
export const SITE = path.join(ROOT, `_site${BASEURL}`);

const isExternal = (url) => /^https?:$/.test(url.protocol) && url.hostname !== '127.0.0.1';

export const test = base.extend({
  // localStorage 的初始內容，例如 { 'site-lang': 'en' }。用 storageState 只寫一次；
  // addInitScript 每次重新載入都會再寫一次，蓋掉頁面自己存的值
  stored: [{}, { option: true }],
  storageState: async ({ stored, baseURL }, use) => {
    const localStorage = Object.entries(stored).map(([name, value]) => ({ name, value }));
    await use({ cookies: [], origins: [{ origin: new URL(baseURL).origin, localStorage }] });
  },

  // 對外部網域的請求一律在本機回應，並記下網址，測試可以檢查有沒有送出（例如 googletagmanager.com）。
  // spec 自己註冊的 route 較晚註冊，會先比對到
  external: [
    async ({ context }, use) => {
      const urls = [];
      await context.route(isExternal, (route) => {
        urls.push(route.request().url());
        return route.fulfill({ status: 200, contentType: 'text/javascript', body: '' });
      });

      const errors = [];
      context.on('weberror', (error) => errors.push(error.error().stack));
      await use(urls);
      expect(errors, '頁面有未捕捉的例外').toEqual([]);
    },
    { auto: true }
  ]
});

// 文章每天在變，不寫死網址：從建置成品挑第一篇符合條件的文章，傳回相對於 baseURL 的路徑
export function findPost(need, match) {
  const dir = path.join(SITE, 'posts');
  for (const slug of fs.readdirSync(dir).sort()) {
    const file = path.join(dir, slug, 'index.html');
    if (fs.existsSync(file) && match(fs.readFileSync(file, 'utf8'))) return `posts/${slug}/`;
  }
  throw new Error(`${dir} 裡沒有${need}的文章`);
}

export const searchIndex = () =>
  JSON.parse(fs.readFileSync(path.join(SITE, 'assets/js/data/search.json'), 'utf8'));
