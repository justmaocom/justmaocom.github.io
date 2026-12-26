# 本機執行指南

這個網站使用 Jekyll 與 Chirpy 主題。主題程式碼已搬進 repo，停在 Chirpy 7.6.0，不需要另外安裝主題 gem。CI 使用 Ruby 4.0，本機也應使用 Ruby 4.0，避免 Ruby 與 Bundler 版本不相容。

## 環境需求

請先安裝下列工具：

- Git
- Ruby 4.0
- Bundler
- Bash。macOS 與 Linux 可直接使用，Windows 建議透過 WSL 或 Git Bash 執行專案腳本。

macOS 內建的 Ruby 2.6 無法執行此專案。可透過 rbenv、asdf 或 Homebrew 安裝 Ruby 4.0，用 Homebrew 時安裝 `ruby`。

先前照舊版說明裝過 `ruby@3.4` 的話，先改連結到 `ruby`，並從 `PATH` 拿掉 `ruby@3.4` 的 `bin` 目錄：

```bash
brew unlink ruby@3.4
brew link ruby
```

完成後先檢查目前 shell 實際使用的版本：

```bash
ruby -v
bundle -v
```

`ruby -v` 應顯示 `ruby 4.0.x`。若仍顯示 `2.6.x` 或 `3.4.x`，請先修正 Ruby 版本管理工具的 shell 設定，再繼續安裝依賴。

## 首次設定

從 GitHub 取得專案，再安裝 Ruby gems：

```bash
git clone https://github.com/justmaocom/justmaocom.github.io.git
cd justmaocom.github.io
bundle install
```

