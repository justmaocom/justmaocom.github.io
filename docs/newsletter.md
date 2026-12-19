# 電子報訂閱表單與週報

頂欄導覽的「電子報」tab（`_tabs/newsletter.md` 與譯文）與首頁的 hero（`_includes/home/hero.html`）都 include `_includes/newsletter-form.html`，表單送到自架的 listmonk（`https://news.justmao.com`）。`assets/js/newsletter.js` 由這個 include 引入，只在這兩處載入；它只處理頁面上第一份表單，一頁只能 include 一次。

- 每個語系一份清單，UUID 在 `_data/newsletter.yml`。表單字串（含送出後的 `success`、`error`，與元件載入的 `loading`、`widget_error` 提示）與 ALTCHA 元件的 `strings` 在 `_data/locales/<lang>.yml` 的 `newsletter`。
- 讀者第一次聚焦表單時，`assets/js/newsletter.js` 才載入 ALTCHA 元件。元件載入失敗時，`.newsletter-status` 顯示 `widget_error`，讀者再按訂閱會重新載入。元件還沒載入完就按訂閱，會顯示 `loading`，載入完由 `newsletter.js` 自動送出。元件掛上之前，表單一律不送出。
- 元件驗證完後，`assets/js/newsletter.js` 以 fetch 送出、不帶 `next`，依回應在表單下方的 `.newsletter-status` 顯示提示，讀者留在原頁，沒有感謝頁。
- 前端讀得到回應，是因為 listmonk 把 trusted URLs 的來源（`https://justmao.com`）當成 CORS 白名單；元件跨站取題目也靠它，所以本機預覽時驗證一定失敗。前端的送出流程（成功、被限流後重試、取題目失敗後重試、元件載入失敗後重試）由 `tools/e2e/newsletter.spec.mjs` 在本機扮演 listmonk 測試，見[瀏覽器測試](local-development.md#瀏覽器測試)；listmonk 實際建立訂閱者、寄出確認信這一段，仍然只能在正式站測。
- 對 news.justmao.com 的每次 POST 都會建立訂閱者並寄出確認信。已確認過的地址再訂閱同一份清單不會再收到信，測試要用沒訂閱過的地址。
- `tools/check-i18n.rb` 逐頁檢查三語首頁與電子報頁各有一份表單，且清單 UUID 符合該語系。
- ALTCHA 元件（`assets/lib/altcha`）的大版本跟著 listmonk 走，見[相依套件與部署](deps-and-deploy.md)。
- 週報程式每天解析三個語系 `llms.txt` 的 `## Posts` 文章行，挑出上週的文章寄出。文章行連到 `index.md`，週報程式去掉結尾的 `index.md`，才從 HTML 頁面取得信裡的連結與封面圖。改了 `llms.txt` 的文章行格式，週報程式要一起改。週報程式之後改讀下面的 `articles.json`，改完之前這條仍然成立。

## articles.json

`articles.json` 是給程式讀的文章索引。週報程式改讀它之後，不必解析 `llms.txt` 的文章行，也不必逐篇抓文章頁找封面。它由根目錄的 `articles.json`（Liquid 頁面）產生，每個語系一份：

- 正體中文：`https://justmao.com/articles.json`
- 簡體中文：`https://justmao.com/zh-CN/articles.json`
- 英文：`https://justmao.com/en/articles.json`

```json
{
  "version": 1,
  "language": "zh-TW",
  "posts": [
    {
      "title": "…",
      "url": "https://justmao.com/posts/<slug>/",
      "date": "2026-12-18T09:00:00+08:00",
      "description": "…",
      "image": { "url": "https://justmao.com/assets/img/posts/<slug>/cover.webp", "alt": "…" }
    }
  ]
}
```

| 欄位 | 必填 | 內容 |
| --- | --- | --- |
| `version` | 是 | 整數，目前是 `1`。 |
| `language` | 是 | 語系代碼，與 `_config.yml` 的 `languages` 相同。 |
| `posts` | 是 | 每篇已發布的文章各一項，由新到舊。 |
| `title` | 是 | 文章標題，連續的空白併成一個。 |
| `url` | 是 | 文章的 HTML 頁面，非預設語系帶語系前綴。 |
| `date` | 是 | 發布時間，ISO 8601 格式，帶時區（`+08:00`）。 |
| `description` | 否 | 文章描述，連續的空白併成一個。 |
| `image` | 否 | 封面圖，有 `url`，選填 `alt`。圖片各語系共用，網址在 `assets/` 下，不帶語系前綴。 |

選填欄位沒有值時不輸出這個鍵，不會是 `null` 或空字串。

- 新增選填欄位時 `version` 不變，讀取端要略過不認得的鍵。刪除或改名欄位、改變欄位的意義或格式時，`version` 加一，並先改好讀取端。
- `tools/check-seo.rb` 檢查每份都剛好列出每篇文章一次，網址是本語系的文章頁，日期由新到舊。它也逐篇對照舊來源：標題、描述、日期要等於 `llms.txt` 的文章行，封面要等於文章頁的 `og:image` 與 `og:image:alt`。`og:image` 是全站預覽圖（`_config.yml` 的 `social_preview_image`）的文章沒有自己的封面，不能有 `image`。所以每次建置都比對過新舊兩份清單。新增欄位時，這條規則也要一起改，否則新的鍵會被當成不符。
- `tools/check-i18n.rb` 檢查非預設語系那兩份的網址前綴。
