# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 專案性質

以 [Chirpy Starter](https://github.com/cotes2020/chirpy-starter) 建立的 Jekyll 部落格，由 GitHub Actions 建置後部署到 GitHub Pages，自訂網域 `justmao.com`（`CNAME` 與 `_config.yml` 的 `url`）。站台提供繁中（預設，根目錄）、簡中（`/zh-CN/`）、英文（`/en/`）三個語系，時區 `Asia/Taipei`。push 到 `main` 就部署（只改 `docs/` 等文件時不觸發），PR 只跑建置與檢查。

## 常用指令

```bash
bundle install                # 安裝依賴（版本以已提交的 Gemfile.lock 為準）
npm ci && npm run sync-lib    # 只在更新 assets/lib 時需要；建置與預覽不需要 Node
npm ci && npx playwright install chromium  # 第一次跑瀏覽器測試前執行一次，升級 Playwright 後再執行

bash tools/run.sh             # 本機開發伺服器：bundle exec jekyll s -l，綁 127.0.0.1
bash tools/run.sh -H 0.0.0.0  # 改綁定位址
bash tools/run.sh -p          # 以 JEKYLL_ENV=production 啟動

bash tools/test.sh --e2e      # 推送前執行，等同 CI 的驗證流程
npm run test:e2e              # 只對現有的 production _site 跑瀏覽器測試，-- -g <標題> 篩選
```

`tools/test.sh` 先跑 `tools/check-content.rb`（三語來源、新文章的標題與英文描述長度）、`tools/check-scripts.rb`（`assets/js/` 的語系排除與 `versioned` 引用）與 `tools/check-doc-links.rb`（文件連結），再清掉 `_site`、從 `_config.yml` 讀 `baseurl`、以 `JEKYLL_ENV=production bundle exec jekyll b` 建置，再依序跑 `tools/check-i18n.rb`（非預設語系成品中的網址）、`tools/check-seo.rb`（SEO 輸出）、`tools/indexnow.rb --check`（IndexNow 金鑰檔與 sitemap，不連網）、`tools/check-asset-version.rb`（CSS、JS 版本）與 html-proofer（`--disable-external`）。帶 `--e2e` 時最後再跑 `tools/e2e/` 的 Playwright 瀏覽器測試；不帶時不需要 Node。CI 的 build job 跑的也是這支腳本，以 `--baseurl` 傳入 Pages 的 `base_path` 並帶 `--e2e`，所以新增或調整檢查只改 `tools/test.sh`。要拆開跑或縮小檢查範圍：

```bash
JEKYLL_ENV=production bundle exec jekyll b -d _site
ruby tools/check-i18n.rb _site                           # 參數是 _site 加上 baseurl
ruby tools/check-seo.rb _site                            # 參數相同
bundle exec htmlproofer _site/posts --disable-external   # 可只吃某個子目錄或單一 HTML 檔
```

改動應該不影響建置成品時（重構、搬主題檔案、升級 Ruby 或 gem），跑 `ruby tools/diff-site.rb main` 證明，預期會變的路徑用 `--allow '<glob>'` 放行。它要建置兩次，`tools/test.sh` 不跑它。

給人看的本機指南（安裝、草稿預覽、常見問題）在 `docs/local-development.md`。

### 本機環境

- Ruby 用 4.0，與 CI 相同，本機用 Homebrew 的 `ruby`（bundler 4.1.0）。系統預設的 Ruby 2.6.10（Bundler 1.17.2）無法執行 `bundle exec`。
- shell 沒有設定 `LANG` 時，Ruby 以 US-ASCII 讀檔，`_plugins/posts-lastmod-hook.rb` 會在建置時報 `invalid byte sequence in US-ASCII`。在 agent 的沙箱裡建置時，指令前加上 `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`。
- `gh` 可能同時登入多個帳號。開 PR 要用有本 repo 寫入權限的 `justmaocom`；作用中帳號不是它時，`gh pr create` 會回 `must be a collaborator`。切換帳號由使用者決定，agent 不要自行切換。

## 每次改動都適用的規則

- 主題程式碼已從 `jekyll-theme-chirpy` gem 搬進 repo，停在 Chirpy 7.6.0，由本站維護。要改主題行為就直接改 repo 裡的檔案；檔頭寫「覆寫自 jekyll-theme-chirpy 7.6.0」的檔案，與 7.6.0 的差異寫在檔頭。
- `_plugins/` 的 hook 以精確字串比對改寫主題與 jekyll-seo-tag 的輸出，格式一變就會靜默失效，只有 `tools/check-i18n.rb` 與 `tools/check-seo.rb` 抓得到。改主題程式碼或升級 gem 之後跑 `bash tools/test.sh`。
- `_plugins/posts-lastmod-hook.rb` 每次建置用一次 `git log` 查出所有文章的 commit，把建立之後最後一次 commit 的時間寫入 `last_modified_at`（「更新於」、JSON-LD 的 `dateModified`、sitemap 的 `lastmod`）。所以建置需要完整歷史（CI 用 `fetch-depth: 0`）。沒有動到文章內容的批次變更（圖片轉檔、全站改路徑）合併進 main 之後，要把它的完整 SHA 加進 `.lastmod-ignore-revs`，否則所有文章會同時顯示成剛更新過，搜尋引擎不再採信 `lastmod`，那次部署還會把所有文章送一次 IndexNow。SHA 要等進了 main 再填，rebase 會改變它。
- 新增介面文字（自訂 JS、CSS `content`、`_data/locales/`）時，三個語系都要給，寫法見 `docs/translation-guide.md`。
- 新增或移除追蹤碼、第三方嵌入或會寫入瀏覽器的功能，或改了 `consent.js`、listmonk 與 SMTP2GO 的追蹤設定時，三個語系的隱私權政策要一起改，細節見 `docs/analytics-privacy.md`。
- 根目錄的 `README.md` 是英文版，正體中文版是 `README.zh-TW.md`，修改其中一份時另一份要同步更新。兩份都列在 `_config.yml` 的 `exclude` 與 workflow 的 `paths-ignore`；新增其他語言的 README 時兩處都要補，否則它會被輸出到網站上。

## 依任務先讀的文件

任務涉及下表任一項時，第一步先讀對應的文件，再去讀程式碼。只做規劃、調查或回答問題時也一樣。

改了表中子系統的行為時，在同一個 PR 更新對應文件。

| 任務涉及 | 先讀 |
| --- | --- |
| `_layouts/`、`_includes/`、`_sass/`、`assets/js/`、mermaid、站台外觀（`skin`）、刪掉用不到的樣式 | `docs/theme.md` |
| `package.json`、`assets/lib/`、Dependabot 的 PR、Ruby 或 gem 升級、`.github/workflows/`、IndexNow | `docs/deps-and-deploy.md` |
| `tools/e2e/`、`tools/test.sh --e2e`、Playwright 瀏覽器測試 | `docs/local-development.md` 的「瀏覽器測試」 |
| 首頁、文章列表與分頁、頂欄導覽、頁尾、`_tabs/`、文章搜尋、AI 搜尋、專案頁 | `docs/layout.md` |
| 電子報表單、`assets/js/newsletter.js`、`../newsletter-server/`、週報 | `docs/newsletter.md`，伺服器端再讀下面的「電子報伺服器端」 |
| polyglot 設定、`_plugins/i18n-hook.rb`、`tools/check-i18n.rb`、hreflang、`assets/js/i18n.js` | `docs/i18n.md` |
| `<head>` 的 SEO 標籤、`_plugins/seo-hook.rb`、`tools/check-seo.rb`、`llms.txt`、`_plugins/markdown-hook.rb` | `docs/seo.md` |
| 分析平台、`assets/js/consent.js`、隱私權政策 | `docs/analytics-privacy.md` |

### 電子報伺服器端

本檔與 `docs/` 都公開在 GitHub 上。伺服器端的組成、限流門檻、主機設定與 listmonk 版本只寫在 `../newsletter-server/` 的 `README.md`，不寫進這個 repo 的任何檔案。

- `../newsletter-server/` 是另一個私有 git repo，放 listmonk 的伺服器端設定、三語確認頁與週報程式。改動在那邊另外提交與推送，伺服器端的 issue 也開在那個 repo。動到伺服器端之前先讀它的 `README.md`。
- 升級 `assets/lib/altcha` 的大版本前，先到 `../newsletter-server/` 確認伺服器端的 listmonk 支援新版。
- 週報程式讀的文章清單格式寫在 `docs/newsletter.md`。改了那裡列的格式，`../newsletter-server/` 的週報程式要一起改。

## SEO 方案與例行工作的狀態

SEO 執行方案和 `/seo-autopilot`、`/seo-roast` 的狀態都放在 Notion 的「SEO」頁（https://app.notion.com/p/422ee3d68c18817c9e86fd7e217190ef），不在 repo 裡。狀態包括背景資料、待辦、變更紀錄、Roast 路線圖、AI 問題清單、報告、競爭對手 sitemap，以及「關鍵字對照」database。這兩個 skill 預設把狀態寫進 repo 的 `seo/`，執行時要改成讀寫 Notion，不要重建這個目錄。`_config.yml` 的 `exclude` 保留 `seo`，萬一目錄被重建，也不會輸出到網站。

## 文章撰寫

動手前先讀對應的文件：

- 撰寫或修改文章內文前，先讀 [`docs/post-writing-style.md`](docs/post-writing-style.md)，交稿前再逐條對照一次。`tools/check-post-rewrite.mjs` 只檢查句長、段長等數字規則，開頭與結尾的句數、H2 是否說出重點、有沒有重複、術語有沒有解釋，要靠閱讀確認。
- 新增或修改 `_posts`、`_drafts` 與文章媒體前，讀 [`docs/chirpy-post-authoring.md`](docs/chirpy-post-authoring.md)。它涵蓋 front matter 範本、標題與描述的長度上限、分類與標籤的選法、作者、單篇開關、圖片與 WebP 轉檔參數、影音 embed、提示框、程式碼區塊、Liquid `raw` 與草稿流程，以 Chirpy v7.6.0 tag 為準。
- 每篇文章都要有繁中、簡中、英文三個版本，分開寫，不互相翻譯。寫法、檔案位置、簡中用詞、`tags` 與 `categories` 對照表、站內連結與系列導覽，照 [`docs/translation-guide.md`](docs/translation-guide.md)。新分類補在那份的對照表上。
- 寫系列文、或替系列新增一篇前，讀 [`docs/series-playbook.md`](docs/series-playbook.md)（何時寫成系列、slug、標題格式、三語導覽範本、導讀結構）。
- 畫封面或插圖時（新文章配圖、重畫舊封面），使用 `post-images` skill（[`.claude/skills/post-images/SKILL.md`](.claude/skills/post-images/SKILL.md)）。風格規則、範本與腳本都在 skill 的資料夾。

上面的文件沒寫到的事：

- `_data/authors.yml` 的作者資料要與 `_config.yml` 的 `author` 相同，ID 也要與 `name` 相同，因為主題的 `feed.xml` 直接把 ID 當作者名稱輸出。
- 保留 `_config.yml` 替 posts 設的 `permalink: /posts/:title/`，主題的其他連結產生邏輯依賴它。
- 文章內文不要有以 `Source: ` 開頭的行，`tools/check-i18n.rb` 會把它當成 `llms-full.txt` 的來源行檢查。
- 文章用到新的 class（Kramdown attributes）時，補進 `tools/unused-css.rb` 的 `KEEP_*`，否則之後刪樣式時會被當成沒用到。

## 清理已合併的分支

- 清理已合併的分支與 worktree 時，一併檢查並刪除已合併的本機分支與遠端 `origin` 分支，再同步本機的遠端追蹤引用。
- 刪除前確認分支目前的內容已合併到 `main`。保留預設分支、仍有開啟中 PR 的分支、含未合併變更的分支，以及有未提交變更的 worktree。

## Commit 訊息

沿用現有歷史的慣例：Conventional Commits 前綴（含 scope）搭配正體中文描述，例如 `ci(pages): 啟用 checkout 的 submodules`、`chore(config): 設定站台基本資訊與語系`。
