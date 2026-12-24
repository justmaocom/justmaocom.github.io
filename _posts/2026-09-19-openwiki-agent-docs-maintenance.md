---
title: OpenWiki 追得到程式碼變更，卻證明不了文件正確
description: "實測 LangChain 的 OpenWiki 0.11.0 搭配 Claude Code，給想用 coding agent 維護 repo 文件的團隊參考：它找得出引用過期的頁面，但我故意交出的錯誤敘述照樣過關，內容對不對仍要人核對。"
date: 2026-09-19 08:20:00 +0800
categories: [AI, 文件維護]
tags: [openwiki, coding-agent, documentation]
media_subpath: /assets/img/posts/openwiki-agent-docs-maintenance/
image:
  path: cover.webp
  alt: "來源檢查全部通過，只代表引用的程式碼沒變，文件裡的錯誤數字一樣會留下來。"
mermaid: true
faq:
  - question: "OpenWiki 是什麼？"
    answer: "OpenWiki 是 LangChain 的開源命令列工具，替 coding agent 產生 repo 文件，放在 repo 的 openwiki/ 資料夾裡。程式碼改了以後，它會檢查每條敘述引用的程式碼，找出該重看的頁面。"
  - question: "OpenWiki 的檢查全部通過，代表文件正確嗎？"
    answer: "不代表，只表示引用的程式碼沒有變。我在 0.11.0 故意把 8 小時寫成 12 小時交出去，它照樣收下，下一次更新也判定沒事可做。敘述對不對，要打開引用的那幾行程式碼比對。"
  - question: "OpenWiki 怎麼安裝？"
    answer: "先準備 Node.js 22.22.0 以上，用 npm install -g openwiki 安裝。接著執行 openwiki integrations install claude，就能接上 Claude Code。只想在一個 repo 試用，就在第二個指令後面加上 --project 和 repo 路徑，才不會改到使用者層級的設定。"
  - question: "OpenWiki 可以搭配 Claude Code 嗎？要另外付 API 費用嗎？"
    answer: "可以，它沿用 Claude Code 的登入，用的是訂閱額度，不必另外設定 API 金鑰。我的專案初始化一次約用 345 萬 tokens，其中 321 萬是快取讀取。直接執行 openwiki --init 或開排程 workflow，才要另外設定模型服務商。"
  - question: "OpenWiki 會改到我的哪些檔案？"
    answer: "初始化會新增 openwiki/ 資料夾，在 AGENTS.md 寫入一個區塊，並建立一個 GitHub Actions 排程。已經有 CLAUDE.md 的話，裡面也會多一個只寫著 @AGENTS.md 的區塊。初始化完要看整份 diff，不能只看 wiki。"
---

我把 repo 文件裡的一個時間上限從 8 小時故意改成 12 小時，照 LangChain OpenWiki 的更新流程交出去，它照樣收下。下一次更新只花 5 秒，就回報 wiki 已是最新，錯的數字還留在頁面上。所以 OpenWiki 追得到引用的程式碼有沒有變，但不能保證文件寫得對。

它擅長的是縮小範圍。我拿一個虛擬貓專案來測，把餵食的冷卻時間（餵完一次，要隔多久才能再餵）從 30 秒改成 45 秒。OpenWiki 標出 1 條引用過期的敘述，11 頁裡只改寫了 1 頁。

我建議有人會在每次更新後抽查敘述時再採用，因為寫錯的頁面也會標成剛驗證過。

