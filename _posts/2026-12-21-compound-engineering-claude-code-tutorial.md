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
    answer: "不用。Compound Engineering 是 MIT 授權的開源 plugin，花費只有 coding agent 本身的用量。"
  - question: "只想用 ce-compound，可以不跑整套流程嗎？"
    answer: "可以。修完問題後輸入 /ce-compound 加一句說明。它會先判斷這次的教訓值不值得留下，不值得就什麼都不寫。"
  - question: "docs/solutions/ 要 commit 嗎？"
    answer: "要。下一個對話和隊友都從 repo 讀這些筆記。ce-compound 只寫檔、不 commit，我實測時是 ce-debug 把筆記和修正放進同一個 commit。"
  - question: "裝了之後，每個對話都會多用 token 嗎？"
    answer: "會。依 claude plugin details 的估算，39 個 skill 的說明固定占約 3,695 token。叫用某個 skill 時，才載入它的完整內容。"
  - question: "除了 Claude Code，還能用在哪些工具？"
    answer: "README 列了 14 個支援的工具，包括 Cursor 和 Codex。在 Codex 裡用 $ce-plan 這種寫法叫用 skill。"
---

上次 AI 修 bug 時走錯的路，下次開新對話它還記得嗎？我用 Compound Engineering 修了一個只在美國時區出錯的日期 bug。修完後，ce-compound 把原因和兩個失敗的修法寫進 `docs/solutions/`。

接著我開新對話加一個日期篩選，規劃書引用了這份筆記，照筆記的規則建出截止日。這一輪收尾時，ce-compound 判斷新的教訓都已經有測試擋住，什麼都沒寫。它只把測試裝不下的事寫成筆記。

代價是時間。修 bug 加寫筆記花了 16 分鐘，加一個 `--since` 參數從討論到 commit 花了 44 分鐘。我認為值不值得，要看下一個任務會不會碰到同一塊程式。

Compound Engineering 是 Every 開源的 plugin，裝進 Claude Code 後有 39 個 skill。名稱裡的 compound 是複利的意思：每做完一件事，就把學到的寫回 repo，讓下一件事更好做。

