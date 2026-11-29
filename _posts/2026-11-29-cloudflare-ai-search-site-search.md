---
title: "Cloudflare AI Search 設定教學：幫自己的網站加上語意搜尋"
description: "用 Cloudflare AI Search 替網站加上自然語言搜尋：建立實例、用 sitemap 爬取網站、在 Playground 試查、打開公開端點並設定授權主機與限速，再把官方搜尋元件貼進任何網頁。每一步都附後台截圖。"
date: 2026-11-29 11:30:00 +0800
categories: [軟體開發, Web應用]
tags: [cloudflare, cloudflare-ai-search, site-search, semantic-search, web-components]
media_subpath: /assets/img/posts/cloudflare-ai-search-site-search/
image:
  path: cover.webp
  alt: "用 Cloudflare AI Search 爬取網站，再把官方搜尋元件貼進網頁，讀者就能用自己的話找文章。"
mermaid: true
---

一般的站內搜尋只比對關鍵字，讀者換個說法問就找不到。Cloudflare AI Search 會爬取你的網站、建立索引，再提供一個可以直接貼進網頁的搜尋元件。

這篇從建立實例做到把搜尋框放上網頁，每一步都附上 Cloudflare 後台的截圖。網站用什麼架構都可以照做，最後一節再補充本站的實作取捨。

