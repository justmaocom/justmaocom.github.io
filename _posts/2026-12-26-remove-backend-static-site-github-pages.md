---
title: "網站要不要留後端？我把 FastAPI 題庫站改成純靜態"
description: "你的小網站還需要後端嗎？我拿掉了採購法題庫網站的 FastAPI 和 PostgreSQL，抽題、對答案和弱項統計都還能用。這篇幫你判斷自己的網站該不該留後端、拿掉之後會少什麼，最後附上動手前的檢查清單。"
date: 2026-12-26 12:00:00 +0800
categories: [軟體開發, Web應用]
tags: [github-pages, static-site, fastapi, postgresql, software-architecture, side-project]
media_subpath: /assets/img/posts/remove-backend-static-site-github-pages/
image:
  path: cover.webp
  alt: "後端原本做 12 件事，6 件交給瀏覽器、3 件發布前先做好、3 件不用再做，題庫網站照樣能練習。"
mermaid: true
faq:
  - question: "GitHub Pages 可以跑 FastAPI 或 PostgreSQL 嗎？"
    answer: "不行。GitHub Pages 只能放做好的檔案，例如 HTML、CSS 和 JavaScript。需要伺服器程式或資料庫時，要另外找地方放。"
  - question: "沒有後端，網站還能記住使用者的紀錄嗎？"
    answer: "可以，存在瀏覽器的 localStorage 裡，關掉瀏覽器也還在。但紀錄只留在那一個瀏覽器，換手機或電腦就看不到，清除網站資料也會跟著不見。"
  - question: "改成純靜態後，使用者看得到題庫的答案嗎？"
    answer: "看得到。3,592 題的正解都在 questions.json 裡，打開檔案就能查。這份題庫的答案官方本來就公開，所以我可以接受，但正式考試就不適合這樣做。"
  - question: "舊的練習紀錄有搬到新版嗎？"
    answer: "就我查到的，沒有。專案裡沒有看到搬移舊紀錄的程式，新版也不會讀舊版的識別碼。如果你的使用者在意舊紀錄，要在舊站關掉之前先匯出。"
  - question: "沒有資料庫，題庫要怎麼更新？"
    answer: "在自己的電腦重新匯出 questions.json，再上傳到 GitHub，網站就會更新。另外有一個每週執行的檢查，發現官方題庫有新版，就會在 GitHub 上開一則待辦事項提醒。"
---

我把採購法題庫網站的後端拿掉了，抽題、對答案、看弱項都還能用。以前做完一輪 20 題，瀏覽器得向後端要資料、送答案，一共 23 次（打開網頁不算），現在是 0 次。伺服器和資料庫也都不用顧了。

後端就是放在伺服器上的程式和資料庫。如果它做的事，瀏覽器自己就能做，或是網站發布前就能先準備好，那就用不到後端。拿掉之後，網站只剩下事先做好的檔案，這就是標題說的「純靜態」。

不過，拿掉也有代價。現在誰都查得到題庫的答案，成績頁換個瀏覽器就打不開。你的網站要不要留後端，就看這類代價你能不能接受。

