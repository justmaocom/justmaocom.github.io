import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { test, expect, ROOT } from './fixtures.mjs';

const CHALLENGE = 'https://news.justmao.com/api/public/captcha/altcha';
const FORM = 'https://news.justmao.com/subscription/form';
const LIST = fs.readFileSync(path.join(ROOT, '_data/newsletter.yml'), 'utf8').match(/^zh-TW: (\S+)/m)[1];
const EMAIL = 'reader@example.com';
const CORS = { 'Access-Control-Allow-Origin': '*' };

// ALTCHA 2.3.0 的題目：challenge 是 salt 接上秘密數字的 SHA-256。數字很小，元件立刻解得出來
const SECRET = 3;
function newChallenge() {
  const salt = `e2e-${crypto.randomUUID()}`;
  const challenge = crypto.createHash('sha256').update(salt + SECRET).digest('hex');
  return { algorithm: 'SHA-256', challenge, salt, signature: '', maxnumber: 10 };
}

// 在本機扮演 listmonk，記下取題目的次數與送出的表單。status 依呼叫順序取，沒給的回 200；
// 送出的回應等 hold 完成才回
async function listmonk(context, { challenge = [], form = [], hold } = {}) {
  const calls = { challenges: 0, posts: [] };
  await context.route(CHALLENGE, (route) => {
    const status = challenge[calls.challenges++] ?? 200;
    return route.fulfill({ status, headers: CORS, json: status === 200 ? newChallenge() : {} });
  });
  await context.route(FORM, async (route) => {
    const status = form[calls.posts.length] ?? 200;
    calls.posts.push(new URLSearchParams(route.request().postData()));
    await hold;
    // Nginx 限流回的 429 不帶 CORS 標頭，頁面讀不到回應，和斷線一樣
    return route.fulfill(status === 429 ? { status } : { status, headers: CORS });
  });
  return calls;
}

async function openForm(page) {
  await page.goto('newsletter/');
  const form = page.locator('.newsletter-form');
  await form.locator('input[name="email"]').fill(EMAIL);
  // 元件在第一次聚焦表單時才載入，還沒掛上就按訂閱，newsletter.js 會直接擋下
  await expect(form.locator('.altcha')).toHaveAttribute('data-state', 'unverified');
  const status = form.locator('.newsletter-status');
  return {
    email: form.locator('input[name="email"]'),
    button: form.locator('button[type="submit"]'),
    widget: form.locator('.altcha'),
    status,
    success: await status.getAttribute('data-success'),
    error: await status.getAttribute('data-error')
  };
}

test('訂閱成功：送出時停用按鈕，顯示成功訊息並清空地址；送出本語系的清單與驗證結果', async ({ page, context }) => {
  let release;
  const calls = await listmonk(context, { hold: new Promise((resolve) => (release = resolve)) });
  const f = await openForm(page);

  await f.button.click();
  await expect(f.button).toBeDisabled();
  release();

  await expect(f.status).toHaveText(f.success);
  await expect(f.email).toHaveValue('');
  await expect(f.button).toBeEnabled();

  expect(calls.posts).toHaveLength(1);
  const body = calls.posts[0];
  expect(body.get('email')).toBe(EMAIL);
  expect(body.get('l')).toBe(LIST);
  expect(JSON.parse(Buffer.from(body.get('altcha'), 'base64').toString()).number).toBe(SECRET);
});

test('送出被限流：顯示錯誤並保留地址；再按一次會重新取題目並訂閱成功', async ({ page, context }) => {
  const calls = await listmonk(context, { form: [429] });
  const f = await openForm(page);

  await f.button.click();
  await expect(f.status).toHaveText(f.error);
  await expect(f.email).toHaveValue(EMAIL);
  await expect(f.button).toBeEnabled();

  await f.button.click();
  await expect(f.status).toHaveText(f.success);
  expect(calls.challenges).toBe(2);
  expect(calls.posts).toHaveLength(2);
});

test('元件載入失敗：顯示錯誤、不送出；網路恢復後再按一次訂閱，顯示載入中，載入完自動訂閱成功', async ({ page, context }) => {
  const calls = await listmonk(context);
  let release;
  const held = new Promise((resolve) => (release = resolve));
  let loads = 0;
  await page.route(/altcha\.min\.js$/, async (route) => {
    if (loads++ === 0) return route.abort();
    await held;
    return route.continue();
  });

  await page.goto('newsletter/');
  const form = page.locator('.newsletter-form');
  const status = form.locator('.newsletter-status');
  await form.locator('input[name="email"]').fill(EMAIL);
  await expect(status).toHaveText(await status.getAttribute('data-widget-error'));

  await form.locator('button[type="submit"]').click();
  await expect(status).toHaveText(await status.getAttribute('data-loading'));
  await form.locator('button[type="submit"]').click();
  release();

  await expect(status).toHaveText(await status.getAttribute('data-success'));
  expect(loads).toBe(2);
  expect(calls.challenges).toBe(1);
  expect(calls.posts).toHaveLength(1);
});

test('取題目失敗：不送出表單；再按一次訂閱會重新驗證並成功', async ({ page, context }) => {
  const calls = await listmonk(context, { challenge: [500] });
  const f = await openForm(page);

  await f.button.click();
  await expect(f.widget).toHaveAttribute('data-state', 'error');
  expect(calls.posts).toHaveLength(0);

  await f.button.click();
  await expect(f.status).toHaveText(f.success);
  expect(calls.challenges).toBe(2);
  expect(calls.posts).toHaveLength(1);
});
