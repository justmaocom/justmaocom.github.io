# SEO 輸出、llms.txt 與 Markdown for Agents

`<head>` 的 SEO 標籤由 jekyll-seo-tag 產生、主題的 `head.html` 再加工。本站在下列幾處補強，成品由 `tools/check-seo.rb` 檢查；修改這幾處後跑 `ruby tools/check-seo.rb _site`。

## 逐頁檢查

- 三個語系共用[逐頁網址檢查](i18n.md#逐頁檢查)。一般頁面的 `title`、作者、描述、viewport、`og:title`、`og:description`、`og:image`、`og:type` 和 feed 連結各要有一個。只有文章輸出 `article:published_time`。分類明細頁不放 hreflang，其餘一般頁面每個語系和 `x-default` 各要一條，指向同一路徑的對應版本。
- 舊分頁 `/pageN/` 只檢查 canonical、refresh 和 robots 各一次。前兩者要指向同語系且存在的 `/blog/pageN/`，頁碼取自舊路徑，robots 須為 `noindex`。
- 逐頁檢查以外的規則放在 `tools/check-seo.rb` 的 `rules`，依功能分成結構化資料、標題與描述、版面、收錄、給 agent 的檔案五組，新規則放進對應的組。每條規則回傳 `{ 欄位 => [實際值, 預期值] }`，預期值以 `===` 比對，可以是值、Regexp，或 `tools/site-page.rb` 的 `StartsWith`、`EndsWith`、`Not`。
- 建置後可另跑 `ruby tools/test-page-metadata.rb _site`。它在暫存副本刪除和複製不同頁的 `og:url`、改錯轉址頁碼與 `og:type`、移除搜尋索引路徑、電子報表單與一份 `llms.txt`，弄壞一段 JSON-LD 與 AI 搜尋的設定，並在 `articles.json` 刪除、重複、對調文章，改錯網址與封面，確認檢查會指出檔案、規則、預期與實際值，解析失敗時帶上原因。

## _config.yml

- `author` 是 jekyll-seo-tag 的預設作者（`<meta name="author">`、`twitter:creator`、JSON-LD 的 `author`），主題顯示的作者仍讀 `social.name`。
- `home_title` 是首頁的 `<title>`，比 `title` 多帶主題字詞，各語系在 `i18n_site` 覆寫。其他頁面 `<title>` 的後綴、頂欄的站名、`og:site_name` 與 feed 都用 `title`。
- `defaults` 以 `sitemap: false` 把網站驗證檔與 `assets/img/posts` 下的獨立 HTML 排除在 sitemap 之外。

## _plugins/seo-hook.rb

補上 seo-tag 與主題沒處理的部分，逐項清單在檔頭註解：標籤頁 `noindex`、首頁的 `<title>`、文章列表、它的分頁與分類頁的標題與描述、tab 頁改回一般頁面、「關於」頁改成 `ProfilePage`、`ImageObject`、補上結構化資料欄位、`BreadcrumbList`、封面圖立即載入。檔頭沒寫到的細節：

- 文字樣板放在 `_data/locales/<lang>.yml` 的 `seo`，三個語系都要給。「彙整」與「分類」兩個 tab 沒有內文，描述也由這支 hook 補上，不然會沿用首頁的描述。分類頁保持可收錄。
- tab 頁的 `og:title` 與 JSON-LD 的 `headline` 換成該語系的 tab 名稱。文章的 `publisher` 與作者相同。
- JSON-LD 的修改都集中在 `structured_data`。hook 先解析 seo-tag 輸出的那段，改完欄位再寫回，沒有改動就保留原文，所以不受空白與鍵的順序影響。改了這部分後跑 `bundle exec ruby tools/test-json-ld.rb`，不必先建置。它把同一份資料寫成緊湊格式，以及加上空白、鍵的順序倒過來的格式，確認兩者結果相同，且只改了指定的欄位。`<title>`、封面與 tab 頁的 meta 仍以精確字串比對改寫。
- `BreadcrumbList`（首頁、分類、子分類、文章）與 `acquireLicensePage` 的語系前綴由 hook 以 `I18nHook.local_url` 補上，因為 polyglot 只改 `href`，而且它在 seo-hook 之後才執行，見 [hook 的執行順序](i18n.md#hook-的執行順序)。`tools/check-i18n.rb` 檢查前綴。
- 採購法題庫網站（`/gpa-question-webapp/`）由另一個 repo 發布在同網域下，只有繁中，所以 `list_gpa_site` 只把它加進預設語系的 sitemap，也不寫 `lastmod`。`tools/check-seo.rb` 檢查三份 sitemap。
- 每頁第一張封面（文章頁的預覽圖、文章列表第一張卡片）改成立即載入並加上 `fetchpriority="high"`，同時拿掉外層的 `shimmer`，因為主題的腳本只替 lazy 圖片補做「已載入」的檢查。使用 LQIP 的封面不處理。

## _includes/metadata-hook.html

依 `page.noindex` 輸出 `<meta name="robots" content="noindex, follow">`，並輸出 feed 的自動探索連結。要讓其他頁面不被收錄，在 front matter 寫 `noindex: true`。

## llms.txt 與 llms-full.txt

- 根目錄的 `llms.txt` 是給 coding agent 與 AI 瀏覽器讀的文章索引（格式見 llmstxt.org），從 `site.posts` 自動產生，新增文章不必手動維護。Google 明說不讀 `llms.txt`，它只服務會主動抓它的工具。
- `## Posts` 的文章連結指向該篇的 `index.md`，不送 `Accept: text/markdown` 的工具也拿得到 Markdown；其餘連結仍指向 HTML 頁面。改了文章行的格式，`tools/check-seo.rb` 解析文章行的 regex 要一起改，否則建置會失敗。週報讀的是 `articles.json`，不受影響。
- 它不在 `exclude_from_localization`，所以三個語系各輸出一份，非預設語系的網址前綴由 `_plugins/i18n-hook.rb` 補上。`tools/check-seo.rb` 檢查它與建置出的文章頁一一對應，`tools/check-i18n.rb` 檢查語系前綴。
- 給程式讀的文章索引是 `articles.json`，`llms.txt` 沒有連到它。欄位與版本規則見[電子報](newsletter.md#articlesjson)。
- `llms-full.txt` 把每篇文章的 Markdown 依新到舊串成一份，每篇以 `# 標題` 與 `Source:` 網址開頭，`llms.txt` 的 `## Optional` 連到它。它由 `_plugins/markdown-hook.rb` 在建置最後寫出，三個語系各一份，每份約 1.3 MB。
- 它不是 Liquid 頁面，因為 `_plugins/i18n-hook.rb` 會替非 HTML 輸出裡的所有網址補語系前綴，連內文引用的網址也會改掉。`Source:` 行的前綴由 markdown-hook 自己補。`tools/check-seo.rb` 檢查它收錄每篇文章、內文與該篇 `index.md` 相同，`tools/check-i18n.rb` 只檢查 `Source:` 開頭的行，所以文章內文不要有以 `Source: ` 開頭的行。

## Markdown for Agents

請求帶 `Accept: text/markdown` 時回 Markdown，分成兩半：

- repo 這邊由 `_plugins/markdown-hook.rb` 在每篇文章與「關於」頁的 `index.html` 旁輸出 `index.md`（原始 Markdown，圖片的相對路徑會補上 `media_subpath`），首頁的 `index.md` 是 `llms.txt` 的複本。GitHub Pages 會以 `text/markdown` 送出 `.md`。
- 內容協商在 Cloudflare（Free 方案沒有內建開關），是 dashboard 裡的一條 URL Rewrite Rule，不在 repo 內。條件與改寫式記在 `_plugins/markdown-hook.rb` 開頭的註解。
- 規則只列出有 `index.md` 的路徑，其餘頁面照常回 HTML。新增語系，或讓 hook 多輸出其他頁面時，規則要跟著改。
- `tools/check-seo.rb` 只檢查檔案有輸出，規則本身要用 `curl -sI -H 'Accept: text/markdown' https://justmao.com/` 看 `content-type`。