> 這是我自己做的專案 [gpa-question-webapp](https://github.com/justmaocom/gpa-question-webapp)。每次把改好的程式存成一個版本，就叫一個 commit，`b29fe3f` 這種代號是它的編號。文中的舊版是 `b29fe3f`，新版是 `074c1ce`，2026-12-26（台北時間）查證。
>
> 我在 macOS 上把兩個版本都跑起來，各做一輪練習。舊版用 Docker 29.8.2 啟動，這個工具會把程式和需要的環境包在一起。瀏覽器是 Chromium，由 Playwright 1.66.0 自動操作。舊版裡的題目，是從新版題庫取出第 1 類的 56 題，轉成舊格式匯入的。
{: .prompt-info }

## 先看結論：瀏覽器做不到，或不能交給瀏覽器的事，才要留後端

先找出你的網站符合哪幾列，其他的不用管。符合的那幾列裡，寫「要」的就得靠後端。

| 你的情況 | 後端 | 依據 |
| :- | :- | :- |
| 每個人看到的內容都一樣 | 不用 | [GitHub](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages) |
| 只在同一個瀏覽器看紀錄 | 不用 | 本文實測 |
| 換手機或電腦也要看紀錄 | 要 | 本文實測 |
| 大家共用一份會變的資料 | 要 | 我的判斷 |
| 答案不能先被看到 | 要 | 本文實測 |
| 會用到不能公開的金鑰 | 要 | [Stripe](https://docs.stripe.com/keys) |
| 成績或權限不能被偷改 | 要 | 我的判斷<br>[OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html) |

後端不一定是自己顧的一台主機。租用雲端的資料庫，或是把一小段程式放到雲端執行，也都算。

表裡有三列要多說一點：

- **換手機或電腦**：我測的是同一台電腦上的另一個瀏覽器，沒有真的換一台裝置。
- **不能公開的金鑰**：金鑰是網站使用別家服務時，用來證明身分的密碼。以收款服務 Stripe 來說，publishable key（可以公開的金鑰）能放在網頁裡，secret key（要保密的金鑰）不行。
- **成績和權限**：這列是我的判斷。推廣網站安全的組織 OWASP 說，使用者填的資料，瀏覽器檢查過，伺服器還要再檢查一次。我認為成績和權限也一樣，不能只相信瀏覽器送來的結果。

我的題庫網站只符合前兩列，所以後端拿得掉。但要確定這一點，得先把後端做的事一件一件列出來。

## 後端原本做 12 件事，有 6 件瀏覽器自己就能做

舊版的後端分成兩部分，一個是用 FastAPI（Python 的後端工具）寫的程式，一個是存資料的 PostgreSQL 資料庫。我把它們做的事全部列出來，一共 12 件，再看新版各由誰來做。

這份清單是照 `b29fe3f` 的程式整理的，後端處理的每個網址、每張資料表都算進去。左欄連到舊版的程式，右欄連到新版的，不看程式也沒關係，看文字就好。

| 後端原本做的事 | 現在誰做 |
| :- | :- |
| [抽題、打亂順序](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L32-L97) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/index.html#L298-L338) |
| [對答案](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L100-L170) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L178-L192) |
| [擋下重複作答](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L119-L128) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L139-L169) |
| [算這次的成績](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L228-L280) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/results.html#L79-L138) |
| [統計各類別的弱項](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L173-L225) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/weakness.html#L79-L153) |
| [保存作答紀錄](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/models/database.py#L93-L133) | [瀏覽器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/app.js#L4-L10) |
| [產生四個網頁](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/main.py#L14-L40) | [發布前先做好](https://github.com/justmaocom/gpa-question-webapp/tree/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs) |
| [列出類別和題數](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/categories.py#L11-L42) | [發布前先做好](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/home_page.py#L11-L32) |
| [匯入、更新題庫](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/ingestion/base.py#L28-L100) | [發布前先做好](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/cli.py#L28-L102) |
| [另一個隨機出題功能](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/questions.py#L12-L47) | 不用了，沒有網頁用它 |
| [回報伺服器是否正常](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/health.py#L6-L8) | 不用了，沒有伺服器 |
| [建立、調整資料表](https://github.com/justmaocom/gpa-question-webapp/tree/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/alembic/versions) | 不用了，沒有資料庫 |

「發布前先做好」的意思是，網站要用的檔案都先在我的電腦上準備好，再上傳到 GitHub。四個網頁是事先寫好的，直接放在專案裡。題庫則靠一個匯出指令處理，它會寫出題庫檔 `questions.json`，再把類別和題數寫進首頁。之後 GitHub Pages（GitHub 放靜態網站的服務）只負責把這些檔案傳給訪客。

你也可以列出自己網站的後端做了哪些事，網站如果是請別人做的，就請對方幫你列。接著每一件都照這張圖問一遍，圖裡的「紀錄」是指使用者留下的資料，題庫這類內容不算。

```mermaid
flowchart TD
  A[後端做的一件事] --> B{還有人用嗎？}
  B -->|沒有| X[直接刪掉]
  B -->|有| C{紀錄要換裝置看或共用？}
  C -->|要| K[留在後端]
  C -->|不用| E{怕被看到或偷改？}
  E -->|怕| K
  E -->|不怕| D{每個人看到的都一樣？}
  D -->|一樣| P[發布前先做好]
  D -->|不一樣| W[交給瀏覽器]
```

有一件事容易誤會：網頁由後端產生，不代表內容就已經寫在網頁裡。表裡的「列出類別和題數」就是例子。舊版首頁由後端產生，但放類別清單的那一塊，一開始只有「載入中...」。

清單要等網頁裡的 JavaScript 程式再去問一次後端，才會出現。搜尋引擎也是靠程式自動讀網頁，如果那個程式不執行 JavaScript，就讀不到這份清單。

拿掉後端也沒有解決這個問題。直到 12 月 24 日的 [`1a9c85a`](https://github.com/justmaocom/gpa-question-webapp/commit/1a9c85a07d6431100e1f0a2d51aecd4472b9f71b)，匯出指令才會把類別和題數直接寫進首頁。

## 為什麼拿得掉：舊版換了瀏覽器，也看不到弱項紀錄

12 件事裡，我覺得最需要想清楚的是保存作答紀錄，因為資料庫看起來就是為了它才存在。移除後端的 commit 是 [`5ece02a`](https://github.com/justmaocom/gpa-question-webapp/commit/5ece02ae6083db792cff7bab5aaca3eaa3275bc6)，訊息裡寫的理由是：弱項紀錄原本就是一個瀏覽器一份，後端已經沒有事要做了。

舊版不用登入，它認的是瀏覽器。第一次練習時，[瀏覽器會產生一串隨機的識別碼](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/templates/index.html#L58-L65)，存進 localStorage，也就是瀏覽器替每個網站保管資料的地方。作答紀錄放在伺服器的資料庫裡，弱項分析要靠這串識別碼，才找得到你的紀錄。

所以換一個瀏覽器，識別碼不同，弱項分析就找不到原本的紀錄。我在同一台電腦上開了兩個互不相通的瀏覽器來試，先用 A 做完 20 題，再到 B 看弱項分析，結果 B 沒有紀錄。舊版雖然有後端，但沒有登入，所以認不出 A 和 B 是同一個人在用。

![舊版的弱項分析頁：左邊的瀏覽器 A 顯示整體正確率 60%、答對 12 題，右邊的瀏覽器 B 顯示尚無練習記錄](old-two-browsers.webp){: w="1114" h="712" }
_同一個舊版網站，左邊是做完 20 題的 A，右邊是還沒練習的 B_

我把下面四種情況，在新舊兩版都試了一次。

| 情況 | 舊版 | 新版 |
| :- | :- | :- |
| 換瀏覽器看弱項 | 沒有紀錄 | 沒有紀錄 |
| 清除網站資料後看弱項 | 沒有紀錄 | 沒有紀錄 |
| 換瀏覽器開成績頁 | 看得到 | 看不到 |
| 做 3 題後重新整理 | 進度歸零 | 進度還在 |

只看弱項紀錄的話，兩版用起來沒有差別。清除網站資料之後，舊版的紀錄其實還在資料庫裡，我把原本的識別碼填回瀏覽器，數字又出現了。可是網站沒有地方讓你填，一般人也不會記下那串識別碼。

既然弱項紀錄只有同一個瀏覽器看得到，新版就直接把統計存在瀏覽器的 localStorage 裡。負責讀取和儲存的是下面這兩段程式，看不懂可以跳過。

```javascript
function loadStats() {
    return JSON.parse(localStorage.getItem('gpa_stats')) || {sessions: 0, categories: {}};
}

function saveStats(stats) {
    localStorage.setItem('gpa_stats', JSON.stringify(stats));
}
```
{: file="docs/app.js" }

存進去的東西很簡單：練習過幾次，以及每個類別做了幾題、答對幾題。我在新版做完 20 題，答對 14 題，瀏覽器裡存的就是這樣。

```json
{
  "sessions": 1,
  "categories": {
    "1": {"name": "政府採購全生命週期概論", "total": 20, "correct": 14}
  }
}
```

## 我怎麼改：先加入靜態版，再刪掉後端

我做這個網站，是因為[家人報名了採購法證照考試](/posts/gpa-question-webapp-study-loop/)。家人考過之後，我就想把網站關掉，舊站也在 2026 年 10 月關了。後來想到其他還在努力的考生也需要它，所以又重新開放。

現在線上的是靜態版，主要的改動是 12 月 4 日的兩個 commit。第一個是 [`311c0ee`](https://github.com/justmaocom/gpa-question-webapp/commit/311c0ee6173dc2f9973c4d0c6769677cb5099362)，在 `docs/` 資料夾加入靜態網站和匯出指令。第二個就是 `5ece02a`，刪掉後端和資料庫的程式、用來產生網頁的樣板，還有 Docker 設定。

下面是改版前後的差別。圖裡的「呼叫 API」，就是瀏覽器去找後端要資料或送答案。

![舊版的題目和作答都要經過 FastAPI 和 PostgreSQL，新版在發布前把 PDF 匯出成 questions.json，再由瀏覽器抽題、對答案和存統計](before-after.webp){: w="800" h="450" }

如果你也要這樣改，我建議兩步中間留一段時間：先讓靜態版上線，照平常的流程用過一遍，再刪後端。別拿我這次當範例，因為兩個 commit 只隔 78 秒，題庫檔又過了 41 分鐘才加入。新版的成績頁換個瀏覽器就打不開，也是我把兩版放在一起測才發現的。

分成兩個 commit 的好處，是反悔時可以只把刪掉的部分救回來。不過，放久了就沒那麼好救。我在 12 月 26 日用當時最新的 `074c1ce` 試著還原第二個 commit，已經有 5 個檔案和後來的修改衝突，要自己決定每一處留哪個版本。

第二個 commit 動了 41 個檔案，加 107 行、刪 3,881 行。刪掉的行數裡，有 882 行來自 `uv.lock`，這個檔案只是記下每個套件（別人寫好、可以直接拿來用的程式）要裝哪個版本。專案直接用到的 Python 套件也從 11 個減到 2 個，剩下的都是用來讀題庫檔案的。

原本用來檢查程式有沒有壞掉的自動測試，也要跟著搬。這次刪掉了 21 個 API 測試，包括對答案和弱項排序。現在的 26 個測試全部通過，但檢查的是讀取題庫、匯出檔案和網頁，沒有測到瀏覽器裡的計分，我覺得這是目前還缺的一塊。

## 拿掉後端，有五件事要接受

### 誰都查得到答案

舊版出題時不會附上正解，你作答之後，伺服器才告訴你對不對。新版把整份題庫交給瀏覽器，題庫檔 [`questions.json`](https://justmao.com/gpa-question-webapp/questions.json) 裡的 3,592 題都帶著正解，打開檔案就看得到。

這份題庫的題目和答案，[工程會](https://web.pcc.gov.tw/psms/plrtqdm/questionPublic/indexReadQuestion)本來就公開，所以我可以接受。換成正式考試就不行。

### 成績頁只能在原本的分頁看

移除後端的那個 commit（`5ece02a`），訊息裡說靜態版做得到伺服器原本做的每一件事。我實測後找到一個例外，就是成績頁。

舊版的成績頁網址帶著練習編號，所以我把 A 的網址拿到 B 打開，還是看得到 12 / 20 的成績。

新版把這次的作答放在 sessionStorage，這也是瀏覽器裡存資料的地方，但留得比較短。依網頁技術文件 [MDN 的說明](https://developer.mozilla.org/en-US/docs/Web/API/Window/sessionStorage)，它只屬於一個分頁，關掉分頁就清除。所以就算在同一個瀏覽器，開新分頁也只會看到「無法載入結果」。

### 紀錄變簡略，也沒有備份

舊版的資料庫留著每一題的作答，新版只留每個類別的總數。以後想加「只練答錯的題目」，就得先改儲存的方式。

放在 localStorage 的紀錄，也可能被瀏覽器清掉。以 Safari 來說，[依 MDN 的說明](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria)，開啟防止跨網站追蹤後，如果最近七天（只算有用瀏覽器的日子）都沒有在這個網站上點擊或操作，資料就會被刪掉。刪的是網站的程式存下的資料，localStorage 也包括在內。舊版的識別碼也放在 localStorage，會遇到同樣的問題。

就我查到的，舊的紀錄也沒有跟過來。專案裡沒有看到搬移舊紀錄的程式，新版也不會讀舊版的識別碼。

### 更新題庫要重新發布

以前把新題目匯入資料庫，網站馬上就有。現在要在自己的電腦重新匯出 `questions.json`，再上傳到 GitHub。

我也想知道官方題庫什麼時候改版，所以在 12 月 6 日的 [`de3d2f9`](https://github.com/justmaocom/gpa-question-webapp/commit/de3d2f97521dc6c90774e63896646a71d4fa4222) 加了一個排程，每週檢查一次。它用的是 GitHub 的自動執行服務 GitHub Actions，發現新版就在 GitHub 上開一則待辦事項（issue）。

不過，排程也不能完全放著不管。我設定的時間是週一早上 9 點，到 12 月 26 日為止自動跑了三次，實際時間卻是 17:31、23:20 和 14:57。[GitHub 的文件](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)也寫明，尖峰時段可能會延後，而且公開的專案如果 60 天沒有任何活動，排程會自動停用。

### 第一次要下載整份題庫

舊版只送出這一輪要做的題目。新版一打開首頁，就會下載整份 `questions.json`。檔案原本約 1.1 MB（1,143,338 bytes），用網頁常用的 gzip 格式壓縮後，約 216 KB（216,088 bytes）。

我覺得兩百多 KB 對這個網站還可以，但題庫如果大上十倍，我會先依類別拆成幾個檔案。

## 哪些功能會讓我把後端加回來

題庫網站以後如果要做下面任何一件事，我就會把後端加回來。

- **登入後，手機和電腦可以接著練**：紀錄要放在兩邊都連得到的地方，localStorage 做不到。
- **讓老師看全班的成績**：很多人的資料要集中在一起，還要管誰能看誰的。
- **拿來正式考試**：答案不能先送到瀏覽器。成績也不能在瀏覽器裡算，因為新版把這一輪的作答放在 sessionStorage，統計放在 localStorage，這兩個地方使用者都能自己改。前面提過 OWASP 的說法：使用者填的資料，伺服器要再檢查一次。我認為成績也一樣。
- **用 AI 解釋答案**：呼叫 AI 服務要用不能公開的金鑰，放進網頁就等於公開。Stripe 的文件也寫明，secret key 不能放在瀏覽器執行的程式裡。
- **收費**：除了要加後端，網站也得換地方放。GitHub Pages 的[使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)寫明，不能把它當免費主機來經營網路生意，也不該用來傳送密碼或信用卡號。

GitHub Pages 只能放 HTML、CSS 和 JavaScript 這類檔案。所以真的要後端時，FastAPI 和 PostgreSQL 都得另外找地方放。

不過，需要其中一項，不代表整個後端都要加回來。我會只替那一項寫一個小服務，其他頁面照樣用靜態檔案。

## 動手前先檢查這幾件事

這份清單可以直接複製，從第一項照順序做。

- [ ] 列出後端處理的每個網址、每張資料表和每個排程
- [ ] 每一項都標上：交給瀏覽器、發布前先做好、不用了、留在後端
- [ ] 用另一個瀏覽器打開現在的網站，記下哪些東西還看得到
- [ ] 打開準備公開的檔案，確認裡面有沒有答案、不能公開的金鑰和個人資料
- [ ] 量資料檔壓縮後有多大
- [ ] 決定舊紀錄要不要搬，要搬就在舊站關掉之前匯出
- [ ] 把對答案、計分這類測試搬到新版
- [ ] 讓靜態版先上線，照平常的流程用過一遍
- [ ] 把舊網址轉到新網址
- [ ] 最後才刪後端，單獨放一個 commit

要量壓縮後的大小，先把下面這行指令最後的網址，換成你自己檔案的網址，再到終端機（輸入指令的視窗）執行。

```bash
curl -sS -H 'Accept-Encoding: gzip' -o /dev/null -w '%{size_download}\n' https://justmao.com/gpa-question-webapp/questions.json
```

它會印出實際下載了幾個 bytes。我在 12 月 26 日量到的是 `216088`，約 216 KB。

只有時間做一項的話，我建議做第三項，換個瀏覽器打開網站看看。如果還看得到個人紀錄，就表示使用者真的有用到伺服器上的資料，拿掉後端之前要先想好怎麼辦。我的舊版換了瀏覽器，弱項紀錄就沒了，成績頁卻還能用原本的網址打開。換成新版之後，打不開的正是成績頁。

## 常見問題

**GitHub Pages 可以跑 FastAPI 或 PostgreSQL 嗎？**

不行。GitHub Pages 只能放做好的檔案，例如 HTML、CSS 和 JavaScript。需要伺服器程式或資料庫時，要另外找地方放。

**沒有後端，網站還能記住使用者的紀錄嗎？**

可以，存在瀏覽器的 localStorage 裡，關掉瀏覽器也還在。但紀錄只留在那一個瀏覽器，換手機或電腦就看不到，清除網站資料也會跟著不見。

**改成純靜態後，使用者看得到題庫的答案嗎？**

看得到。3,592 題的正解都在 questions.json 裡，打開檔案就能查。這份題庫的答案官方本來就公開，所以我可以接受，但正式考試就不適合這樣做。

**舊的練習紀錄有搬到新版嗎？**

就我查到的，沒有。專案裡沒有看到搬移舊紀錄的程式，新版也不會讀舊版的識別碼。如果你的使用者在意舊紀錄，要在舊站關掉之前先匯出。

**沒有資料庫，題庫要怎麼更新？**

在自己的電腦重新匯出 questions.json，再上傳到 GitHub，網站就會更新。另外有一個每週執行的檢查，發現官方題庫有新版，就會在 GitHub 上開一則待辦事項提醒。

## 延伸閱讀

- [採購法 PDF 題庫變成不靠題序記憶的練習網站](/posts/gpa-question-webapp-study-loop/)：舊版怎麼讀 PDF、出題和計算弱項。
- [Jekyll 多語系部落格：用 polyglot 維護繁簡英三版](/posts/jekyll-blog-three-languages/)：另一個放在 GitHub Pages 的靜態網站，三種語言都在發布前產生。
- [Cloudflare AI Search 設定教學：幫自己的網站加上語意搜尋](/posts/cloudflare-ai-search-site-search/)：靜態網站只把搜尋這一項交給外部服務。
- [agent-browser 入門：讓 AI 自己打開瀏覽器檢查成果](/posts/agent-browser-ai-test-web-pages/)：刪後端之前，可以請 AI 把兩版的流程各走一遍。
- [MDN：Window.localStorage](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage)：資料什麼時候會留著、什麼時候會清掉。
- [GitHub Pages 的使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)：網站大小、流量和禁止的用途。
