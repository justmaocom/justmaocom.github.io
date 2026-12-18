---
title: "herdr vs Claude Squad vs AoE：多 agent 終端機實測比較"
description: "我用 Claude Code 實測 herdr、Claude Squad 與 Agent of Empires：誰標得出在等你允許的 agent、關掉重開後接不接得回對話、刪除時會不會連分支一起刪。"
date: 2026-12-09 10:00:00 +0800
categories: [AI, 軟體開發]
tags: [coding-agent, workflow, git, claude-code, herdr, comparison]
media_subpath: /assets/img/posts/herdr-vs-claude-squad/
image:
  path: cover.webp
  alt: "同時跑多個 AI 時，選管理工具要看三件事：標不標得出誰在等你、重開後接不接得回對話、刪除時留不留分支。"
mermaid: true
---

同時跑好幾個 coding agent（會自己改檔、跑指令的 AI）時，最容易漏掉的是停下來等你允許的那一個。我讓 Claude Code 停在寫檔的權限提示上，herdr 亮紅點，Agent of Empires（AoE）顯示 `Waiting`。Claude Squad 卻亮綠點，跟做完時一樣。

我在同一台 Mac 上用 Claude Code 試了這三個工具。對照組是只用 tmux 搭配 Git worktree：tmux 讓終端機程式在背景繼續跑，worktree 是同一個 repo 的另一個工作目錄。

> herdr 系列
>
> - 上一篇：[herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)
> - 下一篇：[herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本](/posts/herdr-plugins/)
> - 系列導讀：[五篇各講什麼、該從哪篇讀起](/posts/herdr-series-guide/)
>
> 我在 2026 年 12 月 9 日用 Claude Code 2.1.340 在 macOS 上測試。工具都用 Homebrew 安裝，版本是 herdr 0.9.5（終端機版）、Claude Squad 1.0.20、AoE 1.26.0（GitHub 已發布 1.27.0）和 tmux 3.8。
>
> 截圖都是實際畫面，只把專案資料夾的路徑換成 `~/code`。
{: .prompt-info }

## 三個工具差在狀態、接回對話和刪除

| | herdr | Claude<br>Squad | AoE |
| --- | --- | --- | --- |
| worktree | 自己建 | 一律建 | 勾選才建 |
| 等你允許 | 紅點 | 綠點 | Waiting |
| 重開後 | 要裝整合 | 接不回 | 接得回 |
| 看 diff | 無 | 有 | 有 |
| 刪除 | 留分支 | 刪分支 | 留分支 |

「重開後」指背景程序全部停掉，再打開工具時接不接得回原本的對話。「看 diff」指能不能在工具裡直接看檔案改了哪些地方。

herdr 要先裝它的 Claude Code 整合才接得回，沒裝就接不回。Claude Squad 接不回，重開後是一段新對話。

AoE 在我同意它裝 hook 之後接得回。Hook 是 Claude Code 在特定事件發生時自動執行的指令。

## 三個都能用 Homebrew 安裝

```bash
brew install herdr
brew install claude-squad
brew install aoe
```

- **herdr** 自己管理終端機，用一個執行檔就能跑。
- **Claude Squad** 的 README 建議把 `claude-squad` 連結成 `cs`，方便輸入。[Codex Security](/posts/codex-security-cs-scan-repo/) 的指令也叫 `cs`，兩個都裝的話，我建議直接打 `claude-squad`。
- **AoE** 會連帶安裝 tmux、`libgit2` 和 `openssl@4`。第一次啟動有六步設定，其中一步問要不要傳送匿名使用統計，預設是不傳。依 README 的說明，`aoe serve` 還能讓你在瀏覽器裡看 agent 的狀態。

和 herdr 不同，Claude Squad 和 AoE 都靠 tmux 讓 agent 在背景繼續跑。

三個工具都不只支援 Claude Code：Claude Squad 用 `-p` 指定要啟動的程式，`aoe agents` 會列出 AoE 支援的 agent。

## Claude Squad 每次都建 worktree，AoE 要自己勾

