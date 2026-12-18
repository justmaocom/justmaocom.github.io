---
title: "herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本"
description: "我用 herdr 0.9.5 實測 reviewr plugin：建 worktree 時它自動開在 Claude Code 旁邊，留言按 s 就送回去。安裝預覽只把 build 寫成一行，這一行卻下載 11.8 MB 執行檔並連到 ~/.local/bin，解除安裝後連結還在。"
date: 2026-12-10 14:00:00 +0800
categories: [AI, 軟體開發]
tags: [coding-agent, workflow, claude-code, herdr, code-review, supply-chain-security]
media_subpath: /assets/img/posts/herdr-plugins/
image:
  path: cover.webp
  alt: "herdr plugin 的安裝預覽只把 build 寫成一行，裝之前要自己讀腳本，解除安裝後還要手動刪掉留下的連結。"
mermaid: true
---

herdr 的 plugin 安裝預覽，把 reviewr（在 agent 旁邊看檔案改動的 plugin）的 build 寫成一行 `bash herdr/install.sh`。我回答 `y` 之後，這一行下載了 11.8 MB 的執行檔，還連結到 `~/.local/bin`，畫面上卻只印出兩行，沒提到下載和連結。解除安裝後，這個連結還留著。

reviewr 補上了[上一篇比較](/posts/herdr-vs-claude-squad/)提到 herdr 沒有的 diff，也就是在工具裡直接看檔案改了哪些地方。agent 改完檔，你在 diff 上留言，按 `s` 就送回 agent 的輸入框。但裝之前，要自己讀預覽沒有展開的 build 腳本。

> herdr 系列
>
> - 上一篇：[herdr vs Claude Squad vs AoE：多 agent 終端機實測比較](/posts/herdr-vs-claude-squad/)
> - 下一篇：[herdr agent skill 實測：沒裝也開 pane，herdr 外這次才停手](/posts/herdr-agent-skill/)
> - 系列導讀：[五篇各講什麼、該從哪篇讀起](/posts/herdr-series-guide/)
>
> 我在 2026 年 12 月 10 日於 macOS 測試。版本是 herdr 0.9.5、reviewr 0.52.2（commit `bb71050`）和 Claude Code 2.1.341。herdr-auto-title 0.26.1 則跑到安裝預覽，回答 `n`。
>
> 截圖是把終端機的文字和顏色擷取下來轉成的圖片，字型和配色可能和你的不同，Claude Code 標頭拿掉了訂閱方案名稱。貼出的輸出把家目錄換成 `~`。
{: .prompt-info }

## plugin 以你的身分執行，herdr 不審查也不放進沙箱

herdr 的 plugin 是一個放了 `herdr-plugin.toml` 的資料夾，通常是一個 GitHub repo。這份 manifest（plugin 的設定檔）宣告要執行哪些指令，以及什麼時候執行。下表的 server 指 herdr 在背景跑的主程式。

| 區塊 | 什麼時候執行 |
| --- | --- |
| `build` | 安裝時 |
| `startup` | 每次 server 啟動 |
| `events` | 事件發生時 |
| `actions` | 你觸發時 |
| `panes` | 開窗格時 |
| `link_handlers` | Ctrl 點連結時 |

