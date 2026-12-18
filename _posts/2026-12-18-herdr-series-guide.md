---
title: "herdr 系列導讀：五篇各講什麼、該從哪篇讀起"
description: "herdr 是在終端機同時管理多個 coding agent 的開源工具。本站五篇分別講終端機版、桌面 App、三個工具的比較、plugin 與 agent skill，這篇整理各篇重點，並依你的情況建議從哪篇讀起。"
date: 2026-12-18 09:00:00 +0800
categories: [AI, 軟體開發]
tags: [coding-agent, workflow, claude-code, codex, herdr]
media_subpath: /assets/img/posts/herdr-series-guide/
image:
  path: cover.webp
  alt: "五篇不必照順序讀：先挑終端機版或桌面 App 上手，再依需要看比較、plugin 或 agent skill。"
mermaid: true
faq:
  - question: "herdr 要付費嗎？"
    answer: "不用。Herdr TUI 和桌面 App 都可以免費使用，並以 Apache 2.0 授權開源。"
  - question: "Herdr TUI 和桌面 App 可以一起用嗎？"
    answer: "兩個可以裝在同一台電腦上，但不共用 agent。在其中一個啟動的 agent，不會出現在另一個裡。"
  - question: "herdr 支援哪些 coding agent？"
    answer: "依官方文件，支援 Claude Code、Codex、Cursor Agent CLI、GitHub Copilot CLI、OpenCode 等。完整清單在官方文件的 Agents 頁。"
  - question: "關掉終端機，herdr 裡的 agent 會停嗎？"
    answer: "不會。agent 在背景的 server 裡繼續跑，再輸入 herdr 就能接回。但 server 或電腦重開時，原本的程式都會結束，herdr 會恢復版面，裝了整合才接得回原本的對話。"
  - question: "一定要裝 herdr 的 agent skill 嗎？"
    answer: "不一定。在 herdr 裡，Claude Code 沒裝 skill，讀完 herdr --help 也會開 pane。我仍選擇全域安裝，因為在 herdr 外沒裝 skill 的那次測試中，它分割了我正在用的 session 裡的 pane。"
---

搜尋 herdr 這個管理多個 AI agent 的工具時，你可能會點進本站五篇 herdr 文章中的任一篇，但不一定是最該先讀的那篇。herdr 有終端機版和桌面 App 兩個程式，五篇裡只有一篇講桌面 App，其餘四篇都講終端機版。這篇整理五篇各講什麼，再依你想怎麼用 herdr，建議從哪篇讀起。