> 步驟依 Cloudflare 的 [AI Search 官方文件](https://developers.cloudflare.com/ai-search/)與後台實際畫面整理，查證日期是 2026-11-29（台北時間）。截圖是繁中介面，搜尋元件以 `@cloudflare/ai-search-snippet` 0.0.43 為準。
{: .prompt-info }

## AI Search 爬取你的網站，讀者的查詢直接送到 Cloudflare

AI Search 是 Cloudflare 代管的搜尋服務，前身叫 AutoRAG。你建立一個「實例」（一份獨立的索引與設定），接上資料來源，它就會把內容切塊、建成索引。依官方說明，預設開啟混合搜尋（hybrid search），同時比對語意與關鍵字。

整個流程裡，你的伺服器只負責提供網頁：

```mermaid
flowchart LR
  site["你的網站"] -->|sitemap| crawler["AI Search 爬蟲"]
  crawler --> index[("向量與關鍵字索引")]
  reader["讀者的瀏覽器"] -->|載入網頁與元件| site
  reader -->|"POST /search"| endpoint["公開端點"]
  endpoint --> index
```

讀者打的字會從瀏覽器直接送到 Cloudflare 的公開端點，不經過你的伺服器。所以靜態網站也能用，但隱私權政策要寫清楚，這點在後面「費用與隱私」一節說明。

## 開始前確認三件事

1. **Cloudflare 帳號**：建立實例一定要有帳號。官方首頁寫明 AI Search 所有方案都能用。
2. **網域加入同一個帳號**：用網站爬蟲當資料來源時，官方文件寫明只能爬取已加入同一個 Cloudflare 帳號的網域。文件沒有要求開啟 Proxy（橙色雲）。
3. **網站有 sitemap**：爬蟲預設讀 sitemap。沒有 sitemap 的網站，要改用「探索」模式從起始網址追連結。

嵌入搜尋元件的那一端沒有這些限制。依官方說明，元件可以用在任何網站上，只要把網站的網址加進「授權主機」。

網站不在 Cloudflare 上，也可以改用其他資料來源：

| 資料來源 | 適合的情況 | 要求 |
| --- | --- | --- |
| 網站爬蟲（Web Crawl） | 網站已經上線，有 sitemap | 網域在同一個 Cloudflare 帳號 |
| 內建儲存 | 自己上傳 Markdown、PDF 等檔案 | 無，每個實例都有 |
| R2 Bucket | 檔案已經放在 R2 | 帳號啟用 R2；走 API 連接時要有 service API token |
| D1 資料庫（測試版） | 內容在 D1 資料表裡 | 用唯讀 SQL 挑出要索引的列；走 API 連接時要有 service API token |

依官方文件，在後台或用 Wrangler 連接 R2 時，會自動建立並註冊 service API token。這篇以網站爬蟲為主。建好之後的試查、公開端點與嵌入元件，不論哪種來源都一樣。

## 步驟 1：建立實例，資料來源選 Web Crawl

到 Cloudflare 後台左側選單的「AI」>「AI Search」。右上角的藍色按鈕預設是「建立命名空間」，點旁邊的箭頭，選「建立實例」。

![AI Search 首頁：右上角「建立命名空間」按鈕的下拉選單裡有「建立實例」，下方列出 justmao 與 default 兩個命名空間，右側的用量面板顯示語意查詢 16 / 1k](create-menu.webp){: w="1246" h="560" }

命名空間是一組實例的分類。每個帳號都有一個 `default` 命名空間，只有一個網站的話用它就好。

精靈的第一步要填三樣東西：

- **實例名稱**：後台會先帶入一個隨機名稱。規則是最多 64 個字元，只能用小寫字母、數字、底線與單一連字號。
- **命名空間**：保留 `default`。
- **資料來源**：「內建儲存」一定會有，下面再選 **Web Crawl**。

![建立實例精靈的第一步「為您的實例命名」：實例名稱欄帶入隨機名稱，命名空間是 default，資料來源已選內建儲存，下方的 Web Crawl 卡片被選取，R2 Bucket 因為帳號沒有啟用 R2 而無法選](wizard-source.webp){: w="720" h="590" }

按「下一步」。

## 步驟 2：填爬取目標，選 sitemap 或探索模式

「爬取目標」填網站網址，例如 `https://example.com`。後台會立刻檢查網域，通過時欄位右邊出現綠色勾勾，並顯示「此網域已在您的 Cloudflare 帳號中啟用」。

![設定網路爬取：爬取目標填 https://justmao.com，右側有綠色勾勾與「此網域已在您的 Cloudflare 帳號中啟用」，解析類型選了站點圖，下方有解析選項、內容擷取與路徑過濾條件三個可展開的區塊](wizard-crawl.webp){: w="720" h="630" }

我把 `https://example.com` 填進去測試，後台回的是「找不到 Sitemap。請檢查您的 robots.txt」。後台會先找 sitemap，找不到就不能用預設的 sitemap 模式。

「解析類型」二選一：

| | 站點圖（sitemap） | 探索（discover） |
| --- | --- | --- |
| 怎麼找頁面 | 讀 sitemap 列出的網址 | 從起始網址追連結 |
| 適合 | sitemap 完整且會更新的網站 | 沒有 sitemap 的網站 |
| 重新爬取 | 依 `<lastmod>` 判斷哪些頁面變了 | 依快取時間重抓，預設 1 天 |

依官方說明，sitemap 模式會依序找三個地方：你指定的 sitemap 網址、robots.txt 裡的 `Sitemap:`、`/sitemap.xml`。有完整 sitemap 的網站，官方建議用 sitemap 模式。

展開「解析選項」的「顯示更多」，可以設定解析模式、額外標頭、特定網站地圖與是否包含圖片。「包含圖片」預設關閉。解析模式也是二選一：

![解析模式的兩個選項：靜態網站「快速且具成本效益。最適合純 HTML 頁面。」，已渲染網站標示「預設」，說明是「使用無頭瀏覽器。最適合 JavaScript 渲染的內容。」](wizard-parse-mode.webp){: w="720" h="630" }

- **靜態網站**：直接下載 HTML。Jekyll、Hugo 這類產生靜態頁面的網站選這個就夠了。
- **已渲染網站**：用無頭瀏覽器（沒有畫面的瀏覽器）執行 JavaScript 後再讀內容。內容靠前端程式畫出來的網站要選這個。

「路徑過濾條件」可以只索引部分網址。依官方說明，規則比對的是完整網址，所以要寫成 `**/blog/**`，只寫 `/blog/**` 對不到任何頁面。

網站有開 WAF、Bot 防護或 Turnstile 的話，這些規則也會擋到 AI Search 的爬蟲。官方文件給的做法是新增一條自訂規則：欄位選「Bot Detection ID」，等於 `122933950`，動作選「Skip」，放在第一條。

爬蟲的 User-Agent 是 `Cloudflare-AI-Search`，也會遵守 robots.txt。被 robots.txt 擋下的頁面會出現 `blocked_by_robots_txt` 錯誤。

## 步驟 3：檢閱預設值，按下建立

第三步「檢視您的設定」列出索引與檢索的預設值。後台寫明「以下所有設定皆使用智慧預設值」，第一次建立不用改。

![檢視您的設定：AI Gateway 是 default；索引是 Hybrid search、1024 tokens、10% 重疊；檢索是重寫關、重新排序關、10 筆結果、分數 0.4；Cache 是相似度快取開、強](wizard-review.webp){: w="720" h="460" }

這幾個值之後都能在實例的「設定」分頁修改：

- **區塊大小 1024 tokens、重疊 10%**：每篇文章會切成這種大小的區塊來建索引。
- **10 筆結果、比對臨界值 0.4**：一次最多回 10 個區塊，相似度低於 0.4 的不回。
- **相似度快取**：相近的查詢直接回傳快取的結果。

最後一步確認名稱、命名空間、資料來源與目標，按「建立」。

![建立您的實例：列出實例名稱、命名空間 default、資料來源 Web Crawl、目標 justmao.com，右下角是藍色的「建立」按鈕](wizard-create.webp){: w="720" h="360" }

習慣用命令列的話，官方文件也提供 Wrangler 的寫法。`--type web-crawler` 對應 Web Crawl，`--source` 填網域：

```bash
npx wrangler ai-search create my-search --type web-crawler --source example.com
```

## 步驟 4：等索引跑完，在 Playground 試查

建立後，實例的「概觀」分頁會顯示索引進度。本站的 198 個頁面都已編入索引，錯誤是 0，最近一次排程同步花了約 6 分鐘。

![實例概觀：索引結果總計顯示已佇列 0、處理中 0、已編製索引 198、錯誤 0；工作區塊顯示最近一次排程同步已完成、期間約 5 分 53 秒，下方是處理記錄；右側的 Source 是 Web Crawler、justmao.com](instance-overview.webp){: w="1160" h="480" }

之後 AI Search 會定期重新同步。依官方說明，新實例的同步間隔預設是 24 小時，也可以按「同步」手動觸發。官方 Limits 頁也寫明，Workers 免費方案每天最多爬 500 頁。

索引完成後到「Playground」分頁，在「搜尋」輸入一句話試試看：

![Playground 的搜尋分頁：輸入「部落格怎麼做三個語系」，結果第一筆是「多語系網站」分類頁，分數 0.662，第二筆是 Jekyll 多語系部落格的文章，分數 0.633；右側可以調整改寫查詢、重新排序、比對臨界值與結果數量上限](playground.webp){: w="1246" h="720" }

每筆結果會列出分數、標題、來源網址與命中的那段內容。右側可以調整結果數量與比對臨界值，先在這裡試出合適的值。

第一筆是分類頁，因為爬蟲把 sitemap 裡的所有頁面都收進來了。只想讓讀者搜到文章的話，可以回到「設定」分頁，在「路徑過濾」加上包含規則。

![設定分頁的路徑過濾面板：分成包含規則與排除規則，各有一個輸入框和新增按鈕，底部提醒更新路徑過濾設定會在儲存後觸發完整重新索引](path-filter.webp){: w="1076" h="816" }

改路徑過濾會觸發整個實例重新索引，最好在建立時就想好。

## 步驟 5：打開公開端點，設定授權主機與限速

網頁要呼叫 AI Search，得先打開公開端點。到實例的「公共端點」分頁，打開最上面的「公共端點」開關，再打開「搜尋端點」。

![公共端點分頁：公共端點開關已開；網域區塊有自訂網域 search.justmao.com；搜尋端點已開，網址是 https://search.justmao.com/search；聊天完成端點與 MCP 伺服器關閉；安全性區塊列出限速 60 requests per 60s (fixed) 與授權主機 justmao.com](public-endpoint.webp){: w="1080" h="800" }

依官方說明，公開端點的網址格式是 `https://<ID>.search.ai.cloudflare.com/`。截圖裡是本站換成的自訂網域，做法見後面的選用步驟。這一頁有三個端點可以各自開關：

| 端點 | 路徑 | 用途 |
| --- | --- | --- |
| 搜尋端點 | `/search` | 回傳相關的內容區塊，搜尋框用這個 |
| 聊天完成端點 | `/chat/completions` | OpenAI 相容的聊天，會用模型生成回答 |
| MCP 伺服器 | `/mcp` | 讓 AI 工具以 MCP 協定查詢這個索引 |

只放搜尋框的話，開搜尋端點就夠了。

往下捲到「安全性」，先改「授權主機」。這裡決定哪些網站的網頁可以從瀏覽器呼叫這個端點，一行一個：

![授權主機對話框：說明是「授權存取此 AI Search 的主機清單（每行一個）」，輸入框裡只有 justmao.com，下方有取消與儲存按鈕](authorized-hosts.webp){: w="800" h="420" }

依官方說明，資料來源是網站爬蟲時，預設會允許被爬的網域；其他資料來源預設允許所有來源（`*`），上線前要改成自己的網域。本機預覽時要另外加上本機網址，官方文件的例子是 `http://localhost:3000`。

我用 curl 確認過。請求帶 `Origin: https://justmao.com` 時，回應有 `access-control-allow-origin` 標頭。換成別的來源，回應就沒有這個標頭。

接著看「限速」：

![限速對話框：啟用限速已開，請求 60，期間 1 分鐘，限速技術是固定窗口，說明寫固定窗口在固定間隔重置計數，滑動窗口較精確](rate-limit.webp){: w="500" h="440" }

官方文件寫的預設值是每分鐘 120 次，套用在同一個實例所有開啟的端點上。本站改成每分鐘 60 次。

> 授權主機只管瀏覽器，不是存取控制。公開端點不需要驗證，知道網址的人都能用 curl 或程式直接查詢，用量也算在你的帳上。限速一定要開，並依網站流量調整。
{: .prompt-warning }

在終端機打一次 `/search`，確認端點正常。請求格式和元件送出的一樣，把網址換成你的端點：

```bash
curl -X POST https://<ID>.search.ai.cloudflare.com/search \
  -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"怎麼限制 coding agent 的權限"}]}'
```

回應是 JSON，`result.chunks` 是命中的區塊。每個區塊有 `score`（分數）、`text`（內容），以及 `item.key`（頁面網址）和 `item.metadata` 裡的標題、描述與預覽圖。

## 步驟 6：把搜尋元件貼進網頁

官方提供四個搜尋元件，都是 Web Components（瀏覽器原生的自訂 HTML 標籤），不需要 React 或其他框架：

| 元件 | 樣子 |
| --- | --- |
| `search-bar-snippet` | 頁面上的搜尋框，結果顯示在下拉清單 |
| `search-modal-snippet` | 搜尋視窗，按 Cmd/Ctrl+K 打開 |
| `chat-bubble-snippet` | 頁面角落的浮動聊天按鈕 |
| `chat-page-snippet` | 整頁的聊天介面 |

這篇只示範搜尋元件。最簡單的做法是從公開端點載入元件，再把標籤放進網頁。這段是官方文件的範例，`<ID>` 換成你的端點：

```html
<script type="module" src="https://<ID>.search.ai.cloudflare.com/assets/v0.0.25/search-snippet.es.js"></script>

<search-bar-snippet
  api-url="https://<ID>.search.ai.cloudflare.com/"
  placeholder="Search..."
  max-results="10">
</search-bar-snippet>
```

我把 `<ID>` 換成本站的端點，插進本站的一個頁面測試，搜尋框可以正常查詢：

![官方範例的搜尋框：輸入 Claude Code sandbox，下拉清單顯示 Found 10 results，結果混著英文文章、英文與繁中的分類頁，以及繁中、簡中兩篇文章](snippet-test.webp){: w="520" h="540" }

結果混進了其他語系和分類頁，因為官方範例沒有加任何篩選。只想搜特定路徑時，可以在建立時設定路徑過濾，或像本站在查詢時篩選（見最後一節）。

官方範例的網址寫 `v0.0.25`。我查證時，同一個端點也提供 `v0.0.43`，和 npm 上的最新版相同。

用打包工具的專案，也可以改用 npm 套件：

```bash
npm install @cloudflare/ai-search-snippet
```

在前端程式的入口 `import "@cloudflare/ai-search-snippet";`，標籤寫法相同。

常用屬性如下：

| 屬性 | 作用 |
| --- | --- |
| `api-url` | 必填，公開端點的網址 |
| `placeholder` | 搜尋框的提示文字 |
| `theme` | `light`、`dark` 或 `auto`（預設，跟著系統） |
| `max-results` | 一次向端點要幾筆結果 |
| `translations` | 介面文字的翻譯，JSON 格式 |
| `show-url`、`show-date` | 在結果裡顯示網址與日期 |
| `request-options` | 附加在每次查詢的請求內容，例如篩選條件 |
| `disable-analytics` | 停止把搜尋字詞與點擊送到端點的 `/stats` |

其中 `show-url`、`show-date` 只出現在官方的 React 範例。`request-options` 與 `disable-analytics` 文件沒寫，是我從 0.0.43 原始碼的屬性清單查到的。其餘都列在官方文件的屬性表。

顏色與圓角可以用 `--search-snippet-` 開頭的 CSS 變數調整，例如 `--search-snippet-primary-color`。

## 上線前確認費用與隱私

依官方 Limits & pricing 頁，AI Search 自 2026-12-01 起開始計費。每月的免費額度與超量價格如下：

| 項目 | 每月免費額度 | 超量價格 |
| --- | --- | --- |
| 擷取（ingestion） | 500 萬 tokens | 每百萬 tokens 0.75 美元 |
| 儲存 | 10 GB-month | 每 GB-month 2.00 美元 |
| 語意、向量、混合查詢 | 1,000 次 | 每 1,000 次 0.75 美元 |
| 全文查詢 | 1,000 次 | 每 1,000 次 0.10 美元 |

處理圖片另計每百萬 tokens 0.50 美元。AI Search 首頁右側的「用量」面板會顯示當月用量，步驟 1 的截圖右側就是它。

元件會邊打字邊查詢。0.0.43 的原始碼在讀者停止輸入約 300 毫秒後送出請求，可以用 `debounce-ms` 調整，所以打一句話可能送出不只一次請求。

本站 11 月到截圖時用了 16 次語意查詢與 1.34M 擷取 tokens，都還在免費額度內。

隱私方面，要在網站的隱私權政策寫清楚三件事：

- 讀者輸入的搜尋字詞會送到 Cloudflare。
- 元件預設會把搜尋字詞與點擊另外送到端點的 `/stats`。不想要的話加上 `disable-analytics`。
- 元件會在 localStorage 保存最近的結果與收藏。鍵名是 `search-snippet:recent-results` 與 `search-snippet:favorite-results`。

## 選用：把公開端點換成自己的網域

想讓端點網址變成 `search.example.com` 這種形式，可以在「公共端點」分頁的「自訂網域」設定。依官方文件，條件是：

- 公開端點要先打開。
- 主機名稱要屬於同一個 Cloudflare 帳號裡、已啟用的 zone（網域）。
- 每個實例只能設一個自訂網域，不能用萬用字元。
- DNS 要新增一筆 CNAME 指向 `<ID>.search.ai.cloudflare.com`，而且要設成 **Proxied**，不能是 DNS only。

設好之後，可以關掉「啟用公共網域」，讓請求只能走自訂網域。官方文件也建議，想限制誰能查詢時，在自訂網域前面再加 Cloudflare Access。

## 本站的做法（選讀）

前面的步驟不需要 Jekyll，也不需要多語系。這一節記錄本站整合時另外做的幾個取捨，[PR #168](https://github.com/justmaocom/justmaocom.github.io/pull/168) 有完整的程式碼。

**三個語系各有一份 sitemap**。本站的繁中、簡中、英文各自輸出 sitemap，所以在「特定網站地圖」填了三個網址。

![特定網站地圖面板：列出 https://justmao.com/zh-CN/sitemap.xml、https://justmao.com/en/sitemap.xml、https://justmao.com/sitemap.xml 三個網址，底部提醒更新後會觸發完整重新索引](sitemaps.webp){: w="1076" h="816" }

**用查詢時的篩選取代路徑過濾**。三個語系共用一個索引，所以不能在建立時只留一種語系。我改用元件的 `request-options`，每次查詢都帶上 `folder` 範圍篩選，繁中頁面送出的條件長這樣：

```json
{"body":{"ai_search_options":{"retrieval":{"filters":{"folder":{"$gte":"https://justmao.com/posts/","$lt":"https://justmao.com/posts0"}}}}}}
```

`0` 在字元順序上緊接在 `/` 後面，所以這個範圍剛好涵蓋所有以 `https://justmao.com/posts/` 開頭的網址。分類頁和其他語系的文章都不會出現。

簡中與英文頁面把前綴換成 `/zh-CN/posts/` 與 `/en/posts/`。語系路徑怎麼分，見[這篇三語部落格的設定](/posts/jekyll-blog-three-languages/)。

**元件自己放在站內**。本站用 npm 鎖定 0.0.43，把 UMD 檔複製到站內，不從 Cloudflare 載入腳本。讀者第一次點頂欄的搜尋按鈕或按 Ctrl/⌘+K 時，才載入元件，沒用到搜尋的讀者不必多下載。

**深淺色跟著網站切換**。元件的 `theme` 不會跟著網站的深淺色切換，所以每次打開前，我依 `<html>` 的 `data-bs-theme` 設定一次。0.0.43 的深色變數只在系統是深色時才生效，本站另外在 CSS 補了 `[theme='dark']` 的變數。

**關掉元件的統計，並寫進隱私權政策**。本站加上 `disable-analytics`，避免搜尋字詞繞過網站的同意流程送出，並在三個語系的隱私權政策列出 localStorage 的兩個鍵。

另外，本站用自訂網域 `search.justmao.com`，關掉了預設網域，限速設成每分鐘 60 次。

## 結論

先在 Playground 確認結果合理，再打開公開端點、設好授權主機與限速，最後才把元件放上網頁。上線前記得更新隱私權政策，並在用量面板留意 12 月起的查詢次數。

## 延伸閱讀

- [AI Search 官方文件](https://developers.cloudflare.com/ai-search/)：功能總覽與所有設定。
- [Add search to your website](https://developers.cloudflare.com/ai-search/how-to/add-search-to-your-website/)：官方的網站搜尋教學。
- [Public endpoint](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/)：公開端點、授權主機與限速。
- [Embed search snippets](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/embed-search-snippets/)：搜尋元件的屬性與樣式。
- [Website data source](https://developers.cloudflare.com/ai-search/configuration/data-source/website/)：爬蟲的條件、路徑過濾與 WAF 設定。
- [Limits & pricing](https://developers.cloudflare.com/ai-search/platform/limits-pricing/)：用量上限與計費。
- [Custom domains](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/custom-domains/)：公開端點改用自己網域的條件。