我會為每個 agent 開一個 worktree，免得兩個 agent 同時改到同一份檔案。三個工具建 worktree 的時機和位置都不一樣：

- **herdr** 要自己建 worktree，可以下指令或按 `prefix+shift+g`。預設位置是 `~/.herdr/worktrees/<repo>/<分支>`。
- **Claude Squad** 按 `n` 輸入名稱後，就會在 `~/.claude-squad/worktrees/` 下建立 worktree。新分支的名稱前面會加上系統使用者名稱，例如 `alice/login-page`。要改這個前綴，可以調整 `~/.claude-squad/config.json` 裡的 `branch_prefix`。
- **AoE** 按 `n` 開的新 session 視窗裡，`Worktree` 預設不勾。勾了之後，才會在 repo 旁邊的 `<repo>-worktrees/<分支>` 建立工作目錄。

![AoE 的新 session 視窗，Worktree 預設未勾選](aoe-new-session.webp){: w="819" h="592" }

用 herdr 時，在 repo 裡執行這行就能建 worktree。

```bash
herdr worktree create --branch login-page
```

## 等你允許時，Claude Squad 看起來像已經做完

我請 Claude Code 建一個檔案，記下每個工具在兩個時間點顯示的狀態：等我允許寫檔時，以及寫完之後。

| 工具 | 等你允許 | 寫完之後 |
| --- | --- | --- |
| herdr | `blocked` | `done` |
| Claude Squad | 綠點 `Ready` | 綠點 `Ready` |
| AoE | `Waiting` | `Idle` |

- **herdr** 沒裝整合就認得出這個提示，側欄會亮紅點。
- **Claude Squad** 的綠點在兩種情況下都一樣。要知道 agent 是做完了還是在等你，得切到 `Preview` 看。
- **AoE** 在我同意它裝 Claude Code hook 之後，會在預覽區上方的資訊欄顯示 `Waiting`。視窗太窄時，這一欄不會出現。

![herdr 側欄亮紅點，Claude Code 正在等你允許寫檔](herdr-blocked.webp){: w="999" h="650" }

![Claude Squad 裡在等你允許的 login-page 和已完成的 docs-update 都亮綠點](claude-squad-ready.webp){: w="999" h="670" }

![AoE 在預覽區上方顯示 Waiting，Claude Code 正在等你允許寫檔](aoe-waiting.webp){: w="1143" h="670" }

herdr 和 AoE 也各漏掉了一次不同的提示。Claude Code 問要不要切換到 auto mode 時，herdr 顯示 `idle`。問要不要啟用專案的 MCP server 時，AoE 也顯示 `Idle`。

