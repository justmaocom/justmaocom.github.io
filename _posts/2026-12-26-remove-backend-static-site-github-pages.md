---
title: "網站要不要留後端？我把 FastAPI 題庫站改成純靜態"
description: "小網站還需要後端嗎？我把自己的採購法題庫網站拆成 12 項工作，逐項看能不能交給瀏覽器，或在發布前先做好，最後拿掉 FastAPI 和 PostgreSQL。附新舊兩版的實測對照、拿掉後少了什麼，以及動手前的檢查清單。"
date: 2026-12-26 12:00:00 +0800
categories: [軟體開發, Web應用]
tags: [github-pages, static-site, fastapi, postgresql, software-architecture, side-project]
media_subpath: /assets/img/posts/remove-backend-static-site-github-pages/
image:
  path: cover.webp
  alt: "後端的 12 項工作，6 項交給瀏覽器、3 項在發布前做好、3 項不再需要，題庫網站照樣能練習。"
mermaid: true
faq:
  - question: "GitHub Pages 可以跑 FastAPI 或 PostgreSQL 嗎？"
    answer: "不行。GitHub Pages 是靜態網站的代管服務，只發布 HTML、CSS 和 JavaScript 這類檔案。需要伺服器程式或資料庫時，要另外找地方放。"
  - question: "沒有後端，網站還能記住使用者的紀錄嗎？"
    answer: "可以，存在瀏覽器的 localStorage 裡，關掉瀏覽器也還在。但紀錄只留在那一個瀏覽器，換裝置看不到，清除網站資料就沒了。"
  - question: "改成純靜態後，使用者看得到題庫的答案嗎？"
    answer: "看得到。3,592 題的正解都在 questions.json 裡，打開檔案就能查。這份題庫的答案官方本來就公開，所以我可以接受，正式考試就不適合這樣做。"
  - question: "舊的練習紀錄有搬到新版嗎？"
    answer: "repo 裡沒有看到搬移舊紀錄的程式，新版也不會讀舊版用的識別碼。如果你的使用者在意舊紀錄，要在舊站關掉之前先匯出。"
  - question: "沒有資料庫，題庫要怎麼更新？"
    answer: "在自己的電腦重新匯出 questions.json，commit 之後推上 GitHub，網站就會更新。另外有一個每週執行的檢查，發現官方題庫有新版就開 issue 提醒。"
---

在我的採購法題庫網站做完一輪 20 題，瀏覽器原本要呼叫後端的 API 23 次，現在是 0 次。後端是在伺服器上執行的程式和資料庫，API 是瀏覽器向它要資料、交資料的窗口。

網站要不要留後端，先看它做的事能不能交給瀏覽器，或是在發布前就做好。都可以，就能拿掉，只留下事先做好的檔案，也就是純靜態網站。

我拿掉的是 FastAPI（用 Python 寫後端的工具）和 PostgreSQL（資料庫），一共刪了 3,881 行，抽題、對答案和弱項統計都還在。代價是答案會公開，成績網址也不能換瀏覽器開。

