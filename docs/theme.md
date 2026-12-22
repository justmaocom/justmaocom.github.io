# 主題程式碼、本站 JS 與樣式

## 主題程式碼在 repo 裡，停在 Chirpy 7.6.0

網站不再使用 `jekyll-theme-chirpy` gem。建置會讀到的 Chirpy 7.6.0 版型、include、Sass 與 `assets/` 已原樣搬進 repo（#260），由本站自己維護，不再跟著上游更新。Chirpy 的授權全文在 `docs/licenses/jekyll-theme-chirpy.txt`，`LICENSE` 維持純 MIT。

- 要修改主題行為，直接改 repo 裡的檔案。檔頭寫「覆寫自 jekyll-theme-chirpy 7.6.0」的，是搬進來之前就改過的檔案，與 7.6.0 的差異寫在檔頭。
- Chirpy 的三語 locale 已合併進 `_data/locales/<lang>.yml`。
- 只搬了這份設定與內容用得到的檔案。其他分析平台、留言系統、`toc.html`，以及 Twitch、bilibili、Spotify 嵌入都沒有搬，要用時從 Chirpy v7.6.0 原始碼取回，少了它們建置會失敗。Disqus、utterances 與 Twitch、Spotify 嵌入的樣式也已在 #282 刪掉，取回時連 `_sass/` 裡的規則一起取回。本站沒有留言區，`_config.yml` 不設 `comments`。
- 搬進來後沒有作用的部分已在 #262 刪掉：右側欄、主題搜尋結果（`search-results.html`）、`search-loader.html`、`comment.html`、simple-jekyll-search、lazy-loading polyfill、dayjs 的 relativeTime 與 MathJax。要寫數學式時，照[文章撰寫指南](chirpy-post-authoring.md)取回 MathJax。
- 主題的 JS（`assets/js/dist` 的 bundle 與打包在裡面的 Bootstrap JS）已在 #264 換成本站的腳本並刪掉，dayjs 與 ClipboardJS 也一起移除。日期由 `_includes/datetime.html` 在建置時寫入，固定 Asia/Taipei。標記仍沿用 Bootstrap 的 `data-bs-toggle`、`data-bs-placement`，由本站的 `common.js` 讀取。
- PWA（離線快取、更新提示、manifest）已在 #263 移除。`/sw.min.js` 改由 `assets/js/sw-unregister.js` 輸出，替回訪讀者刪掉主題的 `chirpy-` 快取並取消註冊舊的 service worker。這個檔案要永久保留：刪掉後，瀏覽器的更新檢查拿到 404，舊的 service worker 會一直留著，繼續給讀者快取裡的舊頁面。
- 切換 CDN 與站內資源的那一層（`_data/origin/`、`origin-type.html`、`jsdelivr-combine.html`、`assets.self_host`）與瀏覽次數（`pageviews`）已刪掉。`assets/lib` 的路徑直接寫在 `_includes/head.html` 與 `_includes/js-selector.html`，樣式表在每種建置環境都包含 Bootstrap。
- `Gemfile` 直接列出 Jekyll 與外掛：`jekyll-archives`、`jekyll-include-cache`、`jekyll-paginate`、`jekyll-polyglot`、`jekyll-seo-tag`、`jekyll-sitemap`。

## 本站的 JS

每一頁都載入 `assets/js/common.js`，負責深淺色選單、兩個下拉選單、tooltip、回到頂端與 `.shimmer`。`<head>` 由 `_includes/head.html` 的內嵌腳本在渲染前套用深淺色。版型專用的腳本由 `_includes/js-selector.html` 載入，排在 `assets/lib` 的函式庫之後：