> 以 Compound Engineering [v3.41.0](https://github.com/EveryInc/compound-engineering-plugin/releases/tag/compound-engineering-v3.41.0)（2026-12-15 發布）為準。我在 2026-12-21 用 Claude Code 2.1.353 搭配 Opus 5.5 實測。
{: .prompt-info }

## 四個步驟之後，多一步寫回 repo

依 [README](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/README.md#the-loop)，Compound Engineering 的核心是四個 skill。修 bug 時則從 `ce-debug` 開始。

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

`ce-brainstorm` 釐清要做什麼，`ce-plan` 寫出實作計畫。`ce-work` 照計畫寫程式，再簡化、審查、commit。`ce-compound` 把程式碼裡看不出來的教訓寫進 `docs/solutions/`，下一次規劃時 agent 會先讀這個資料夾。

README 用一句話講這個循環：「Run one teaches it. Run two remembers.」這篇就照這句話跑兩輪，看第二輪記不記得。

文中的終端機截圖是把錄下的畫面文字排成圖片。我拿掉了 Claude Code 的標頭、輸入框與狀態列，並讓它用英文回覆，其餘是原始輸出。

## 安裝前，先看哪幾個 skill 不用問就能跑指令

在專案根目錄執行下面兩行。第一行加入 Every 的 plugin 市集，第二行安裝。

```bash
claude plugin marketplace add EveryInc/compound-engineering-plugin
claude plugin install compound-engineering@compound-engineering-plugin --scope local
```

`--scope local` 只在這個專案、這台電腦啟用。省略時預設是 `user`，會套用到你所有的專案。想讓隊友 clone 專案後也啟用，改成 `--scope project`。

裝完 Claude Code 列出 4 個權限比較大的 skill。它們的 `allowed-tools` 允許不經詢問就跑任何指令或改任何檔案。`ce-product-pulse` 只有你自己輸入才會啟動，另外三個 Claude 可以自己決定啟動。

![終端機實際輸出：安裝成功後列出 4 個 skill 的權限，ce-product-pulse 只在你自己執行時啟動，ce-proof、ce-resolve-pr-feedback、ce-sweep 可以不經詢問就跑指令或改檔，而且 Claude 可以自己決定啟動](term-install.webp){: w="969" h="495" }
_安裝時列出不用詢問就能跑指令的 skill（實際輸出）_

這 4 個 skill 的用途如下，我這次實測的流程都沒用到它們。

- `ce-product-pulse`：產生產品報告。
- `ce-proof`：把文件發到 Proof 分享。
- `ce-resolve-pr-feedback`：處理 PR 上的審查意見。
- `ce-sweep`：整理 Slack 和 GitHub Issues 的回饋。

想看完整清單和 token 成本，執行這行。

```bash
claude plugin details compound-engineering@compound-engineering-plugin
```

這個 plugin 只有 skill，沒有 hook、MCP 伺服器或子代理定義。依它的估算，39 個 skill 的說明每個對話固定占約 3,695 token，叫用某個 skill 時再載入那個 skill 的內容。

## ce-setup 在 CLAUDE.md 加了兩條規則

我拿自己寫的 `post-archive` 來試。這個 Node.js 小工具讀一個資料夾的 Markdown 文章，依 front matter 裡的 `date: 2026-12-01` 按月份列出文章。它有 4 個測試，沒有任何相依套件。

裝好之後，在 Claude Code 裡先跑一次設定。

```text
/compound-engineering:ce-setup
```

`ce-setup` 檢查了選用的工具，回報 `agent-browser` 和 `ast-grep` 沒裝，但沒有替我裝。接著它改了這些檔案。

- 建立 `.compound-engineering/config.yaml` 和範例檔，選項全部先註解掉。
- 在 `.gitignore` 加上 `.context/compound-engineering/`，這是 skill 的暫存資料夾。
- 在 `CLAUDE.md` 加一行，說明 `docs/solutions/` 放的是過去問題的解法。

最後它問我要不要在 `CLAUDE.md` 再加一條規則：修完問題後，把教訓記成測試、規範或 `docs/solutions/` 裡的筆記。

![終端機實際輸出：ce-setup 在 CLAUDE.md 加了一行說明 docs/solutions/ 的用途，接著問要不要加入記錄教訓的規則，選項是先問再記（推薦）、自動記錄、不加規則](term-setup-lessons.webp){: w="973" h="698" }
_ce-setup 問要不要讓 agent 修完問題後記錄教訓（實際輸出）_

我選了推薦的 **Ask first**。之後 agent 修完一個問題，如果過程中推翻了原本的想法，會在收尾時問一次要不要跑 `ce-compound`。選 **Run automatically** 則不問直接跑。

它還問了要不要加一條「回報用白話寫」的規則，我沒加。整個設定約 5 分鐘，含我回答問題的時間，最後由 `ce-commit` 提交。

## 第一輪：只在洛杉磯早一天的日期 bug

我在 `post-archive` 裡藏了一個 bug。在台北跑一切正常，`npm test` 也全過，換成洛杉磯時區每篇文章就早一天。

```bash
TZ=America/Los_Angeles node src/cli.js examples/posts
```

日期是 `2026-12-01` 的文章，被列在 `2026-11` 底下，顯示成 `2026-11-30`。我把現象原封不動交給 `ce-debug`。

```text
/compound-engineering:ce-debug A user in Los Angeles ran node src/cli.js examples/posts and the post dated 2026-12-01 shows up under 2026-11 as 2026-11-30. Every day is one day early for them. On my machine in Taipei the output is correct and npm test passes.
```

`ce-debug` 先用 `TZ` 重現問題，再寫出因果鏈。JavaScript 把 `new Date('2026-12-01')` 當成 UTC 午夜，程式卻用本地時間的 `getDate()` 讀回來。洛杉磯比 UTC 慢 8 小時，讀到的是 11 月 30 日下午 4 點。

它還試了另一個修法：改用 `getUTCDate()` 這類 UTC 讀法。洛杉磯對了，但用本地時間建立的日期，換成在台北差一天。bug 只是搬到 UTC 的另一邊。

它提出的修法是用 `new Date(y, m - 1, d)` 建出本地午夜。我選了「Fix it now」。它先寫一個在 5 個時區跑的測試，確認舊程式會失敗，再改 `src/posts.js`。

## 簡化審查抓到修法本身的 bug

改完之後，`ce-debug` 自動跑 `ce-simplify-code`。5 個審查員平行看這次的修改，分別看重複的程式、品質、效率、測試價值和註解，都跑在 Sonnet 5.5 上。

看重複程式的審查員建議改用字串寫法，比較短。它順便指出一個問題：`new Date(y, m, d)` 遇到 0 到 99 年會自動加上 1900。日期 `0050-01-01` 會變成 1950 年，舊程式解析出來的還是西元 50 年。

```js
// ce-debug 的第一版：0050-01-01 變成 1950 年
new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));

// 簡化後的版本：沒有時區的日期時間字串，照本地時間解析
new Date(`${value}T00:00`);
```

第一版在 5 個時區的測試都通過，因為測試裡沒有 100 年以前的日期。接著 `ce-code-review` 判斷改動只有 10 行、沒有風險，用單人的輕量模式審查，沒有發現問題。

因為 `CLAUDE.md` 有 Ask first 那條規則，`ce-debug` 在 commit 前停下來問我要不要記錄教訓。它列出三個被推翻的想法：台北測試全過不代表日期正確、改用 UTC 讀法只會搬走 bug、第一版修法改掉了 0 到 99 年。

![終端機實際輸出：修正後的品質檢查，簡化改用 T00:00 字串寫法，也修好第一版把 0000 到 0099 年變成 1900 到 1999 年的問題，審查沒有發現問題；接著問要不要跑 ce-compound 記錄教訓，推薦 Capture it](term-compound-offer.webp){: w="973" h="800" }
_修完 bug 後，ce-debug 問要不要記錄教訓（實際輸出）_

## ce-compound 寫進 docs/solutions 的是什麼？

我選了 **Capture it**。依 [`form.md`](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/skills/ce-compound/references/form.md)，`ce-compound` 會照下面的順序，挑第一個擋得住同樣錯誤的形式。

1. **統一寫法**：錯誤來自同一件事有兩種做法。這要改產品程式，所以只回報，不動手。
2. **檢查**：加一個測試或 lint 規則。
3. **規範**：在既有的 `CODING_STANDARDS.md` 加一條。檔案不存在時不會新建。
4. **筆記**：寫進 `docs/solutions/`，記錄程式碼、測試和規範裝不下的理由。

對照這四條，跨時區的測試已經在修 bug 時加進去了，repo 也沒有 `CODING_STANDARDS.md`。它最後寫了一份筆記，記下測試說不出來的事：試過但失敗的修法，以及為什麼失敗。

```text
docs/solutions/logic-errors/
└── date-only-front-matter-dates-shift-a-day-west-of-utc.md
```

筆記開頭的 YAML 記錄模組、問題類型、根本原因和標籤，下次搜尋時用得到。內文分成問題、症狀、失敗的做法、解法、原理、預防和相關問題。

```markdown
## What Didn't Work

- **Trusting a green `npm test`.** The suite only ever ran in the developer's zone, UTC+8. ...
- **Switching `buildArchive` to UTC getters** ...
  - The bug moves to the other side of UTC instead of going away.
- **Building the date with `new Date(y, m - 1, d)`.**
  - But the multi-argument constructor maps years 0–99 to 1900–1999, so `0050-01-01` became 1950. ...
  - Review caught this before commit, and it was replaced with the string form below.
```

這次跑的是完整模式，多了兩個子代理。一個找 repo 裡有沒有重疊的舊筆記，一個逐條核對筆記裡的說法和程式碼是否一致。

核對的子代理沒有找到錯誤，只補了一個細節：西元 50 年在 UTC 以西也會早一天。`ce-compound` 不會 commit，最後由 `ce-debug` 把修正、測試和筆記放進同一個 commit。第一輪從下指令到 commit 花了 15 分 46 秒。

## 第二輪：新對話裡，ce-brainstorm 先翻出這份筆記

我用 `/clear` 清掉對話，請它加一個新功能：只列出某天之後的文章。

```text
/compound-engineering:ce-brainstorm add a --since YYYY-MM-DD option that only lists posts dated on or after that day
```

`ce-brainstorm` 一開始就讀了 `README.md`、測試，以及 `docs/solutions/logic-errors/` 底下的筆記。它的說明文件沒有要它讀這個資料夾。我推測是 `ce-setup` 加進 `CLAUDE.md` 的那一行，讓它知道日期相關的工作該先看這裡。

![終端機實際輸出：ce-brainstorm 判斷需求清楚、改動小，用輕量模式，回報會寫在多個時區執行的測試，因為 repo 裡記錄過同樣差一天的問題；接著推薦交給 ce-plan 寫實作計畫](term-brainstorm.webp){: w="973" h="700" }
_ce-brainstorm 提到 repo 裡記錄過同樣的問題（實際輸出）_

它判斷需求清楚，不另外寫需求文件，直接把決定交給 `ce-plan`。交接的內容裡寫明了筆記的路徑，以及筆記的兩條規則：日期在本地午夜建立、用本地時間讀，新的日期程式要在多個時區跑測試。

`ce-plan` 寫出 219 行的計畫，放在 `docs/plans/`，其中 4 處引用這份筆記。最關鍵的是截止日怎麼建。

```markdown
- KTD3. **Build the cutoff at local midnight using the string form `parseDate` uses (`YYYY-MM-DDT00:00`), and keep posts whose date is on or after the cutoff (`date >= cutoff`).** Posts and cutoff then share one time frame, which is the rule the solutions doc sets. The alternatives each fail:
  1. `new Date('YYYY-MM-DD')` gives UTC midnight and drops the cutoff day east of UTC.
  2. Comparing the day strings `buildArchive` makes breaks for years below 1000 (`50-01-01` sorts after `2026-12-01`) and lets `NaN-NaN-NaN` through.
  3. `toISOString()` reads the date in UTC.
```

計畫的「留待之後」也照筆記寫了一條：讓 `npm test` 在 UTC 以東和以西各跑一次。這是第一輪筆記推薦、但當時沒做的事。

這次結果有兩個限制。筆記的預防段本來就拿「日期篩選參數」當例子，而我是故意挑同一塊程式來測。下一個任務如果跟日期無關，這份筆記只會躺在資料夾裡。

另外，程式碼裡已經有 `parseDate` 和跨時區測試，仔細讀程式的 agent 也可能做對。筆記多給的是失敗過的做法。KTD3 列出的第一個錯誤選項，就是第一輪的 bug 本身。

## 規劃和實作又花了 40 多分鐘

計畫寫完後，`ce-plan` 交給 `ce-doc-review` 審。它先派一個輕量審查員。審查員發現計畫會讓原本能跑的指令失敗，例如多給一個參數，這算改了 CLI 的行為約定，於是升級成 4 人審查。

4 個審查員分別看範圍、一致性、可行性，最後一個專門挑毛病。跑最久的是挑毛病的那個，花了 4 分 54 秒。最後只改了一處用詞，把「不早於截止日」改成明確的 `date >= cutoff`。

我選了 **Start ce-work**。`ce-work` 照兩個實作單元寫程式和測試，再跑同樣 5 人的簡化審查與輕量 code review。審查抓到一個真的問題：資料夾參數傳空字串時，新程式會印出 stack trace。

![終端機實際輸出：ce-work 回報 --since 完成並提交到 feat/since-date-filter，說明行為、被拒絕的輸入、23 個測試在三個時區都通過、審查找到空字串參數會當掉並已修好、4 個 commit，最後問要不要跑 ce-compound 記錄三個被推翻的想法](term-work-done.webp){: w="971" h="1145" }
_ce-work 的最後回報（實際輸出）_

最後 23 個測試在預設時區、洛杉磯和台北都通過，4 個 commit 留在 `feat/since-date-filter` 分支。這個 repo 沒有設定遠端，所以它沒有推送或開 PR。

## 第二輪的 ce-compound 什麼都沒寫

`ce-work` 收尾時，同樣依 `CLAUDE.md` 的規則問我要不要記錄教訓。這次它列出三個被推翻的想法。

- 審查抓到空字串參數會讓程式當掉。
- 計畫第一版的比較寫法，會留下讀不出日期的文章。
- 第一批測試在拿掉日期格式檢查後，仍然全過。

我答應後，`ce-compound` 花了 1 分 8 秒，結論是不寫。三個教訓都已經有測試擋住，它也確認拿掉對應的檢查時，測試會失敗。

![終端機實際輸出：ce-compound 回報 Nothing was written，三個教訓都已有測試擋住，表格列出每個教訓、對應的測試，以及怎麼確認測試擋得住；最後說明第一輪的日期筆記仍然正確，不需要更新](term-compound-nothing.webp){: w="1360" h="736" }
_第二輪的 ce-compound 判斷測試已經擋住，不寫筆記（實際輸出）_

這對應前面四種形式的第 2 種。檢查已經存在，再寫筆記只會重複測試說過的事。它也重讀了第一輪的筆記，判斷內容仍然正確，不需要更新。

第三個教訓背後的習慣是「每個檢查單獨弄壞一次，看測試會不會失敗」。它認為這是一般的測試習慣，不是這個專案特有的事，所以也不寫。

兩輪實測的時間如下，含我回答問題、按同意的時間。

| 步驟 | 時間 | 子代理 |
| --- | --- | --- |
| `ce-setup` | 約 5 分 | 0 |
| 第一輪 `ce-debug` | 15 分 46 秒 | 7 |
| 第二輪 brainstorm | 約 1.5 分 | 0 |
| 第二輪 plan | 約 20 分 | 6 |
| 第二輪 work | 約 23 分 | 5 |
| 第二輪 compound | 1 分 8 秒 | 0 |

一個只有 48 行可執行程式的參數，規劃和實作的時間差不多。18 個子代理有 14 個跑在 Sonnet 5.5，1 個用 Haiku 5.5，另外 3 個沿用主對話的 Opus 5.5。

## 和 Superpowers、OpenSpec 比，下一次會讀到什麼？

三套工具都會先規劃再實作，差別在做完之後留下什麼，給下一次用。

| 工具 | 每次留下 | 下一次怎麼用 |
| --- | --- | --- |
| Compound Engineering | 計畫與教訓筆記 | 規劃前先讀筆記 |
| OpenSpec | 同步進主規格 | 提案時改原需求 |
| Superpowers | 設計文件與計畫 | 每次寫新的一份 |

OpenSpec 的主規格記的是系統現在該怎麼運作。Compound Engineering 的筆記記的是哪裡踩過坑、為什麼。我認為兩者回答不同的問題，可以並存。

最有力的反對說法是：寫進 `CLAUDE.md` 不就好了？`CLAUDE.md` 每個對話都會讀，適合每次都要遵守的規則。

一次 bug 的來龍去脈放進 `CLAUDE.md`，每個對話都得多讀一段多半用不到的文字。`ce-setup` 也只在 `CLAUDE.md` 放一行指向 `docs/solutions/`，內容留在筆記裡。

我會把 `ce-compound` 單獨拿來用。修完一個讓我意外的 bug，就跑一次，讓它決定要寫測試、規範還是筆記。整套 brainstorm 到 work 的流程，我留給會碰到多個檔案、要先想清楚的功能。

想試的話，在一個常踩同類坑的 repo 裡，修完下一個 bug 時跑 `ce-compound`。等下次在同一區加功能，看 `ce-plan` 有沒有引用那份筆記。

## 常見問題

**Compound Engineering 要付費嗎？**

不用。Compound Engineering 是 MIT 授權的開源 plugin，花費只有 coding agent 本身的用量。

**只想用 ce-compound，可以不跑整套流程嗎？**

可以。修完問題後輸入 /ce-compound 加一句說明。它會先判斷這次的教訓值不值得留下，不值得就什麼都不寫。

**docs/solutions/ 要 commit 嗎？**

要。下一個對話和隊友都從 repo 讀這些筆記。ce-compound 只寫檔、不 commit，我實測時是 ce-debug 把筆記和修正放進同一個 commit。

**裝了之後，每個對話都會多用 token 嗎？**

會。依 claude plugin details 的估算，39 個 skill 的說明固定占約 3,695 token。叫用某個 skill 時，才載入它的完整內容。

**除了 Claude Code，還能用在哪些工具？**

README 列了 14 個支援的工具，包括 Cursor 和 Codex。在 Codex 裡用 $ce-plan 這種寫法叫用 skill。

## 延伸閱讀

- [OpenSpec 2.0 教學：從 propose 跑到 archive，看規格怎麼累積](/posts/openspec-claude-code-tutorial/)：把每次的規格合進主規格的另一種做法。
- [Superpowers 教學：v7 的安裝與完整流程，對照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)：靠 hook 自動接手的規劃與實作流程。
- [Addy Osmani 的 agent-skills 教學：從 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：從 `SPEC.md` 開始的開發流程。
- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：哪些規則該放進每次都讀的檔案。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：裝 plugin 前要看的權限與檔案。
- [Compound Engineering 的 ce-compound 說明](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/docs/guides/ce-compound.md)：官方對寫回這一步的說明。
