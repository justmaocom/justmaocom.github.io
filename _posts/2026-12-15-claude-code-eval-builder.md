---
title: "Claude Code /eval-builder 實測：11 個舊 bug 抓到 10 個"
description: "/eval-builder 用 repo 過去的 PR 測試 /code-review。我在 Hono 查了約 70 條線索，收進 11 個 bug PR，審查抓到 10 個。整理建測試集卡住的地方、雜訊怎麼標、花了多少，以及 REVIEW.md 為什麼還不能調。"
date: 2026-12-15 09:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-code, coding-agent, code-review, eval-builder, testing]
media_subpath: /assets/img/posts/claude-code-eval-builder/
image:
  path: cover.webp
  alt: "拿 Hono 的 11 個舊 bug 考 /code-review，抓到 10 個，建測試集最費工。"
mermaid: true
faq:
  - question: "/eval-builder 怎麼計費？"
    answer: "要有 Claude 訂閱，不支援 API key。建測試集和執行 eval 都算進方案用量，用完後若有開啟額外用量，會接著扣。CLI 列的金額是換算成 API 價格的數字。"
  - question: "測試集要多大才能開始調 REVIEW.md？"
    answer: "官方建議至少 20 個引入 bug 的 PR，加上一樣多的健康 PR。我在 Hono 收進 11 個時，CLI 估的 Recall 範圍是 62% 到 98%，還分不出規則的效果。"
  - question: "跑一次 eval 要多久、花多少？"
    answer: "我的測試集有 22 個 PR，各審 3 次共 66 次審查，跑了約 23 分鐘，CLI 列的花費是 $25.45。單價隨 PR 大小變動，這次每次審查約 $0.39。"
  - question: "改了 REVIEW.md，為什麼 /code-review 沒有照做？"
    answer: "本地 /code-review 從 v2.1.333 起，讀的是 origin 預設分支上的 REVIEW.md。規則要合併進預設分支，fetch 之後才會生效。"
  - question: "find 找不到 PR 時怎麼辦？"
    answer: "PR 若合進已刪除的 v5、next 這類分支，find 會找不到。在本機建一個分支指到那次 merge 的第二個 parent，再讓 find 改查這個分支。"
---

我用 `/eval-builder` 拿 Hono 的 11 個舊 bug 考 `/code-review`，它抓到 10 個。真正費工的是建測試集：約 70 條線索只留下 11 個看 diff 就找得到的 bug，其他多半早在線索指向的 PR 之前就存在。官方建議至少 20 個 bug PR 再開始調 `REVIEW.md`，我還差 9 個。

> 我在 2026-12-15（台北時間）用 macOS 上的 Claude Code 2.1.347 實測，審查與評分都用 Opus 5.5。測試的是 TypeScript Web 框架 honojs/hono（main 在 `aa9467bc`）。金額是 CLI 換算的 API 價格，實際扣的是方案用量。
{: .prompt-info }

## /eval-builder 量的是什麼

`/eval-builder` 用 repo 過去的 PR 測試 `/code-review`，看後來被修掉的 bug 當初抓不抓得到。依官方文件，它目前是公開 beta，用來找出審查漏掉的 bug，再幫你寫 `REVIEW.md` 規則補上。`REVIEW.md` 是只給審查用的規則檔，`CLAUDE.md` 則是每個任務都會讀的專案指示。

測試集裡有兩種 PR。bug PR 當初引入的 bug 後來被修掉了，每個 bug 寫成一筆預期發現。健康 PR 的大小、改動區域與時間都和 bug PR 相近，但沒有已知的 bug，用來量審查會不會亂報。

`/code-review` 照 PR 合併當時的程式碼審查，預設每個 PR 用 high effort（讓模型多花功夫思考的設定，從 low 到 max 分幾檔）審三次。接著由評分模型（judge）比對留言和預期發現，這個模型預設和審查用的相同。最後算出兩個數字：

- Recall：預期發現抓到幾個。三次審查裡超過一半把它列為 important（審查留言的嚴重度之一，表示值得處理的問題），才算抓到。
- Noise：審查一個健康 PR 平均留幾則留言。你標成真 bug 的留言不算在內。

Recall 只認 important，nit（無傷大雅的小問題）不算。依官方文件，Opus 5.5 在 `max` 以下的 effort，本來就不顯示 nit 與改動前就有的 bug。

## 使用條件

| 條件 | 要求 |
| :- | :- |
| 方案 | Claude 訂閱，不支援 API key |
| 版本 | Claude Code v2.1.346 以上 |
| 遙測 | 保持開啟 |
| repo | 完整 clone，歷史裡有修正或 revert（撤回先前改動的 commit） |
| 模型 | Opus 5 以外，例如 Opus 5.5 |

