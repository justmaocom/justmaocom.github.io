import { test, expect, findPost } from './fixtures.mjs';

const POST = findPost('有英文版', (html) => html.includes('hreflang="en"'));
const GOOGLEBOT = 'Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)';
const stored = (page, key) => page.evaluate((k) => localStorage.getItem(k), key);

// 進站方式 entry：direct 直接開網址；search 從搜尋引擎點進來；
// internal 先開繁中首頁，在頁面上改存的語系（選單會蓋掉它），再點導覽列的連結
const ROWS = [
  { name: '直接開首頁、沒選過、瀏覽器簡中 → 簡中首頁', locale: 'zh-CN', entry: 'direct', start: '', expected: 'zh-CN/', hint: false },
  { name: '直接開首頁、沒選過、瀏覽器英文 → 英文首頁', locale: 'en-US', entry: 'direct', start: '', expected: 'en/', hint: false },
  { name: '直接開首頁、沒選過、瀏覽器香港繁中 → 留在繁中首頁', locale: 'zh-HK', entry: 'direct', start: '', expected: '', hint: false },
  { name: '直接開文章、沒選過、瀏覽器英文 → 留在原頁並顯示提示', locale: 'en-US', entry: 'direct', start: POST, expected: POST, hint: true },
  { name: '從搜尋引擎進首頁、沒選過、瀏覽器英文 → 留在原頁並顯示提示', locale: 'en-US', entry: 'search', start: '', expected: '', hint: true },
  { name: '選過英文、直接開繁中文章 → 同一篇的英文版', stored: 'en', locale: 'zh-TW', entry: 'direct', start: POST, expected: `en/${POST}`, hint: false },
  { name: '選過繁中、瀏覽器英文、直接開英文首頁 → 繁中首頁', stored: 'zh-TW', locale: 'en-US', entry: 'direct', start: 'en/', expected: '', hint: false },
  { name: '選過英文、站內點連結進繁中頁 → 不導向', stored: 'en', locale: 'zh-TW', entry: 'internal', start: 'blog/', expected: 'blog/', hint: false },
  { name: '爬蟲、瀏覽器英文、直接開首頁 → 不導向也不提示', ua: GOOGLEBOT, locale: 'en-US', entry: 'direct', start: '', expected: '', hint: false }
];

for (const row of ROWS) {
  test.describe(() => {
    test.use({
      locale: row.locale,
      ...(row.ua && { userAgent: row.ua }),
      ...(row.stored && row.entry !== 'internal' && { stored: { 'site-lang': row.stored } })
    });

    test(row.name, async ({ page }) => {
      if (row.entry === 'internal') {
        await page.goto('');
        await page.evaluate((lang) => localStorage.setItem('site-lang', lang), row.stored);
        await page.locator(`.index-nav a[href$="/${row.start}"]`).click();
      } else {
        await page.goto(row.start, row.entry === 'search' ? { referer: 'https://www.google.com/' } : {});
      }

      await expect(page).toHaveURL(row.expected);
      // 語系選單出現代表 i18n.js 已跑完，這時才能確認提示列有沒有出現
      await expect(page.locator('#lang-toggle')).toBeVisible();
      await expect(page.locator('.lang-hint')).toHaveCount(row.hint ? 1 : 0);
    });
  });
}

test('在文章頁從語系選單選英文：到同一篇的英文版並記住選擇', async ({ page }) => {
  await page.goto(POST);
  await page.locator('#lang-toggle').click();
  await page.locator('.lang-switcher a[hreflang="en"]').click();

  await expect(page).toHaveURL(`en/${POST}`);
  await expect(page.locator('html')).toHaveAttribute('lang', 'en');
  expect(await stored(page, 'site-lang')).toBe('en');
});

test.describe('瀏覽器英文、沒選過語系', () => {
  test.use({ locale: 'en-US' });

  test('點提示列的連結切到英文版，之後直接開繁中頁也導向英文', async ({ page }) => {
    await page.goto(POST);
    await page.locator('.lang-hint a').click();
    await expect(page).toHaveURL(`en/${POST}`);

    await page.goto(POST);
    await expect(page).toHaveURL(`en/${POST}`);
  });

  test('關閉提示列後，下次從站外進來不再顯示', async ({ page }) => {
    await page.goto(POST);
    await page.locator('.lang-hint-close').click();
    await expect(page.locator('.lang-hint')).toHaveCount(0);
    expect(await stored(page, 'site-lang-hint-dismissed')).not.toBeNull();

    await page.goto(POST);
    await expect(page).toHaveURL(POST);
    await expect(page.locator('#lang-toggle')).toBeVisible();
    await expect(page.locator('.lang-hint')).toHaveCount(0);
  });
});