> 2026-12-24（台北時間）實測 OpenWiki `0.11.0`，接在 Claude Code `2.1.356` 裡跑，模型是 Opus 5.6，用訂閱登入。電腦是 macOS 27.2，Node.js 是 25.2.1。測試對象是我的公開專案 [herdr-buddy](https://github.com/justmaocom/herdr-buddy)，一隻住在 Herdr App 裡、要人餵食和清理的虛擬貓。它有 17 個 JavaScript 檔，其中 6 個是測試。
>
> 每種情況只採計一次。直接手改 wiki 頁面那輪重跑過一次，經過寫在「直接手改頁面，不一定會被擋下」那節。原生 CLI 的 `openwiki --init` 和排程 workflow 都沒有試過。
{: .prompt-info }

## OpenWiki 是什麼：放在 repo 裡、跟著程式碼更新的 wiki

OpenWiki 是 LangChain 的開源命令列工具，替 coding agent 產生 repo 文件，放在 repo 的 `openwiki/` 資料夾裡一起做版本控制。它採用 [MIT License](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/LICENSE#L1)，要求 [Node.js `22.22.0` 以上](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/package.json)。

`AGENTS.md` 是給 coding agent 看的專案規則檔，適合放建置指令和工作規則，放不下完整的架構說明。[LangChain 發表 OpenWiki 時](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation)主張讓這份檔案只負責指路，架構說明放進 wiki，agent 需要時再讀。

![短指引指向 repo wiki，wiki 再連回原始碼與測試](agents-md-points-to-wiki.webp){: width="800" height="430" }
_AGENTS.md 只負責指路；wiki 是需要時才翻的索引，看完仍要回到程式碼確認。_

代價是 repo 裡多了一份會隨程式碼過期的文件，所以後面要看的是它怎麼更新。跑 OpenWiki 有兩種方式：

| 方式 | 模型 | 這次 |
| :- | :- | :- |
| 接在 agent 裡 | 沿用它的登入 | 測過 |
| 原生 CLI | 自己選服務商 | 沒試過 |

[README](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#quick-start) 建議第一種，Claude Code、Codex、Cursor 等工具都能接。[第二種](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#run-openwiki-directly)是執行 `openwiki --init`，由 OpenWiki 自己呼叫模型。

### 初始化會多出哪些檔案

我請 Claude Code 初始化這個專案，花了 6 分 51 秒，包含等我批准指令的時間。它寫了 11 個內容頁和 6 個索引頁，另外還在 `openwiki/` 外面新增兩個檔案：

- `AGENTS.md`：寫入由 OpenWiki 管理的區塊，告訴 agent 什麼時候該查 wiki。
- `.github/workflows/openwiki-update.yml`：每天更新一次 wiki 的 GitHub Actions 排程，進了預設分支就會照時間執行。

專案原本沒有 `CLAUDE.md`，初始化後也沒有多出來。依[原始碼](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/ingestion/code-mode.ts#L74-L85)，OpenWiki 只在缺少 `AGENTS.md` 時新建它。已經有 `CLAUDE.md` 的話，裡面會多一個只寫著 `@AGENTS.md` 的區塊。

[寫進 `AGENTS.md` 的指引](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/ingestion/code-mode.ts#L704)說得很清楚：以原始碼和測試為準，也不要手改產生的頁面。

## 一次更新會改哪些頁面：先看 Git，再看引用

每頁的重要敘述都會另外存成 Claim，也就是一句敘述加上它引用的程式碼行號，放在 `openwiki/.claims/`。這次初始化寫了 59 條 Claims，共 116 筆引用。更新時，OpenWiki 靠 Git 變更和這些引用，走完四個步驟：

![OpenWiki 更新流程：Git 變更、planner、page job 與收尾檢查](openwiki-update-pipeline.webp){: width="800" height="430" }
_一次更新先看程式碼改了什麼，再決定頁面、寫入 Claims，最後才做整批檢查。_

**Git 變更。** [`getRepositoryChangedPaths`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/utils.ts#L1063) 比較上次更新的 commit 和目前的 `HEAD`，還沒提交的變更也算在內。它會排除 `openwiki/` 自己，以及 `.openwikiignore` 列出的路徑。

**Planner。** 規劃時要決定改寫哪些頁面，依系統邊界和跨系統的流程安排，[給 planner 的提示](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/repository-prompts.ts#L43)禁止照原始碼目錄逐檔列清單。從 `0.8.0` 起，它也會看每頁上次更新之後的 [commit 訊息](https://github.com/langchain-ai/openwiki/pull/1103)。

**Page job。** 每頁是一個 page job，寫完後要交代哪些 Claims 是新增、確認、修訂或撤回。提交時，[`submitRepositoryPage`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1511) 會檢查引用找不找得到。接在 coding agent 裡時一頁一頁來，原生 CLI 可以[同時處理最多 8 頁](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#parallel-page-workers)，預設是 1。

**收尾檢查。** 全部寫完後，[`finalizeWikiArtifacts`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/wiki-finalizer.ts#L271) 檢查 Mermaid 圖、索引、內部連結和 Claim 來源。每完成一頁就存一次進度，全部通過後 [`finishRepositoryRun`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1848) 才移除這份執行狀態，所以中途失敗可以接著跑。

### 四種變更，各跑一次更新

我依序做了四種變更，每次都開新的 Claude Code 對話，用同一句話請它更新：

| 變更 | 檢查結果 | 改寫 | 耗時 |
| :- | :- | -: | -: |
| 提交初始化產物 | 0 條過期 | 0 頁 | 20 秒 |
| 沒有新變更 | 直接跳過 | 0 頁 | 7 秒 |
| 上方加 4 行 | 0 條過期 | 0 頁 | 23 秒 |
| 冷卻 30→45 秒 | 1 條過期 | 1 頁 | 33 秒 |

第一次更新沒有直接跳過，和我預期的不同。原因是初始化產生的 `AGENTS.md` 和 workflow 在 `openwiki/` 外面，提交後也算變更。Claude Code 看過後沒改任何頁面，再跑一次才是真正的 no-op，也就是判定沒事可做、直接結束。

第三種只在兩個程式檔的最上方加註解，讓下面的行號往後移。OpenWiki 用[引用內容的雜湊值](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts#L424)找回新位置，沒有誤報過期。雜湊值是由內容算出的一串識別碼，內容一改就會變。

但它不會把新行號寫回去，更新後有 17 筆引用的行號指到別行，所以審查時要核對內容，不能只看行號。

### 標成過期的敘述，不一定寫錯

改冷卻時間那次，被標成過期的 Claim 說「除了清潔，每個照顧動作都會叫醒睡著的寵物」。這句話其實還是對的，只是它引用的那幾行剛好被改到。

真正過時的「30 s」寫在頁面的表格裡，沒有任何 Claim 涵蓋。它是 Claude Code 讀 diff 時自己發現並改掉的，還補上一條 Claim。它也回報 `README.md`、`RECIPE.md` 和規格檔仍寫著 30 秒，但沒有動它們，因為那些檔案不屬於 wiki。

所以「過期」只負責把你帶到該看的頁面，頁面裡哪一句要改，還是得讀過才知道。

## 檢查全部通過，錯的敘述還是留著

每次更新前，[`runClaimsPreflight`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/brains/code/preflight.ts#L40) 會解析每條 Claim 引用的程式碼，結果分成三種：

```mermaid
flowchart TD
  A[解析 Claim 引用的程式碼] --> B{檔案或範圍找得到？}
  B -->|找不到| U[unresolved]
  B -->|找得到| C{內容版本相同？}
  C -->|不同| S[stale]
  C -->|相同| G[全綠，引用沒過期]
  class G pass
  class U,S fail
```

這裡只比對引用的位置和內容，不看敘述和程式碼的意思合不合。從 `0.10.1` 起，新增和修訂的 Claim [一定要寫行號範圍](https://github.com/langchain-ai/openwiki/pull/1268)，不能再引用整個檔案，審查時要讀的範圍因此變小。

### 照流程交出一個錯的數字

我用一個錯的數字測試這件事。依這個專案的規則，Herdr 關掉或視窗看不到的期間，只有前 8 小時會計入，用來推算寵物的狀態。程式碼是這樣寫的：

```js
export const AWAY_CAP_MS = 8 * 60 * MINUTE_MS;
```
{: file="mods/herdr-buddy/lib/constants.js" .nolineno }

我把頁面和 Claim 裡的 8 小時都改成 12 小時，引用仍然指著上面這一行，再寫一支小腳本，呼叫 OpenWiki 自己的提交工具交出去。這個錯是我故意放的，不是 OpenWiki 寫錯，用來模擬 agent 讀錯數字。

程式碼沒變時，更新本來會直接跳過，所以腳本用了 `force` 參數讓更新照跑。依原始碼，`force` 只略過「要不要跳過」的判斷，後面的提交和收尾檢查都照常執行。

提交這一步沒有經過模型。所以它證明的是 OpenWiki 的檢查擋不住這種錯，不能說明 agent 多常犯這種錯。

提交成功，頁面的驗證時間也更新了。接著我請 Claude Code 照一般提示再更新一次，這次沒有用 `force`。OpenWiki 判定 no-op，5 秒就結束，頁面變成這樣（`...` 是我省略的內容）：

```markdown
verified:
  - by: openwiki/0.11.0
    at: 2026-12-24T02:43:59.628Z
...
- **Away cap.** At most 12 hours count.
```
{: file="openwiki/concepts/care-and-time.md" .nolineno }

會判定 no-op，是因為[三個條件](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L560-L616)都成立，但它們都不檢查敘述對不對：

- [Git 檢查](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/utils.ts#L147)沒有發現要處理的變更。
- 所有 Claims 的引用都沒有問題。
- 每頁都有上次完成時的紀錄。

### 直接手改頁面，不一定會被擋下

我也試過只改 Markdown，不動 Claim。OpenWiki [記了每頁的雜湊值](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/page-manifest.ts#L462)，這次發現對不上，更新還沒開始就被拒絕：

```console
invalid_state: Cannot advance page coverage for /openwiki/concepts/care-and-time.md; Markdown and verified Claims are not durable.
```

這輪我跑過兩次。第一次的 commit 訊息寫出了測試意圖，Claude Code 讀得到，所以作廢，換成中性的訊息重跑。兩次被拒絕的訊息相同。

OpenWiki 認的是檔案有沒有被動過。我把同一句改寫成意思一樣、仍然正確的說法，也被同一個訊息擋下。

反過來，手改和一行程式碼註解放在同一個 commit 時，更新順利完成，錯的頁面被記成新版本，下一次就是 no-op。依[原始碼](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1113-L1156)，OpenWiki 只在 `openwiki/` 以外沒有變更時，才會在更新開始前做這項比對。這次多了那行註解，所以沒有比對。

改寫成正確說法的那次，和手改加註解的那次，都是用腳本跑的，沒有經過模型。手改加註解那次，腳本開始更新後，直接回報沒有頁面要改寫。換成真正的 agent，途中可能會讀到那一頁並發現數字不對，這部分我沒有測。

回到只改 Markdown 的那輪。重跑被拒絕後，Claude Code 先看 Git 紀錄，找到把 8 改成 12 的那個 commit。它再查原始碼、測試和規格，發現都寫 8 小時，然後停下來問我該用哪個數字。

Git 紀錄讓它找到被改的那一行，但判斷哪個數字才對，靠的是回頭讀程式碼。所以我認為審查者要做的也是這件事：打開引用的那幾行，和敘述比一次。

![CI 面板顯示來源檢查全綠，開發者詢問文件是否正確，審查者拿出紅筆](claims-green-review-red-pen.webp){: width="800" height="430" }
_文件寫重試三次，程式碼只重試兩次。只要那段程式碼沒改，來源檢查就會一直是綠的。_

## 日常工作用在哪裡：隔很久再接手、跨團隊改介面

### 個人專案隔幾個月後再維護

幾個月沒碰專案，回來修登入錯誤時，你可能還記得功能在哪個目錄，卻忘了這些細節：

- session 在哪裡續期
- 逾時由哪些測試覆蓋
- 部署時讀取哪個環境變數

如果 wiki 有一頁說明登入流程，並用 Claims 連到這幾個位置，coding agent 就能從那裡開始讀，不必在整個 repo 搜尋關鍵字。不過個人專案沒有人會退回錯誤的文件 PR，所以我會建議把抽查 Claims 排進每次更新。

### 企業值班與跨團隊修改

假設值班工程師收到訂單重複建立的告警，原作者正在休假。如果 wiki 的訂單流程頁已經連到接收訂單的 API、重試的地方，以及檢查冪等鍵（用來認出同一筆請求、避免重複處理的識別碼）的程式，他就能從引用位置開始查。wiki 不會判斷事故的根因，但能先確認請求經過哪些服務。

跨團隊改介面時，文件落後的代價更明顯。假設付款團隊替事件格式加了必填的版本欄位，OpenWiki 可以從 Git 變更和既有 Claims 找出要重看的頁面。舊版事件還能不能用、測試有沒有涵蓋新舊格式，仍要審查者確認。

從 `0.6.0` 起，agent 也能用 `openwiki_search` [搜尋 wiki](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#search-your-wiki)，或把[多個 repo 的 wiki](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#create-wiki-workspaces) 連成一組來查。搜尋的效果我這次沒有測。

## 值不值得導入：先算額度、權限和審查時間

導入前，我至少會確認這三項由誰承擔：

- **額度或 API 費用。** 接在 Claude Code 裡用的是訂閱額度。這次初始化合計約 345 萬 tokens，其中 321 萬是快取讀取，輸出約 3.5 萬。五小時額度從 21% 變成 24%，但當時 `/usage` 標著 2x 加倍額度，帳號也有別的工作在跑，這個百分比只能粗略參考。
- **CI 權限。** 產生的 workflow 需要 `contents: write`、`pull-requests: write`，以及一把 `OPENAI_API_KEY`，費用另計。不打算用排程，就在合併前刪掉這個檔案。
- **人工審查。** 團隊要先指定誰審文件 PR、多久內處理。沒有這些安排，自動產生的 PR 只會一直排隊。

### 限制與不適合的情況

- **小型 repo。** 只有幾個進入點時，我建議直接讀原始碼和測試，規則寫進 `AGENTS.md` 就夠了，不必多維護一份內容相近的 wiki。
- **不能出錯的數字。** 我建議寫成測試。我只改冷卻時間、不改測試時，174 個測試立刻有 2 個失敗；照流程交出去的那個 12 小時，卻沒有觸發任何失敗。
- **沒有人力審查。** 我不會開排程更新，因為每次執行只會再多一個等待處理的 PR。

這次測試也有侷限。專案很小，每種情況只採計一次，只用 Claude Code 和 Opus 5.6，所以耗時和用量不能直接套到你的 repo。

### 不該交給模型的檔案

`.openwikiignore` 可以[列出不要讀的路徑](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#ignoring-paths)。原生 CLI 由 OpenWiki 自己的檔案工具執行這項限制，shell 也[只放行 `pwd` 和 `git rev-parse HEAD`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/docs-only-backend.ts#L87-L90)。

接在 Claude Code 裡就不同了，讀檔的是 Claude Code 自己的工具。依[原始碼](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts#L195-L199)，我推論 OpenWiki 這時只能拒絕引用這些路徑的 Claim，擋不住 agent 讀檔。

我另外用一個假專案試了一次，Claude Code 有照規則略過被忽略的資料夾，裡面的假資料也沒出現在 wiki。只跑一次不能保證每次都這樣，所以我建議敏感路徑再用 agent 自己的權限設定擋一層。

OpenWiki 的[遙測預設開啟](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#telemetry)，README 說只收匿名的使用統計。不想送的話，把環境變數 `OPENWIKI_TELEMETRY_DISABLED` 設成 `1`。

## 在自己的 repo 試跑一次

安裝整合時要加 `--project`。不加的話，它會[裝在使用者層級](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/integrations/install/registry.ts#L51-L52)，寫進 `~/.claude/skills/openwiki` 和 `~/.claude.json`，之後每個專案都會載入。

下面的指令在家目錄建一個新資料夾，把 OpenWiki 和一份 repo 都放進去，再拿掉 remote，避免不小心推送。把第一行換成你自己的 repo：

```bash
REPO=https://github.com/justmaocom/herdr-buddy.git
LAB="$(mktemp -d ~/openwiki-lab.XXXXXX)"
npm install --global --prefix "$LAB/tool" openwiki@0.11.0 --no-audit --no-fund
git clone "$REPO" "$LAB/repo"
cd "$LAB/repo"
git switch -c openwiki-lab
git remote remove origin

export PATH="$LAB/tool/bin:$PATH"
export OPENWIKI_CONFIG_DIR="$LAB/state" OPENWIKI_TELEMETRY_DISABLED=1
openwiki integrations install claude --project "$LAB/repo"
git add -A
git commit -m "chore: add OpenWiki integration"
claude
```
{: .nolineno }

Claude Code 會先問你信不信任這個資料夾，再問要不要用 `.mcp.json` 裡的 openwiki。`.mcp.json` 是設定檔，記錄這個專案要讓 Claude Code 連哪些外部工具。

第二題預設是不用，要改選 `Use this MCP server`。這個檔案是你剛才自己裝的，可以放心用；別人的 repo 附的就要先看過，原因見[用 Claude Code 和 Codex 開陌生 repo 的測試](/posts/claude-code-codex-untrusted-repo/)。

接著貼上 README 給的這句話，請它初始化：

```text
Initialize this repository's OpenWiki from the current source and tests.
```

完成後先提交，改一個有測試的行為再提交一次，然後請它更新：

```text
Update this repository's OpenWiki for changes since its last successful run.
```

兩次跑完，照這個順序看：

1. 看整份 diff，包括 `AGENTS.md` 和 workflow，確認它改了哪些檔案、要了哪些權限。
2. 挑一頁你熟悉的功能，看它有沒有漏掉主要入口、例外處理或代表性測試。
3. 抽幾條 Claims，打開引用的程式碼和測試逐條比對。記下寫錯幾條、花了多少時間。

確定要用以後，README 的裝法是 `npm install -g openwiki`，不必再放進臨時資料夾。

## 自動化到哪一步：排程放最後

這次抽查的結果不差。我從 59 條 Claims 隨機抽出 10 條，抽法固定，可以重抽出同一批。

逐條比對的是另一個 AI agent，同樣是 Opus 5.6，所以這不是人工檢查。它對過敘述、引用範圍和測試，沒有找到寫錯的。其中一條只引用文件，沒有程式碼可以佐證，另一條少寫了一個條件。

LangChain 在 `0.4.0` 版[自己做的評測](https://www.langchain.com/blog/self-correcting-memory-openwiki)裡，2,000 條敘述有 97.8% 得到程式碼支持，1.7% 無法確認。這兩組數字都不能替你的 repo 擔保，所以我會分階段導入，排程放到最後才開：

```mermaid
flowchart TD
  A[可丟棄的 repo 試跑一輪] --> B[抽查相關頁面的 Claims]
  B --> C{文件正確、成本可接受？}
  C -->|否| X[不開排程]
  C -->|是| D[真實 repo 手動執行]
  D --> E[團隊審查 wiki 與 Claims]
  E --> F{品質與審查時間可接受？}
  F -->|否| X
  F -->|是| G[GitHub Actions 定期建立 PR]
  class G pass
  class X fail
```

我覺得最該記的數字是抽查花掉的時間。如果它比你直接改文件還久，自動化只是把時間移到 PR 審查。

## 常見問題

**OpenWiki 是什麼？**

OpenWiki 是 LangChain 的開源命令列工具，替 coding agent 產生 repo 文件，放在 repo 的 `openwiki/` 資料夾裡。程式碼改了以後，它會檢查每條敘述引用的程式碼，找出該重看的頁面。

**OpenWiki 的檢查全部通過，代表文件正確嗎？**

不代表，只表示引用的程式碼沒有變。我在 `0.11.0` 故意把 8 小時寫成 12 小時交出去，它照樣收下，下一次更新也判定沒事可做。敘述對不對，要打開引用的那幾行程式碼比對。

**OpenWiki 怎麼安裝？**

先準備 Node.js `22.22.0` 以上，用 `npm install -g openwiki` 安裝。接著執行 `openwiki integrations install claude`，就能接上 Claude Code。只想在一個 repo 試用，就在第二個指令後面加上 `--project` 和 repo 路徑，才不會改到使用者層級的設定。

**OpenWiki 可以搭配 Claude Code 嗎？要另外付 API 費用嗎？**

可以，它沿用 Claude Code 的登入，用的是訂閱額度，不必另外設定 API 金鑰。我的專案初始化一次約用 345 萬 tokens，其中 321 萬是快取讀取。直接執行 `openwiki --init` 或開排程 workflow，才要另外設定模型服務商。

**OpenWiki 會改到我的哪些檔案？**

初始化會新增 `openwiki/` 資料夾，在 `AGENTS.md` 寫入一個區塊，並建立一個 GitHub Actions 排程。已經有 `CLAUDE.md` 的話，裡面也會多一個只寫著 `@AGENTS.md` 的區塊。初始化完要看整份 diff，不能只看 wiki。

## 延伸閱讀

- [Introducing OpenWiki](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation)：首發時為何用短 agent 指引連到大型 repo wiki。
- [OpenWiki README](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md)：安裝、Grounded Claims、忽略規則與排程更新的用法。
- [Claims preflight 實作](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/brains/code/preflight.ts)：`stale` 與 `unresolved` 的實際判定。
- [Repository evidence resolver](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts)：行號移動後，如何用內容雜湊與上下文重新定位。
- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：OpenWiki 寫入指引區塊的那份檔案，本身該放什麼、不該放什麼。
- [用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)：自動產生的文件 PR 一樣要有人審，這篇整理了自動檢查、AI 審查與人工核准各看什麼。