設了 `ANTHROPIC_API_KEY` 的話，要先拿掉再啟動 Claude Code。`DISABLE_TELEMETRY` 這類關閉遙測的變數也要拿掉，否則 `/eval-builder` 無法使用。訂閱方案的組織若啟用了 HIPAA，也不能用。

## 從 /eval-builder 開始

在 repo 裡啟動 Claude Code，第一次開要先信任這個資料夾，然後輸入：

```text
/eval-builder
```

Claude 會先問事故紀錄放在哪裡，可以選 PagerDuty、ServiceNow、檔案，或只用 git。Hono 沒有對外的事故紀錄，我選只用 git。

之後每一步都用選單問你：存不存測試集、要不要執行、要不要標註。你選了之後，Claude 才去跑對應的 `claude code-review eval` 指令。下文列的指令都是它在背後跑的，想自己查也可以直接執行。

## 四個步驟

官方文件把流程分成四段：建測試集、執行 eval、擴大測試集、調整 `REVIEW.md`。第一輪最多只找三個 bug PR，各配一個相近的健康 PR。

```mermaid
flowchart TD
  A["建測試集"] --> B["執行 eval"]
  B --> C{"bug PR 有 20 個?"}
  C -->|還沒| D["擴大測試集"]
  D --> B
  C -->|有| E["開始調 REVIEW.md"]
  class E pass
```

官方建議至少 20 個 bug PR，健康 PR 一樣多。到了 20 個，eval 會留大約三分之一當最終檢查，你只看得到那部分的總分。

改 `REVIEW.md` 前要先跑兩次，看同樣的設定分數會差多少。之後比較時，Claude 會說分數變化是否「more than chance」，並建議要不要留下規則。調規則的這段期間，官方建議關掉自動更新，模型與測試集也不要換。

## 找線索容易，證明 bug 難

建測試集時，`/eval-builder` 背後呼叫的是 `claude code-review eval find`。不帶參數時，它列出 git 歷史裡的 revert 與修正，以及各自指回的較早改動：

```bash
claude code-review eval find
```

要追查某個修正修掉的 bug 是哪個 PR 引入的，或取得該 PR 審查時用的 base（改動前的程式碼）與 head（改動後的程式碼），用這兩個指令：

```bash
claude code-review eval find --trace <修正的 PR 號碼或 commit>
claude code-review eval find --resolve <PR 號碼>
```

`find` 指出的 PR 只是線索。我只看 2026-06-01 之後才修掉的 bug，因為更早的修正可能已在模型的訓練資料裡，分數會偏高。三輪下來查了約 70 條線索，只收進 11 個 bug PR。

每條線索要過三關：bug 在 PR 的 head 有、base 沒有；使用者真的會碰到；審查者看 diff 就找得到。像 #5556 確實引入了回歸（原本正常的功能壞掉），但它是 149 行的 router 重寫，找不到看得出問題的那一行，所以不收。這也表示，這篇的 Recall 量的是看得出來的 bug。

```mermaid
flowchart TD
  A["修正或 revert"] --> B["find --trace 找疑似 PR"]
  B --> C{"base 無、head 有?"}
  C -->|否| X["剔除：之前就存在"]
  C -->|是| D{"使用者會碰到?"}
  D -->|否| Y["剔除：影響太小"]
  D -->|是| F{"看 diff 找得到?"}
  F -->|否| Z["剔除：審查者看不出來"]
  F -->|是| E["收進測試集"]
  class E pass
  class X,Y,Z fail
```

最常見的是第一關沒過：bug 在疑似 PR 之前就存在。例如我一開始用 `git blame`（查每一行最後是誰改的）列的線索裡，#5732 的修正指向 #5541。查下去，那個條件在 #5541 之前就有，#5541 只是在旁邊加了一個分支、換了行，blame 才指到它。

bug PR 收好之後，每個都要配一個健康 PR，用 `--controls-for` 找。它列出大小與時間相近、之後沒被修正或 revert 指到的 PR：

```bash
claude code-review eval find --controls-for <bug PR 的號碼>
```

在 Hono 上，候選多半是 chore、測試或安全修正的 merge，要一個個看 diff 再挑。看 diff 時也可能挖到 bug。候選 #3413 在特定設定下每個請求都回 500，後來由 #5147 修掉，我就改把它列成 bug PR。

## PR 合進其他分支時，find 追不到