[herdr 的 Agents 文件](https://herdr.dev/tui/docs/0.9.5/agents/)也提到，認不出來的提示可能顯示成 `idle`。所以不論用哪個工具，看到 idle 都要切進去看一眼，才知道 agent 是在等下一個指示，還是在等你回覆。

## 信任提示：三個工具都留給你回答

Claude Code 第一次在測試 repo 裡啟動時，會問你信不信任這個資料夾，預選的是 `No, exit`。在我的測試中，三個工具都沒有替我回答。

- **herdr** 在側欄亮紅點，標成 `blocked`。
- **Claude Squad** 一樣亮綠點 `Ready`，和做完時分不出來。這次我用的是有 `.mcp.json`（專案的 MCP server 設定）的 repo。
- **AoE** 在同一個 repo 會先跳出自己的 `Repository Trust` 視窗，列出 `.mcp.json` 裡的 server。不論我選 `Trust & Use` 還是 `Skip`，Claude Code 的信任提示都照樣出現，AoE 標成 `Waiting`。

信任這個資料夾後，Claude Code 會載入哪些設定，可以參考[打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)。

## herdr 和 AoE 會在 Claude Code 設定裡加 hook

herdr 用 hook 記下對話 ID，AoE 用 hook 回報狀態。在我的測試中，兩個工具裝 hook 時都會改 `~/.claude/settings.json`，Claude Squad 則沒有動這個檔案。

herdr 的 Claude Code 整合要自己安裝。

```bash
herdr integration install claude
```

安裝後，herdr 會在 `~/.claude/hooks/` 放入 `herdr-agent-state.sh`，並在設定裡加一個 `SessionStart` hook。在 herdr 的 pane（終端機分割窗格）裡啟動 Claude Code 時，這支腳本會把對話 ID 回報給 herdr，讓它下次能接回同一段對話。

AoE 則在第一次建立 agent session 時跳出 `Agent Hooks` 確認視窗，列出要修改的檔案和 hook 事件。視窗也寫明，這些 hook 只在 AoE 啟動的 session 裡生效。

我按下 `Accept` 後，AoE 為八種事件加了 hook，包括 `PreToolUse`、`Notification` 和 `Stop`。它把回報的狀態寫在 `/tmp/aoe-hooks-<uid>/`。

hook 裡的指令會由 Claude Code 自動執行，該小心的地方和第三方 plugin 一樣，所以我建議安裝前先看清楚工具會改哪些設定。詳見[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)。

## 背景程序停掉後：AoE 接回對話，Claude Squad 開新對話

只關掉介面，三個工具的 agent 都會繼續跑。為了模擬重開機，我先讓 Claude Code 記住一個暗號，再停掉各工具的背景程序或 tmux session。重新打開工具後，我問 Claude Code 還記不記得暗號。

| 工具 | 答得出暗號 |
| --- | --- |
| herdr，未裝整合 | 否 |
| herdr，已裝整合 | 是 |
| Claude Squad | 否 |
| AoE，已裝 hook | 是 |

- **herdr** 在我執行 `herdr server stop` 再打開之後，workspace（工作區）和 pane 的排列都恢復了。有裝整合時，herdr 會在 pane 裡執行 `claude --resume <session ID>` 接回剛才的對話；沒裝的話，pane 裡就沒有 Claude Code。真的重開機時會保留哪些東西，見 herdr 的 [Session state 文件](https://herdr.dev/tui/docs/0.9.5/session-state/)。
- **Claude Squad** 的 tmux session 停掉後，再打開工具，清單上會顯示 `Paused`。依[原始碼註解](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/session/instance.go#L249-L251)，這是因為 tmux session 沒了，worktree 和分支還在。按 `r` 會重建 tmux session，但 Claude Code 開的是一段新對話。
- **AoE** 在我停掉背景服務和整個 tmux、清掉 `/tmp/aoe-hooks-<uid>/` 之後，重開時仍會重建 session，接回原來的對話。

## Claude Squad 和 AoE 都能直接看 diff

- **Claude Squad** 的 `Diff` 分頁顯示 worktree 的改動，session 清單也會標出增減行數。按 `c` 會把改動 commit 到分支、暫停 session，再移除 worktree。分支名稱會被複製到剪貼簿，蓋掉你原本複製的內容。
- **AoE** 按 `D` 開啟 diff，左邊是改過的檔案，右邊是和基底分支比較的差異。
- **herdr** 沒有內建 diff 或 commit 功能。我會在同一個工作區另開一個 pane，用 Git 看改動。第三方 plugin reviewr 補上了 diff，裝之前要注意的地方見 [herdr plugin 實測](/posts/herdr-plugins/)。

## 刪除 Claude Squad 的 session 也會刪掉它新建的分支

| 工具 | worktree | 分支 |
| --- | --- | --- |
| herdr | 刪除 | 保留 |
| Claude Squad | 刪除 | 刪除 |
| AoE | 進垃圾桶 | 保留 |

- **herdr** 的 `herdr worktree remove` 遇到有未 commit 改動的 worktree 會拒絕，加上 `--force` 才會強制移除。
- **Claude Squad** 按 `D` 只會問 `Kill session '<名稱>'?`。按 `y` 後，它會強制移除 worktree，並刪掉為這個 session 建的分支。[清理 worktree 的原始碼](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/session/git/worktree_ops.go#L115-L139)跑的是 `git worktree remove -f` 和 `git branch -D`，只有開 session 前就存在的分支會保留。
- **AoE** 按 `d` 會把 session 移到垃圾桶，worktree 則搬進 `<repo>-worktrees/.aoe-trash/` 並鎖住。未 commit 的檔案和分支都會保留，在垃圾桶裡按 `z` 就能還原。永久刪除時，預設只勾 `Delete worktree`。

![Claude Squad 按 D 後的確認視窗只詢問是否終止 login-page](claude-squad-kill.webp){: w="567" h="299" }

![AoE 永久刪除視窗預設勾選 Delete worktree，Delete branch 未勾選](aoe-delete.webp){: w="594" h="377" }

我試過在 Claude Squad 裡先按 `c` 把改動 commit 到分支，再按 `D` 刪 session。刪完之後，就沒有任何分支指著剛才的 commit。

分支只是指向某個 commit 的名字，刪掉分支只會少一個找得到 commit 的名字，commit 本身還在。所以只要 Git 還沒清掉那個 commit，就找得回來。

在 repo 裡執行 `git fsck --lost-found`，輸出中的 `dangling commit` 就是沒有分支指著的 commit。找到要救的那一筆後，把 `git branch rescue <commit>` 的 `<commit>` 換成它的 SHA，就會多一個叫 `rescue` 的分支指著它。

```bash
git fsck --lost-found
git branch rescue <commit>
```

還沒 commit 就按 `D` 的話，worktree 裡的改動不在任何 commit 裡，這個方法也救不回來。所以更省事的是事先防範：我建議先 commit，再另外建一個分支指著要留的 commit。我用下面這行建了 `keep` 分支再按 `D`，Claude Squad 的分支被刪掉後，`keep` 還指著同一筆 commit。

```bash
git branch keep <Claude Squad 的分支>
```

## 只用 tmux：接得回對話，但看不出誰在等你

不裝任何工具也做得到一半。在 repo 裡開一個 worktree，用 tmux session 跑 Claude Code，要看畫面時再接上去。

```bash
git worktree add -b login-page ../demo-app-login-page
tmux new-session -d -s login-page -c ../demo-app-login-page claude
tmux attach -t login-page
```

如果 tmux session 已經結束，到原來的 worktree 執行下面這行，就能接回該資料夾最近一次的對話。我重問暗號時，Claude Code 還答得出來。參數說明見 Claude Code 的 [CLI 文件](https://code.claude.com/docs/en/cli-reference)。

```bash
claude --continue
```

缺的是狀態。要知道哪個 agent 在等你，只能一個一個 session 切過去看。

## 我會怎麼選

```mermaid
flowchart TD
  A{手動管理就夠？} -->|夠| T["tmux + worktree"]
  A -->|不夠| B{最需要哪個功能？}
  B -->|看誰在等回覆| H[herdr]
  B -->|接回對話| R{可以裝 hook？}
  R -->|可以| H
  R -->|不行| T
  B -->|還原已刪 session| E[AoE]
  B -->|內建 diff| C{可以裝 hook？}
  C -->|可以| E
  C -->|不行| S[Claude Squad]
```

我平常用 herdr，因為它不用裝 hook 就標得出誰在等我回覆。只跑一兩個 agent、切換起來還順手時，我會直接用 tmux。如果選 Claude Squad，我會先替要留的 commit 建好分支，再按 `D`。

## 延伸閱讀

- [herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)
- [Herdr 桌面 App 入門：用 space 與分頁管理多個 AI](/posts/herdr-app-desktop-manage-ai-agents/)
- [git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)
- [Claude Code 子代理、Agent Teams、動態工作流怎麼選](/posts/claude-code-subagents-agent-teams-workflows/)
- 官方文件見 [herdr 0.9.5 文件](https://herdr.dev/tui/docs/0.9.5/)、[Claude Squad README（v1.0.20）](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/README.md) 和 [AoE README（v1.26.0）](https://github.com/agent-of-empires/agent-of-empires/blob/v1.26.0/README.md)。