`assets/lib` 存放 Chirpy 使用的字型與前端套件。這些檔案已提交在 repository 內，建置與預覽網站不需要 Node.js。更新方式見[更新 assets/lib](#更新-assetslib)。

專案也需要完整的 Git 歷史來計算文章最後更新時間。一般 clone 不需額外處理。若曾使用 `--depth` 建立淺層 clone，可先檢查：

```bash
git rev-parse --is-shallow-repository
```

結果是 `true` 時，再取得完整歷史：

```bash
git fetch --unshallow
```

## 啟動開發伺服器

在 repository 根目錄執行：

```bash
bash tools/run.sh
```

瀏覽器開啟 [http://127.0.0.1:4000](http://127.0.0.1:4000)。開發伺服器已啟用 LiveReload，修改文章或版面後會重新產生頁面。修改 `_config.yml` 後需要停止並重新啟動伺服器。

按 `Ctrl+C` 可停止伺服器。

需要讓同一個區域網路內的其他裝置連線時，改綁所有網路介面：

```bash
bash tools/run.sh -H 0.0.0.0
```

其他裝置需使用這台電腦的區網 IP 與連接埠 `4000`。此模式會讓區網內的裝置存取開發站台，不使用時請維持預設的 `127.0.0.1`。

要用正式環境設定預覽，可執行：

```bash
bash tools/run.sh -p
```

## 預覽草稿

`_drafts/` 內的草稿不會出現在一般開發伺服器。預覽草稿時直接執行 Jekyll：

```bash
bundle exec jekyll serve --livereload --drafts --host 127.0.0.1
```

若文章已放在 `_posts/` 且 front matter 設為 `published: false`，則使用：

```bash
bundle exec jekyll serve --livereload --unpublished --host 127.0.0.1
```

這是兩種不同的草稿流程。`_drafts/` 不需要 `draft: true`。

## 送出前驗證

執行與 CI 相同的 production 建置及站內連結檢查：

```bash
bash tools/test.sh
```

CI 的 build job 執行同一支腳本，以 `--baseurl` 傳入 GitHub Pages 的路徑，並帶 `--e2e` 跑[瀏覽器測試](#瀏覽器測試)。本機不帶 `--baseurl` 時，腳本讀 `_config.yml` 的 `baseurl`。兩者必須相同。要新增或調整檢查，只改 `tools/test.sh`，CI 會一起執行。

開發伺服器（`bash tools/run.sh`）啟動前與這支測試腳本建置前，都會執行 `ruby tools/check-content.rb`。也可以單獨執行這個指令，依錯誤訊息中的語系和檔案路徑補齊[三語來源](translation-guide.md#建置前檢查)，或縮短新文章[過長的標題與英文描述](chirpy-post-authoring.md#標題與描述的長度)。有錯誤時，開發伺服器不會啟動。直接執行 Jekyll 或 LiveReload 重新建置時不會跑這項檢查。

測試腳本接著執行 `ruby tools/check-scripts.rb`，檢查[本站腳本](theme.md#本站的-js)（`assets/js/*.js`）都列在 `_config.yml` 的 `exclude_from_localization`，樣板也都以 `versioned` 濾鏡引用。錯誤訊息會指出腳本，以及要改的設定或樣板行號。修改這支腳本後，執行 `ruby tools/test-scripts.rb`，用暫存資料確認它會回報錯誤。

再來執行 `bundle exec ruby tools/check-doc-links.rb`，檢查 `docs/`、README 與 skill 文件裡的相對連結。連結的目標要是 git 追蹤的檔案或目錄，`#` 後面的錨點要對得上目標文件的標題。程式碼區塊裡的連結不檢查。`_posts/`、`_drafts/` 與 `_tabs/` 的連結是站內網址，這支腳本不檢查。修改這支腳本後，執行 `bundle exec ruby tools/test-doc-links.rb`，用暫存資料確認它會回報錯誤。

這些檢查通過後，測試腳本會刪除舊的 `_site/`、重新建置網站，以 `tools/check-i18n.rb`、`tools/check-seo.rb`、`tools/indexnow.rb --check` 與 `tools/check-asset-version.rb` 檢查語系網址、SEO 輸出、[IndexNow](deps-and-deploy.md#indexnow) 金鑰檔與 sitemap，以及 CSS、JS 版本，再用 html-proofer 檢查產生的 HTML。外部網址不在檢查範圍內。指令成功結束且沒有錯誤訊息，才算通過驗證。

只想檢查部分輸出時，可先建置，再指定 `_site/` 內的目錄或 HTML 檔：

```bash
JEKYLL_ENV=production bundle exec jekyll build -d _site
bundle exec htmlproofer _site/posts --disable-external
```

### 瀏覽器測試

上面的檢查只看建置出來的檔案，讀者操作之後的狀態要在瀏覽器裡測。`tools/e2e/` 的 Playwright 測試對 production 建置的 `_site` 執行，涵蓋語系導向與切換、深淺色、手機版導覽、文章搜尋、AI 搜尋的快捷鍵、電子報表單、cookie 同意橫幅、Mermaid 配色與放大檢視，以及程式碼的複製鈕與換行鈕。文章搜尋與電子報的測試以 `page.route` 讓 `search.json` 與 ALTCHA 元件第一次下載失敗，再恢復網路，檢查錯誤提示與重試。

第一次執行前，安裝 npm 套件與 Chromium：

```bash
npm ci && npx playwright install chromium
```

`npx playwright install` 下載的是 `package-lock.json` 鎖定的 Playwright 版本對應的瀏覽器，升級 Playwright 後要再執行一次。

建置、檢查完再跑瀏覽器測試：

```bash
bash tools/test.sh --e2e
```

`_site` 已經是 production 建置時，可以只跑瀏覽器測試。`--` 之後的參數交給 Playwright，例如 `-g` 只跑標題符合的測試：

```bash
npm run test:e2e
npm run test:e2e -- -g 提示列
```

測試以 `jekyll serve --skip-initial-build` 在 `127.0.0.1:4173` 提供現有的 `_site`，不會重新建置。`_site` 不存在或不是 production 建置時，測試開始前就會結束，並提示先建置。連接埠被占用時測試直接失敗，不會接到別的伺服器。

測試不會連到外部網路，所以不會寄出確認信、建立訂閱者，也不會送出分析資料：

- Chromium 以 `--host-resolver-rules` 啟動，`127.0.0.1` 以外的網域都解析不到。
- `tools/e2e/fixtures.mjs` 攔下所有對外請求，在本機回空的內容並記下網址。cookie 同意的測試靠這份紀錄，檢查有沒有請求 Google Analytics 與 Clarity。
- 電子報的測試在本機扮演 listmonk，回 ALTCHA 題目與訂閱結果，也模擬被限流時讀不到內容的 429。listmonk 實際建立訂閱者、寄出確認信這一段，仍然只能在正式站測。

新增測試時，從 `tools/e2e/fixtures.mjs` import `test` 與 `expect`，上面的攔截與檢查才會生效；頁面有未捕捉的例外時，測試也會失敗。文章每天在變，不要寫死文章網址，用 `findPost` 從 `_site` 挑出有需要內容的文章。

測試失敗時，終端機會列出失敗的步驟與預期值。HTML 報告寫在 `tools/e2e/report`，失敗測試的 trace 與截圖寫在 `tools/e2e/test-results`，兩者都不進 git：

```bash
npx playwright show-report tools/e2e/report
npx playwright show-trace tools/e2e/test-results/<測試名稱>/trace.zip
```

trace 可以逐步查看每個動作前後的畫面、DOM、console 與網路請求。CI 的 build job 失敗時，會把 HTML 報告（含 trace 與截圖）上傳成 `playwright-report` artifact，保留 7 天。下載解壓後，以 `npx playwright show-report <資料夾>` 開啟。

## 更新 assets/lib

`assets/lib` 的版本由 `package.json` 的固定版本與 `package-lock.json` 的 sha512 integrity 決定。`tools/sync-lib.mjs` 從 `node_modules` 把主題、電子報頁訂閱表單與頂欄 AI 搜尋需要的檔案複製到 `assets/lib/`。`fonts/` 與 `LICENSE` 不受腳本管理，維持原樣。

更新需要 Node.js 與 npm。先改版本，再重新產生 `assets/lib`：

```bash
npm install <套件>@<版本>
npm run sync-lib
```

接著把 `package.json`、`package-lock.json` 與 `assets/lib/` 一起提交。CI 的 `lib` job 會執行 `npm ci && npm run sync-lib`，產生的檔案與提交的 `assets/lib` 不同時就失敗。

Dependabot 每週檢查 npm 套件，minor 與 patch 合成一個 PR，major 各自一個 PR。這些 PR 只會修改 `package.json` 與 `package-lock.json`，所以要在 PR 分支上執行 `npm ci && npm run sync-lib`，提交 `assets/lib/` 後推回，`lib` 檢查才會通過。

mermaid 等套件的 dist 檔已把自己的相依套件打包進去。`package-lock.json` 裡的間接相依套件（例如 dompurify）升版時，站上的檔案不會改變。要修正這類漏洞，必須升級直接相依的套件，讓新版的 dist 檔帶入修正。

## 常見問題

### `bundle exec` 無法執行

先執行 `ruby -v` 與 `which ruby`。最常見的原因是 shell 仍在使用 macOS 內建的 Ruby 2.6 或舊的 Ruby 3.4。切換到 Ruby 4.0 後，重新執行 `bundle install`。

### 頁面沒有樣式、圖示或互動功能

檢查 `assets/lib` 是否與提交的內容一致：

```bash
git status -- assets/lib
```

若有檔案被修改或刪除，執行 `git restore assets/lib` 後重啟伺服器。

### 連接埠 4000 已被占用

不用 [tools/run.sh](../tools/run.sh)，直接指定其他連接埠：

```bash
bundle exec jekyll serve --livereload --host 127.0.0.1 --port 4001
```

接著開啟 [http://127.0.0.1:4001](http://127.0.0.1:4001)。

### 文章最後更新時間不正確

執行 `git rev-parse --is-shallow-repository`。若結果是 `true`，執行 `git fetch --unshallow` 後重新建置網站。
