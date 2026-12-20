import { test, expect, findPost } from './fixtures.mjs';

// 本站的 Mermaid 配色（assets/js/mermaid-render.js 的 PALETTE）。退回 Mermaid 原本的配色時，這裡會對不上
const PALETTE = {
  light: { node: '#ffffff', decision: '#F6EEDB' },
  dark: { node: '#25292D', decision: '#332D22' }
};
const rgb = (hex) => `rgb(${hex.match(/\w\w/g).map((h) => parseInt(h, 16)).join(', ')})`;

// 要有一般節點和判斷節點的流程圖，才驗得到兩種顏色
const MERMAID_POST = findPost('有一般節點與判斷節點的 Mermaid 流程圖', (html) =>
  [...html.matchAll(/<code class="language-mermaid">([^<]*)</g)].some(
    ([, src]) => /^(flowchart|graph)\b/.test(src) && /\w\[/.test(src) && /\w\{/.test(src)
  )
);

const codeLines = (html) =>
  [...html.matchAll(/<td class="rouge-code"><pre>([\s\S]*?)<\/pre>/g)].map(([, code]) =>
    Math.max(...code.replace(/<[^>]+>/g, '').split('\n').map((line) => line.length))
  );
const CODE_POST = findPost('有很長與很短的程式碼', (html) => {
  const lengths = codeLines(html);
  return Math.max(...lengths) > 150 && Math.min(...lengths) < 40;
});

test('Mermaid 圖用本站配色，切換深色時改用深色配色重畫', async ({ page }) => {
  await page.goto(MERMAID_POST);
  const svg = page
    .locator('pre.mermaid svg')
    .filter({ has: page.locator('g.node > polygon') })
    .filter({ has: page.locator('g.node > rect') })
    .first();
  const fill = (selector) => () => svg.locator(selector).first().evaluate((el) => getComputedStyle(el).fill);
  const node = fill('g.node:not(.pass):not(.fail) > rect');
  const decision = fill('g.node:not(.pass):not(.fail) > polygon');

  await expect.poll(node).toBe(rgb(PALETTE.light.node));
  await expect.poll(decision).toBe(rgb(PALETTE.light.decision));

  await page.locator('#mode-toggle').click();
  await page.locator('#mode-toggle + .dropdown-menu .dropdown-item[data-theme-mode="dark"]').click();
  await expect.poll(node).toBe(rgb(PALETTE.dark.node));
  await expect.poll(decision).toBe(rgb(PALETTE.dark.decision));
});

// data-strings 與 locale 相同由 tools/check-i18n.rb 檢查，這裡確認腳本把它們放到對的地方
test('點 Mermaid 圖開啟放大檢視，介面文字取自 data-strings，Esc 關閉後焦點回到圖上', async ({ page }) => {
  await page.goto(MERMAID_POST);
  const t = JSON.parse(await page.locator('script[src*="/assets/js/mermaid-zoom.js"]').getAttribute('data-strings'));
  const diagram = page.getByRole('button', { name: t.open, exact: true }).first();

  await diagram.click();
  const dialog = page.getByRole('dialog', { name: t.dialog, exact: true });
  await expect(dialog).toBeVisible();
  for (const name of [t.out, t.in]) await expect(dialog.getByRole('button', { name, exact: true })).toBeVisible();
  await expect(dialog.getByRole('button', { name: t.reset, exact: true })).toHaveText(t.resetText);
  await expect(dialog.getByRole('button', { name: t.close, exact: true })).toBeFocused();

  await page.keyboard.press('Escape');
  await expect(dialog).toBeHidden();
  await expect(diagram).toBeFocused();
});

test.describe('程式碼區塊', () => {
  test('複製鈕把程式碼放進剪貼簿，按鈕暫時顯示已複製', async ({ page, context }) => {
    await context.grantPermissions(['clipboard-read', 'clipboard-write']);
    await page.goto(CODE_POST);
    const header = page.locator('.code-header').first();
    const button = header.locator('[data-title-succeed]');
    const label = button.locator('span');
    const original = await label.textContent();
    // 照主題的 ClipboardJS：複製的是程式碼本身，不含行號，也不含結尾的換行
    const code = (await header.locator('xpath=following-sibling::*[1]').locator('.rouge-code').textContent()).replace(/\n$/, '');

    await button.click();
    await expect(label).toHaveText(await button.getAttribute('data-title-succeed'));
    expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(code);
    await expect(label).toHaveText(original, { timeout: 3000 });
  });

  test('換行鈕只在程式碼超出寬度時出現；按下後換行、不再橫向捲動，再按恢復', async ({ page }) => {
    await page.goto(CODE_POST);
    const headers = page.locator('.code-header');
    const lengths = await headers.evaluateAll((els) =>
      els.map((h) => Math.max(...h.nextElementSibling.textContent.split('\n').map((line) => line.length)))
    );
    const block = (i) => headers.nth(i).locator('xpath=following-sibling::*[1]');
    const overflows = (i) => block(i).evaluate((el) => el.scrollWidth > el.clientWidth);
    const wide = lengths.indexOf(Math.max(...lengths));
    const narrow = lengths.indexOf(Math.min(...lengths));
    expect(await overflows(wide), '最長的程式碼應該超出區塊寬度').toBe(true);
    expect(await overflows(narrow), '最短的程式碼不該超出區塊寬度').toBe(false);

    await expect(headers.nth(narrow).locator('[data-wrap]')).toBeHidden();

    const button = headers.nth(wide).locator('[data-wrap]');
    await expect(button).toBeVisible();
    await button.click();
    await expect(block(wide)).toHaveClass(/(^|\s)wrap(\s|$)/);
    await expect(button).toHaveAttribute('aria-pressed', 'true');
    expect(await overflows(wide)).toBe(false);

    await button.click();
    await expect(block(wide)).not.toHaveClass(/(^|\s)wrap(\s|$)/);
    await expect(button).toHaveAttribute('aria-pressed', 'false');
    expect(await overflows(wide)).toBe(true);
  });
});
