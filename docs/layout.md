# 首頁、導覽、頁尾、搜尋與專案頁

## 首頁與文章列表

首頁 `/` 是 landing，文章列表在 `/blog/`。`page.layout == 'home'` 指的是文章列表，首頁是 `landing`；頂欄導覽（`_includes/home/nav.html`）的 `aria-current` 與 `_plugins/seo-hook.rb` 的標題都靠這兩個版型區分。每一頁的頂欄都是這份橫向導覽，主題的麵包屑與手機版標題已拿掉；主題的 404 頁也由 `_layouts/page.html` 套用導覽分頁的標題區。

- 首頁的版型鏈是 `index.html` → `_layouts/landing.html` → `_layouts/raw.html` → 主題的 `default`。主題的 `default.html` 只在頁面版型的上一層就是 `default` 時，才把內容送進 `refactor-content.html`（替圖片加燈箱與載入動畫、替標題加錨點）。多隔一層 `raw`，首頁內容就原樣輸出。
- 首頁在週報、系列捷徑和文章搜尋下方依序列出最新文章、系列和主題。最新文章在寬版保留右側空間，暫不顯示 LEARN WITH ME。首頁的內容與三語文字在 `_data/home.yml`，區塊在 `_includes/home/`，樣式在 `_sass/site/home/`。完整教學與系列以 slug 指定；新系列要在 `series` 加一筆才會出現，篇數由系列標籤算出。
- 首頁與文章列表的樣式依元件分在 `_sass/site/home/`，每個檔案開頭寫了它負責的區塊。`_sass/site/_home.scss` 依序 `@use` 這些檔案，這個順序就是層疊順序。拆分時每個檔案取原本單一檔案連續的一段，編譯結果不變，所以有幾條規則留在相鄰的檔案：`.index-hero` 的窄版排法在 `_list.scss`，最新文章的內縮與首頁兩欄的排法在 `_hero.scss`，最新文章標題的大寫在 `_section.scss`。只重新分檔、不搬動規則時，`ruby tools/diff-site.rb main` 不會列出 `.css` 檔，代表編譯結果沒變。把規則搬到另一個檔案會改變它的層疊位置。`tools/screenshot-diff.mjs` 拍到的容器寬度只有約 21rem 與 72rem，這些檔案在 26rem 到 55rem 之間的 container 斷點，要另外調整視窗寬度檢查。
- `tools/check-content.rb` 在建置前檢查所有文章是否缺譯。`_data/home.yml` 的 slug 寫錯則由建置後的 `tools/check-seo.rb` 與 html-proofer 擋下。
- 文章列表是 `blog/index.html`（`layout: home`）搭配 `_config.yml` 的 `paginate_path: /blog/page:num/`。jekyll-paginate 在符合 `paginate_path` 的 `index.html` 裡挑路徑最長的當分頁模板，所以分頁落在 `blog/index.html`，不是根目錄的 `index.html`。
- `_includes/post-paginator.html` 覆寫自 Chirpy 7.6.0，只改第 1 頁的連結：主題寫死連到 `/`，這裡連到 `/blog/`。
- 文章列表原本在 `/`，分頁是 `/page2/` 起。搬到 `/blog/` 後，`page2.html` 到 `page6.html` 沿用舊網址，透過 `_layouts/redirect.html` 轉到同語系、同頁碼的文章列表。轉址頁的檢查見[逐頁檢查](seo.md#逐頁檢查)。

## _tabs、導覽與頁尾

`_tabs` 是自訂 collection。`collections.tabs` 依 front matter 的 `order` 排序，輸出 permalink `/:title/`，預設 `layout: page`。新增分頁 = 在 `_tabs/` 新增一個 `.md` 並給定 `order`；`icon` 是 Chirpy 側欄用的，本站已不顯示。tab 的譯文規則見[三語翻譯規則](translation-guide.md)。

- 每一頁的頂欄都是 `_includes/home/nav.html`：站名與頭像回首頁（在首頁帶 `aria-current`），接著是連到 `/blog/` 的「文章」（`_data/locales/<lang>.yml` 的 `tabs.blog`）、其餘 tab，最後是「關於我」。
- front matter 加上 `footer: true` 的 tab 不進頂欄導覽（目前是分類、標籤、彙整、隱私權政策）。有譯文的 tab，譯文也要寫 `footer: true`，因為 polyglot 在該語系的建置只留譯文那份，少了它就會出現在該語系的導覽。
- 「關於」是 `sidebar: false`（沿用 Chirpy 的鍵名），不進導覽與頁尾的 tab 迴圈，`nav.html` 與 `footer.html` 另外放「關於我」的連結。三個語系的檔案都要寫。
- 主題的側欄與右側欄已從 `_layouts/default.html` 刪掉。它們與主題搜尋的樣式、`#mask`、`#sidebar-trigger`、`#search-*`，以及主題替側欄留給 `#main-wrapper` 的左邊距，已在 #281 刪掉。
- `_includes/footer.html` 覆寫自 Chirpy 7.6.0，在版權列上方分三欄：「學習」（文章、系列）、「瀏覽」（`privacy` 與 `sidebar: false` 以外的 tab）、「聯繫」（「關於我」與 `_data/contact.yml`，顯示文字取各筆的 `name`，三個語系共用）。欄標題是 `<h2>`，標題文字在 `_data/locales/<lang>.yml` 的 `footer`。
- 版權列的 `<p>` 帶 `data-consent-settings`，`assets/js/consent.js` 把「Cookie 設定」接在它最後。搬動版權列時，標記要跟著搬。

## 頂欄與搜尋

`_includes/topbar.html` 覆寫自 Chirpy 7.6.0，拿掉主題的搜尋按鈕、搜尋框與「取消」，右側的 `.topbar-actions` 放 AI 搜尋按鈕與從側欄移來的深淺色切換，`assets/js/i18n.js` 再把語系選單插在最左邊。

首頁與文章列表（`/blog/` 與它的分頁）共用文章搜尋。首頁在 `_includes/home/hero.html` 的自介下方引入搜尋欄。`_layouts/home.html` 覆寫自 Chirpy 7.6.0，在 `#post-list` 前面 include `_includes/post-search.html`，與 7.6.0 的其他差異列在它的檔頭註解。`assets/js/post-search.js` 在搜尋欄第一次聚焦或輸入時才下載本語系的 `search.json`，篇數與標題連結列在搜尋欄下方，文章卡片照常留著。下載失敗時，搜尋欄下方顯示 `search.load_error` 與「重試」鈕，不顯示「沒有搜尋結果」。讀者按重試或再輸入時重新下載。主題的 `search-loader.html` 與 simple-jekyll-search 已刪掉，主題不再在每一頁下載 `search.json`。`tools/check-i18n.rb` 的 search.json 路徑檢查，檢查的是首頁與文章列表搜尋欄的 `data-index`。

每一頁的 AI 搜尋：

- 頂欄的放大鏡按鈕與 Ctrl/⌘+K 打開 Cloudflare AI Search 的 `<search-modal-snippet>`。`assets/js/ai-search.js` 在第一次點按或按快捷鍵時才載入元件，設定全由按鈕的 data 屬性帶入：端點、元件的 translations（`_data/locales/<lang>.yml` 的 `ai_search.modal`）與 request-options。
- 端點只寫在 `_config.yml` 的 `ai_search_endpoint`（AI Search 的自訂網域）。索引與爬取範圍、authorized hosts（決定 CORS 放行的來源）與限流都在 Cloudflare dashboard，不在 repo。
- 索引混了三個語系與分頁、分類頁，結果靠 request-options 的 `folder` 範圍篩選（`$gte` 本語系的 `…/posts/`、`$lt` `…/posts0`）只留本語系的文章，前綴由 `topbar.html` 以 `site.url` 組出，`tools/check-i18n.rb` 的「AI 搜尋的文章範圍」逐頁檢查三個語系的上下界。`jekyll s` 在 development 環境把 `site.url` 換成 localhost，本機預覽時篩選對不上，搜不到結果。
- 元件一定要帶 `disable-analytics`，否則它把搜尋字詞與點擊另外送到端點的 `/stats`，繞過 `consent.js`。它寫入 localStorage 的 `search-snippet:recent-results` 與 `search-snippet:favorite-results`，已列在隱私權政策。
- 元件的 `theme` 不跟著主題的深淺色切換，`ai-search.js` 每次打開前照 `<html>` 的 `data-bs-theme` 設定。0.0.43 的深色值只在系統深色時生效，`_sass/site/_topbar.scss` 補了 `search-modal-snippet[theme='dark']` 的變數，上游修好後刪掉。

## 專案頁

「專案」頁（`_tabs/projects.md`）的內容來自 `_data/projects.yml`，由 `_includes/projects.html` 輸出，一個專案一張卡片，底色與首頁的完整教學卡片（`_sass/site/home/_series.scss` 的 `.hl-hub`）相同，樣式在 `_sass/site/_projects.scss` 的 `.projects`。新增專案時只要在 YAML 加一筆，欄位說明寫在該檔開頭，要填的三語欄位見[三語翻譯規則](translation-guide.md)。還在開發的專案填 `status: wip`。

卡片右上的像素圖示選填，YAML 的 `icon` 填 `_includes/projects/` 裡的檔名，不填時卡片只有文字。圖示的 `viewBox` 與首頁教學卡片的圖示（`assets/img/home/`）同為 `0 0 86 72`，根元素要有 `class="project-icon"` 與 `aria-hidden="true"`。圖示內嵌在頁面裡，因為主題的 `refactor-content.html` 會替內文的 `<img>` 包一層燈箱連結。