- 文章頁載 `assets/js/post.js`（目錄、燈箱、兩種複製按鈕、程式碼的換行鈕、LQIP）。程式碼區塊的複製鈕直接把按鈕文字換成「已複製」。換行鈕只在程式碼超出區塊寬度時出現，點了替 `.highlight` 加上 `wrap`。分享連結的複製鈕用 `common.js` 匯出的 `window.siteTooltip` 顯示「已複製連結」。
- 文章頁頂端的閱讀進度條沒有 JS，寫在 `_sass/site/_post.scss`。`.post-page` 宣告 `view-timeline`。`::before` 是全寬的灰色底軌，顏色是文字色以 17% 混進頁面背景色。`::after` 是填色，用 scroll-driven animations 依文章的捲動位置伸長。文章頂端捲到視窗頂端時是 0，文章底部捲到視窗底部時填滿。填色是外觀的 `--hl-brand`，與目錄標示目前段落的色條相同。整段包在 `@supports (animation-timeline: view())` 裡，不支援的瀏覽器不顯示進度條。拿掉 `@supports` 的話，這些瀏覽器會把 0 秒的動畫停在最後一格，畫出一條永遠填滿的線。
- `/categories/` 載 `assets/js/categories.js`（子分類收合）。
- 只有單一版型用到的程式不要放進 `common.js`。#264 規定首頁與文章頁載入的 JS 不能比改動前大，量法是 headless Chrome 停用快取。
- `common.js` 的選單不用 Popper，位置寫在 `_sass/site/_topbar.scss`，照正式站靠左對齊按鈕，超出視窗時改成靠右。tooltip 的位置與取整照 Popper。
- 正式站的 CSS、JS 快取 4 小時，HTML 只快取 10 分鐘。本站的 CSS 與 JS 網址都經過 `versioned` 濾鏡（`_plugins/asset-version-filter.rb`），帶上原始檔雜湊的 `?v=`。檔案一改網址就變，回訪讀者不會拿到新 HTML 配快取裡的舊檔案。新增本站的腳本時照這個寫法引用：`{{ '/assets/js/<name>.js' | versioned | relative_url }}`，並把它加進 `_config.yml` 的 `exclude_from_localization`（見[多語系文件](i18n.md#建置與網址)）。`tools/check-scripts.rb` 在建置前檢查這兩件事，也檢查設定沒有留著已刪除的腳本、每支腳本都有樣板載入。`sw-unregister.js` 是例外，它不用 `<script>` 載入，檢查改確認它的 permalink 仍是 `/sw.min.js`。
- 樣式表的雜湊取自 `assets/css/jekyll-theme-chirpy.scss`、整個 `_sass/` 與 `_config.yml` 的 `skin` 和 `theme_mode`。切換外觀或把 `theme_mode` 從留空改成 `light` 或 `dark` 時，CSS 網址會改變，JS 網址維持不變。用 `bundle exec ruby tools/check-asset-version.rb` 可以單獨檢查這些情境與重建時的版本穩定性。反方向仍可能混用：部署後 10 分鐘內，快取裡的舊 HTML 會拿到新的 CSS 與 JS。改了 JS 與 HTML 之間的介面時，新 JS 要能處理舊 HTML。

## 站台外觀（skin）

配色、標題區像素圖與頁尾像素圖合稱站台外觀。`_config.yml` 的 `skin` 指定建置時用哪一套，全站讀者看到同一套。目前有預設的 `cat`（橘貓）與聖誕節用的 `2026-xmas`（戴聖誕帽的橘貓、雪景、紅綠配色）。「主題」已經指 Chirpy 主題程式碼，`theme_mode` 與 `_sass/themes/` 指深淺色，所以這裡叫外觀。鍵名不用 `theme`，因為 Jekyll 會把 `theme` 當成 gem 主題載入。

一套外觀由三個同名的部分組成，少了任何一個，建置就會失敗：

| 部分 | 檔案 | 內容 |
| --- | --- | --- |
| 配色 | `_sass/skins/_<名稱>.scss` | 一個 `body:has(.index-nav)` 區塊寫淺色值，深色值寫在裡面的 `[data-bs-theme='dark'] &` |
| 標題區像素圖 | `_includes/skins/<名稱>/art.html` | 依 `include.scene` 輸出一張 SVG，class 用 `include.css_class`，沒給時用 `index-art` |
| 頁尾像素圖 | `_includes/skins/<名稱>/footer.html` | 淺色、深色各一張 `<img class="footer-art light">`、`<img class="footer-art dark">`，圖檔放在 `assets/img/skins/<名稱>/` |

- 配色檔只寫實際的色值。由色值推導的變數（`--hl-hair`、`--hl-panel`、`--link-color`、`--footer-ink`）留在 `_sass/site/`。配色檔是樣式表最後載入的模組，所以也能覆寫這些推導變數，以及 `_sass/themes/` 裡 Chirpy 的變數。樣式表以 `@use 'skins/<名稱>' as skin` 載入配色檔，所以名稱可以數字開頭。
- `art.html` 收到的 `scene` 是 tab 的路徑名稱，由 `_layouts/page.html` 決定：`about` 換成 `desk`，其餘照原樣傳入，例如 `archives`、`categories`、`privacy`、`newsletter`、`projects`、`tags` 與 `404`。首頁傳 `desk`，文章列表傳 `books`。`cat` 與 `2026-xmas` 遇到沒畫的場景就畫 `books`，新外觀也要有這樣的預設圖，之後新增 tab 才不會出現空白。
- 標題區的 SVG 寬度撐滿欄位，高度依 `viewBox` 的比例。`cat` 的比例是 112×66，比例不同時，標題區的高度跟著改變。頁尾圖的寬度由 `_sass/site/_footer.scss` 的 `.footer-art` 決定。
- 每套外觀都要有深淺兩組配色。標題區的 SVG 內嵌在頁面裡，可以用 `currentColor` 與 CSS 變數跟著深淺色換色。只有這套像素圖用到的顏色也寫在配色檔，例如 `2026-xmas` 雪花的 `--hl-snow`。頁尾是 `<img>`，讀不到頁面的 CSS 變數，所以深淺色各要一張圖檔。
- 文章封面、社群預覽圖、Mermaid 配色、頭像、favicon、首頁教學卡片的圖示（`assets/img/home/`）與專案卡片的圖示（`_includes/projects/`）不屬於外觀，換外觀時不會改變。`<head>` 的 `theme-color` 也還寫死在 `_includes/head.html`。

新增一套外觀時，沒有要換的部分寫一行轉給 `cat`：

1. 建立 `_sass/skins/_<名稱>.scss`。只改部分顏色時，第一行寫 `@use 'cat';`，下面的 `body:has(.index-nav)` 區塊只寫要改的變數。`cat` 的深色區塊選擇器比較具體，`cat` 有深色值的變數只覆寫淺色時，深色模式仍是 `cat` 的顏色，所以這些變數要在 `[data-bs-theme='dark'] &` 裡再寫一次。
2. 建立 `_includes/skins/<名稱>/art.html`。整組沿用時只寫 `{% include skins/cat/art.html scene=include.scene css_class=include.css_class %}`。只換部分場景時，用 `{% if include.scene == 'desk' %}` 包住新圖，`{% else %}` 裡寫上面那行。
3. 建立 `_includes/skins/<名稱>/footer.html`。沿用時只寫 `{% include skins/cat/footer.html %}`。
4. 把 `_config.yml` 的 `skin` 改成新名稱，跑 `bash tools/test.sh`，再用 `bash tools/run.sh` 在深淺色下逐一看過每個場景。

只改 `skin` 時，樣式表的網址也會改變，因為 `versioned` 濾鏡的雜湊包含 `skin` 的值。圖檔放在各自外觀的路徑下，網址不會與舊外觀重複，回訪讀者不會拿到快取裡的舊圖。

## Mermaid

`mermaid-render.js` 把 `mermaid` 程式碼區塊轉成 `<pre class="mermaid">`，以 `mermaid.initialize` 直接設定配色，樣式寫在 `themeCSS`。它依賴 Mermaid 節點的 class 與 SVG 結構，一變就會靜默退回 Mermaid 原本的配色。`tools/test.sh` 的靜態檢查抓不到，要靠 `--e2e` 的[瀏覽器測試](local-development.md#瀏覽器測試)：它檢查一般節點與判斷節點的實際填色，也檢查切換深色後重畫的配色。

- 改 `mermaid-render.js` 或升級 mermaid 後，跑 `bash tools/test.sh --e2e`。瀏覽器測試沒有檢查 `pass`／`fail` 的上色與流程圖以外的圖表，這些要打開幾篇有圖的文章確認。
- 要升到 mermaid 12 時，先確認 `assets/js/mermaid-render.js` 仍能畫圖與換色，再移除 `.github/dependabot.yml` 裡忽略 mermaid 大版本更新的設定。

## 刪掉用不到的樣式

#265 已把工具找得到的樣式刪完，`unused-css.rb` 目前回報 0 個。之後要再刪時，兩支工具都要先以 `JEKYLL_ENV=production` 建置：

```bash
bundle exec ruby tools/unused-css.rb _site                  # 依來源 Sass 檔列出沒用到的 selector 與自訂屬性
node tools/screenshot-diff.mjs shoot <site-dir> <out-dir>   # 改動前後各拍一次整頁截圖
node tools/screenshot-diff.mjs compare <out-a> <out-b>      # 結束碼 0 表示每張截圖逐位元組相同
```

- `unused-css.rb` 判斷保守，名稱在成品 HTML、頁面載入的 JS 或版型裡出現過就算用到，所以列出的是下限。宣告被其他規則蓋掉、selector 仍匹配得到的樣式，它看不出來。文章 Markdown 寫得出來的 class 列在 `KEEP_*`，新增文章寫法時補進去。
- `screenshot-diff.mjs` 要本機的 Google Chrome（路徑可用 `CHROME` 覆寫），只拍 `PAGES` 列的頁面，選單、tooltip、分類收合這類展開後的狀態要另外檢查。同一份成品拍兩次再 compare 應該全部相同，可先用來確認這台機器拍得穩定。
