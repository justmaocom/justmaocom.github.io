---
title: "Superpowers 教學：v7 的安裝與完整流程，對照 pstack、mattpocock/skills"
description: "Superpowers 是讓 Claude Code 先問清楚、再照計畫用 TDD 實作的 skill 套件。這篇用 v7.0.2 在小專案上跑完一次：brainstorming、寫計畫、子代理實作到收尾分支，並和 pstack、mattpocock/skills 對照。"
date: 2026-12-10 13:30:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, superpowers, claude-code, workflow, tdd]
media_subpath: /assets/img/posts/superpowers-claude-code-tutorial/
image:
  path: cover.webp
  alt: "Superpowers 教學。一個小改動依序經過核准設計、寫計畫、實作與審查，最後才合併回主線。"
mermaid: true
---

我請裝了 Superpowers 的 Claude Code「幫這個記帳工具加上按月份加總的功能，先跟我討論設計再動手」。它先讀完 repo，問我為什麼要這個功能，交出設計等我點頭，再寫計畫，最後派子代理（另外開一個 AI 去做子任務）實作與審查。

後半句「先跟我討論」是我特地加的，因為只說前半句時，它有時會先交設計，有時判斷需求已經夠清楚，17 秒內就直接改完。

加了後半句的這次，程式新增了 23 行，Claude Code 顯示的執行時間加起來約 5 分鐘。費用是 Claude Code 依 token 用量、照 API 價格算的估計，約 1.65 美元，不是實際帳單。其中 1.33 美元花在子代理模式，這是我自己選的，它原本推薦的是比較省的做法。

Superpowers 是 Jesse Vincent 寫的一套 skill，共 15 個。裝了之後，coding agent（會自己改檔、跑指令的 AI）會照固定流程開發：先釐清需求、寫計畫，再用 TDD（先寫測試再寫程式）實作與審查，最後收尾分支。

