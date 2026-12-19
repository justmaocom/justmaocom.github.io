# 電子報訂閱表單與週報

頂欄導覽的「電子報」tab（`_tabs/newsletter.md` 與譯文）與首頁的 hero（`_includes/home/hero.html`）都 include `_includes/newsletter-form.html`，表單送到自架的 listmonk（`https://news.justmao.com`）。`assets/js/newsletter.js` 由這個 include 引入，只在這兩處載入；它只處理頁面上第一份表單，一頁只能 include 一次。

- 每個語系一份清單，UUID 在 `_data/newsletter.yml`。表單字串（含送出後的 `success`、`error`，與元件載入的 `loading`、`widget_error` 提示）與 ALTCHA 元件的 `strings` 在 `_data/locales/<lang>.yml` 的 `newsletter`。
- 讀者第一次聚焦表單時，`assets/js/newsletter.js` 才載入 ALTCHA 元件。元件載入失敗時，`.newsletter-status` 顯示 `widget_error`，讀者再按訂閱會重新載入。元件還沒載入完就按訂閱，會顯示 `loading`，載入完由 `newsletter.js` 自動送出。元件掛上之前，表單一律不送出。
- 元件驗證完後，`assets/js/newsletter.js` 以 fetch 送出、不帶 `next`，依回應在表單下方的 `.newsletter-status` 顯示提示，讀者留在原頁，沒有感謝頁。
- 前端讀得到回應，是因為 listmonk 把 trusted URLs 的來源（`https://justmao.com`）當成 CORS 白名單；元件跨站取題目也靠它，所以本機預覽時驗證一定失敗。前端的送出流程（成功、被限流後重試、取題目失敗後重試、元件載入失敗後重試）由 `tools/e2e/newsletter.spec.mjs` 在本機扮演 listmonk 測試，見[瀏覽器測試](local-development.md#瀏覽器測試)；listmonk 實際建立訂閱者、寄出確認信這一段，仍然只能在正式站測。
- 對 news.justmao.com 的每次 POST 都會建立訂閱者並寄出確認信。已確認過的地址再訂閱同一份清單不會再收到信，測試要用沒訂閱過的地址。
- `tools/check-i18n.rb` 逐頁檢查三語首頁與電子報頁各有一份表單，且清單 UUID 符合該語系。
- ALTCHA 元件（`assets/lib/altcha`）的大版本跟著 listmonk 走，見[相依套件與部署](deps-and-deploy.md)。
- 週報程式每天解析三個語系 `llms.txt` 的 `## Posts` 文章行，挑出上週的文章寄出。文章行連到 `index.md`，週報程式去掉結尾的 `index.md`，才從 HTML 頁面取得信裡的連結與封面圖。改了 `llms.txt` 的文章行格式，週報程式要一起改。