> herdr 系列｜導讀
>
> - 從頭開始：[herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)
>
> 講終端機版的四篇都以 herdr [`0.9.5`](https://github.com/herdrdev/herdr/releases/tag/v0.9.5) 為準。我在 2026-12-18 確認，它仍是 GitHub 上最新的 release。桌面 App 那篇依 herdr-app `v0.1.15` 的官方文件寫成。App 之後還有更新，操作以[官方 README](https://github.com/herdrdev/herdr-app) 為準。
{: .prompt-info }

## herdr 是什麼

herdr 讓你在同一個地方跑好幾個 coding agent（會自己改檔、跑指令的 AI），並標出哪一個停下來在等你。它由 GitHub 上的 [herdrdev](https://github.com/herdrdev) 組織開發，以 Apache 2.0 授權開源，可以免費使用。

依 README，herdr 管的是終端機，沒有另外包一層程式來取代 agent，所以你可以照平常的方式啟動 Claude Code、Codex 或 OpenCode。

herdr.dev 上有兩個名字很像的程式：

- **Herdr TUI**：也就是終端機版，指令是 `herdr`，整個介面都在終端機裡。原始碼在 [herdrdev/herdr](https://github.com/herdrdev/herdr)，本站有四篇講它。
- **Herdr 桌面 App**：程式名稱是 herdr-app，有自己的視窗，由背景的 herdr-core 執行 agent。原始碼在 [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)，本站有一篇講它。

依官方 FAQ，兩個程式不共用 agent，在一邊啟動的 agent，另一邊看不到。所以我建議挑一個當主力，不然兩邊各開幾個，又得來回切換才知道誰在等你。我平常用的是 Herdr TUI。

## 適合誰、不適合誰

我會建議在這幾種情況下用 Herdr TUI：

- 同時跑好幾個 agent，常漏看哪個正在等你允許寫檔。
- 常用 SSH 連到遠端，想關掉終端機或斷線後讓 agent 繼續跑。
- 想讓 Claude Code 自己開分割畫面（pane）跑測試，或把審查交給另一個 agent。

下面這些情況，我覺得不一定要用：

- **只跑一兩個 agent，切換起來還順手**：我這時會直接用 tmux 讓 agent 在背景跑，再用 git worktree 替每個 agent 開一個工作目錄。
- **最需要在工具裡看程式碼差異（diff）**：Herdr TUI 沒有內建 diff，得另外裝第三方 plugin（外掛）reviewr。我建議先讀它安裝時會執行的 build 腳本，再決定要不要裝。

## 五篇各講什麼

兩篇入門擇一讀就好，看你要用終端機版還是桌面 App。還在挑終端機工具，可以直接跳到比較文。

![五篇分成四段：上手、比較、加功能、交給 agent](series-map.webp){: w="800" h="450" }

### herdr 入門：在終端機同時跑多個 AI，找出卡住的那個

第一次用終端機版，跟著這篇做一次：

- 用 brew 或 mise 安裝。
- 每個 worktree 各開一個工作區（workspace），在 pane 裡啟動 agent。
- 從側欄找出卡住的 agent。
- 離開畫面，讓 agent 在背景繼續跑，之後再接回來。

讀的時候留意兩件事。通知預設是關的，agent 停下來時不會跳出提醒。

另外，herdr 沒見過的提示畫面，側欄可能先顯示成 idle（閒置），而不是 blocked（在等你回答）。所以看到 idle，也要先點進去看清楚，再決定要不要按允許。

→ [herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)

### Herdr 桌面 App 入門：用 space 與分頁管理多個 AI

想用手機查看 agent，要先看這篇。手機 App 透過 SSH 連到 herdr-core，連不到 Herdr TUI。

我依官方文件整理了 App 由大到小的三層：space 通常是一個 repo，分頁是其中一件工作，pane 是分頁裡的一格終端機。也說明了關掉視窗後，herdr-core 怎麼讓 agent 繼續跑。App 預設會傳送使用統計，文中列了三種關閉方式。

→ [Herdr 桌面 App 入門：用 space 與分頁管理多個 AI](/posts/herdr-app-desktop-manage-ai-agents/)

### herdr vs Claude Squad vs AoE：多 agent 終端機實測比較

我用 Claude Code 比較了三個終端機工具，想知道：

- 哪個工具看得出 agent 在等我允許寫檔？
- 背景程序停掉後，能不能接回原本的對話？
- 刪除 session 時，分支還在嗎？

| | herdr | Claude<br>Squad | AoE |
| --- | --- | --- | --- |
| 等你允許 | 紅點 | 綠點 | Waiting |
| 接回對話 | 要裝整合 | 接不回 | 接得回 |
| 刪 session | 留分支 | 刪分支 | 留分支 |

我讓 Claude Code 停在寫檔的權限提示上，Claude Squad 亮的綠點跟做完時一樣，看不出 agent 在等我。Agent of Empires（AoE）會問你要不要替 Claude Code 裝 hook，也就是特定事件發生時自動執行的指令。我同意之後，AoE 會在預覽區上方的資訊欄顯示 `Waiting`，但視窗太窄時這一欄不會出現。

herdr 的 Claude Code 整合也是一支 hook，會把對話 ID 回報給 herdr，所以要先裝好，背景程序重開後才接得回對話。Claude Squad 刪掉的，是它替這個 session 新建的分支。

→ [herdr vs Claude Squad vs AoE：多 agent 終端機實測比較](/posts/herdr-vs-claude-squad/)

### herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本

reviewr 是第三方 plugin，補上 herdr 沒有的 diff。我用 herdr 建立 worktree 時，它自動開在 agent 旁邊。我在 diff 上留言，按 `s` 把留言貼進 Claude Code 的輸入框，再按 `Enter` 才送出。

安裝預覽把 build 寫成一行 `bash herdr/install.sh`，沒有展開腳本的內容。但我同意安裝後，這一行下載了 11.8 MB 的執行檔，還在 `~/.local/bin` 建了連結。解除安裝後連結還在，所以文末列了我裝第三方 plugin 前會先檢查的地方。

→ [herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本](/posts/herdr-plugins/)

### herdr agent skill 實測：沒裝也開 pane，herdr 外這次才停手

herdr 附了一份官方 skill，是教 agent 下 herdr 指令的說明檔。我想知道 Claude Code 要不要裝它，才會自己開 pane、跑測試、等 Codex 審完程式碼。結果在 herdr 的 pane 裡，沒裝的 Claude Code 讀完 `herdr --help` 也全做到了。

接著我在 herdr 外的一般終端機啟動 Claude Code，同樣請它開 pane，裝和沒裝 skill 各測一次。沒裝的那次，它找到我平常用、還開著的 herdr session，分割了另一個專案的 pane。裝了的那次，它停下來說自己不在 herdr 裡。

我因此把這份 skill 裝在全域，每個專案都能用。

→ [herdr agent skill 實測：沒裝也開 pane，herdr 外這次才停手](/posts/herdr-agent-skill/)

## 依你的情況選起點

```mermaid
flowchart LR
  A{想怎麼用？} -->|桌面或手機| D[桌面 App 入門]
  A -->|還在挑工具| C[三工具比較]
  A -->|終端機| B{想做什麼？}
  B -->|安裝或接回對話| T[herdr 入門]
  B -->|審 agent 的 diff| P[plugin 實測]
  B -->|讓 agent 開 pane| S[agent skill 實測]
```

碰到特定問題，可以直接跳到對應章節：

- [側欄顯示 idle，能不能按允許？](/posts/herdr-run-multiple-ai-agents/#idle-不代表可以核准)
- [關掉終端機或 SSH 斷線後，怎麼接回 session？](/posts/herdr-run-multiple-ai-agents/#步驟-6離開再接回來)
- [想在重開機後接回 Claude Code 對話，要先裝什麼？](/posts/herdr-run-multiple-ai-agents/#步驟-4在-pane-裡啟動-agent)
- [怎麼用手機查看 agent？](/posts/herdr-app-desktop-manage-ai-agents/#用手機查看)
- [怎麼關掉桌面 App 的使用統計？](/posts/herdr-app-desktop-manage-ai-agents/#遙測預設開啟三種關法)
- [解除安裝 reviewr 後，哪些檔案和連結還在？](/posts/herdr-plugins/#解除安裝後連結和安裝目錄都還在)

還拿不定主意，就從 herdr 入門開始。裝好之後開兩個 agent，讓 Claude Code 停在寫檔的權限提示上，看側欄是不是亮紅點。

## 常見問題

**herdr 要付費嗎？**

不用。Herdr TUI 和桌面 App 都可以免費使用，並以 Apache 2.0 授權開源。

**Herdr TUI 和桌面 App 可以一起用嗎？**

兩個可以裝在同一台電腦上，但不共用 agent。在其中一個啟動的 agent，不會出現在另一個裡。

**herdr 支援哪些 coding agent？**

依官方文件，支援 Claude Code、Codex、Cursor Agent CLI、GitHub Copilot CLI、OpenCode 等。完整清單在官方文件的 Agents 頁。

**關掉終端機，herdr 裡的 agent 會停嗎？**

不會。agent 在背景的 server 裡繼續跑，再輸入 `herdr` 就能接回。但 server 或電腦重開時，原本的程式都會結束，herdr 會恢復版面，裝了整合才接得回原本的對話。

**一定要裝 herdr 的 agent skill 嗎？**

不一定。在 herdr 裡，Claude Code 沒裝 skill，讀完 `herdr --help` 也會開 pane。我仍選擇全域安裝，因為在 herdr 外沒裝 skill 的那次測試中，它分割了我正在用的 session 裡的 pane。

## 延伸閱讀

- [git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)：讓每個 agent 在自己的工作目錄裡改檔。
- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：在 pane 裡跑的 Claude Code 怎麼設定。
- [Claude Code 子代理、Agent Teams、動態工作流怎麼選](/posts/claude-code-subagents-agent-teams-workflows/)：不開多個 pane，讓 Claude Code 自己分工的四種方式。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：裝 plugin、skill 或 hook 之前要看什麼。
- 官方資料：[herdr.dev](https://herdr.dev/)、[herdr 0.9.5 文件](https://herdr.dev/tui/docs/0.9.5/)、[herdrdev/herdr](https://github.com/herdrdev/herdr)、[herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)。
