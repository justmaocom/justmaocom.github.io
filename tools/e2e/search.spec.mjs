import { test, expect, searchIndex } from './fixtures.mjs';

const ENTRIES = searchIndex();

test.describe('文章列表的搜尋', () => {
  test('聚焦搜尋欄之前不下載 search.json', async ({ page }) => {
    const requested = [];
    page.on('request', (request) => request.url().includes('search.json') && requested.push(request.url()));
    await page.goto('blog/');
    expect(requested).toEqual([]);

    await Promise.all([page.waitForRequest(/search\.json$/), page.locator('#post-search-input').focus()]);
  });

  test('輸入一篇文章的標題：顯示篇數，列出符合的文章', async ({ page }) => {
    const post = ENTRIES[0];
    // 每個以空白分隔的字詞都出現在標題、分類、標籤或內文裡才算符合，不分大小寫；別篇引用這個標題時也算
    const words = post.title.toLowerCase().split(/\s+/);
    const hits = ENTRIES.filter((e) =>
      words.every((word) => [e.title, e.categories, e.tags, e.content].join(' ').toLowerCase().includes(word))
    );

    await page.goto('blog/');
    const search = page.locator('#post-search');
    await page.locator('#post-search-input').fill(post.title);

    const results = (await search.getAttribute('data-results')).replace(':count', hits.length).replace(':query', post.title);
    await expect(search.locator('.post-search-status')).toHaveText(results);
    await expect(search.locator('.post-search-results a')).toHaveText(hits.map((e) => e.title));
    await expect(search.locator(`.post-search-results a[href="${post.url}"]`)).toHaveText(post.title);
  });

  test('找不到時顯示沒有結果', async ({ page }) => {
    await page.goto('blog/');
    const search = page.locator('#post-search');
    await page.locator('#post-search-input').fill('zqxjv 不可能出現的字');

    await expect(search.locator('.post-search-status')).toHaveText(await search.getAttribute('data-empty'));
    await expect(search.locator('.post-search-results li')).toHaveCount(0);
  });

  test('search.json 下載失敗：顯示載入失敗而不是沒有結果；網路恢復後按重試列出結果', async ({ page }) => {
    let offline = true;
    await page.route(/search\.json$/, (route) => (offline ? route.abort() : route.continue()));
    const post = ENTRIES[0];

    await page.goto('blog/');
    const search = page.locator('#post-search');
    const retry = search.locator('.post-search-retry');
    await page.locator('#post-search-input').fill(post.title);

    await expect(search.locator('.post-search-status')).toHaveText(await search.getAttribute('data-error'));
    await expect(search.locator('.post-search-results li')).toHaveCount(0);

    offline = false;
    await retry.click();
    await expect(search.locator(`.post-search-results a[href="${post.url}"]`)).toHaveText(post.title);
    await expect(retry).toBeHidden();
  });

  test('清除鈕清空搜尋欄與結果', async ({ page }) => {
    await page.goto('blog/');
    const search = page.locator('#post-search');
    const input = page.locator('#post-search-input');
    await input.fill(ENTRIES[0].title);
    await expect(search.locator('.post-search-results li').first()).toBeVisible();

    await search.locator('.post-search-clear').click();
    await expect(input).toHaveValue('');
    await expect(search.locator('.post-search-results li')).toHaveCount(0);
    await expect(search.locator('.post-search-status')).toHaveText('');
    await expect(search.locator('.post-search-clear')).toBeHidden();
  });
});

test.describe('AI 搜尋', () => {
  const OPEN = /(^|\s)open(\s|$)/;

  test('Ctrl/⌘+K 打開搜尋視窗並聚焦輸入框，Esc 關閉後可以再打開', async ({ page }) => {
    await page.goto('');
    const modal = page.locator('search-modal-snippet .modal-container');

    await page.keyboard.press('ControlOrMeta+k');
    await expect(modal).toHaveClass(OPEN);
    await expect(page.locator('search-modal-snippet .modal-search-input')).toBeFocused();

    await page.keyboard.press('Escape');
    await expect(modal).not.toHaveClass(OPEN);

    await page.keyboard.press('ControlOrMeta+k');
    await expect(modal).toHaveClass(OPEN);
  });

  test.describe(() => {
    test.use({ colorScheme: 'dark' });

    test('點頂欄的 AI 搜尋按鈕打開視窗，深色模式下視窗也是深色', async ({ page }) => {
      await page.goto('');
      await page.locator('#ai-search-trigger').click();

      await expect(page.locator('search-modal-snippet .modal-container')).toHaveClass(OPEN);
      await expect(page.locator('html')).toHaveAttribute('data-bs-theme', 'dark');
      await expect(page.locator('search-modal-snippet')).toHaveAttribute('theme', 'dark');
    });
  });
});
