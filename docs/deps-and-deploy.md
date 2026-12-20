# 相依套件、升級與部署

## assets/lib 由 npm 鎖定版本，檔案提交在 repo

`_config.yml` 開啟 `assets.self_host.enabled: true`，前端資源（fontawesome、mermaid、glightbox、tocbot…）改由站內 `assets/lib` 提供，路徑由 `_data/origin/basic.yml` 決定。非 production 建置另外從 `_data/origin/cors.yml` 讀完整 Bootstrap CSS 的網址。這些檔案直接提交在 repo。

- 版本寫在根目錄 `package.json`（exact），`package-lock.json` 記錄 sha512。`.npmrc` 設了 `ignore-scripts` 與 `save-exact`。
- `tools/sync-lib.mjs` 以一張「npm 套件、來源檔、`assets/lib` 目的路徑」的表，把檔案從 `node_modules` 複製到暫存目錄 `assets/.lib-staging`。表內列出的頂層目錄因此整個重建，舊版多出來的檔案不會留下。`fonts/`、`LICENSE` 等不在表內的項目原樣複製過去。全部成功後，暫存目錄才換成 `assets/lib`。主題新增需要的檔案時，在表內補一筆。
- 更新步驟是 `npm install <pkg>@<ver>`、`npm run sync-lib`，再把 `package.json`、`package-lock.json`、`assets/lib/` 一起提交。沒先跑 `npm ci`，或新版改了來源路徑時，sync-lib 列出複製失敗的套件與路徑後以結束碼 1 結束，`assets/lib` 維持原狀。執行到一半被中斷時留下的 `assets/.lib-staging` 與 `assets/.lib-backup`，下次執行會先清掉，`assets/lib` 不在時則從 `.lib-backup` 還原。
- 修改 sync-lib 後，先跑 `npm ci`，再執行 `node tools/test-sync-lib.mjs`。它在暫存副本模擬缺檔、來源無法讀取與替換失敗，確認 `assets/lib` 不變，也確認正常同步會刪掉舊檔、保留表外項目，連跑兩次結果相同，並能從中斷的執行還原。
- CI 的 `lib` job 跑 `npm ci && npm run sync-lib`，`assets/lib` 有任何變動就失敗，deploy 要等它通過。Dependabot 的 npm PR 只改 `package.json` 與 lock，要在其分支上跑 sync-lib 並提交 `assets/lib` 後推回。
- mermaid 等 dist 檔已把相依套件（DOMPurify、KaTeX…）打包進去。lock 裡間接相依的版本與站上檔案無關，`npm audit` 也看不到 bundle 內的版本；要確認實際版本，直接讀 `assets/lib` 裡的檔案。目前停在 mermaid 11.x，因為 `assets/js/mermaid-render.js` 照 11 寫，`.github/dependabot.yml` 因此忽略 mermaid 的大版本更新。升級 mermaid 前讀[主題文件](theme.md)的「Mermaid」。
- `assets/lib/altcha` 不屬於主題，是電子報頁訂閱表單的 ALTCHA 元件，由 `assets/js/newsletter.js` 在讀者第一次聚焦表單時載入。它的大版本要跟著 listmonk 的伺服器端走，所以 Dependabot 也忽略它的大版本更新。
- `assets/lib/ai-search-snippet` 也不屬於主題，是頂欄 AI 搜尋的 `@cloudflare/ai-search-snippet`，由 `assets/js/ai-search.js` 在第一次使用時載入。它還在 0.0.x，升級後確認 `ai-search.js` 設的屬性與 `_data/locales/<lang>.yml` 的 `ai_search.modal` 鍵仍然有效。
- `@playwright/test` 是 `devDependencies` 裡唯一的套件，只給 `tools/e2e/` 的[瀏覽器測試](local-development.md#瀏覽器測試)用，不會複製進 `assets/lib`。Dependabot 的 npm 群組也包含它；只升級它的 PR 不會改到 `assets/lib`，sync-lib 跑完沒有變動。瀏覽器不在 npm 套件裡，由 `npx playwright install` 下載鎖定版本對應的 Chromium；CI 每次重新安裝，本機升級後要再執行一次。

## 升級 Ruby

同時更新 `.github/workflows/pages-deploy.yml` 的 `ruby-version`（加引號，例如 `'4.0'`，否則 YAML 讀成數字，會自動跟到下一個小版本）。用新版附的 bundler 跑 `bundle install` 重新鎖定 `Gemfile.lock`，應該只改到 `BUNDLED WITH`。[本機執行指南](local-development.md)與兩份 README 的 Ruby 版本一起改，再跑 `bash tools/test.sh` 與 `ruby tools/diff-site.rb main`。

## 部署

`.github/workflows/pages-deploy.yml` 在 push 到 `main`（`paths-ignore`：`.gitignore`、`README.md`、`README.zh-TW.md`、`LICENSE`、`docs/**`、`CLAUDE.md`、`AGENTS.md`）、開 PR 或手動 `workflow_dispatch` 時觸發。build job 先用 runner 內建的 Node 執行 `npm ci` 並安裝 Chromium，再以 Ruby 4.0 執行 `bash tools/test.sh --baseurl <base_path> --e2e`，與本機推送前跑的是同一支腳本，檢查項目與順序見[本機執行指南](local-development.md#送出前驗證)。`<base_path>` 由 `configure-pages` 提供，自訂網域時是空字串，必須等於 `_config.yml` 的 `baseurl`，不一致時 html-proofer 會回報大量斷掉的連結。任一項檢查失敗，腳本就以非零結束碼結束，build job 不會列出 IndexNow 網址，也不會上傳成品，deploy job 因此不會執行。build job 失敗時，會把 Playwright 的 HTML 報告上傳成 `playwright-report` artifact，診斷方式見[本機執行指南](local-development.md#瀏覽器測試)。全部通過後，以 `upload-pages-artifact` 與 `deploy-pages` 部署。要新增或調整檢查，只改 `tools/test.sh`。PR 只跑建置與檢查，不列 IndexNow 網址、不上傳成品，也不部署。

只改 `paths-ignore` 所列檔案的 push 不跑整個 workflow。`pull_request` 刻意不設路徑過濾，純文件的 PR 照樣跑 `tools/check-doc-links.rb`，日後把 job 設成必要檢查時，也不會因為 workflow 被略過而一直等不到結果。純文件變更不開 PR、直接推到 `main` 時不會檢查連結，斷掉的連結要等下一次改到網站的 push 才會發現。`workflow_dispatch` 不看 `paths-ignore`；從 `main` 以外的分支手動執行時，`github-pages` environment 只允許 `main` 部署，deploy job 會被拒絕。

站台由 Actions 自行建置後上傳成品。repo 設定的 Pages 來源是 GitHub Actions，GitHub Pages 內建的 Jekyll 流程不會執行，這也是 repo 內 `_plugins/` 能生效的前提。

## IndexNow

- `tools/test.sh` 每次建置後執行 `ruby tools/indexnow.rb --check`，只檢查金鑰檔與剛建好的三份 sitemap，不連網，所以 PR 與本機也跑。
- push 與手動執行時，build job 最後執行 `tools/indexnow.rb`，比對剛建好的三份 sitemap 與線上版本，列出新增、`lastmod` 改變或被移除的網址；做法與不整份重送的原因見檔頭註解。腳本本身不發請求，可以在本機以 `ruby tools/indexnow.rb _site` 重跑，看這次部署會送哪些網址。
- deploy 完成後，`indexnow` job（`permissions: {}`）把這份清單 POST 到 `api.indexnow.org`，轉給 Bing 等搜尋引擎。
- 根目錄的 `<key>.txt`（檔名等於內容、不含換行）是驗證金鑰，已列在 `exclude_from_localization`。不要改名或讓編輯器補上換行，否則 build 會失敗。

## 供應鏈

- gem 版本以 `Gemfile.lock` 為準，CI 以 frozen 模式安裝並核對其中的 CHECKSUMS。改 `Gemfile` 後要一併提交更新過的 lock 檔。
- workflow 裡的 actions 以 commit SHA 指定，行尾的 `# vX.Y.Z` 註解要保留，Dependabot 靠它同時更新 SHA 與版本號。
- 寫入權限（`pages: write`、`id-token: write`）只給 deploy job，build job 只有 `contents: read` 與 `pages: read`。
- `.github/dependabot.yml` 每週檢查 bundler、github-actions 與 npm（npm 的 minor 與 patch 合成一個 PR），新版本發布滿 7 天後才提出 PR。
- main 有 `protect-main` ruleset，禁止刪除與 force-push。
