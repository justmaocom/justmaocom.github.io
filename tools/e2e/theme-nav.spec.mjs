import { devices } from '@playwright/test';
import { test, expect, findPost } from './fixtures.mjs';

const NAME = { light: '淺色', dark: '深色' };
const stored = (page, key) => page.evaluate((k) => localStorage.getItem(k), key);

async function chooseTheme(page, mode) {
  await page.locator('#mode-toggle').click();
  await page.locator(`#mode-toggle + .dropdown-menu .dropdown-item[data-theme-mode="${mode}"]`).click();
}

// 只觀察每次設定的 data-bs-theme，不寫入任何值，所以重新載入時再跑一次也不影響頁面
const recordTheme = (page) =>
  page.addInitScript(() => {
    window.themeHistory = [];
    new MutationObserver((records) =>
      records.forEach((r) => window.themeHistory.push(r.target.getAttribute('data-bs-theme')))
    ).observe(document, { subtree: true, attributes: true, attributeFilter: ['data-bs-theme'] });
  });

for (const [system, chosen] of [['dark', 'light'], ['light', 'dark']]) {
  test.describe(() => {
    test.use({ colorScheme: system });

    test(`系統${NAME[system]}時選${NAME[chosen]}：立即套用並記住，重新載入時一開始就是${NAME[chosen]}`, async ({ page }) => {
      const html = page.locator('html');
      await recordTheme(page);
      await page.goto('');
      await expect(html).toHaveAttribute('data-bs-theme', system);

      await chooseTheme(page, chosen);
      await expect(html).toHaveAttribute('data-bs-theme', chosen);
      expect(await stored(page, 'theme')).toBe(chosen);

      await page.reload();
      // 只設定過一次，代表沒有先畫出系統的深淺色再換掉
      expect(await page.evaluate(() => window.themeHistory)).toEqual([chosen]);
    });
  });
}

test.describe(() => {
  test.use({ colorScheme: 'dark', stored: { theme: 'light' } });

  test('改回跟隨系統：不再記住設定，之後跟著系統的深淺色即時切換', async ({ page }) => {
    const html = page.locator('html');
    await page.goto('');
    await expect(html).toHaveAttribute('data-bs-theme', 'light');

    await chooseTheme(page, 'system');
    await expect(html).toHaveAttribute('data-bs-theme', 'dark');
    expect(await stored(page, 'theme')).toBeNull();

    await page.emulateMedia({ colorScheme: 'light' });
    await expect(html).toHaveAttribute('data-bs-theme', 'light');
    await page.emulateMedia({ colorScheme: 'dark' });
    await expect(html).toHaveAttribute('data-bs-theme', 'dark');
  });
});

test.describe('手機 375×812', () => {
  // 整份裝置設定放進 describe 的 test.use 時，defaultBrowserType 會讓 Playwright 報錯
  const { defaultBrowserType, ...iPhone } = devices['iPhone X'];
  test.use(iPhone);

  test('導覽連結都完整顯示在畫面內，頁面沒有橫向捲動', async ({ page }) => {
    await page.goto('');
    for (const link of await page.locator('.index-nav a').all()) {
      await expect(link).toBeInViewport({ ratio: 1 });
    }
    expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(375);
  });

  test('點導覽連結換頁，目標頁的連結標示為目前頁面', async ({ page }) => {
    await page.goto('');
    const hrefs = await page.locator('.index-nav a').evaluateAll((links) => links.map((a) => a.getAttribute('href')));
    for (const href of hrefs) {
      await page.locator(`.index-nav a[href="${href}"]`).tap();
      await expect(page).toHaveURL(new URL(href, page.url()).href);
      await expect(page.locator(`.index-nav a[href="${href}"]`)).toHaveAttribute('aria-current', 'page');
    }
  });

  for (const [name, toggle] of [['深淺色', '#mode-toggle'], ['語系', '#lang-toggle']]) {
    test(`${name}選單在畫面內打開，點選單外面就收起`, async ({ page }) => {
      await page.goto('');
      const menu = page.locator(`${toggle} + .dropdown-menu`);
      await page.locator(toggle).tap();
      await expect(menu).toBeInViewport({ ratio: 1 });

      await page.locator('h1').tap({ position: { x: 5, y: 5 } });
      await expect(menu).toBeHidden();
    });
  }

  test('文章目錄：打開目錄視窗，點項目後關閉並捲到該段', async ({ page }) => {
    await page.goto(findPost('有目錄', (html) => html.includes('data-toc="true"')));
    const popup = page.locator('dialog#toc-popup');
    await page.locator('#toc-solo-trigger').tap();
    await expect(popup).toBeVisible();

    const link = popup.locator('.toc-link').last();
    const id = decodeURIComponent((await link.getAttribute('href')).slice(1));
    await link.tap();
    await expect(popup).toBeHidden();
    await expect(page.locator(`[id="${id}"]`)).toBeInViewport();
  });
});