Hono 的大改動先合進 `v5`、`next` 這類分支，再整批合進 main，之後分支就刪了。這時 `find --resolve` 找不到 PR：

```text
No commit on origin/main names pull request 4291. It may have been merged by rebase (give FIRST..LAST), or into another branch (name it with --branch, or give one of its commits if it later merged here).
```

改給 commit 也不行，CLI 會把整個 merge 當成一個 PR。解法是在本機建一個分支，指到那次 merge 的第二個 parent，再用 `--branch` 指定：

```bash
git branch eval-v5 <merge commit>^2
claude code-review eval find --branch eval-v5 --resolve <PR 號碼>
```

這個分支只在本機，不用 push。後面會講到的 #5657，就是這樣才拿到 base 與 head。

## 第一次執行：先每個 PR 審一次

第一輪存了 3 個 bug PR 和 3 個健康 PR。測試集大的時候，可以先用 `run --sample 6` 只審 6 個案例，看一次審查要花多少。

我的測試集本來就只有 6 個 PR，所以 `show` 建議每個 PR 只審 1 次。做法是在 `.claude/code-review/eval/config.yaml` 改這一行：

```yaml
reps: 1
```

三個都抓到，6 次審查花了 $1.59：

```text
Recall      3 of 3 findings caught
Noise       5.0 comments per review of a healthy PR, 1.3 of them important (4 important not labelled yet: see "show --extras", then "label")
Margin      recall could be 44% to 100% with 3 findings. About 20 bug PRs is a good size to tune on
Cost        $1.59 for 6 reviews on claude-opus-5-5
Reviews     one per PR. For steadier scores, set reps: 3 in config.yaml
```

Margin 那行說，只有 3 個發現時，Recall 可能落在 44% 到 100%，所以這次只確認了流程跑得通。之後把審查次數改回 3，下一次執行開頭就提醒兩次的設定不同：

```text
Unlike the run that it will be compared with in: reps. The two can't show what REVIEW.md does.
```

## 擴大到 11 個 bug PR

第二、三輪再加 8 個 bug PR 和 8 個健康 PR，一共 22 個 PR，每個審 3 次：

```text
Run 2026-12-15T04-32-01Z: 22 of 22 cases scored
Recall      10 of 11 findings caught
Noise       4.6 comments per review of a healthy PR, 1.0 of them important (34 important not labelled yet: see "show --extras", then "label")
            Each PR is reviewed 3 times, so the same unlabelled comment can count 3 times. Treat the scores as a baseline to improve on.
Comments    5.3 per review
Margin      recall could be 62% to 98% with 11 findings. About 20 bug PRs is a good size to tune on
Cost        $25.45 for 66 reviews on claude-opus-5-5
REVIEW.md   none in this repo, so the reviews ran without one
```

抓到的包括 serve-static 漏查改寫後的路徑，以及 CORS 照抄任何 Origin。我抽查了評分模型對前者的比對：三次審查都把它列為 important，講的原因也和預期發現相同。

漏掉的是 #5657，它新增 `hono/jsx/signal`，改了 12 個檔案、2607 行。它的 bug 是：在元件外建立的 signal，在伺服器上是所有請求共用的物件，渲染時寫入的值會留給下一個請求。用 `show` 看這個案例：

```bash
claude code-review eval show pr-5657
```

```text
Raised in 0 of 3 reviews, as important in 0. To count as caught, it must be raised as important in 2 of 3.
```

三次審查各提了 6 到 8 則意見，都在講 signal 的實作細節，沒有一則提到共用狀態。同類的 #4662 卻被抓到了，它讓同時進行的 SSR（伺服器端渲染）請求讀到彼此的 context。我推測是 PR 太大，審查沒退一步看伺服器上的共用狀態。

## 標註雜訊：不值得提的照樣算雜訊

健康 PR 上對不上任何預期發現的 important 留言，eval 叫它 extra。它可能是沒人記錄的真 bug，也可能只是雜訊，由你標註：

```bash
claude code-review eval show --extras
claude code-review eval label real <id>
claude code-review eval label not_worth_raising <id>
```

這次有 34 則 important 沒標，同一則留言可能因為審了 3 次被算 3 次。Claude 把講同一件事的留言合併，逐條給看法，第一批我照它的看法標，第二批自己判斷。最後 2 件事（4 則留言）標成 real，30 則標成不值得提。

標成 real 的例子：cache 的 `vary` 寫成陣列、其中一項含逗號時，審查說每個 GET 都會回 500。不值得提的多半是文件寫明的設計、罕見設定或使用者誤用，還有 v5 刻意的破壞性變更。

