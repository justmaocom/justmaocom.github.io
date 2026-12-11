---
title: "Chrome DevTools MCP 教學：讓 AI 跑效能追蹤，先關掉預設遙測"
description: "Chrome DevTools MCP 讓 Claude Code、Codex 錄效能追蹤，讀出 LCP 和拖慢頁面的原因。我在 1.15.0 實測：用一個設定檔關掉預設開啟的使用統計與 CrUX 查詢，並避開 service worker 讓數字失真的陷阱。"
date: 2026-12-07 20:30:00 +0800
categories: [AI, 軟體開發]
tags: [chrome-devtools-mcp, mcp, coding-agent, web-performance, telemetry]
media_subpath: /assets/img/posts/chrome-devtools-mcp-performance-trace/
image:
  path: cover.webp
  alt: "裝 Chrome DevTools MCP 前先用設定檔關掉遙測，量效能時用乾淨的瀏覽器量第一次造訪，數字才不會被快取美化。"
mermaid: true
---

AI 改完前端，頁面有沒有變慢，光讀程式碼看不出來。這時可以請它用 [Chrome DevTools MCP](https://github.com/ChromeDevTools/chrome-devtools-mcp) 開 Chrome 錄一份效能追蹤，看主要內容多久才出現、哪些請求拖慢了畫面。第一次啟動前，我建議先關掉兩項預設開啟、可能把資料傳給 Google 的功能。

MCP 是讓 AI 呼叫外部工具的協定。這篇只談效能追蹤，要測按鈕能不能點、表單能不能送出，可以用〈[agent-browser 入門：讓 AI 自己打開瀏覽器檢查成果](/posts/agent-browser-ai-test-web-pages/)〉裡的做法。

> 設定和指令以 2026-12-02 發布的 1.15.0 版為準，詳見 [README](https://github.com/ChromeDevTools/chrome-devtools-mcp/tree/chrome-devtools-mcp-v1.15.0)、[設定說明](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/configuration.md)和[工具參考](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/tool-reference.md)。我在 2026-12-07 用 macOS、Node.js 25.2.1 和 Google Chrome 158 實測，日期均為台北時間。
{: .prompt-info }

## 安裝前先寫設定檔，關掉使用統計與 CrUX

README 列出兩項預設開啟的功能，都可能把資料傳給 Google。

- **使用統計**。Google 會收集工具呼叫的成功率、延遲和執行環境資訊。它和 Chrome 瀏覽器本身的使用統計是分開的，關掉其中一個，不會關掉另一個。
- **CrUX 查詢**。CrUX（Chrome 使用者體驗報告）收錄真實使用者的效能資料。效能工具可能把追蹤記錄中的網址送到 CrUX API，再把查到的資料和這次的量測結果一起顯示。

直接啟動伺服器時，可以用 `--no-usage-statistics` 和 `--no-performance-crux` 分別關掉這兩項。但透過外掛（plugin）安裝時，啟動指令由外掛指定，安裝指令後面沒辦法加這兩個參數。

改用環境變數也只能關掉一項：`CHROME_DEVTOOLS_MCP_NO_USAGE_STATISTICS` 關得掉使用統計，CrUX 卻沒有對應的環境變數。

所以我建議把兩項都寫進同一份全域設定檔，外掛、`mcp add` 和命令列工具都讀得到。但依官方設定說明，伺服器只採用找到的第一份設定檔，不會合併多份。找的順序是：

1. `--config` 指定的檔案
2. 外掛專用設定
3. 全域設定

前兩種有任何一種存在，全域設定就不會套用。

在 macOS 或 Linux 上，先建立預設的設定目錄。

```bash
mkdir -p ~/.config/cd4a
```

接著把這份設定存成 `~/.config/cd4a/config.json`。

```json
{
  "usageStatistics": false,
  "performanceCrux": false,
  "isolated": true
}
```
{: file="~/.config/cd4a/config.json" }

Windows 的設定檔放在 `%LOCALAPPDATA%\Google\cd4a\config.json`。macOS 和 Linux 若有設定 `XDG_CONFIG_HOME`，伺服器會優先找 `$XDG_CONFIG_HOME/cd4a/config.json`。

`usageStatistics` 和 `performanceCrux` 分別關掉使用統計與 CrUX 查詢。依原始碼，停用使用統計後，伺服器就不會建立負責傳送統計資料的元件。

`isolated` 讓伺服器每次開 Chrome 都使用臨時的使用者資料目錄（profile）。Chrome 的登入狀態、Cookie 和快取都存在這個目錄裡，瀏覽器關閉後就會清掉。

我在 MCP 模式下拿掉 `isolated`，發現伺服器下次啟動時會沿用 `~/.cache/chrome-devtools-mcp/chrome-profile`。README 也提醒，agent 能讀取它所控制的瀏覽器裡的所有資料，所以我讓每次啟動都用臨時 profile。

> 官方設定說明提醒，別讓 agent 寫入設定檔或它所在的目錄。只要 agent 能換掉設定，就能更改 Chrome 執行檔的位置或移除網址封鎖規則。Claude Code 的寫入權限可參考〈[Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)〉。
{: .prompt-warning }

存好設定檔後，再啟動一次伺服器看提示訊息。順序不能反過來，因為伺服器在啟動時讀設定檔，沒讀到就會照預設啟用使用統計。

```bash
npx -y chrome-devtools-mcp@1.15.0 < /dev/null
```

有了 `< /dev/null`，伺服器印完提示就會退出，不用等 MCP 客戶端連線。我這次只看到瀏覽器資料的警告。

```text
chrome-devtools-mcp exposes content of the browser instance to the MCP clients allowing them to inspect,
debug, and modify any data in the browser or DevTools.
Avoid sharing sensitive or personal information that you do not want to share with MCP clients.
```

依原始碼，CrUX 查詢和使用統計各有一段啟用時才會顯示的提示。

- `Performance tools may send trace URLs to the Google CrUX API`
- `Google collects usage statistics`

如果只看到瀏覽器資料的警告，表示這次啟動時兩項功能都已關閉。

## 安裝到 Claude Code 或 Codex

在 Claude Code 裝外掛，會一併裝好 MCP 伺服器和 7 個官方 skill。skill 是寫給 agent 看的工具使用指南。其中 `debug-optimize-lcp` 專門查 LCP，也就是從開始載入到最大的可見內容顯示出來所花的時間。

安裝前可以先照〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉檢查外掛內容，再在 Claude Code 裡依序輸入這兩行。

```text
/plugin marketplace add ChromeDevTools/chrome-devtools-mcp
/plugin install chrome-devtools-mcp@chrome-devtools-plugins
```

重開 Claude Code 後，用 `/skills` 確認有載入。1.15.0 版的外掛會把 MCP 伺服器固定在 1.15.0。

如果只需要 MCP 伺服器，Claude Code 可以直接用指令加進去。

```bash
claude mcp add chrome-devtools --scope user -- npx -y chrome-devtools-mcp@1.15.0
```

用 Codex 則執行這行。

```bash
codex mcp add chrome-devtools -- npx -y chrome-devtools-mcp@1.15.0
```

官方範例用的是 `@latest`，我改成固定 1.15.0，什麼時候升級由自己決定。這兩行都不用加參數，Claude Code 和 Codex 都會沿用前面建好的全域設定檔。

## 請 agent 跑一次效能檢查

要確認工具能不能用，可以照 README 的例子，先請 agent 測一頁。

```text
檢查 https://example.com/ 的效能
```

下圖是重新載入頁面的錄法。依工具參考，`performance_start_trace` 只要啟用 `reload` 或 `autoStop`，就要先用 `navigate_page` 開好目標網址。

```mermaid
flowchart TD
  A[請 agent 檢查效能] --> B[navigate_page]
  B --> C[performance_start_trace]
  C --> D["摘要：LCP、CLS、insight"]
  D --> E[performance_analyze_insight]
  E --> F[修改程式]
  F --> C
```

兩項都啟用時，`performance_start_trace` 會重新載入頁面、自動停止錄製，再回傳摘要。摘要裡的 insight 是 DevTools 根據這次追蹤列出的檢查項目，例如阻擋畫面顯示的請求。

為了看到工具回傳的原始內容，我改用同一個套件附的 `chrome-devtools` 命令列工具（CLI），照上圖量了一次本站首頁。CLI 會在背景啟動伺服器、讀取同一份設定檔，預設以臨時 profile 開 Chrome，不顯示視窗。

```bash
npm i -g chrome-devtools-mcp@1.15.0
chrome-devtools navigate_page 1 --url "https://justmao.com/"
chrome-devtools performance_start_trace 1 --reload --autoStop --ignoreCache
```

工具名稱後面的 `1` 是分頁編號，`--ignoreCache` 會略過 HTTP 快取。下面是這次的摘要，省略錄製的時間範圍和各項 insight 的說明。

```text
## insight set id: NAVIGATION_0

URL: https://justmao.com/
Metrics (lab / observed):
  - LCP: 372 ms, event: (eventKey: r-4075, ts: 239266772208), nodeId: 17
  - LCP breakdown:
    - TTFB: 149 ms, bounds: {…}
    - Render delay: 224 ms, bounds: {…}
  - CLS: 0.00, event: (eventKey: c-4980, ts: 239266884832)
Metrics (field / real users): n/a – no data for this page in CrUX
Available insights:
  - insight name: LCPBreakdown
  - insight name: CLSCulprits
  - insight name: RenderBlocking
  - insight name: NetworkDependencyTree
  - insight name: ImageDelivery
  - insight name: FontDisplay
  - insight name: ThirdParties
  - insight name: Cache
  - insight name: LegacyJavaScript
```

- **LCP**。這次的明細拆成兩段：TTFB 是從開始載入到收到第一個位元組，Render delay 是從那之後到 LCP 元素顯示出來。
- **CLS**。版面位移的累積分數。這次是 0，表示錄製期間沒有計入分數的位移。
- **`Metrics (field / real users)`**。這一欄顯示 CrUX 的真實使用者資料。依原始碼，關掉 CrUX 查詢時會顯示 `n/a`，因為工具直接跳過了查詢。所以 `n/a` 和後面那句 no data 只代表這次沒去查，CrUX 裡可能其實有這頁的資料。
- **`Available insights`**。這份追蹤可以再查的項目。完整輸出會附上官方說明和範例問題。

要查哪些請求阻擋畫面顯示，可以用 `performance_analyze_insight`。參數是摘要裡的 insight set id `NAVIGATION_0` 和 insight 名稱 `RenderBlocking`。

```bash
chrome-devtools performance_analyze_insight 1 NAVIGATION_0 RenderBlocking
```

本站首頁有 5 個阻擋畫面顯示的請求，分別是兩支 JavaScript 和三份 CSS。每筆都有請求時間、優先順序和回應標頭，agent 可以順著這份清單找出該檢查的檔案。

工具裡也有 `lighthouse_audit`，但依 1.15.0 的工具參考，它不含效能，只檢查無障礙、SEO、最佳做法和 agent 瀏覽。所以要看效能，我建議直接請 agent 錄效能追蹤。

## 第一次造訪要從空白分頁開始錄

我在同一個瀏覽器重跑上一節的錄製指令，TTFB 從 149 ms 降到 6 ms。`RenderBlocking` 裡每筆請求的 `fromServiceWorker` 也從 `f` 變成 `t`，表示這次的回應由 service worker 處理。

Service worker 是在瀏覽器背景執行的腳本，可以攔下請求並用快取回應。本站用 Chirpy 的離線功能，瀏覽器第一次開站時就會安裝這支腳本。

等 service worker 啟用後，重新載入就可能用到它的快取。從原始碼來看，`--ignoreCache` 也幫不上忙：它只會略過 HTTP 快取，已啟用的 service worker 仍能處理請求。

上一節我開完頁面馬上錄製，service worker 還沒接手，所以 TTFB 有 149 ms。另一次我開頁後等了 20 秒才錄，TTFB 只剩 1 ms。我推測 agent 如果開了頁面又隔一會兒才開始錄，也容易量到快取。

要量第一次造訪，先用全新的 profile 開 Chrome，在空白分頁開始錄製，再開目標網址。因為還沒開網址就要開始錄，`reload` 和 `autoStop` 都得關掉，載入完再手動停止。

```bash
chrome-devtools stop
chrome-devtools performance_start_trace 1 --no-reload --no-autoStop
chrome-devtools navigate_page 1 --url "https://justmao.com/"
chrome-devtools performance_stop_trace 1
```

`stop` 會關掉背景的瀏覽器，下一個指令會用新的臨時 profile 開啟 Chrome。這次量到的 TTFB 是 316 ms，檢查的請求裡 `fromServiceWorker` 都是 `f`。我另外錄了三次重新載入，三次都用到 service worker 的快取，比較如下。

| 量法 | TTFB | insight |
| --- | --- | --- |
| 第一次造訪 | 316 ms | 9 項 |
| 重新載入（快取） | 1-6 ms | 6-8 項 |

重新載入列出的 insight 比較少，三次都沒有 `ImageDelivery`。LCP 則是第一次造訪 599 ms、重新載入介於 77 到 379 ms，但多半花在 Render delay，每次差異也大。所以我會先看 TTFB，再比對 `fromServiceWorker`，判斷這次有沒有量到快取。

用 MCP 錄製時，伺服器每新開一個 Chrome，`isolated` 就給它一個臨時 profile。所以只要 agent 還沒在這個 Chrome 開過目標網站，就能直接用下面這句請它錄。

```text
先開始錄效能追蹤，不要重新載入頁面。接著打開 https://example.com/，載入完成後停止錄製，再分析結果。
```

如果目前的 Chrome 已經開過目標網站，先重啟 MCP 伺服器，讓它用新的 profile 開 Chrome 再量。改完前端後重測時，也用同樣的第一次造訪流程，兩次的數字才有得比。

## 延伸閱讀

- [Chrome DevTools for agents 官方文件](https://developer.chrome.com/docs/devtools/agents)：功能介紹與安裝方式。
- [設定說明](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/configuration.md)：所有參數與設定檔的位置。
- [工具參考](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/tool-reference.md)：每個工具的參數。
- 〈[agent-browser 入門：讓 AI 自己打開瀏覽器檢查成果](/posts/agent-browser-ai-test-web-pages/)〉：讓 AI 操作頁面、驗收功能。
- 〈[Modern Web Guidance 實測：讓 coding agent 跟上網頁新寫法](/posts/modern-web-guidance-coding-agent/)〉：官方建議搭配 DevTools for agents 使用的寫法指南。
- 〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉：裝 plugin 前要看的檔案。
- 〈[Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)〉：限制 agent 能讀寫的範圍。
