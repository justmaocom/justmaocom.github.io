import { test, expect } from './fixtures.mjs';

const ANALYTICS = ['googletagmanager.com', 'clarity.ms'];
const loaded = (external) =>
  ANALYTICS.filter((host) => external.some((url) => new URL(url).hostname.endsWith(host)));

async function strings(page) {
  return JSON.parse(await page.locator('script[src*="consent.js"]').getAttribute('data-strings'));
}

test.describe('歐洲時區', () => {
  test.use({ timezoneId: 'Europe/Berlin' });

  test('選擇前顯示橫幅且不載入分析工具', async ({ page, external }) => {
    await page.goto('');
    await expect(page.locator('.consent-banner')).toBeVisible();
    expect(loaded(external)).toEqual([]);
  });

  test('接受後載入分析工具，重新載入後不再詢問', async ({ page, external }) => {
    await page.goto('');
    await page.getByRole('button', { name: (await strings(page)).accept }).click();

    await expect(page.locator('.consent-banner')).toHaveCount(0);
    expect(await page.evaluate(() => localStorage.getItem('analytics-consent'))).toBe('granted');
    await expect.poll(() => loaded(external)).toEqual(ANALYTICS);

    external.length = 0;
    await page.reload();
    await expect(page.locator('.consent-settings')).toBeVisible();
    await expect(page.locator('.consent-banner')).toHaveCount(0);
    await expect.poll(() => loaded(external)).toEqual(ANALYTICS);
  });

  test('拒絕後清掉分析 cookie，也不載入分析工具', async ({ page, context, external }) => {
    // GA 把 _ga 寫在網站根目錄（path=/），不是 baseurl 底下
    await context.addCookies([{ name: '_ga', value: 'GA1.1.1.1', domain: '127.0.0.1', path: '/' }]);
    await page.goto('');
    await page.getByRole('button', { name: (await strings(page)).decline }).click();

    await expect(page.locator('.consent-banner')).toHaveCount(0);
    expect(await page.evaluate(() => localStorage.getItem('analytics-consent'))).toBe('denied');
    expect((await context.cookies()).map((c) => c.name)).not.toContain('_ga');

    await page.reload();
    await expect(page.locator('.consent-settings')).toBeVisible();
    expect(loaded(external)).toEqual([]);
  });

  test('從頁尾的 Cookie 設定改成拒絕，重新載入後停用分析工具', async ({ page, external }) => {
    await page.goto('');
    const t = await strings(page);
    await page.getByRole('button', { name: t.accept }).click();
    await expect.poll(() => loaded(external)).toEqual(ANALYTICS);

    await page.locator('.consent-settings').click();
    await expect(page.locator('.consent-banner')).toBeVisible();
    external.length = 0;
    // 已在這一頁執行的追蹤碼停不下來，所以拒絕時重新載入
    await Promise.all([page.waitForEvent('load'), page.getByRole('button', { name: t.decline }).click()]);

    await expect(page.locator('.consent-settings')).toBeVisible();
    await expect(page.locator('.consent-banner')).toHaveCount(0);
    expect(await page.evaluate(() => localStorage.getItem('analytics-consent'))).toBe('denied');
    expect(loaded(external)).toEqual([]);
  });
});

test('歐洲以外的時區直接載入分析工具，不顯示橫幅', async ({ page, external }) => {
  await page.goto('');
  await expect.poll(() => loaded(external)).toEqual(ANALYTICS);
  await expect(page.locator('.consent-banner')).toHaveCount(0);
  await expect(page.locator('.consent-settings')).toHaveCount(0);
});