> 這是我自己的專案 [gpa-question-webapp](https://github.com/justmaocom/gpa-question-webapp)。舊版依 commit（程式的一次存檔紀錄）`b29fe3f`，新版依 `074c1ce`，2026-12-26（台北時間）查證。
>
> 兩版都在 macOS 本機執行，舊版用 Docker 29.8.2（把程式和執行環境包在一起的工具）啟動。我再用 Playwright 1.66.0（用程式操作瀏覽器的工具）打開 Chromium，兩版各做一輪練習。
{: .prompt-info }

## 先看結論：要跨裝置、共用、保密或防竄改，才留後端

雲端的函式服務和代管資料庫也算後端，不一定要自己顧主機。

| 你的網站需要 | 後端 | 依據 |
| :- | :- | :- |
| 每個人看到的內容都一樣 | 不用 | [GitHub](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages) |
| 紀錄只在同一個瀏覽器看 | 不用 | 本文實測 |
| 換裝置也看得到紀錄 | 要 | 本文實測 |
| 多人共用會變動的資料 | 要 | 我的判斷 |
| 不能先讓人看到的答案 | 要 | 本文實測 |
| 用到不能公開的金鑰 | 要 | [Stripe](https://docs.stripe.com/keys) |
| 不能竄改的成績或權限 | 要 | [OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html) |

有三列的依據要說清楚：

- **換裝置**：我實測換的是同一台電腦上的另一個瀏覽器，沒有真的換一台裝置。
- **不能公開的金鑰**：指的是 secret key。收款服務 Stripe 的文件把金鑰分成兩種：publishable key 可以放在瀏覽器，secret key 不行。
- **成績和權限**：這列是我的判斷，從 OWASP（推廣網站安全的組織）的原則套用過來。那一頁談的是輸入驗證：瀏覽器檢查過的東西，伺服器還要再驗證一次。

我的題庫網站只碰到前兩列，所以拿得掉。但要確定只碰到前兩列，得先把後端做的每件事都列出來。

## 原本的後端做 12 件事，瀏覽器接走 6 件

我照 `b29fe3f` 的路由（網址對應到哪段程式）和資料表，列出後端的每一項工作，再對照新版由誰做。左欄連到舊程式，右欄連到新程式。

| 舊版的工作 | 現在誰做 |
| :- | :- |
| [抽題、打亂順序](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L32-L97) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/index.html#L298-L338) |
| [對答案](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L100-L170) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L178-L192) |
| [擋下重複作答](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L119-L128) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L139-L169) |
| [算這次的成績](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L228-L280) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/results.html#L79-L138) |
| [統計各類別弱項](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L173-L225) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/weakness.html#L79-L153) |
| [保存作答紀錄](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/models/database.py#L93-L133) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/app.js#L4-L10) |
| [送出四個頁面](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/main.py#L14-L40) | [發布前](https://github.com/justmaocom/gpa-question-webapp/tree/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs) |
| [列出類別和題數](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/categories.py#L11-L42) | [發布前](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/home_page.py#L11-L32) |
| [匯入、更新題庫](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/ingestion/base.py#L28-L100) | [發布前](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/cli.py#L28-L102) |
| [另一支隨機取題 API](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/questions.py#L12-L47) | 不需要，沒有頁面用它 |
| [健康檢查](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/health.py#L6-L8) | 不需要，沒有伺服器了 |
| [資料庫結構和遷移](https://github.com/justmaocom/gpa-question-webapp/tree/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/alembic/versions) | 不需要，沒有資料庫了 |

「發布前」是指我在自己的電腦跑一次匯出指令，把產生的檔案 commit 進 repo（放程式碼和版本紀錄的地方）。GitHub Pages 是 GitHub 的靜態網站代管服務，只負責把這些檔案送出去。

最後一列的「遷移」，是資料表的結構要改時，用來更新資料庫的程式。

換成你的網站，每一項工作都可以照下面的順序問。

```mermaid
flowchart TD
  A[後端的一項工作] --> B{還有人用嗎？}
  B -->|沒有| X[直接刪掉]
  B -->|有| C{要跨裝置或共用？}
  C -->|要| K[留在後端]
  C -->|不用| E{要保密或防竄改？}
  E -->|要| K
  E -->|不用| D{人人結果都一樣？}
  D -->|一樣| P[發布前做好]
  D -->|不一樣| W[交給瀏覽器]
```

回頭看表裡的「列出類別和題數」，這項最容易看錯。首頁的內容有沒有寫進 HTML（網頁檔案本身），跟有沒有後端是兩回事。

舊版首頁由 FastAPI 送出，看起來內容應該都在 HTML 裡，實際上類別那一塊只有「載入中...」。類別清單要等 JavaScript 呼叫 API 才會出現，所以不執行 JavaScript 的爬蟲（搜尋引擎這類自動讀網頁的程式）看不到。

拿掉後端也沒有解決這個問題。直到 12 月 24 日的 [`1a9c85a`](https://github.com/justmaocom/gpa-question-webapp/commit/1a9c85a07d6431100e1f0a2d51aecd4472b9f71b)，發布前的匯出指令才會把類別和題數寫進首頁。

## 為什麼拿得掉：舊版的紀錄本來就跟著瀏覽器

12 項裡，我覺得最需要想清楚的是保存紀錄，因為資料庫看起來就是為了它存在。[`5ece02a`](https://github.com/justmaocom/gpa-question-webapp/commit/5ece02ae6083db792cff7bab5aaca3eaa3275bc6) 是移除後端的那次 commit，訊息裡寫的理由是：弱項紀錄原本就是一個瀏覽器一份，後端已經沒有事要做了。

舊版沒有登入功能，靠一串隨機的識別碼（UUID）認人。第一次練習時，[瀏覽器會產生這串 UUID](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/templates/index.html#L58-L65)，存進 localStorage，也就是瀏覽器替每個網站保管資料的地方。作答紀錄則存在伺服器的 PostgreSQL，要用這串 UUID 才查得到。

所以換一個瀏覽器，UUID 不同，就查不到原本的紀錄。我實際試了一次。

舊版用的題目，是從新版題庫取出第 1 類的 56 題，換成舊格式後匯入。接著在同一台電腦上，用兩個互相獨立的瀏覽器環境打開舊版，A 先做完 20 題，再到 B 看弱項分析。

![舊版的弱項分析頁：左邊的瀏覽器 A 顯示整體正確率 60%、答對 12 題，右邊的瀏覽器 B 顯示尚無練習記錄](old-two-browsers.webp){: w="1114" h="712" }
_同一個舊版網站，左邊是做完 20 題的 A，右邊是還沒練習的 B_

我把幾種情況在兩版都試了一次。

| 情況 | 舊版 | 新版 |
| :- | :- | :- |
| 換瀏覽器看弱項 | 沒有紀錄 | 沒有紀錄 |
| 清除網站資料後看弱項 | 沒有紀錄 | 沒有紀錄 |
| 換瀏覽器開成績頁 | 看得到 | 看不到 |
| 做 3 題後重新整理 | 進度歸零 | 進度還在 |

就弱項紀錄來說，兩版對使用者沒有差別。清除網站資料之後，舊版的紀錄其實還在 PostgreSQL 裡，我把原本的 UUID 填回瀏覽器，數字又出現了。可是網站沒有地方讓你填，一般人也不會記下那串識別碼。

既然這份紀錄只有同一個瀏覽器用得到，新版就直接把統計存進 localStorage。

```javascript
function loadStats() {
    return JSON.parse(localStorage.getItem('gpa_stats')) || {sessions: 0, categories: {}};
}

function saveStats(stats) {
    localStorage.setItem('gpa_stats', JSON.stringify(stats));
}
```
{: file="docs/app.js" }

我在新版做完 20 題後，瀏覽器裡存的就是下面這些：練習過幾次，以及每個類別作答幾題、答對幾題。

```json
{
  "sessions": 1,
  "categories": {
    "1": {"name": "政府採購全生命週期概論", "total": 20, "correct": 14}
  }
}
```

## 我怎麼改：先加入靜態版，再移除後端

我做這個網站，是因為[家人報名了採購法證照考試](/posts/gpa-question-webapp-study-loop/)。家人考過之後，我就想把網站關掉，舊站也在 2026 年 10 月關了。後來想到其他還在努力的考生也需要它，所以又重新開放。

現在線上的是靜態版，主要改動在 12 月 4 日的兩個 commit 裡。[`311c0ee`](https://github.com/justmaocom/gpa-question-webapp/commit/311c0ee6173dc2f9973c4d0c6769677cb5099362) 先在 `docs/` 加入靜態網站和匯出指令，`5ece02a` 再移除 API、樣板、資料模型、資料庫遷移和 Docker 設定。

![舊版的題目和作答都要經過 FastAPI 和 PostgreSQL，新版在發布前把 PDF 匯出成 questions.json，再由瀏覽器抽題、對答案和存統計](before-after.webp){: w="800" h="450" }

移除後端的 commit 動了 41 個檔案，加 107 行、刪 3,881 行。刪掉的行數裡，有 882 行來自鎖定檔 `uv.lock`，它記下每個套件要裝哪個版本。專案直接用到的 Python 套件從 11 個剩下 2 個，都是解析題庫檔案用的。

分成兩個 commit 的好處，是反悔時可以只還原刪除那一步。不過這個退路會過期。我在 12 月 26 日用當時最新的 `074c1ce` 試著還原 `5ece02a`，已經有 5 個檔案衝突，要自己決定每一處留哪個版本。

這兩個 commit 只隔 78 秒，題庫檔又過了 41 分鐘才加入，所以別把它當成「先上線試用再刪」的範例。我建議中間留一段時間，讓靜態版先上線，照同一套流程走過一遍，再刪後端。我就是把兩版並排跑，才看到成績頁的差別。

測試也要一起搬。`5ece02a` 刪掉了 21 個 API 測試，包括對答案和弱項排序。現在 repo 裡的 26 個測試全部通過，但檢查的是解析、匯出和頁面，沒有測到瀏覽器裡的計分，我覺得這是目前還缺的一塊。

## 拿掉後要接受什麼

### 答案變成公開的

舊版送出題目時不附正解，作答之後伺服器才告訴你。新版把整份題庫交給瀏覽器，題庫檔 [`questions.json`](https://justmao.com/gpa-question-webapp/questions.json) 裡的 3,592 題都帶著正解，打開檔案就看得到。

這份題庫的題目和答案，[工程會](https://web.pcc.gov.tw/psms/plrtqdm/questionPublic/indexReadQuestion)本來就公開，所以我可以接受。換成正式考試就不行。

### 成績頁只能在原本的分頁看

`5ece02a` 的 commit 訊息說，靜態版做得到伺服器原本做的每一件事。我實測找到一個例外。

舊版的成績頁網址帶著練習編號，我把 A 的網址拿到 B 打開，看得到 12 / 20 的成績。

新版把這次的作答放在 sessionStorage，也就是瀏覽器裡的暫存區。[依 MDN 的說明](https://developer.mozilla.org/en-US/docs/Web/API/Window/sessionStorage)，它只屬於一個分頁，關掉分頁就清除。所以在同一個瀏覽器開新分頁，也只會看到「無法載入結果」。

### 紀錄更簡略，也沒有備份

舊版的資料庫留著每一題的作答，新版只留每個類別的總數。以後想加「只練錯過的題目」，就得先改儲存的格式。

存在 localStorage 的紀錄也可能被瀏覽器清掉。[依 MDN 的說明](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria)，Safari 開啟防止跨網站追蹤時，如果使用瀏覽器的七天裡都沒有點過這個網站，就會刪除它的網頁程式存下的資料，localStorage 也在其中。舊版的 UUID 也放在 localStorage，會遇到同樣的問題。

舊的紀錄也沒有跟過來。repo 裡沒有看到搬移程式，新版也不會讀舊版的 UUID。

### 更新題庫要重新發布

以前把新題目匯入資料庫，網站馬上就有。現在要在自己的電腦重新匯出 `questions.json`，commit 之後推上 GitHub。

為了知道官方題庫什麼時候改版，12 月 6 日的 [`de3d2f9`](https://github.com/justmaocom/gpa-question-webapp/commit/de3d2f97521dc6c90774e63896646a71d4fa4222) 加了一個排程，每週檢查一次。它用的是 GitHub Actions，也就是 GitHub 的自動執行服務，發現新版就開一個 issue（GitHub 上的待辦事項）。

排程也不能完全放著不管。它設定在週一早上 9 點，到 12 月 26 日為止自動跑了三次，實際時間是 17:31、23:20 和 14:57。[GitHub 的文件](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)也寫明，尖峰時段可能會延後，公開的 repo 如果 60 天沒有任何活動，排程會自動停用。

### 第一次要下載整份題庫

舊版只送出這一輪要做的題目。新版一打開首頁，就下載整份 `questions.json`。檔案原本約 1.1 MB（1,143,338 bytes），用 gzip（網頁傳輸常用的壓縮格式）壓縮後約 216 KB（216,088 bytes）。

我覺得兩百多 KB 對這個網站還可以，但題庫如果大上十倍，我會先依類別拆成幾個檔案。

## 什麼時候要留後端

如果題庫網站以後要做下面這幾件事，我會把後端加回來。

- **登入後在手機和電腦接著練**：紀錄要放在兩邊都連得到的地方，localStorage 做不到。
- **讓老師看全班的成績**：很多人的資料要集中在一起，還要管誰能看誰的。
- **用來正式考試**：答案不能先送到瀏覽器，成績也不能在瀏覽器裡算，因為使用者可以自己改 localStorage。前面提到的 OWASP 原則在這裡也適用：就算瀏覽器檢查過，伺服器還是要再驗證一次。
- **用 AI 解釋答案**：呼叫 AI 服務要用不能公開的金鑰，放進網頁就等於公開。Stripe 的文件也寫明，secret key 不能放在瀏覽器執行的程式裡。
- **收費**：這項除了要加後端，放網站的地方也要換。GitHub Pages 的[使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)寫明，不能把它當免費主機來經營網路生意，也不該用來傳送密碼或信用卡號。

GitHub Pages 只發布 HTML、CSS 和 JavaScript 這類檔案。所以真的要後端時，FastAPI 和 PostgreSQL 都得另外找地方放。

不過，需要其中一項，不代表整個後端都要留著。我會只替那一項寫一個小服務，其他頁面照樣做成靜態檔案。

## 動手前先檢查這幾件事

下面的清單可以直接複製，照順序做。

- [ ] 列出每條路由、每張資料表和每個排程
- [ ] 逐項標上：瀏覽器、發布前、不需要、留在後端
- [ ] 用另一個瀏覽器打開現在的網站，記下哪些東西還看得到
- [ ] 打開準備公開的檔案，找有沒有答案、不能公開的金鑰和個人資料
- [ ] 量資料檔壓縮後的大小
- [ ] 決定舊紀錄要不要搬，要搬就在舊站關掉之前匯出
- [ ] 把對答案、計分這類測試搬到新版
- [ ] 讓靜態版先上線，照同一套流程走一遍
- [ ] 把舊網址轉到新網址
- [ ] 最後才刪後端，單獨放一個 commit

量壓縮後的大小用這行指令，把網址換成你的檔案。

```bash
curl -sS -H 'Accept-Encoding: gzip' -o /dev/null -w '%{size_download}\n' https://justmao.com/gpa-question-webapp/questions.json
```

它會印出實際下載了幾個 bytes，我在 12 月 26 日量到的是 `216088`，約 216 KB。

如果只有時間做一項，我建議做第三項。換了瀏覽器還看得到的個人紀錄，才是使用者真的有用到伺服器資料的地方。我測的舊版換了瀏覽器，弱項紀錄就沒了，但拿原本的網址，還是打得開成績頁。

## 常見問題

**GitHub Pages 可以跑 FastAPI 或 PostgreSQL 嗎？**

不行。GitHub Pages 是靜態網站的代管服務，只發布 HTML、CSS 和 JavaScript 這類檔案。需要伺服器程式或資料庫時，要另外找地方放。

**沒有後端，網站還能記住使用者的紀錄嗎？**

可以，存在瀏覽器的 localStorage 裡，關掉瀏覽器也還在。但紀錄只留在那一個瀏覽器，換裝置看不到，清除網站資料就沒了。

**改成純靜態後，使用者看得到題庫的答案嗎？**

看得到。3,592 題的正解都在 questions.json 裡，打開檔案就能查。這份題庫的答案官方本來就公開，所以我可以接受，正式考試就不適合這樣做。

**舊的練習紀錄有搬到新版嗎？**

repo 裡沒有看到搬移舊紀錄的程式，新版也不會讀舊版用的識別碼。如果你的使用者在意舊紀錄，要在舊站關掉之前先匯出。

**沒有資料庫，題庫要怎麼更新？**

在自己的電腦重新匯出 questions.json，commit 之後推上 GitHub，網站就會更新。另外有一個每週執行的檢查，發現官方題庫有新版就開 issue 提醒。

## 延伸閱讀

- [採購法 PDF 題庫變成不靠題序記憶的練習網站](/posts/gpa-question-webapp-study-loop/)：舊版怎麼解析 PDF、出題和計算弱項。
- [Jekyll 多語系部落格：用 polyglot 維護繁簡英三版](/posts/jekyll-blog-three-languages/)：另一個放在 GitHub Pages 的靜態網站，三種語言都在發布前產生。
- [Cloudflare AI Search 設定教學：幫自己的網站加上語意搜尋](/posts/cloudflare-ai-search-site-search/)：靜態網站只把搜尋這一項交給外部服務。
- [agent-browser 入門：讓 AI 自己打開瀏覽器檢查成果](/posts/agent-browser-ai-test-web-pages/)：刪後端之前，可以請 AI 把兩版的流程各走一遍。
- [MDN：Window.localStorage](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage)：資料什麼時候會留著、什麼時候會清掉。
- [GitHub Pages 的使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)：網站大小、流量和禁止的用途。
