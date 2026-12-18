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
    answer: "不一定。在 herdr 裡，沒裝的 Claude Code 讀完 herdr --help 也會操作 pane。我還是把它裝在全域，因為在 herdr 外測試的那次，沒裝的 Claude Code 動了我正在用的 session。"
---

你可能是搜尋 herdr 時點進其中一篇，讀完才發現本站還有四篇，其中一篇講的還是另一個程式。這五篇是我陸續寫的，沒有編號，每篇回答用 herdr 時遇到的一個問題。這篇導讀整理各篇的重點，並依你的情況建議從哪篇讀起。

> herdr 系列｜導讀
>
> - 從頭開始：[herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)
>
> 講終端機版的四篇都以 herdr [`0.9.5`](https://github.com/herdrdev/herdr/releases/tag/v0.9.5) 為準。我在 2026-12-18 確認，它仍是 GitHub 上最新的 release。桌面 App 那篇依 herdr-app `v0.1.15` 的官方文件寫成。App 之後還有更新，操作以[官方 README](https://github.com/herdrdev/herdr-app) 為準。
{: .prompt-info }

## herdr 是什麼

herdr 讓你在同一個地方跑好幾個 coding agent（會自己改檔、跑指令的 AI），並標出哪一個停下來在等你。它由 GitHub 上的 [herdrdev](https://github.com/herdrdev) 組織開發，以 Apache 2.0 授權開源，可以免費使用。

依 README，herdr 不包住也不取代 agent，它管的是 agent 所在的終端機。所以 Claude Code、Codex、OpenCode 這些你原本用的 agent，都能直接放進去。

herdr.dev 上有兩個名字很像的程式：

- **Herdr TUI**：指令是 `herdr`，整個介面都在終端機裡。原始碼在 [herdrdev/herdr](https://github.com/herdrdev/herdr)，本站有四篇講它。
- **Herdr 桌面 App**：程式名稱是 herdr-app，有自己的視窗，由背景的 herdr-core 執行 agent。原始碼在 [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)，本站有一篇講它。

依官方 FAQ，在其中一個啟動的 agent，不會出現在另一個裡。所以我建議挑一個當主力，我自己平常用的是 TUI。

## 適合誰、不適合誰

綜合五篇的實測與看法，下面這幾種情況，我會建議用 herdr：

- 同時跑兩個以上的 agent，常漏看停下來等你允許的那一個。在比較文裡，Claude Code 停在權限提示時，herdr 亮紅點，Claude Squad 卻亮綠點。
- 常離開座位或用 SSH 連遠端，想關掉畫面後讓 agent 繼續跑。
- 想讓 Claude Code 自己開 pane 跑測試，或把審查交給另一個 agent。

下面這些情況，我覺得不一定要用：

- **只跑一兩個 agent，切換起來還順手**：我這時會直接用 tmux 搭配 git worktree。
- **最需要在工具裡看 diff**：herdr 本身沒有 diff，要靠第三方 plugin reviewr 補上。而裝 reviewr 之前，得先讀它的 build 腳本。

## 五篇照使用順序排：先上手，再比較與擴充

兩篇入門擇一讀就好，看你想在終端機裡用，還是用桌面視窗。後面三篇都用終端機版實測。

![五篇分成四段：上手、比較、加功能、交給 agent](series-map.webp){: w="800" h="450" }
_兩篇入門擇一，後面三篇都建立在終端機版上。_

### herdr 入門：在終端機同時跑多個 AI，找出卡住的那個

第一次用終端機版，從這篇開始。它帶你走完一輪：

- 用 brew 或 mise 安裝。
- 每個 worktree 開一個 workspace，在 pane 裡啟動 agent。
- 從側欄找出卡住的 agent。
- 離開，再接回來。

讀的時候留意兩件事。通知預設是關的，agent 停下來時不會跳出提醒。herdr 沒見過的提示畫面也可能先顯示成 idle，所以看到 idle 不代表可以直接按允許。

→ [herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)

### Herdr 桌面 App 入門：用 space 與分頁管理多個 AI

想用桌面視窗管理 agent，或想用手機查看，讀這篇。它說明 space、分頁、pane 三層怎麼分，以及關掉視窗後，agent 仍會在 herdr-core 裡繼續跑。

這篇依官方文件整理。有一點要先知道：App 的使用遙測預設開啟，文中列了三種關法。

→ [Herdr 桌面 App 入門：用 space 與分頁管理多個 AI](/posts/herdr-app-desktop-manage-ai-agents/)

### herdr vs Claude Squad vs AoE：多 agent 終端機實測比較

還在挑工具，或想知道 herdr 少了什麼，讀這篇。我用 Claude Code 實測了三個工具，比的是這三件事：

- 標不標得出在等你允許的 agent。
- 背景程序停掉後，接不接得回原本的對話。
- 刪除 session 時，留不留分支。

結果 Claude Squad 在 agent 等你允許時亮綠點，看起來像已經做完。刪除 session 時，它還會刪掉自己新建的分支。herdr 標得出誰在等你，但沒有內建 diff，接回對話也要先裝整合。

→ [herdr vs Claude Squad vs AoE：多 agent 終端機實測比較](/posts/herdr-vs-claude-squad/)

### herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本

想在 herdr 裡審 agent 改了什麼，讀這篇。reviewr 會在你建 worktree 時，自動開在 agent 旁邊。你在 diff 上留言，按 `s` 就送回 Claude Code。

但安裝預覽只把 build 寫成一行，這一行實際下載了 11.8 MB 的執行檔，並連到 `~/.local/bin`。解除安裝後，這個連結還留著。文末列了我裝第三方 plugin 前會先看的幾處。

→ [herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本](/posts/herdr-plugins/)

### herdr agent skill 實測：沒裝也開 pane，herdr 外這次才停手

想讓 Claude Code 自己開 pane、跑測試、等另一個 agent 做完，讀這篇。我比較了裝與不裝官方 skill。在 herdr 裡，沒裝的 Claude Code 讀完 `herdr --help` 也做得到。

差別出在 herdr 外。沒裝 skill 的那次，它分割了我平常用的 session 裡的 pane。裝了的那次停了下來，說自己不在 herdr 裡。我因此把這份 skill 裝在全域。

→ [herdr agent skill 實測：沒裝也開 pane，herdr 外這次才停手](/posts/herdr-agent-skill/)

## 依你的情況選起點

五篇不必照順序讀完。還沒用過 herdr，先決定要在終端機還是桌面視窗用；已經在用，就看你想替它加什麼。

```mermaid
flowchart LR
  A{用過 herdr 嗎？} -->|還沒| B{想怎麼用？}
  B -->|在終端機裡| T[herdr 入門]
  B -->|用桌面視窗| D[桌面 App 入門]
  B -->|還在挑工具| C[三工具比較]
  A -->|用過| E{想加什麼？}
  E -->|審 agent 的 diff| P[plugin 實測]
  E -->|讓 agent 開 pane| S[agent skill 實測]
```

卡在某個細節的話，可以直接看這幾節：

- 側欄顯示 idle，不確定能不能按允許：[herdr 入門](/posts/herdr-run-multiple-ai-agents/)的「idle 不代表可以核准」。
- 關掉終端機或 SSH 斷線後，想讓 agent 繼續跑：[herdr 入門](/posts/herdr-run-multiple-ai-agents/)的「步驟 6：離開，再接回來」。
- 重開機後想接回原本的 Claude Code 對話：[herdr 入門](/posts/herdr-run-multiple-ai-agents/)的「步驟 4」，先裝整合。
- 不想讓桌面 App 送出使用統計：[桌面 App 入門](/posts/herdr-app-desktop-manage-ai-agents/)的「遙測預設開啟，三種關法」。
- 已經裝過 reviewr：[plugin 實測](/posts/herdr-plugins/)的「解除安裝後，連結和安裝目錄都還在」。

還拿不定主意，就從 herdr 入門開始。裝好之後開兩個 agent，讓其中一個停在權限提示上，看側欄是不是亮紅點。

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

不一定。在 herdr 裡，沒裝的 Claude Code 讀完 `herdr --help` 也會操作 pane。我還是把它裝在全域，因為在 herdr 外測試的那次，沒裝的 Claude Code 動了我正在用的 session。

## 延伸閱讀

- [git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)：讓每個 agent 在自己的工作目錄裡改檔。
- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：在 pane 裡跑的 Claude Code 怎麼設定。
- [Claude Code 子代理、Agent Teams、動態工作流怎麼選](/posts/claude-code-subagents-agent-teams-workflows/)：不開多個 pane，讓 Claude Code 自己分工的四種方式。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：裝 plugin、skill 或 hook 之前要看什麼。
- 官方資料：[herdr.dev](https://herdr.dev/)、[herdr 0.9.5 文件](https://herdr.dev/tui/docs/0.9.5/)、[herdrdev/herdr](https://github.com/herdrdev/herdr)、[herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)。
