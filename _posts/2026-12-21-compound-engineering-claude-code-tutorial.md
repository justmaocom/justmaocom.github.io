---
title: "Compound Engineering 教學：plugin 安裝與「把學到的寫回去」那一步"
description: "Compound Engineering 是 Every 開源的 Claude Code plugin。這篇用 v3.41.0 修一個時區 bug，讓 ce-compound 把教訓寫進 docs/solutions/，再開新對話加日期篩選，看下一次規劃有沒有用上這份筆記。"
date: 2026-12-21 20:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, compound-engineering, claude-code, claude-code-plugins, workflow]
media_subpath: /assets/img/posts/compound-engineering-claude-code-tutorial/
image:
  path: cover.webp
  alt: "Compound Engineering 把每次修 bug 學到的事寫進 docs/solutions/，下一次規劃先讀這些筆記。"
mermaid: true
faq:
  - question: "Compound Engineering 要付費嗎？"
    answer: "不用。Compound Engineering 是採用 MIT 授權的開源 plugin，你只需要負擔 coding agent 的使用費。"
  - question: "只想用 ce-compound，可以不跑整套流程嗎？"
    answer: "可以。修好問題後，輸入 /ce-compound，再用一句話說明剛才修了什麼。它會先判斷這次學到的事值不值得記下來，不值得就什麼都不寫。"
  - question: "docs/solutions/ 要 commit 嗎？"
    answer: "要。把筆記放進 repo，下次開新對話時 agent 找得到，隊友也能讀到。ce-compound 只負責寫檔，這次實測是 ce-debug 把修正和筆記放進同一個 commit。"
  - question: "裝了之後，每個對話都會多用 token 嗎？"
    answer: "會。依 claude plugin details 的估算，每次開新對話，39 個 skill 的說明就占了約 3,695 個 token。用到哪個 skill，才會載入它的完整內容。"
  - question: "除了 Claude Code，還能用在哪些工具？"
    answer: "README 列出 14 個支援的工具，包括 Cursor 和 Codex。在 Codex 裡，輸入 $ce-plan 就能執行 ce-plan。"
---

上次 AI 修 bug 時走錯的路，下次開新對話它還記得嗎？我用 Compound Engineering 修了一個讓文章日期提早一天的 bug，`ce-compound` 記下了兩種行不通的修法。我清掉對話，再請它加上日期篩選，結果新計畫裡有 4 處引用了這份筆記。

