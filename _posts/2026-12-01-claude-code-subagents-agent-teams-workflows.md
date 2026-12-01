---
title: "Claude Code 子代理、Agent Teams、動態工作流怎麼選"
description: "Claude Code 有四種在本機讓多個 agent 同時做事的方式：子代理、agent view、Agent Teams 與動態工作流。這篇依官方文件比較它們由誰分工、會不會改到同一個檔案、用量差多少，再依任務告訴你該選哪一種。"
date: 2026-12-01 16:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-code, coding-agent, workflow, comparison, subagents, agent-teams]
media_subpath: /assets/img/posts/claude-code-subagents-agent-teams-workflows/
image:
  path: cover.webp
  alt: "在 Claude Code 裡派多個 agent 時，先看誰來分工，再從四種方式裡挑一種。"
mermaid: true
---

只想把搜尋結果或測試日誌留在主對話外，用子代理就夠了。手上有幾件互不相干的事，可以用 agent view 自己派工。Agent Teams 適合需要共用任務清單的協作，動態工作流則用腳本分批執行或交叉核對結果。

> 我在 macOS 的 Claude Code 2.1.333 確認過文中的指令與旗標。官方文件查閱日期為 2026-12-01（台北時間），參考 [平行執行總覽](https://code.claude.com/docs/en/agents)、[子代理](https://code.claude.com/docs/en/sub-agents)、[agent view](https://code.claude.com/docs/en/agent-view)、[Agent Teams](https://code.claude.com/docs/en/agent-teams)、[動態工作流](https://code.claude.com/docs/en/workflows)和[用量說明](https://code.claude.com/docs/en/costs)。
{: .prompt-info }

## 四種方式怎麼分工？

比較四種做法時，除了看誰派工、怎麼回報，也要看各項工作會不會改到同一個檔案。Git worktree 是同一個儲存庫的另一份工作目錄，讓各個對話能分開改檔。

| 比較項目 | 子代理 | agent view | Agent Teams | 動態工作流 |
| --- | --- | --- | --- | --- |
| 誰派工 | 主對話中的 Claude | 你 | 負責協調的 Claude 對話 | Claude 撰寫的腳本 |
| 誰收結果 | 主對話收到摘要 | 你查看各背景對話的回報 | 主導對話彙整結果 | 腳本收集中間結果，主對話收到最終結果 |
| Agent 怎麼溝通 | 向派工的對話回報，具名子代理也能互傳訊息 | 可透過跨對話訊息交換進度 | 隊員直接互傳訊息，並可共用任務清單 | 腳本把上一階段的結果交給下一階段 |
| 檔案怎麼隔離 | 預設共用工作目錄，可設 `isolation: worktree` | 新派的背景對話通常會在改檔前切到獨立 worktree | 由你分配檔案，一個檔案交給一位隊員 | 在提示中指定分開改檔 |
| 適合的規模 | 每輪幾個小任務 | 幾件能獨立完成的工作 | 從 3 到 5 位隊員開始 | 可安排數十到數百個 agent |
| 功能狀態 | 正式功能 | 研究預覽 | 實驗功能，預設關閉 | 付費方案可用，Pro 須在 `/config` 啟用 |

官方總覽也列了 Projects。它的操作介面在 claude.ai/code 或桌面 App，這裡比較的是本機終端機裡的四種做法。

## 子代理只把摘要帶回主對話

子代理是 Claude 在同一個對話裡派出的助手。它有自己的上下文，也就是這次執行能讀到的資訊。依官方說明，如果你只想知道測試哪裡失敗，原始輸出就可以留在子代理那裡。要查程式碼，可以用內建的唯讀子代理 Explore。

在 `.claude/agents/` 裡新增 Markdown 檔，就能為專案定義子代理。在檔案開頭的設定區（front matter）指定模型和工具，也可以讓子代理在自己的 worktree 執行。

```markdown
---
name: migrator
description: 把指定的元件改寫成 TypeScript，完成後回報改了哪些檔案
tools: Read, Edit, Write, Bash
model: sonnet
isolation: worktree
---
你負責把交給你的 JavaScript 元件改寫成 TypeScript。改完跑型別檢查，回報結果。
```
{: file=".claude/agents/migrator.md" }

如果子代理可能跟其他工作同時改檔，可以設定 `isolation: worktree`。依官方說明，這份 worktree 預設從儲存庫的預設分支建立，所以目前分支上尚未合併的改動可能不在裡面。

- 預設同時執行的子代理達到 20 個時，Claude 透過 Agent 工具再派一個會失敗。可用 `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` 調整上限。啟用 ultracode 的對話不受這項上限限制。
- 子代理也能再派子代理，預設最多三層，從主對話往下算。可用 `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` 調整層數。
- `/subtask` 會建立 fork，也就是繼承完整對話的子代理。它能沿用主對話的 prompt cache（重複輸入的快取），需要同樣背景時可以少花一些 token。

想找子代理的設定檔，在對話裡用 `/agents` 看路徑。要查看背景對話，則在終端機執行下一節的 `claude agents`。

## 在 agent view 查看自己派的工作

agent view 把背景對話列在同一個畫面。每個對話都能在你關閉終端機後繼續跑，你可以等到它需要你回覆時再接手。電腦睡眠時，對話會保留，關機後執行就會停止。

從終端機啟動一個背景對話，再打開 agent view 查看進度。

```bash
claude --bg --name "flaky-test-fix" "找出 test/api 裡偶爾失敗的測試並修好"
claude agents
```

已有對話要繼續跑，可以用 `/bg` 把它移到背景。它會留在原本的工作目錄。

依官方說明，新派的背景對話在 Git 儲存庫裡改檔時，通常會先切到獨立 worktree。從 agent view 或用 `--bg` 派工都適用，worktree 放在 `.claude/worktrees/` 底下。如果新對話一開始就在 worktree 裡，就會沿用那份。

背景對話派出的子代理也會沿用同一個工作目錄。想讓子代理各自改檔時，就替它們另外設定隔離。

背景對話在 Claude 自動建立的 worktree 裡改了檔，收尾時預設會提交變更。如果有遠端儲存庫，Claude 會對自己的任務分支做一般推送，必要時開草稿 PR。合併由你另外處理。

若要自行提交或推送，可以在任務、`CLAUDE.md` 或記憶裡寫清楚。

從 agent view 刪除對話時，Claude 建立的 worktree 可能會連同未提交的改動一起刪除。要留的改動先提交。有些情況還得先推送，例如 worktree 裡有未推送的提交時，Claude Code 會拒絕刪除這個對話。

## Agent Teams 讓隊員共用任務清單

Agent Teams 由一個主導對話（lead）派工和彙整結果。每位隊員（teammate）都是獨立的 Claude Code 對話，有自己的上下文，也能直接傳訊息給其他隊員。有任務工具的隊員還能從共用清單認領工作。

依官方說明，可以把程式碼審查分給不同隊員，再讓他們對照發現。遇到一個有幾種可能原因的 bug，也能讓隊員各驗證一個假設，彼此檢查證據。開發新功能時，則可以按模組或按前端、後端與測試分工。

這項功能預設關閉。要啟用，在 `settings.json` 的 `env` 加入下列設定。

```json
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS": "1"
  }
}
```

啟用後，可以直接請 Claude 組隊，例如「組一個三人小隊，讓隊員各查一個可能原因」。

- 隊員共用工作目錄。同時改同一個檔案可能蓋掉彼此的改動，所以派工時要說清楚各自負責哪些檔案。
- 啟用 Agent Teams 後，Claude 替子代理取名時，就會把它當成隊員啟動。即使你沒要求組隊，也可能開出團隊。
- 這時子代理設定檔裡的 `isolation: worktree` 不會生效，隊員會直接改主對話的工作目錄。只有 fork，或 Claude 派工時直接帶上 `isolation`，才會照一般子代理啟動。
- 隊員只能在互動模式啟動。用 `/resume` 回到舊對話時，原本在同一個程序裡跑的隊員不會跟著恢復。
- 一個對話最多有一個團隊。只有主導對話能新增隊員。

要依序完成、反覆改同一個檔案，或彼此相依太多的工作，依官方說明，用單一對話或依序派子代理比較省事。

## 動態工作流用腳本安排批次任務

Claude 會依你交代的任務寫一支 JavaScript 腳本，在背景派出子代理。腳本保留中間結果，主對話只收到最終輸出。像是要遷移幾百個元件，或請另一批 agent 核對第一批的發現，就可以把這些步驟寫進同一支腳本。

在互動式對話裡，可在提示中加上 `ultracode` 請 Claude 建立工作流。

```text
ultracode: 檢查 src/routes/ 底下每個 API 端點，有沒有漏掉權限檢查
```

啟動後，用 `/workflows` 看目前進到哪個階段、已有幾個 agent 完成。想先看現成的工作流，可以試內建的 `/deep-research`。它會分頭搜尋、核對來源，再產生附出處的報告。

工作流文件沒有列出替 agent 設定 worktree 的選項。若要平行修改檔案，官方範例會在提示裡指定讓每個 agent 在獨立副本中修改。需要隔離時，要把這個要求交代清楚。

- 預設最多同時跑 16 個 agent，實際也受可用 CPU 數限制。一次執行最多派出 1,000 個。
- 執行中，工作流只會因權限提示或符合條件的用量限制而自行暫停。若你要先看完一個階段的結果才放行，就把各階段分開跑。
- 要接續已停止的工作流，可以在同一個對話請 Claude 用原腳本重啟。符合條件的已完成結果可以沿用，停止時還在跑的 agent 會重跑。

## 一件工作適合用哪一種方式？

如果兩件事得先後完成，或要來回修改同一個檔案，先留在主對話。可以各自進行時，再看你要不要自己派工，以及 Claude 需要用什麼方式協調。

```mermaid
flowchart TD
  A{工作能分開做嗎？} -->|否| B[主對話]
  A -->|能| C{你要自己派工？}
  C -->|是| D[agent view]
  C -->|否| E{要共用任務清單？}
  E -->|要| F[Agent Teams]
  E -->|不用| G{要分批或交叉核對？}
  G -->|要| H[動態工作流]
  G -->|不用| I[子代理]
```

| 任務 | 建議 | 原因 |
| --- | --- | --- |
| 找出某個函式的所有呼叫位置 | 子代理（Explore） | 只需回傳位置，搜尋過程可以留在子代理的上下文裡 |
| 同時修三個互不相干的 bug | agent view | 三件事可以各自驗收，新派的對話預設分開改檔 |
| 追查有三種可能原因的線上錯誤 | Agent Teams | 讓隊員各驗一個假設，再互相檢查證據 |
| 遷移幾百個檔案 | 動態工作流 | 由腳本分批處理，逐批驗證 |
| 小幅改動，過程中需要你反覆確認 | 主對話 | 可以直接來回確認，省去交接 |

## 多開 agent 會消耗多少用量？

各個 agent 的請求都會計入你的用量。平行執行通常會讓額度消耗得更快，實際用了多少 token 還得看模型和任務內容。

| 方式 | 依官方說明的用量 | 怎麼省 |
| --- | --- | --- |
| 子代理 | 每個子代理各自送出請求 | 簡單工作可指定 `model: haiku`，要沿用完整對話可用 fork |
| agent view | 十個背景對話同時跑，消耗額度的速度約是單個的十倍 | 只把能各自完成的任務分開跑 |
| Agent Teams | 隊員都在 plan mode（先規劃、暫不改檔）時，整隊約用掉單一普通對話的 7 倍 token | 用 Sonnet，從小團隊開始，做完就關閉隊員 |
| 動態工作流 | 一次執行可能比在主對話處理同一件事用掉更多 token | 先用一個目錄試跑，在 `/workflows` 看各個 agent 的用量 |

預設情況下，工作流安排超過 25 個 agent，或估計會用超過 150 萬 token，進度列就會顯示 `Large workflow`。看到提示後，仍可在 `/workflows` 自行決定要不要停止。

開啟 `/effort ultracode` 後，Claude 會在這個對話中自行判斷哪些任務要用工作流。此時畫面不會顯示 `Large workflow` 提示，訂閱額度也可能更快用完。回到日常工作時，可用 `/effort ultracode off` 關閉。

## 第一次可以從測試日誌開始

我建議先把一份測試日誌交給子代理。在 Claude Code 裡輸入下面這句，主對話只會收到第一個失敗的測試和出錯位置。

```text
用子代理讀 test.log，只回報第一個失敗的測試名稱和出錯的檔案與行號
```

## 延伸閱讀

- 其他 Claude Code 設定怎麼分層。[Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)
- 手動開 worktree，讓各個對話分開改檔。[git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)
- 在同一個終端機管理 Claude Code、Codex 等工具。[herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)
