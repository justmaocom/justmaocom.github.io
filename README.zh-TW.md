# JustMao

[![Build and Deploy](https://github.com/justmaocom/justmaocom.github.io/actions/workflows/pages-deploy.yml/badge.svg?branch=main)](https://github.com/justmaocom/justmaocom.github.io/actions/workflows/pages-deploy.yml?query=branch%3Amain) [![License: MIT](https://img.shields.io/github/license/justmaocom/justmaocom.github.io)](LICENSE) [![Content: CC BY 4.0](https://img.shields.io/badge/content-CC%20BY%204.0-lightgrey)](https://creativecommons.org/licenses/by/4.0/) [![Website](https://img.shields.io/website?url=https%3A%2F%2Fjustmao.com)](https://justmao.com) [![Last commit](https://img.shields.io/github/last-commit/justmaocom/justmaocom.github.io/main)](https://github.com/justmaocom/justmaocom.github.io/commits/main)

[English](README.md) | 正體中文

[justmao.com](https://justmao.com) 的原始碼。這是 JustMao 的個人網站，記錄 coding agent 的 skill 與工作流程、agent 帶來的資安問題，以及開源工具的原始碼拆解。

網站以 [Jekyll](https://jekyllrb.com/) 和 [Chirpy](https://github.com/cotes2020/jekyll-theme-chirpy) 主題建置，透過 GitHub Actions 部署到 GitHub Pages。每篇文章都有正體中文、簡體中文與英文三個版本。

## 技術與設定

- Ruby 4.0 與 Jekyll 4.4，Chirpy 7.6.0 的主題程式碼放在 repository 內
- [jekyll-polyglot](https://github.com/untra/polyglot) 多語系，正體中文在網站根目錄，簡體中文在 `/zh-CN/`，英文在 `/en/`
- `assets/lib` 提供自架的字型與前端套件，版本由 `package.json` 與 `package-lock.json` 鎖定
- 首頁是 landing（精選教學、最新文章、週報訂閱、系列、主題），文章列表在 `/blog/`
- 文章搜尋只在文章列表，第一次使用時才下載搜尋索引
- 每一頁的頂欄都有 AI 搜尋，由 Cloudflare AI Search 處理：按放大鏡或 Ctrl/⌘+K 打開搜尋視窗，第一次使用時才載入，只列出目前語系的文章
- 頂欄導覽「電子報」頁的訂閱表單，送到自架的 [listmonk](https://listmonk.app/)；[ALTCHA](https://altcha.org/) 工作量證明驗證在讀者第一次點進表單時才載入
- production 啟用 Google Analytics 與 Microsoft Clarity，歐洲時區的訪客同意後才載入
- `llms.txt` 文章索引、收錄每篇文章全文的 `llms-full.txt`，以及請求帶 `Accept: text/markdown` 時回傳的 Markdown 版文章
- 自訂網域 `justmao.com`，前面經過 Cloudflare

## 主題程式碼在 repository 內

網站不再使用 `jekyll-theme-chirpy` gem。建置會讀到的 Chirpy layout、include、樣式、腳本與介面文字，已從 Chirpy 7.6.0 搬進這個 repository。它們停在 7.6.0，不再跟著上游發版，要修改時直接改 repository 內的檔案。

## 本機執行

請先安裝 Git、Ruby 4.0、Bundler 與 Bash。macOS 內建的 Ruby 2.6 無法執行此專案。使用 Homebrew 時安裝 `ruby` 即可。先前照舊版說明裝過 `ruby@3.4` 的話，執行 `brew unlink ruby@3.4` 與 `brew link ruby`，並從 `PATH` 拿掉 `ruby@3.4` 的 `bin` 目錄，`ruby -v` 才會顯示 4.0。

```bash
git clone https://github.com/justmaocom/justmaocom.github.io.git
cd justmaocom.github.io
bundle install
bash tools/run.sh
```

網站預設位於 [http://127.0.0.1:4000](http://127.0.0.1:4000)。`assets/lib` 的檔案已提交在 repository 內，建置與預覽網站不需要 Node.js。要更新這些前端套件，請見[本機執行指南](docs/local-development.md#更新-assetslib)。

本專案使用 Git 歷史計算文章最後更新時間，請勿使用 shallow clone。完整的環境設定、草稿預覽方式與常見問題請見[本機執行指南](docs/local-development.md)。

## 驗證

送出變更前，執行與 CI 相同的檢查：

```bash
bash tools/test.sh --e2e
```

這個腳本先比對三語文章、分頁與翻譯鍵，並檢查文件裡的相對連結，通過後以 production 模式建置網站，再檢查語系網址、SEO 輸出與資源版本，最後用 html-proofer 檢查站內連結。`--e2e` 接著對建置結果執行 `tools/e2e` 的瀏覽器測試，第一次執行前要先跑 `npm ci && npx playwright install chromium`，詳見[瀏覽器測試](docs/local-development.md#瀏覽器測試)。不帶 `--e2e` 時，腳本不需要 Node.js。

## 主要結構

```text
_posts/          正式文章，簡體中文與英文譯文在 zh-CN/ 與 en/ 子目錄
_drafts/         草稿，需要時再建立
_tabs/           導覽與頁尾頁面
_includes/       片段，來自 Chirpy 7.6.0 或本站自己寫的
_layouts/        layout，來自 Chirpy 7.6.0 或本站自己寫的
_sass/           Chirpy 7.6.0 的樣式，本站自己的樣式在 site/
_plugins/        自訂 Jekyll plugin，例如多語系網址改寫與 SEO 修正
_data/           聯絡方式、分享選單、首頁內容、專案頁資料、電子報清單 UUID、前端套件路徑與各語系介面文字
assets/img/      網站與文章圖片
assets/js/       自訂前端腳本
assets/lib/      Chirpy、ALTCHA 元件與 AI 搜尋元件的前端資源，由 tools/sync-lib.mjs 從 npm 套件複製
docs/            開發、文章撰寫、寫作風格、系列文與翻譯文件，以及網站各部分的運作說明
tools/           本機啟動、驗證與 IndexNow 腳本
.claude/skills/  Claude Code 的 skill，含文章封面與插圖的視覺風格規則、範本與腳本
_config.yml      網站與主題設定
index.html       首頁入口（文章列表在 blog/index.html）
```

文章檔名使用 `YYYY-MM-DD-title.md`，放在 `_posts/`。簡體中文與英文譯文使用相同檔名，分別放在 `_posts/zh-CN/` 與 `_posts/en/`。Chirpy front matter、圖片、程式碼區塊與草稿規則請見[文章撰寫指南](docs/chirpy-post-authoring.md)。撰寫或修改文章內文前，先讀[文章寫法](docs/post-writing-style.md)。系列文請見[系列教學規則](docs/series-playbook.md)。譯文的用詞與分類對照請見[三語翻譯規則](docs/translation-guide.md)。畫封面或插圖的規則與流程寫在 [`post-images` skill](.claude/skills/post-images/SKILL.md)。多語系與 SEO 的實作說明寫在 `_plugins/` 各檔案開頭的註解。

## 部署

推送到 `main` 後，GitHub Actions 使用 Ruby 4.0 建置網站，執行與 `tools/test.sh --e2e` 相同的檢查，並確認 `assets/lib` 與 `package-lock.json` 一致。全部通過後才部署到 GitHub Pages。只改動 `README.md`、`README.zh-TW.md`、`LICENSE`、`.gitignore` 或 `docs/` 內檔案的推送不會觸發部署。Pull request 只跑建置與檢查，不部署。工作流程也可從 Actions 頁面手動執行。

每次部署前，`tools/indexnow.rb` 比對新建置與線上的 sitemap，找出新增、更新或移除的網址。部署完成後，`indexnow` job 把這些網址送給 [IndexNow](https://www.indexnow.org/)，讓 Bing 等搜尋引擎提早重新抓取。根目錄檔名與內容相同的 `<key>.txt` 是 IndexNow 的驗證金鑰，不要改名或修改內容。

文章的最後更新時間來自 Git 歷史。沒有動到文章內容的批次 commit，例如圖片轉檔或全站改路徑，合併進 `main` 後要把它的完整 SHA 加進 `.lastmod-ignore-revs`。否則所有文章都會顯示成剛更新過，sitemap 的 `lastmod` 也跟著失準。SHA 要等合併後再填，因為 rebase 會改變它。

`Accept: text/markdown` 的內容協商由 Cloudflare dashboard 裡的一條 URL Rewrite Rule 處理，不在 repository 內。規則內容寫在 `_plugins/markdown-hook.rb` 開頭的註解。新增語系，或讓這個 plugin 輸出其他頁面時，要同步修改這條規則。

## 授權

程式碼採用 [MIT License](LICENSE)。`_posts/` 內的文章採用 [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)，與網站上每篇文章頁尾的標示一致。

這個 repository 內含 [Chirpy](https://github.com/cotes2020/jekyll-theme-chirpy) 7.6.0 的程式碼，版權屬於 Cotes Chung（2019），採用 MIT License，授權全文在 [`docs/licenses/jekyll-theme-chirpy.txt`](docs/licenses/jekyll-theme-chirpy.txt)。