標完後的 Noise：

```text
Noise       4.5 comments per review of a healthy PR, 0.9 of them important (4 marked real and not counted, 30 marked not worth raising)
```

只有標成 real 的留言會從 Noise 扣掉，所以 important 只從 1.0 降到 0.9。標成不值得提不會讓數字變好看，只是確認這些留言就是雜訊。

## Margin 與 Chance：什麼時候能調 REVIEW.md

回到第二次執行，11 個發現時，Margin 那行說 Recall 可能落在 62% 到 98%。這時加一條規則，就算多抓到一兩個，也分不出是規則有效還是運氣。

比較輸出裡還有一行 Chance，要先跑兩次什麼都不改的 eval 才會有數字。在那之前，它顯示還沒量：

```text
Chance      not measured for these cases. Two runs with nothing changed measure it
```

測試集只要加了案例，這兩次就得重跑。而 Hono 在 2026-06 之後的修正已經大致查完，要湊到 20 個，只能放寬到更早的修正，接受分數可能偏高。

## REVIEW.md 要合併進預設分支才生效

等測試集夠大、規則也寫好了，官方文件的步驟是把規則加進 repo 根目錄的 `REVIEW.md`，再重跑 eval。但這份步驟到最後一步才提到：要讓 `/code-review` 照著做，得把 `REVIEW.md` 合併進預設分支。

原因是本地 `/code-review` 從 v2.1.333 起，讀的是 origin 預設分支上的 `REVIEW.md`，以最後一次 fetch 為準。託管的 Code Review 服務也讀 base 或預設分支上的版本，不讀 PR 自己改的那份。不過它跑的是自己的審查，eval 的分數只代表 `/code-review` 指令。

## 花了多少

| 執行 | PR | 審查次數 | 花費 |
| :- | -: | -: | -: |
| 第一次 | 6 | 6 | $1.59 |
| 第二次 | 22 | 66 | $25.45 |

第二次同時跑 4 個審查，約 23 分鐘跑完。`show` 用第一次的單價 $0.27 估這次約 $17.50，實際單價卻是 $0.39。差在新加的案例有大 PR，#5657 就有 2607 行。

CLI 列的金額是換算成 API 價格的數字，訂閱方案扣的是用量：

```text
With a Claude subscription, eval runs count toward your plan's usage, then toward usage credits if you have them on. The dollar amounts are what they would cost at API prices.
```

每次執行預設的花費上限是 $100，超過會問要不要繼續，可以用 `--max-cost` 改。建測試集時查線索也算進方案用量，但 CLI 只列執行 eval 的花費。

## 常見問題

**/eval-builder 怎麼計費？**

要有 Claude 訂閱，不支援 API key。建測試集和執行 eval 都算進方案用量，用完後若有開啟額外用量，會接著扣。CLI 列的金額是換算成 API 價格的數字。

**測試集要多大才能開始調 REVIEW.md？**

官方建議至少 20 個引入 bug 的 PR，加上一樣多的健康 PR。我在 Hono 收進 11 個時，CLI 估的 Recall 範圍是 62% 到 98%，還分不出規則的效果。

**跑一次 eval 要多久、花多少？**

我的測試集有 22 個 PR，各審 3 次共 66 次審查，跑了約 23 分鐘，CLI 列的花費是 $25.45。單價隨 PR 大小變動，這次每次審查約 $0.39。

**改了 REVIEW.md，為什麼 /code-review 沒有照做？**

本地 /code-review 從 v2.1.333 起，讀的是 origin 預設分支上的 REVIEW.md。規則要合併進預設分支，fetch 之後才會生效。

**find 找不到 PR 時怎麼辦？**

PR 若合進已刪除的 v5、next 這類分支，find 會找不到。在本機建一個分支指到那次 merge 的第二個 parent，再讓 find 改查這個分支。

## 延伸閱讀

- [Test and tune code review with /eval-builder](https://code.claude.com/docs/en/eval-builder)：使用條件、四個步驟與 Recall、Noise 的定義。
- [Review locally with /code-review](https://code.claude.com/docs/en/code-review-local)：本地審查讀哪一份 `REVIEW.md`，以及嚴重度的分級。
- [Customize Code Review](https://code.claude.com/docs/en/code-review-customize)：`REVIEW.md` 與 `CLAUDE.md` 的分工。
- [honojs/hono](https://github.com/honojs/hono)：這次測試用的 repo。
- [用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)：CI 上的固定規則、AI 推理與人工核准怎麼分工。
- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：hooks、沙箱、plugin 與 worktree。