> 以 Compound Engineering [v3.41.0](https://github.com/EveryInc/compound-engineering-plugin/releases/tag/compound-engineering-v3.41.0)（2026-12-15 發布）為準。我在 2026-12-21 用 Claude Code 2.1.353 搭配 Opus 5.5 實測。
{: .prompt-info }

## 修完 bug 留下的筆記，下一次怎麼用？

Compound Engineering 是 Every 開源的 Claude Code plugin，名稱裡的 compound 指的是「複利」。[README](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/README.md#the-loop) 裡有這麼一句話，「Run one teaches it. Run two remembers.」

我拿同一個專案跑了兩輪。第一輪請 `ce-debug` 修 bug，修完後 `ce-compound` 在 `docs/solutions/` 留下一份筆記。圖裡的兩條虛線就是第二輪用上這份筆記的地方，一次在討論新功能時，一次在寫計畫時。

```mermaid
flowchart LR
  B["ce-brainstorm"] --> P["ce-plan"]
  P --> W["ce-work"]
  D["ce-debug"] --> C["ce-compound"]
  W --> C
  C --> S["docs/solutions/"]
  S -.->|下次先讀| B
  S -.->|下次先讀| P
```

加新功能時，我用了 4 個 skill。先跟 `ce-brainstorm` 討論要做什麼，再請 `ce-plan` 寫實作計畫。`ce-work` 照著計畫寫程式，簡化和審查完才 commit。

最後，`ce-compound` 會看看這次有哪些經驗值得留下。只有在它決定寫筆記時，`docs/solutions/` 裡才會多一份檔案。

第一輪修 bug 加上寫筆記，花了 16 分鐘。第二輪只加一個 `--since` 參數，從討論到 commit 花了 44 分鐘。

這些時間花得值得嗎？我認為要看下個任務會不會改到同一段程式。

我把錄下來的終端機文字重新排版，做成文中的圖片。我請 Claude Code 用英文回覆，排版時拿掉了標頭、輸入框和狀態列，其餘文字照原樣保留。

## 安裝前，先看哪幾個 skill 不用問就能跑指令

安裝時，Claude Code 特別列出 4 個 skill，提醒我它們可以不經詢問就改檔或跑指令。這次實測我一個也沒用到。

| Skill | 用途 | 誰能啟動 |
| --- | --- | --- |
| `ce-product-pulse` | 產生產品報告 | 只有你自己 |
| `ce-proof` | 把文件發到 Proof 分享 | 你或 Claude |
| `ce-resolve-pr-feedback` | 處理 PR 上的審查意見 | 你或 Claude |
| `ce-sweep` | 整理 Slack 和 GitHub Issues 的回饋 | 你或 Claude |

從安裝畫面列出的 `allowed-tools` 可以看出，這 4 個 skill 都能建立或修改任何檔案。`ce-resolve-pr-feedback` 可以執行任何 `bash` 或 `python3` 指令，另外 3 個可以執行任何 shell 指令。

![Claude Code 安裝成功後列出 4 個 skill 的權限。ce-product-pulse 只能由使用者啟動，ce-proof、ce-resolve-pr-feedback 和 ce-sweep 則可由 Claude 自行啟動。啟動後都能直接改檔或執行指令。](term-install.webp){: w="969" h="495" }
_Claude Code 在安裝時列出各個 skill 的權限。_

想在自己的專案試試看，請在專案根目錄執行下面兩行指令。第一行加入 Every 的 plugin 市集，第二行安裝 plugin。

```bash
claude plugin marketplace add EveryInc/compound-engineering-plugin
claude plugin install compound-engineering@compound-engineering-plugin --scope local
```

`--scope local` 只在這台電腦的這個專案裡啟用 plugin。省略 `--scope` 時，預設值是 `user`，你所有的專案都會啟用。想讓隊友 clone 專案後也能用，就改成 `--scope project`。

裝好後，用這行指令查看完整的 skill 清單和預估的 token 用量。

```bash
claude plugin details compound-engineering@compound-engineering-plugin
```

這個 plugin 有 39 個 skill，沒有 hook、MCP 伺服器，也沒有自訂子代理。依 `claude plugin details` 的估算，每次開新對話，光是這些 skill 的說明就占了約 3,695 個 token。用到哪個 skill，才會載入它的完整內容。

## ce-setup 在 CLAUDE.md 加了兩條規則

在同一個專案的根目錄啟動 Claude Code，先執行一次 `ce-setup`。

```text
/compound-engineering:ce-setup
```

我拿自己寫的 `post-archive` 來試。這個 Node.js 小工具會讀取資料夾裡的 Markdown 文章，按照月份列出來。它從每篇文章開頭的設定區塊（front matter）讀取日期，例如 `date: 2026-12-01`。

`ce-setup` 發現我沒裝 `agent-browser` 和 `ast-grep`。這兩個工具都可以選用，它只提醒我，沒有幫我裝。接著它改了幾個檔案。

- 建立 `.compound-engineering/config.yaml` 和範例檔，選項全部先註解掉。
- 在 `.gitignore` 加上 `.context/compound-engineering/`，這是 skill 的暫存資料夾。
- 在 `CLAUDE.md` 加一行，說明 `docs/solutions/` 放的是過去問題的解法。

你可以打開專案根目錄的 `CLAUDE.md`，找找看有沒有這一行。接著，`ce-setup` 問我要不要再加一條規則，讓 agent 修完問題後，視情況補測試、加一條開發規範或寫一份筆記。

![ce-setup 在 CLAUDE.md 補上 docs/solutions/ 的用途，接著詢問修完問題後該怎麼記錄經驗。可以選擇先問我、自動記錄，或不加這條規則。](term-setup-lessons.webp){: w="973" h="698" }
_ce-setup 推薦選 Ask first，讓 agent 記錄前先問我。_

我選了 **Ask first**。這樣一來，修 bug 的過程中如果發現原本的想法有錯，agent 就會在收尾時問我要不要跑 `ce-compound`。選 **Run automatically**，它就會直接跑。

它還問我要不要加一條規則，要求 agent 用白話回報結果。這條我沒加。把我回答問題的時間算進去，整個設定過程大約 5 分鐘，最後由 `ce-commit` 提交變更。

## 第一輪，為什麼 12 月的文章在洛杉磯跑到 11 月？

接下來是我在 `post-archive` 裡跑這兩輪的紀錄。指令裡的 `src/cli.js` 和 `examples/posts` 都是這個專案裡的路徑。想在自己的專案試，可以挑一個遇過的 bug，告訴 `ce-debug` 怎麼重現、原本預期會看到什麼。

`post-archive` 沒有相依套件，原本有 4 個測試。我在裡面藏了一個 bug，在台北跑 `npm test`，4 個測試還是全過。接著我在專案根目錄執行這行指令，用 `TZ` 讓程式在洛杉磯時區跑一次。

```bash
TZ=America/Los_Angeles node src/cli.js examples/posts
```

這下每篇文章的日期都早了一天。`2026-12-01` 那篇顯示成 `2026-11-30`，連月份都換了。我把看到的結果原封不動告訴 `ce-debug`。

```text
/compound-engineering:ce-debug A user in Los Angeles ran node src/cli.js examples/posts and the post dated 2026-12-01 shows up under 2026-11 as 2026-11-30. Every day is one day early for them. On my machine in Taipei the output is correct and npm test passes.
```

`ce-debug` 用 `TZ` 重現了問題。JavaScript 把 `new Date('2026-12-01')` 解讀為 UTC 的 12 月 1 日零點，程式卻用 `getDate()` 讀出當地時間的日期。

同一個時間，在台北是 12 月 1 日早上 8 點，在洛杉磯是 11 月 30 日下午 4 點。所以只要當地時間比 UTC 慢，程式就會把文章列到前一天。

它試著改用 `getUTCDate()` 這類方法，按 UTC 讀取日期。這下洛杉磯的日期對了，可是碰到用當地時間建立的日期，反而是台北早了一天。bug 只是搬到 UTC 的另一邊。

`ce-debug` 建議改用 `new Date(y, m - 1, d)`，把時間設在當地的凌晨零點。我選了 **Fix it now**。它先寫了一個會在 5 個時區執行的測試，確認舊程式過不了，才動手改 `src/posts.js`。

## 簡化審查抓到修法本身的 bug

改完後，`ce-debug` 自動跑了 `ce-simplify-code`，讓 5 個 agent 同時審查這次的修改。它們都用 Sonnet 5.5，分別檢查下面幾件事。

- 有沒有重複的程式碼
- 程式品質如何
- 執行效率如何
- 測試有沒有用
- 註解是否恰當

負責找重複程式碼的 agent 建議直接用字串，寫起來比較短。它還發現 `new Date(y, m, d)` 遇到 0 到 99 的年份會自動加上 1900。原本能正確讀成西元 50 年的 `0050-01-01`，這麼一改就變成了 1950 年。

```js
// ce-debug 的第一版：0050-01-01 變成 1950 年
new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));

// 簡化後的版本：沒有時區的日期時間字串，照本地時間解析
new Date(`${value}T00:00`);
```

第一版在 5 個時區都通過測試，因為測試資料裡沒有西元 100 年以前的日期。改用字串後，`ce-debug` 又在 5 個時區各跑了一次 `npm test`。它也重新確認西元 100 年以前的日期能不能正確解析，再跑一次原本出錯的指令。

`ce-code-review` 判斷這次只改了 10 行，風險低，就派一個 agent 做輕量審查，沒發現問題。

因為 `CLAUDE.md` 裡有 Ask first 這條規則，`ce-debug` 在 commit 前停下來問我，要不要記下這次推翻的三個假設。

![ce-debug 回報改用 T00:00 後，0000 到 0099 年不再被當成 1900 到 1999 年。審查沒發現其他問題。提交前，畫面出現 Capture it 和 Skip 兩個選項。](term-compound-offer.webp){: w="973" h="800" }
_選 Capture it，ce-debug 就會在 commit 前執行 ce-compound。_

## ce-compound 寫進 docs/solutions 的是什麼？

我選了 **Capture it**。依 [`form.md`](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/skills/ce-compound/references/form.md)，`ce-compound` 會依序評估下面 4 種做法，找到能避免再犯同樣錯誤的做法就停下來。

1. **統一寫法**。如果同一件事有兩種寫法，容易讓人用錯，就考慮統一。這得改到產品的程式碼，所以 `ce-compound` 只會提出建議。
2. **加一道檢查**。補一個測試或一條 lint 規則。
3. **補一條規範**。在現有的 `CODING_STANDARDS.md` 加一條規則。專案裡沒有這個檔案就跳過。
4. **寫筆記**。把光看程式碼、測試和規範也看不出來的原因記在 `docs/solutions/`。

修 bug 時已經加了跨時區測試，repo 裡也沒有 `CODING_STANDARDS.md`。從測試看得出來，12 月 1 日的文章就該列在 12 月 1 日。可是下次有人想改用 UTC 讀取日期，怎麼知道這招已經試過，還會讓台北的日期出錯？

`ce-compound` 在同一份筆記裡記下了試過哪兩種修法，以及各自為什麼行不通。

```text
docs/solutions/logic-errors/
└── date-only-front-matter-dates-shift-a-day-west-of-utc.md
```

筆記開頭的 YAML 列出模組、問題類型、根本原因和標籤，方便下次搜尋。內文從問題和症狀寫起，接著記下試過哪些做法、最後怎麼修、為什麼有效。文末還列了預防方法和相關問題。

```markdown
## What Didn't Work

- **Trusting a green `npm test`.** The suite only ever ran in the developer's zone, UTC+8. ...
- **Switching `buildArchive` to UTC getters** ...
  - The bug moves to the other side of UTC instead of going away.
- **Building the date with `new Date(y, m - 1, d)`.**
  - But the multi-argument constructor maps years 0–99 to 1900–1999, so `0050-01-01` became 1950. ...
  - Review caught this before commit, and it was replaced with the string form below.
```

這次 `ce-compound` 跑的是完整模式，另外派了兩個子代理。一個在 repo 裡找有沒有寫過同樣問題的筆記，另一個逐條比對筆記和程式碼。

負責核對的子代理沒發現錯誤，只補了一個細節。在比 UTC 慢的時區，原本的程式就連西元 50 年的日期也會算早一天。

`ce-compound` 只寫檔，最後由 `ce-debug` 把修正、測試和筆記放進同一個 commit。第一輪從我下指令到它提交變更，花了 15 分 46 秒。

## 第二輪：新對話裡，ce-brainstorm 先翻出這份筆記

我用 `/clear` 清掉對話，請它加一個 `--since` 參數。舉例來說，指定 `2026-12-01` 就要列出 12 月 1 日起的文章，包含當天那一篇，但不要列出 11 月 30 日的。

```text
/compound-engineering:ce-brainstorm add a --since YYYY-MM-DD option that only lists posts dated on or after that day
```

`ce-brainstorm` 一開始就讀了 `README.md`、測試和 `docs/solutions/logic-errors/` 裡的筆記。

它的說明文件並沒有要求它去翻這個資料夾。我推測是 `ce-setup` 加進 `CLAUDE.md` 的那一行，讓它知道可以來這裡找線索。

![ce-brainstorm 認為需求明確、改動小，採用輕量模式。它提到專案裡記過日期差一天的問題，因此打算在多個時區跑測試，並建議把討論結果交給 ce-plan。](term-brainstorm.webp){: w="973" h="700" }
_ce-brainstorm 提到上次日期差一天的問題，建議這次也要跨時區測試。_

`ce-brainstorm` 判斷需求已經夠清楚，就省下需求文件，直接把討論結果交給 `ce-plan`。交接時還附上了筆記的路徑和兩條規則。

- 把日期轉成 `Date` 物件時，時間設為當地的凌晨零點。取出年月日時也用當地時區。
- 改到處理日期的程式碼，就要在多個時區跑測試。

`ce-plan` 寫了 219 行實作計畫，放在 `docs/plans/`。其中一項決定編號是 KTD3，引用了這份筆記來解釋 `--since` 的起始日期該怎麼算。

```markdown
- KTD3. **Build the cutoff at local midnight using the string form `parseDate` uses (`YYYY-MM-DDT00:00`), and keep posts whose date is on or after the cutoff (`date >= cutoff`).** Posts and cutoff then share one time frame, which is the rule the solutions doc sets. The alternatives each fail:
  1. `new Date('YYYY-MM-DD')` gives UTC midnight and drops the cutoff day east of UTC.
  2. Comparing the day strings `buildArchive` makes breaks for years below 1000 (`50-01-01` sorts after `2026-12-01`) and lets `NaN-NaN-NaN` through.
  3. `toISOString()` reads the date in UTC.
```

假設我在台北要列出 12 月 1 日起的文章。12 月 1 日那篇的時間是當天零點，但如果拿 `new Date('2026-12-01')` 當起點，就得從早上 8 點開始算。這樣一來，12 月 1 日那篇反而會被濾掉。

所以計畫裡沿用了 `parseDate` 的寫法，在日期後面加上 `T00:00`。文章日期和篩選的起始日都從當地的零點算起，12 月 1 日那篇就留得下來。

第一輪已經在多個時區跑過測試。筆記還建議把這一步寫進測試腳本或持續整合（CI）流程，讓整套測試每次都自動在 UTC 以東和以西各跑一次。第二輪的計畫把這件事留到以後再做。

這次看得出 `ce-plan` 用上了筆記，不過我故意挑了同一段程式來測。筆記裡談怎麼預防問題再發生時，舉的例子剛好就是「日期篩選參數」。

就算沒有筆記，仔細讀過 `parseDate` 和跨時區測試的 agent 也可能做對。筆記還記下了哪些做法試過、為什麼行不通。KTD3 排除的第一個選項，就是第一輪的 bug 本身。

## 為什麼「不早於」會留下日期無效的文章？

`ce-plan` 把計畫交給 `ce-doc-review`，一開始只派了一個 agent 審查。它發現，原本多給一個參數也能跑的指令，照計畫改完就會報錯。這會改變命令列工具（CLI）的行為，所以 `ce-doc-review` 改派 4 個 agent 一起審。

其中 3 個分別看範圍、一致性和可行性，第 4 個專門挑毛病。挑毛病的那個花了 4 分 54 秒，跑得最久。最後計畫只改了一句，把「不早於起始日」明確寫成 `date >= cutoff`。

這兩種寫法差在哪裡？碰到無效的日期，JavaScript 拿它跟起始日比，不管用 `<` 還是 `>=`，結果都是 `false`。如果先判斷「早於」，再用 `!` 把結果反過來，就會得到 `true`。

| 篩選條件 | 日期無效時的結果 | 文章會留下來嗎？ |
| --- | --- | --- |
| `!(date < cutoff)` | `true` | 會 |
| `date >= cutoff` | `false` | 不會 |

我選了 **Start ce-work**。`ce-work` 照計畫分兩部分寫程式和測試，再請 5 個 agent 檢查哪裡可以簡化，最後跑一次輕量的 code review。

這次審查還抓到一個 bug。把空字串當成資料夾路徑傳進去，原本的程式會顯示用法，新版卻會當掉，印出一串錯誤堆疊（stack trace）。

![ce-work 回報已在 feat/since-date-filter 分支完成 4 個 commit，列出 --since 的用法和不接受的輸入。空字串造成的錯誤已修好，23 個測試在預設時區、洛杉磯和台北都通過。最後它問要不要讓 ce-compound 檢查這次學到的三件事。](term-work-done.webp){: w="971" h="1145" }
_ce-work 修好空字串造成的錯誤，也補了測試。_

最後，23 個測試在預設時區、洛杉磯和台北都通過了。這個 repo 沒有設定遠端，所以 4 個 commit 都留在本機的 `feat/since-date-filter` 分支，沒有推送，也沒開 PR。

## 第二輪的 ce-compound 什麼都沒寫

依照 `CLAUDE.md` 的規則，`ce-work` 收尾時也問我要不要記下這次學到的事。除了空字串會讓程式當掉、無效日期可能通過篩選，還有一件事。就算拿掉日期格式檢查，第一批測試還是全過。

原來，第一批測試挑的錯誤日期，光靠 JavaScript 的日期解析器就能擋下來。後來補測的 `+002026-12-01` 就不同了。JavaScript 讀得懂這個日期，但它不符合 `--since` 要求的 `YYYY-MM-DD` 格式。

補上這個案例後，再拿掉格式檢查，測試就過不了了。我同意讓 `ce-compound` 檢查這三件事。1 分 8 秒後，它回報「Nothing was written」。

![ce-compound 回報 Nothing was written。表格逐一列出這三個問題、能抓到問題的測試，以及它怎麼驗證測試有效。第一輪的日期筆記仍然正確，不需要更新。](term-compound-nothing.webp){: w="1360" h="736" }
_這三個問題，現有的測試都抓得到。ce-compound 沒有再寫筆記。_

兩輪都加了測試，為什麼只有第一輪需要寫筆記？

```mermaid
flowchart TD
  C["ce-compound"] --> Q{"測試說清楚了嗎？"}
  Q -->|第一輪，還沒| A["兩種修法為何失敗"]
  Q -->|第二輪，說清楚了| B["三個錯誤都有測試"]
  A --> N["寫一份筆記"]
  B --> S["不必再寫"]
```

`ce-compound` 確認，只要拿掉其中一項檢查，對應的測試就會失敗。它也重讀了第一輪的筆記，確認內容仍然正確，不需要更新。

至於「一次拿掉一項檢查，看看測試會不會失敗」，`ce-compound` 認為這個習慣在哪個專案都適用，所以也沒寫進這個專案的筆記。

## 加一個參數，規劃和實作花的時間差不多

這是我跑兩輪實際花的時間，連我回答問題、按下同意的時間都算在內。

| 步驟 | 時間 | 子代理 |
| --- | --- | --- |
| `ce-setup` | 約 5 分 | 0 |
| 第一輪 `ce-debug` | 15 分 46 秒 | 7 |
| 第二輪 brainstorm | 約 1.5 分 | 0 |
| 第二輪 plan | 約 20 分 | 6 |
| 第二輪 work | 約 23 分 | 5 |
| 第二輪 compound | 1 分 8 秒 | 0 |

加上 `--since` 只多了 48 行可執行的程式碼，光是規劃就花了約 20 分鐘。兩輪總共用了 18 個子代理，其中 14 個用 Sonnet 5.5，1 個用 Haiku 5.5，另外 3 個沿用主對話的 Opus 5.5。

## 下次再改同一塊程式，該翻哪份文件？

之前我也實測過 OpenSpec 和 Superpowers。把三次留下的文件攤開來看，各自能回答的問題不太一樣。

| 工具 | 那次實測留下的文件 | 能查到什麼？ |
| --- | --- | --- |
| Compound Engineering | `docs/solutions/` 裡的日期筆記 | 為什麼改用 UTC 讀取日期還是會差一天 |
| [OpenSpec](/posts/openspec-claude-code-tutorial/) | 封存時選擇同步的主規格 | `--max-length` 現在接受哪些值 |
| [Superpowers](/posts/superpowers-claude-code-tutorial/) | 按月加總功能的設計文件和實作計畫 | 當初打算怎麼算每個月的總額 |

我認為 OpenSpec 的主規格和 Compound Engineering 的筆記可以並存。一份寫系統現在該怎麼運作，另一份記下試過哪些做法、為什麼行不通。

那把教訓寫進 `CLAUDE.md` 不就好了？每次開新對話，agent 都會讀 `CLAUDE.md`。我會把每次都得遵守的規則放在那裡。

如果連西元 50 年怎麼變成 1950 年都寫進去，下次改一個跟日期無關的功能也得讀完這段。`ce-setup` 只用一行告訴 agent 去哪裡找筆記，來龍去脈留在 `docs/solutions/`。

我會把 `ce-compound` 單獨拿來用。遇到出乎意料的 bug，修好後就跑一次，看看有沒有必要補測試、加規範或寫筆記。至於從 brainstorm 到 work 的整套流程，我會留給那些得改好幾個檔案、動手前得先想清楚的功能。

想試的話，挑一個常遇到同一類問題的 repo，修完下一個 bug 時跑 `ce-compound`。如果它留了筆記，下次再改到同一段程式時，看看 `ce-plan` 有沒有引用那份筆記，排除上次試過卻行不通的做法。

## 常見問題

**Compound Engineering 要付費嗎？**

不用。Compound Engineering 是採用 MIT 授權的開源 plugin，你只需要負擔 coding agent 的使用費。

**只想用 ce-compound，可以不跑整套流程嗎？**

可以。修好問題後，輸入 /ce-compound，再用一句話說明剛才修了什麼。它會先判斷這次學到的事值不值得記下來，不值得就什麼都不寫。

**docs/solutions/ 要 commit 嗎？**

要。把筆記放進 repo，下次開新對話時 agent 找得到，隊友也能讀到。ce-compound 只負責寫檔，這次實測是 ce-debug 把修正和筆記放進同一個 commit。

**裝了之後，每個對話都會多用 token 嗎？**

會。依 claude plugin details 的估算，每次開新對話，39 個 skill 的說明就占了約 3,695 個 token。用到哪個 skill，才會載入它的完整內容。

**除了 Claude Code，還能用在哪些工具？**

README 列出 14 個支援的工具，包括 Cursor 和 Codex。在 Codex 裡，輸入 $ce-plan 就能執行 ce-plan。

## 延伸閱讀

- [OpenSpec 2.0 教學：從 propose 跑到 archive，看規格怎麼累積](/posts/openspec-claude-code-tutorial/)：把每次的規格合進主規格的另一種做法。
- [Superpowers 教學：v7 的安裝與完整流程，對照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)：靠 hook 自動接手的規劃與實作流程。
- [Addy Osmani 的 agent-skills 教學：從 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：從 `SPEC.md` 開始的開發流程。
- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：哪些規則該放進每次都讀的檔案。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：裝 plugin 前要看的權限與檔案。
- [Compound Engineering 的 ce-compound 說明](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/docs/guides/ce-compound.md)，可以查到它怎麼決定該不該寫筆記。