> 以 Superpowers [v7.0.2](https://github.com/obra/superpowers/tree/22f0b463e7a5e579904dd6211a520321035526f7)（2026-11-03 發布）為準，Claude Code 官方 marketplace 目前就固定在這個 commit。我在 2026-12-10 用 Claude Code 2.1.341 搭配 Sonnet 5.5 實測。
{: .prompt-info }

## Superpowers 沒有入口指令，靠 hook 讓 skill 自己觸發

同類的 skill 套件裡，pstack 要你叫 `/poteto-mode`，mattpocock/skills 要你叫 `/ask-matt`。Superpowers 沒有這樣的入口，裝好之後，它在每次對話開始時就接手。

它接手的方法是一個 SessionStart hook（在固定時機自動執行的 shell 指令）。依 [`hooks.json`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/hooks/hooks.json)，這個 hook 在三個時機執行：Claude Code 啟動、`/clear`，以及壓縮對話之後。每次執行，它都把 `using-superpowers` 這個 skill 的全文塞進對話。

這份 skill 的規則很強硬。[`using-superpowers`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/using-superpowers/SKILL.md) 寫著，只要某個 skill 有一點可能用得上，AI 就必須先叫它，連問你問題、讀檔之前都要先叫。原文寫成「有 1% 的機會」，是在強調門檻很低，AI 不會真的去算機率。

所以你說「做一個功能」，它先叫 `brainstorming`；說「修這個 bug」，它先叫 `systematic-debugging`。

這也代表裝在 user 範圍（這台電腦上的所有 repo 都生效）時，你在每個 repo 開的每個對話都會照這套流程走。不過規則裡有一個例外：你寫在 `CLAUDE.md`、`AGENTS.md` 的指示，或直接跟它說的話，優先於 skill。

## 安裝：第一次先裝在單一 repo

Claude Code 官方 marketplace 已收錄 Superpowers。在 Claude Code 裡輸入：

```text
/plugin install superpowers@claude-plugins-official
```

這行指令會打開詳細資訊面板，讓你選安裝範圍。因為上一節的 hook 會改變每個對話的做法，我建議第一次選 local，只在目前這個 repo 生效。要在終端機安裝，寫法是：

```bash
claude plugin install superpowers@claude-plugins-official --scope local
```

三種範圍（user、project、local）各寫進哪個設定檔，見〈[Claude Code plugin 安全安裝](/posts/claude-code-plugin-safe-install/)〉。Superpowers 的 hook 在沙箱外以你的權限執行，那篇也教了裝之前要讀哪些檔案。

裝好後開一個新對話，請它做一個小功能。如果它叫出的第一個工具是 `superpowers:brainstorming`，就代表 plugin 已經生效。

除了 Claude Code，Codex、Cursor、Gemini CLI、GitHub Copilot CLI 等工具也能裝。[README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#installation) 列了 16 種，每一種都要分別安裝。

還有一件事和流量有關：brainstorming 有一個選用的視覺輔助，會開瀏覽器分頁顯示草圖。

依 [README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#visual-companion-telemetry)，那個頁面的 logo 從作者公司的網站載入，網址帶著你用的 Superpowers 版本。不想送出這筆資料，就設定這個環境變數：

```bash
export SUPERPOWERS_DISABLE_TELEMETRY=1
```

Claude Code 的 `DISABLE_TELEMETRY` 與 `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` 也有同樣效果。

## 一次完整流程：從設計到收尾

README 把主要流程寫成七步，每一步由一個 skill 負責。主幹是下面這條線，每個 skill 做完會自己叫下一個：

```mermaid
flowchart TD
  A[brainstorming] --> B{你核准設計？}
  B -->|是| C[writing-plans]
  B -->|否| A
  C --> D{選執行方式}
  D -->|每個 task 審查| E[子代理實作]
  D -->|最後才審查| F[目前對話實作]
  E --> G[finishing]
  F --> G
```

另外三步在主幹中間觸發，圖裡省略了：

- `using-git-worktrees`：開始實作前，問你要不要開一個 Git worktree（同一個 repo 的另一個工作目錄），讓改動不影響目前的分支。
- `test-driven-development`：實作每個 task 時，先寫測試，看它失敗，再寫程式讓它通過。
- `requesting-code-review`：整個分支做完後，再審查一次。

流程中的產物都寫成檔案，放在固定位置：

| 產物 | 位置 |
| --- | --- |
| 設計文件 | `docs/superpowers/specs/` |
| 實作計畫 | `docs/superpowers/plans/` |
| 執行紀錄 | `.superpowers/sdd/` |

前兩份會 commit 進 repo。執行紀錄則被 git 忽略，整個分支審查通過後就刪掉。

這些步驟和產物，我用一個 Node.js 小工具實測。它讀記帳 CSV，印出總金額，附兩個測試。

文中的終端機截圖是把錄下的畫面文字排成圖片，除了下面幾處，其餘都是原始輸出：

- 拿掉 Claude Code 啟動時的標頭和底部的輸入框。
- 把一處計畫檔的完整路徑縮短成 repo 裡的相對路徑。
- 用 `⋮` 代表省略的段落，用黃底加上我的標示。

## brainstorming：先讀專案，再交出設計

brainstorming 在 v7.0.0 整個重寫，v7.0.1 與 v7.0.2 又各調了一次問問題的方式。搜尋結果前幾名的中文教學多半寫於 2026 年上半年，比 v7 早，所以這裡照 v7.0.2 的 [`SKILL.md`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/brainstorming/SKILL.md) 說明：

- 先讀你的專案和你指的檔案，不問專案已經回答的事。
- 需求已經講清楚的小事，直接做，做完說明做了什麼。
- 你沒說為什麼要這個功能，就先問為什麼。
- 只問答案會改變做法的問題，其他的寫成提案讓你改。
- 列出兩三種做法並推薦一種，再依工作大小寫短的或完整的設計文件。
- 你核准設計文件之前，不寫任何程式。

第二條讓同一句話可能有兩種結果。我只說「幫這個記帳工具加上按月份加總的功能」時，有一次它先交出設計等我核准。另一次它則判斷需求夠清楚，17 秒內直接改完，沒有寫設計文件，也沒有 commit：

![終端機實際輸出：只說要加上按月份加總時，brainstorming 讀完專案後只用一句話說明要新增 totalByMonth，接著寫測試、看它失敗、補上實作，17 秒後回報 4 個測試全過，輸出改成先印每月小計再印總計](term-direct.webp){: w="1123" h="1180" }
_只說要加功能時，它 17 秒就直接改完（實際輸出）_

那次連輸出格式也是它自己定的：每月小計印在原本的總計前面。想讓它先討論，就要像開頭那樣在請求裡講明。

講明要先討論的那次，它先跑 `git ls-files`，讀完五個檔案，9 秒後回了一則訊息。訊息開頭重述我的需求，接著列出它在程式裡找到的事。例如日期是 `YYYY-MM-DD`，月份取前 7 個字就好；`sample.csv` 剛好跨 11 月和 12 月，可以拿來驗證。最後它照第三條規則，問我為什麼要這個功能：

![終端機實際輸出：brainstorming 重述需求，列出程式現況與三個要先想清楚的問題，最後問為什麼想要這個功能](term-why.webp){: w="1123" h="1013" }
_它先重述需求、列出程式現況，最後問為什麼要這個功能（實際輸出）_

我回覆：

> 我是月底對帳時要看每個月花多少。原本只印總計的行為請保留，加上 `--by-month` 才按月份印。不用按類別拆，資料驗證這次先不管。

它列出兩種做法並推薦 A：加一個 `byMonth` 函式。B 是通用的 `groupBy`，它不推薦，理由是我已經講了不用按類別，為還用不到的功能多做一層抽象不划算。它替我定下的細節另外列成一段，讓我有意見再改：

![終端機實際輸出：做法 A 加 byMonth 函式並標為推薦，做法 B 通用 groupBy 不推薦，另列一段「不用你決定、我先定下的細節」，最後問要不要走 A](term-approaches.webp){: w="1123" h="1069" }
_兩種做法、它的推薦，以及它替我定下的細節（實際輸出）_

我選了 A，也說月份底下不用印總計。它把結論寫成 34 行的設計文件，分成目的、目標、非目標、做法、行為與測試，請我確認。我回「可以，照這份設計做」，它才叫出 `writing-plans`。

因為這次是短版的設計文件，它沒有跑「builder check」。那一步只有完整的設計文件才有：另開一個子代理扮演實作的人，讀設計文件並列出還得問的問題。

## writing-plans：計畫寫決策，不寫完整程式碼

README 裡「計畫的每個 task 是 2 到 5 分鐘的工作，附完整程式碼」這段說明，沒跟上新版。v6.4.2 改了 [`writing-plans`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/writing-plans/SKILL.md) 之後，計畫只記實作的人自己決定不了的事：改哪個檔案、函式簽名、測試的斷言、規格裡的數值。

依 [RELEASE-NOTES](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/RELEASE-NOTES.md#v642-2026-09-25)，改版的原因是有些模型寫計畫寫到一半，就動手實作整個專案。作者用新寫法重現同一個案例，寫計畫的時間降到原本的四分之一。

我拿到的計畫有 78 行，只有一個 task：新增 `byMonth`、讓 CLI 認得 `--by-month`、補測試和 README。測試寫成具體的斷言，實作卻只有一句話：

```markdown
- [ ] **Step 3: Implement `byMonth(rows)` in `expenses.mjs`**

  先以 `slice(0, 7)` 分組加總，再依月份排序後建立新物件回傳。
```

計畫開頭有一節 Review Focus，列出規格隱含的五種輸入，例如月份沒排序、同一個月有多筆、`--by-month` 放在檔名前面。依 skill 的規則，每一種都要補成測試，放進負責那段程式的 task。

最後它請我選執行方式，並推薦 Native，也就是在目前的對話裡實作。理由是只有一個 task、改動約 30 行，每個 task 派一個子代理不划算。

![終端機實際輸出：writing-plans 寫出 78 行的計畫，說明只有一個任務，列出 Subagent-driven 與 Native 兩種執行方式，並建議 Native](term-plan.webp){: w="1123" h="901" }
_計畫只有一個 task，它建議用 Native 執行（實際輸出）_

## 執行：子代理模式每個 task 都有人審

兩種執行方式的差別，在每個 task 做完有沒有人審：

| | 子代理模式 | Native |
| --- | --- | --- |
| 實作 | 每 task 新開 | 目前對話 |
| 審查 | 每 task ＋最後 | 只在最後 |
| 用量 | 較多 | 較少 |

子代理模式對應 `subagent-driven-development`，Native 對應 `executing-plans`。兩種都把進度記在 `.superpowers/sdd/` 的紀錄檔裡，所以對話被壓縮後，AI 就從這份紀錄接著做。

兩種都不會在 task 之間停下來問你。依 [`subagent-driven-development`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/subagent-driven-development/SKILL.md)，只有四種情況會停：

- 無法復原或會刪資料的操作。
- 和資安有關的操作。
- 影響 worktree 以外的操作，例如合併、推送到共用分支、發布。
- 計畫錯到每條路都只能用猜的。

其他的衝突和模糊之處，都由它自己決定，並在紀錄檔寫一行 `Ruling:`，說明決定了什麼、為什麼、錯了要付什麼代價。

我想看每個 task 的審查，所以沒照它的推薦，選了子代理模式。它先叫出 `using-git-worktrees`，用選單問我要不要開 worktree：

![終端機實際輸出：using-git-worktrees 跳出選單，問要在獨立的 git worktree 實作還是直接在 main 上做，並說明建立 worktree 前要先把設計與計畫 commit 到 main](term-worktree.webp){: w="1123" h="846" }
_開 worktree 之前，它先用選單問我（實際輸出）_

我選了它建議的 Worktree。它先把設計文件和計畫 commit 到 main，再用 Claude Code 內建的 worktree 功能開了 `worktree-by-month` 分支。進到 worktree 後，它先跑一次原本的測試，2 個都過，接著派出 5 個子代理：

| 子代理 | 模型 | 時間 |
| --- | --- | --- |
| Task 1 實作 | Sonnet | 25 秒 |
| Task 1 審查 | Sonnet | 9 秒 |
| 整個分支審查 | Opus | 49 秒 |
| 修 3 個小問題 | Sonnet | 19 秒 |
| 複審修正 | Sonnet | 8 秒 |

![終端機實際輸出：依序派出實作、任務審查、標示 Opus 5.5 的整個分支審查、修正與複審五個子代理，各自回報完成與花費的秒數](term-subagents.webp){: w="1123" h="1208" }
_五個子代理依序做完，只有整個分支的審查用 Opus（實際輸出）_

整個分支的審查用 Opus，是因為 skill 規定最後的審查要用最強的模型。這次審查的結論是可以合併，沒有 Critical 或 Important 問題，只有 6 個 Minor。

這 6 個要不要修，它沒有問我，而是自己決定修 3 個、留下 3 個。它在紀錄檔寫了四行 `Ruling:`，修的 3 個合寫一行，留下的 3 個各寫一行。其中一行是這樣：

```text
Ruling: defer Minor 3 (missing filename → raw stack trace) — pre-existing behavior, outside the spec's scope — costs an ugly error for a bare `--by-month` with no file.
```

留下的 3 個，它都說是改動前就有的問題。我對照原本的程式，「沒給檔名就噴出一大串錯誤」和「透過 symlink 路徑執行時什麼都不印」確實原本就有。第三個是小數金額的浮點誤差。它說誤差出在原本的 `total()`，但這次新加的 `byMonth` 用同樣的加法，所以也會有同樣的誤差。

整個分支審查通過後，skill 要它刪掉這次的執行紀錄。Claude Code 把這個 `rm -rf` 當成危險操作，先停下來問我，我同意了。

執行這一步，Claude Code 顯示 4 分 20 秒，其中約 50 秒在等我回答 worktree 的選單和刪除的詢問。用量換算約 1.33 美元，其中 Opus 的審查約 0.34 美元。

## 收尾：finishing 讓你選合併、開 PR 或先留著

所有 task 做完後，`finishing-a-development-branch` 先跑一次完整測試，8 個都過，才回報結果並列出選項。回報裡，剛才那四行 `Ruling:` 改寫成了白話，標題是「我自己做的決定，以及改錯的代價」：

![終端機實際輸出：回報分支上的兩個 commit，列出「我自己做的決定，以及改錯的代價」四點，再問要在本機合併、推送並建立 PR，還是先保留分支](term-finish.webp){: w="1123" h="957" }
_四行 Ruling 改寫成白話，再問怎麼處理分支（實際輸出）_

README 寫的是四個選項，多一個「捨棄」。但 v7.0.2 的 [`SKILL.md`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/finishing-a-development-branch/SKILL.md) 只列三個，你要明確說要捨棄，它才會刪掉這些改動。

我回了「1」，選擇在本機合併，它就離開 worktree，回到原本的目錄。這個分支可以直接快轉（fast-forward），合併後它在 main 上重跑測試，8 個都過，再刪掉 worktree 和分支，沒有推送到任何遠端。這一步花 11 秒。

最後的改動是 `expenses.mjs` 新增 23 行、刪掉 3 行，測試新增 47 行、刪掉 1 行，README 新增 11 行。設計文件和計畫也 commit 進了 repo，日後回頭查得到當初為什麼這樣做。我也在終端機自己跑了一次：

![終端機實際輸出：--by-month 印出 2026-11 180 與 2026-12 200，不加參數仍印總計 380，npm test 的 8 個測試全過，git log 由新到舊是修正、功能、設計與計畫、init 四個 commit](term-results.webp){: w="1123" h="1097" }
_我自己在終端機跑的結果（實際輸出）_

## 出問題時，叫 diagnosing-superpowers 讀對話紀錄

如果 skill 該觸發卻沒觸發、AI 不照計畫走，或用量比預期多，可以直接跟它說：

```text
figure out what went wrong with superpowers in this session
```

這會叫出 `diagnosing-superpowers`。依 [README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#when-something-goes-wrong)，它讀這次對話的紀錄，逐行指出發生了什麼。你同意的話，它會把紀錄去掉敏感資訊後打包，附在 bug 回報裡。

## 和 pstack、mattpocock/skills 比：差在誰決定要不要走流程

三套都把開發拆成固定步驟，差別在流程從哪裡開始、由誰往下推：

| | 入口 | 下一步 | 模型 |
| --- | --- | --- | --- |
| Superpowers | 自動 | 自動接 | 依難度 |
| pstack | 指令 | playbook | 依角色 |
| mattpocock | 指令 | 你叫 | 不指定 |

表上的 mattpocock 指 mattpocock/skills。另外兩套的資料取自〈[mattpocock/skills 與 pstack 比較](/posts/mattpocock-skills-vs-pstack/)〉。那篇用的版本是 pstack `0.15.48` 與 mattpocock/skills `1.3.2`。

- **入口**：Superpowers 不用記指令，但要不要走完整流程由它判斷。依 brainstorming 的 `SKILL.md`，你說不用討論、直接做，它就照做；要它先討論，就在請求裡講明。
- **下一步**：Superpowers 的每個 skill 做完會叫下一個。中間停下來問你的地方是釐清需求、核准設計、選執行方式和收尾，這次還多問了要不要開 worktree。pstack 也會自己往下做，但會先挑一份 playbook（針對某類任務寫好的固定步驟）。mattpocock/skills 每一步都由你叫。
- **模型**：Superpowers 的子代理模式依任務難度挑模型，簡單的 task 用便宜的模型，最後的整體審查用最強的。pstack 依角色在設定檔指定，mattpocock/skills 不管模型。
- **產物**：Superpowers 的設計與計畫寫成 repo 裡的檔案，和 mattpocock/skills 一樣能交接。但它沒有 mattpocock/skills 的詞彙表與決策紀錄。
- **規模**：Superpowers 有 15 個 skill，pstack 有 59 個加 22 份 playbook，mattpocock/skills 有 27 個。

三套可以裝在同一個 Claude Code。但 Superpowers 裝在 user 範圍時，hook 會在每個 repo 的每個對話開頭先叫 skill，平常用另外兩套的 repo 也一樣。要不要讓它自己觸發，可以先用 local 範圍裝在一個 repo，跑一個像這篇一樣的小功能，看時間和用量划不划算，再決定要不要裝到 user 範圍。

## 延伸閱讀

- [mattpocock/skills 與 pstack 比較：兩套 skill 該裝哪一套](/posts/mattpocock-skills-vs-pstack/)：另外兩套 skill 的對照。
- [Addy Osmani 的 agent-skills 教學：從 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：另一套開發流程 skill，沒有 hook，要自己下指令。
- [OpenSpec 2.0 教學：從 propose 跑到 archive，看規格怎麼累積](/posts/openspec-claude-code-tutorial/)：封存時把這次的規格合進主規格，文中也和 Superpowers 對照。
- [Compound Engineering 教學：plugin 安裝與「把學到的寫回去」那一步](/posts/compound-engineering-claude-code-tutorial/)：修完 bug 把教訓寫進 `docs/solutions/`，下次規劃先讀。
- [pstack 系列導讀：這套 skill 是什麼、四篇該怎麼讀](/posts/pstack-series-guide/)：四篇照工作流程排。
- [mattpocock/skills 系列導讀：這套 skill 是什麼、六篇該怎麼讀](/posts/mattpocock-skills-series-guide/)：六篇照開發順序排。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：hook 會在沙箱外執行。
- [Superpowers 的 RELEASE-NOTES](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/RELEASE-NOTES.md)：每一版改了什麼。
