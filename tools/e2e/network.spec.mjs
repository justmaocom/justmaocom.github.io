import { test, expect } from './fixtures.mjs';

// 自己開的 context 沒有 fixtures.mjs 的攔截，只剩 config 裡 --host-resolver-rules 這道底線
test('沒有攔截時，頁面也連不到外部網域', async ({ browser, baseURL }) => {
  const context = await browser.newContext();
  const page = await context.newPage();
  await page.goto(baseURL);

  const url = 'https://news.justmao.com/api/public/captcha/altcha';
  const failed = page.waitForEvent('requestfailed', (request) => request.url() === url);
  // no-cors：網路通的話會拿到 opaque 回應，不會因為 CORS 而失敗
  const result = await page.evaluate((u) => fetch(u, { mode: 'no-cors' }).then(() => 'ok', (e) => e.name), url);

  expect(result).toBe('TypeError');
  expect((await failed).failure().errorText).toBe('net::ERR_NAME_NOT_RESOLVED');
  await context.close();
});
