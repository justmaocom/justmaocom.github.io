// 對 production 建置的 _site 跑瀏覽器測試。執行方式與診斷見 docs/local-development.md 的「瀏覽器測試」。
import fs from 'node:fs';
import { defineConfig, devices } from '@playwright/test';
import { BASEURL, ROOT, SITE } from './fixtures.mjs';

// Playwright 先啟動 webServer 才跑 globalSetup，_site 不在時只會等到逾時，所以在這裡先檢查
const index = `${SITE}/index.html`;
if (!fs.existsSync(index) || !fs.readFileSync(index, 'utf8').includes('analyticsLoaders')) {
  throw new Error(
    `${index} 不存在或不是 production 建置。先執行 bash tools/test.sh，` +
      `或 JEKYLL_ENV=production bundle exec jekyll b -d _site${BASEURL}`
  );
}

const PORT = 4173;

export default defineConfig({
  testDir: '.',
  testMatch: '*.spec.mjs',
  // 輸出留在 tools/ 底下，Jekyll 不會把它建置進 _site
  outputDir: 'test-results',
  reporter: [['list'], ['html', { open: 'never', outputFolder: 'report' }]],
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: 0,
  webServer: {
    command:
      `bundle exec jekyll serve --skip-initial-build --no-watch -H 127.0.0.1 -P ${PORT} -d _site${BASEURL}` +
      (BASEURL ? ` -b ${BASEURL}` : ''),
    cwd: ROOT,
    env: { LANG: 'en_US.UTF-8', LC_ALL: 'en_US.UTF-8' },
    url: `http://127.0.0.1:${PORT}${BASEURL}/`,
    // 固定連接埠，沿用既有伺服器可能接到別的 worktree 的 _site
    reuseExistingServer: false
  },
  use: {
    // Desktop Chrome 的 UA 不含 HeadlessChrome；i18n.js 把 headless 當爬蟲，不導向也不顯示提示
    ...devices['Desktop Chrome'],
    baseURL: `http://127.0.0.1:${PORT}${BASEURL}/`,
    // 預設的 en-US 會讓每次開首頁都被導向 /en/
    locale: 'zh-TW',
    // 不指定時跟著機器的時區，在歐洲的機器上每個測試都會出現 cookie 同意橫幅
    timezoneId: 'Asia/Taipei',
    trace: 'retain-on-failure',
    screenshot: 'only-on-failure',
    launchOptions: {
      // 底線：測試漏攔的請求也連不到外部網域，不會寄信、訂閱或送出分析資料
      args: ['--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1']
    }
  }
});