依[官方文件](https://herdr.dev/tui/docs/0.9.5/plugins/)，這些指令以你的使用者身分執行，繼承你的環境變數，也能呼叫完整的 herdr CLI。herdr 會檢查 manifest 的格式，但不審查 plugin 的程式碼，也不放進沙箱（限制程式能碰哪些檔案的隔離環境）。裝一次就對你所有的 herdr session 生效。

## plugin 市集是自動索引，上架不代表有人看過

[herdr.dev/plugins](https://herdr.dev/plugins/) 會列出加了 `herdr-plugin` 這個 GitHub topic 的公開 repo，條件是預設分支有讀得懂的 manifest。依 [Marketplace 文件](https://herdr.dev/tui/docs/0.9.5/marketplace/)，清單每 30 分鐘自動更新，沒有人審查，fork 和封存的 repo 不會列出。

卡片上的星數、語言和最後更新時間都來自 GitHub，看不出 plugin 會執行哪些指令。要知道這點，得看安裝預覽。

## 安裝預覽列出每一條指令，但不展開腳本

`herdr plugin install` 只接受 GitHub 的 `owner/repo` 寫法。我用 `--ref` 把版本釘在一個 commit 上：

```bash
herdr plugin install persiyanov/herdr-reviewr --ref bb71050caa5d3a0b1a414527783eb7a772447f9f
```

在互動終端機裡，herdr 會先抓下 repo、讀 manifest，列出預覽後才問你要不要裝。

![reviewr 的安裝預覽列出 3 個 action、2 個事件、1 個窗格和 build 指令](install-preview.webp){: w="962" h="552" }

預覽上半部是各區塊的數量，下半部逐條列出指令。`startup commands: 0` 表示 reviewr 不會在 server 啟動時自己執行。

我先回答 `n`，看拒絕後會留下什麼。`herdr plugin list` 仍是 `No plugins installed.`，`~/.local/bin` 也沒有多出東西。herdr 只在 `~/.config/herdr/plugins/.locks/` 留下一個空的 lock 檔。

預覽的問題在 build 那一行。它只寫 `bash herdr/install.sh`，腳本會做什麼要自己去 repo 讀。

## reviewr 的 build 下載 11.8 MB 執行檔，連到 ~/.local/bin

我讀了這個 commit 的 [install.sh](https://github.com/persiyanov/herdr-reviewr/blob/bb71050caa5d3a0b1a414527783eb7a772447f9f/herdr/install.sh)。它從 manifest 讀出版本號，到同名的 GitHub Release 下載編好的執行檔和 `.sha256`（核對檔案用的雜湊值，也叫 checksum）。比對過雜湊值後，它把執行檔放進 plugin 的 `bin/`，再在兩個地方建立 `herdr-reviewr` 連結：

- `~/.local/state/herdr/plugins/persiyanov.reviewr/bin/`
- `~/.local/bin/`，只在這個資料夾已經存在時

README 的 Layouts 一節提到這兩個路徑，讓你在 herdr 的版面設定裡直接用 `herdr-reviewr` 開窗格。

回答 `y` 後，終端機只印出這兩行：

```text
Installed persiyanov.reviewr from persiyanov/herdr-reviewr.
Config: ~/.config/herdr/plugins/config/persiyanov.reviewr
```

我另外下載 v0.52.2 的 macOS arm64 壓縮檔，裡面的執行檔和裝好的那份 SHA-256 相同。要自己比對，可以這樣做：

```bash
gh release download v0.52.2 -R persiyanov/herdr-reviewr -p 'herdr-reviewr-aarch64-apple-darwin.tar.gz'
tar -xzf herdr-reviewr-aarch64-apple-darwin.tar.gz
shasum -a 256 herdr-reviewr ~/.local/state/herdr/plugins/persiyanov.reviewr/bin/herdr-reviewr
```

`v0.52.2` 這個 tag 指向的，正是我釘住的 `bb71050`。不過執行檔是預先編好、下載來的，安裝時沒有在你的電腦上從原始碼編譯。

所以我認為，你讀過腳本之後，信任的仍是 release 上的那個檔案。`--ref` 釘住的是 manifest 和腳本，執行檔則是下載當下 release 上的那一份。

checksum 只能證明下載過程沒有損毀，不能證明 release 本身沒被換過。執行檔和 checksum 放在同一個 release，有人換掉執行檔時，也可以一起換掉 checksum。

裝好之後，`herdr plugin list` 會在來源後面標出 `@bb71050…`。依官方文件，`herdr plugin update` 會重新抓安裝時記下的 ref，所以釘在 commit 上時，manifest 和腳本不會被換成新版。reviewr 的 README 則建議用解除安裝再安裝的方式更新。

## 建 worktree 時，reviewr 自動開在 agent 旁邊

接著，我在測試 repo 裡建了一個 worktree（同一個 repo 的另一個工作目錄）：

```bash
herdr worktree create --branch try-reviewr
```

herdr 開出新的 workspace，reviewr 自己出現在右邊，觸發它的是 manifest 裡的 `worktree.created` 事件。因為還沒有改動，畫面顯示 `no diff`。

![建立 worktree 後，reviewr 自動開在新 workspace 的右側](auto-open.webp){: w="1370" h="372" }

依 README，reviewr 的設定檔是 `~/.config/herdr/plugins/config/persiyanov.reviewr/config.toml`。在裡面寫上 `auto_open = false`，就不會自動開啟。要自己開關，可以從 CLI 觸發 action：

```bash
herdr plugin action invoke toggle --plugin persiyanov.reviewr
```

reviewr 開著時，這行會把它關掉。把 `toggle` 換成 `open` 再執行，它又開回來。

## 在 diff 上留言，按 s 送進 Claude Code

我請左邊的 Claude Code 在 `calc.py` 加一個 `sub(a, b)`。改完後，reviewr 的 `Changes` 分頁列出新增的 4 行，接著照下面的步驟留言：

1. 按 `Tab` 切到 diff。
2. 按 `v`，再按 `j` 選取要留言的行。
3. 按 `c` 輸入留言，按 `Enter` 存起來。
4. 按 `s` 送出。

![reviewr 在 calc.py 第 5 到 6 行存了一則還沒送出的留言](comment.webp){: w="1370" h="527" }

按 `s` 之後，留言貼進 Claude Code 的輸入框，顯示成 `[Pasted text #1 +5 lines]`，不會自己送出。我按 `Enter` 送出，Claude Code 收到的內容是：

```text
Worktree: ~/.herdr/worktrees/plugin-demo/try-reviewr

calc.py:5-6
+def sub(a, b):
+    return a - b
Add a docstring and a test for sub.
```

Claude Code 補上 docstring，也新增了 `test_calc.py`。這時按 `t` 切到 `last turn`，reviewr 只列出這一輪的改動，第一輪加的 `sub` 不算在內。

![last turn 範圍只列出這一輪新增的 docstring 和 test_calc.py](last-turn.webp){: w="615" h="331" }

## log 記下事件和 action，不記 build

plugin 執行過哪些指令，可以用這行查：

```bash
herdr plugin log list --plugin persiyanov.reviewr
```

剛裝好時這份 log 是空的，所以 build 做了什麼，在這裡也查不到。測完後它有三筆：事件觸發的 `auto-open`，以及我觸發的 `toggle` 和 `open`。每筆都記了指令、exit code、開始和結束時間，以及 stdout 與 stderr。

## 解除安裝後，連結和安裝目錄都還在

```bash
herdr plugin uninstall persiyanov.reviewr
```

畫面印出 `Uninstalled persiyanov.reviewr.`，`herdr plugin list` 也回到 `No plugins installed.`。但下面這些都還在：

- `~/.local/bin/herdr-reviewr` 連結，仍指向安裝目錄裡的執行檔。
- `~/.local/state/herdr/plugins/persiyanov.reviewr/` 裡的連結。
- `~/.config/herdr/plugins/github-installations/` 底下的安裝目錄。
- `~/.config/herdr/plugins/config/persiyanov.reviewr/` 設定目錄。

依官方文件，解除安裝會保留安裝目錄，讓還在跑的 plugin 做完。等所有用過它的 herdr server 都結束，下一次安裝、更新或 server 啟動時才會清掉。我平常在用的 herdr server 還鎖著這個目錄，所以測完時它還在。

設定和 state 目錄則是刻意保留的，重裝時會沿用。

兩個連結是 reviewr 的腳本建的，herdr 解除安裝時不會處理。所以安裝目錄清掉之後，`~/.local/bin/herdr-reviewr` 會指向不存在的檔案。要完全移除，自己刪掉這三處：

```bash
rm ~/.local/bin/herdr-reviewr
rm -r ~/.local/state/herdr/plugins/persiyanov.reviewr
rm -r ~/.config/herdr/plugins/config/persiyanov.reviewr
```

## 有 startup 的 plugin，每次 server 啟動都會執行

reviewr 只在事件發生或你觸發時執行。herdr-auto-title 不一樣，它的預覽多了兩行 startup，一行給 macOS 和 Linux，一行給 Windows。

![herdr-auto-title 的安裝預覽列出 2 條 startup 指令](auto-title-preview.webp){: w="962" h="482" }

依官方文件，startup 指令在每次 server 啟動、session 還原之後執行，文件把它定位成跑完就結束的初始化指令。auto-title 的 [manifest 註解](https://github.com/kryptamine/herdr-auto-title/blob/32bd1b8c571b97e73287eb3c341823cfc6a826df/herdr-plugin.toml)則寫明，它啟動的程式會自己持續執行。

它的 build 和 reviewr 也不同。依它的 [install.sh](https://github.com/kryptamine/herdr-auto-title/blob/32bd1b8c571b97e73287eb3c341823cfc6a826df/scripts/install.sh)，只有 checkout 正好是 release 那個 commit 時，才下載編好的執行檔。所以用 `--ref` 釘在其他 commit 上時，它會用 Go 1.27 以上，從那個 commit 的原始碼編譯。

預覽第一行的 id `herdr.auto-title` 是 manifest 自己填的，開頭不必是 repo 擁有者的名稱。這個 plugin 其實放在 `kryptamine/herdr-auto-title`，寫在 `source` 那一行，id 卻是 `herdr` 開頭。所以要看 plugin 從哪裡來，看 `source`，不要看 id。

## 我裝第三方 herdr plugin 前會看這幾處

```mermaid
flowchart TD
  P[預覽時先回答 n] --> S{有 startup 或事件？}
  S -->|有| R[讀它自動跑什麼]
  S -->|沒有| B[讀 build 腳本]
  R --> B
  B --> Q{看得懂它做什麼？}
  Q -->|看得懂| I["用 --ref 釘 commit 安裝"]
  Q -->|看不懂| N[不裝]
  class I pass
  class N fail
```

startup 和事件不必你按任何鍵就會執行，build 在預覽裡卻只有一行，所以這兩處最值得多花幾分鐘。如果你已經裝過 reviewr，可以先看看 `~/.local/bin` 裡有沒有 `herdr-reviewr`，解除安裝時連它一起刪。

## 延伸閱讀

- [herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)
- [herdr vs Claude Squad vs AoE：多 agent 終端機實測比較](/posts/herdr-vs-claude-squad/)
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)
- [git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)
- 官方文件見 herdr 0.9.5 的 [Plugins](https://herdr.dev/tui/docs/0.9.5/plugins/) 與 [Marketplace](https://herdr.dev/tui/docs/0.9.5/marketplace/)，以及 [reviewr README（commit bb71050）](https://github.com/persiyanov/herdr-reviewr/blob/bb71050caa5d3a0b1a414527783eb7a772447f9f/README.md)。
