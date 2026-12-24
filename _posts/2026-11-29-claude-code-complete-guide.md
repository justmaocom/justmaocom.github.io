---
title: "Claude Code 完整教學：hooks、沙箱、plugin、worktree"
description: "已經會用 Claude Code、想放進真實專案的人，常卡在每個功能都會設，卻不知道彼此怎麼搭。這篇用 2.1.332 實測，說明 AGENTS.md、hooks、沙箱、plugin 與 worktree 各管什麼、誰管不到誰，以及設定該放哪個檔案。"
date: 2026-11-29 14:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-code, coding-agent, workflow]
media_subpath: /assets/img/posts/claude-code-complete-guide/
image:
  path: cover.webp
  alt: "把 Claude Code 的規則、hooks、沙箱、plugin 與 worktree 分層設定，先弄清楚每一層擋得住什麼。"
mermaid: true
pin: true
---

我在同一個 repo 另開工作目錄（worktree），Claude 讀不到原本的 CLAUDE.md，沙箱卻照樣擋下了寫檔指令。CLAUDE.md 和 `settings.local.json` 都列在 `.gitignore`，也都沒複製過去。Claude Code 讀的是主工作目錄的沙箱設定，卻只找新目錄裡的 CLAUDE.md。

第一次安裝或啟動 Claude Code，請先看官方的 [Quickstart](https://code.claude.com/docs/en/quickstart)。

> 依據 2026-11-29（台北時間）當天的官方文件：[Worktrees](https://code.claude.com/docs/en/worktrees)、[Settings](https://code.claude.com/docs/en/settings)、[Sandboxing](https://code.claude.com/docs/en/sandboxing)、[Memory](https://code.claude.com/docs/en/memory)、[Plugin components](https://code.claude.com/docs/en/plugins/components) 與 [CLI reference](https://code.claude.com/docs/en/cli-reference)。實測環境是 macOS 上的 Claude Code 2.1.332，各分篇的查證版本以分篇標示為準。
{: .prompt-info }

## 五個功能各管什麼，管不到哪裡

像這次，Claude 沒讀到專案規則，光看沙箱有沒有開就查不出原因。要知道該查哪個檔案，先看哪個功能負責這件事。

表裡的五個功能我各寫過一篇教學。我建議照表格的順序設定，從每天用得到的開始，有需要再裝 plugin、開 worktree。

| 功能 | 負責什麼 | 管不到什麼 | 分篇 |
| --- | --- | --- | --- |
| AGENTS.md | 把專案規則寫給 Claude 讀 | Claude 讀了不一定照做 | [AGENTS.md 怎麼寫](/posts/agents-md-project-rules-for-coding-agents/) |
| hooks | 在指定時機自動排版、跑測試 | 只比對 Edit、Write 的 hook，遇到 Claude 用 Bash 改檔就不會觸發 | [Claude Code hooks 教學](/posts/claude-code-hooks-automate-checks/) |
| 沙箱 | 由作業系統限制 Claude 跑的指令能讀寫哪裡、連到哪裡 | Read 等內建工具、hook、MCP server | [Claude Code 沙箱設定教學](/posts/claude-code-sandbox-setup/) |
| plugin | 一次裝進 skill、hook、MCP server 等元件 | 帶進來的 hook 和 MCP server 不受沙箱限制 | [Claude Code plugin 安全安裝](/posts/claude-code-plugin-safe-install/) |
| worktree | 讓每個 session（一次對話）有自己的工作目錄 | 被 gitignore 的檔案預設不會跟過去 | [git worktree 教學](/posts/git-worktree-parallel-ai-agents/) |

MCP server 是讓 Claude 連到外部服務的程式。被 gitignore 的檔案，指列在 `.gitignore`、不進版本控制的檔案。

開啟沙箱後，以一次成功的工具呼叫為例，PreToolUse hook 在工具執行前觸發，PostToolUse hook 在執行成功後觸發。

```mermaid
flowchart TD
  A[AGENTS.md 規則] --> B[Claude 決定下一步]
  B --> C{"PreToolUse 與權限"}
  C -->|擋下| X[不執行]
  C -->|放行| D{要跑指令？}
  D -->|是| E[在沙箱裡執行]
  D -->|否| F[依權限規則執行]
  E --> G[PostToolUse hook]
  F --> G
  class X fail
```

plugin 可以加進新的 hook 和 MCP server。至於 hook 在哪個目錄跑測試，還得看它怎麼找 worktree 的路徑。

## 規則寫進 AGENTS.md，每次都要做的事交給 hook

Claude 沒照 AGENTS.md 做，先確認它讀得到。只要工作目錄或上層有 CLAUDE.md 或 CLAUDE.local.md，Claude Code 預設就不讀 AGENTS.md。

我會在 CLAUDE.md 第一行寫 `@AGENTS.md` 把它引進來，細節見〈[AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)〉。

就算讀到了，Claude 還是可能漏掉「送出前跑測試」這句話。所以命名和寫法偏好，我寫在 AGENTS.md。每次都得做的事，像排版和跑測試，我交給 hook。

![AGENTS.md 的規則 Claude 可能漏掉；hook 在 PreToolUse、PostToolUse、Stop 等固定時機自動執行，測試失敗時錯誤會交回 Claude](hook-timing.webp){: w="800" h="450" }

例如〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉裡的 Stop hook（Claude 結束回覆時觸發的 hook），每次都會跑測試。測試失敗時，這條 hook 會把錯誤交回給 Claude，讓它繼續修。

## 沙箱只包指令，hook 和 MCP server 在沙箱外

依官方說明，沙箱只管 Bash、PowerShell 和 Monitor 工具跑的指令，以及這些指令再啟動的程式。沙箱外的東西分兩類，各有各的補法：

| 在沙箱外的 | 誰管 | 補法 |
| --- | --- | --- |
| Read、Edit、Write、WebFetch 等內建工具 | 權限規則 | 加 `Read(~/.ssh/**)` 這類拒絕規則 |
| hook、本機 MCP server、plugin 的 monitor 與 LSP server | 以你的完整權限執行 | 加進設定前，先讀過它要跑的指令 |

monitor 是在背景持續執行的指令，LSP server 是提供程式碼跳轉與錯誤提示的背景程式。

hook 不能當作安全邊界。我的做法是把每一條 hook 都當成自己要在終端機執行的指令來看，連 plugin 帶進來的也一樣。

開沙箱、擋金鑰和 token 的步驟，以及我實測 Read 工具繞過沙箱的結果，見〈[Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)〉。

## 裝 plugin 前，先看它會執行哪些指令

plugin 是打包好的擴充套件。依官方的元件說明，一個 plugin 可以同時帶進好幾種元件，我把它們分成兩類：

- 給 Claude 讀的：skill、subagent（Claude 派去處理子任務的助手）
- 自己執行程式的：hook、MCP server、LSP server、monitor

第二類全都在沙箱外。

![plugin 帶進兩類元件：skill、subagent 給 Claude 讀；hook、MCP server、LSP server、monitor 自己執行程式，在沙箱外以你的完整權限執行](plugin-parts.webp){: w="800" h="450" }

我裝 plugin 前一定先打開 `hooks/hooks.json` 和 `.mcp.json`，看看它會跑哪些指令、啟動哪些服務。逐項檢查的方法見〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉。

以 claude-mem 為例，它會透過 hooks 收集工具呼叫的資料，預設也會把提示詞原文存進本機資料庫。安裝前可以先看〈[claude-mem 安裝教學：隱私設定、關閉遙測與完整移除](/posts/claude-mem-install-privacy/)〉裡的隱私設定。

裝了幾個 plugin、加了幾條 hook，Claude 的行為開始變得奇怪時，我會先用安全模式啟動：

```bash
claude --safe-mode
```

依官方說明，這個模式不載入 CLAUDE.md、skill、plugin、hook、MCP server 等自訂內容，組織代管的設定則照常有效。

我在同一個資料夾用兩種模式各跑一次。一般模式載入了 `~/.claude/rules/` 的規則檔和自動記憶，安全模式兩者都沒載入。

如果問題只在一般模式出現，就從自訂內容查起。回到一般模式，一次停用一個 plugin 或一條 hook，看問題還在不在。

## worktree 讀哪一份 CLAUDE.md 和沙箱設定？

最早 clone 下來的資料夾就是主工作目錄。手動開 worktree 時，Git 會取出該版本已提交的檔案。本站把 CLAUDE.md 列在 `.gitignore`，所以我在新目錄裡找不到它。

```text
$ ls CLAUDE.md
ls: CLAUDE.md: No such file or directory
```

Claude Code 也可以自己開 worktree。在 repo 根目錄執行：

```bash
claude -w login-page
```

依官方說明，它會在 `.claude/worktrees/login-page/` 建立 worktree，並開一條叫 `worktree-login-page` 的新分支。

新分支預設從遠端的預設分支分出，通常是 `main`。想從目前所在的版本分出，把設定 `worktree.baseRef` 改成 `"head"`。

被 gitignore 的檔案要跟過去，可以在 repo 根目錄放一個 `.worktreeinclude`，寫法和 `.gitignore` 相同：

```text
.env
.env.local
```

如果 CLAUDE.md 也被 Git 忽略，想讓 Claude Code 一起複製，就在上面的範例另加一行 `CLAUDE.md`。依官方說明，`.worktreeinclude` 只對 Claude Code 自己建立的 worktree 有效，例如 `claude -w` 和 subagent 的 worktree。

### 用暗號確認 Claude 讀到了哪份規則

我建了幾個測試用的 repo，把下表四個檔案都列進 `.gitignore`，並在主工作目錄的 `.claude/settings.local.json` 開啟沙箱。

CLAUDE.md 和 CLAUDE.local.md 各放一句不同的暗號。我開了兩種 worktree，用 `claude -p` 在裡面問暗號是什麼，答得出來就算讀得到：

| 主工作目錄被 gitignore 的檔案 | `.claude/worktrees/` 裡的 worktree | repo 外手動開的 worktree |
| --- | --- | --- |
| `CLAUDE.md` | 讀不到；`.worktreeinclude` 列了它，`claude -w` 才會複製過去 | 讀不到 |
| `CLAUDE.local.md` | 檔案沒有複製，但讀得到 | 讀不到 |
| `.claude/settings.local.json` | 檔案沒有複製，沙箱仍然有效 | 檔案沒有複製，沙箱仍然有效 |
| `.env` | `.worktreeinclude` 列了它，`claude -w` 才會複製過去 | 沒有 |

在兩種 worktree 裡，Claude 都答不出主工作目錄那份 CLAUDE.md 裡的暗號。

我把 CLAUDE.md 列進 `.worktreeinclude`，再用 `claude -w` 開 worktree，Claude 就答得出來了。我建議團隊共用的 CLAUDE.md 直接提交，讓各分支用自己的版本。像本站這樣沒提交的，就把它列進 `.worktreeinclude`。

CLAUDE.local.md 的結果有點不同。依官方文件，被 gitignore 的 CLAUDE.local.md 只存在建立它的那個 worktree。我測到的是，檔案雖然沒複製，Claude 在 `.claude/worktrees/` 裡仍答得出暗號，到了 repo 外才答不出來。

要讓每個 worktree 都穩定讀到個人補充，我會照官方建議改用 import。在 CLAUDE.md 裡引用家目錄的檔案，例如 `@~/.claude/my-project-instructions.md`。前提是 CLAUDE.md 本身進得了 worktree，也就是有提交，或列進了 `.worktreeinclude`。

### 用寫檔測試確認沙箱有沒有生效

依官方說明，worktree 裡的 session 一律用主工作目錄的 `settings.local.json`。所以你在主工作目錄用 `/sandbox` 面板開的沙箱、按過「不再詢問」的指令核准，都會跟到每個 worktree。

這兩項裡，我只測了沙箱。每次都請 Claude 在工作目錄外建一個檔案，只有沒開沙箱的對照組成功建立檔案。

```text
# 請 Claude 執行 touch <工作目錄外的檔案> && echo created
# 主工作目錄
touch: ../probe-main.txt: Operation not permitted
# claude -w 開的 worktree
touch: ../../../probe-wt.txt: Operation not permitted
# repo 外手動開的 worktree
touch: ../probe-sib.txt: Operation not permitted
# 對照：沒有任何沙箱設定的 repo
created
```

## worktree 隔離只看路徑，寫檔要靠沙箱

依官方說明，有兩種情況 session 會被隔離在 worktree 裡：用 `claude -w` 啟動且沒加 `--tmux`，或 Claude 在對話中途進入 worktree。隔離時，Claude Code 會擋下這幾種動作：

- 用 Edit、Write 改主工作目錄的檔案
- 在主工作目錄執行指令
- 用 `git -C`、`GIT_DIR` 這類寫法讓 git 操作主工作目錄
- 看不出 git 會操作哪裡的指令

這些檢查只看路徑和指令文字，不追蹤指令實際寫了哪些檔案。官方舉的例子是 `cp` 和 shell 轉向（用 `>` 把輸出寫進檔案），它們直接寫進主工作目錄不會被擋，要靠權限規則和沙箱。

回頭看 `touch` 的第二筆錯誤。從 `.claude/worktrees/<名稱>/` 往上三層，`../../../probe-wt.txt` 正好落在主工作目錄裡。worktree 的隔離檢查讓指令執行了，寫檔時才由沙箱擋下。

![在 claude -w 的 worktree 執行 touch ../../../probe-wt.txt：worktree 隔離檢查只看路徑所以放行，沙箱回報 Operation not permitted，主工作目錄沒有被寫入](isolation-vs-sandbox.webp){: w="800" h="450" }

反過來，沙箱也會影響 worktree。沙箱那篇提過，在沙箱裡跑 `git worktree add`、`remove` 會失敗，所以請 Claude 用 git 指令開 worktree 行不通。我的測試裡，主工作目錄開了沙箱時，`claude -w` 照樣建好了 worktree。

所以開了沙箱，我就用 `claude -w` 啟動，或自己在終端機建 worktree。依官方說明，沙箱那篇的 `blockWritesOutsideWorkingDirectories` 還會拿掉 Claude 進出 worktree 的工具。開了它，就只剩這兩種方式。

### 對話中途切換 worktree，Stop hook 測的是哪份程式碼？

依官方說明，Claude 在對話中途進入 worktree 後，hook 裡的 `${CLAUDE_PROJECT_DIR}` 仍指向主工作目錄。

照這個說法，hooks 那篇的 Stop hook 會先切到 `CLAUDE_PROJECT_DIR`，所以測到的是主工作目錄的程式碼。要測 Claude 剛改的那份，得從 hook 收到的 JSON 讀取 `cwd` 欄位，切到那個目錄再跑測試。

## 每個設定放在哪個檔案

我建議把共用規則和個人設定分開放。最後一欄依據官方說明和我的實測，列出開了 worktree 後 Claude Code 會用哪一份。

| 檔案 | 放什麼 | 提交進 repo | 在 worktree 裡 |
| --- | --- | --- | --- |
| `AGENTS.md` | 跨工具共用的規則 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.md` | 第一行 `@AGENTS.md`，下面寫 Claude 專屬規則 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.local.md` | 只給自己的補充 | 否 | 不一定讀得到，改用 import 家目錄的檔案 |
| `.claude/settings.json` | 團隊共用的 hook 與權限規則 | 是 | 用 worktree 分支上的那份 |
| `.claude/settings.local.json` | 個人的指令核准、`/sandbox` 面板的設定 | 否 | 一律用主工作目錄那份 |
| `.worktreeinclude` | 要複製進 worktree 的 gitignore 檔案 | 是 | Claude Code 建立 worktree 時使用 |
| `~/.claude/settings.json` | 所有專案的預設值，例如沙箱 | 不在 repo 裡 | 一樣套用 |

同一項沙箱設定寫在好幾個地方，哪一份生效？依官方說明，設定來源的優先順序由高到低如下。

1. 組織代管設定
2. `--settings` 帶入的檔案
3. `.claude/settings.local.json`
4. `.claude/settings.json`
5. `~/.claude/settings.json`

專案設定排在使用者設定前面，所以 repo 裡的 `.claude/settings.json` 可以覆寫、放寬你在使用者層級開的沙箱。沙箱那篇的對策，是把沙箱設定另存一份，用 `--settings` 帶入。

![設定檔優先順序由高到低：組織代管設定、--settings 帶入的檔案、.claude/settings.local.json、.claude/settings.json、~/.claude/settings.json；repo 的設定可以放寬使用者層級的沙箱](settings-precedence.webp){: w="800" h="450" }

## 加入 hook 前，先看指令和執行目錄

加 hook 或裝 plugin 前，先讀過它要在沙箱外用你的權限執行的指令。如果是跑測試的 Stop hook，再看它切到哪個目錄。對話中途換了 worktree，測試全過也可能測的是另一份程式碼。

## 依你卡住的地方選一篇

每篇教學都有完整的設定步驟。

- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：Claude 不照專案規則做，或你同時用 Codex。
- [Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)：每次都要提醒它排版、跑測試。
- [Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)：擔心它讀到 SSH 金鑰或 token。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：想裝別人寫的 plugin。
- [git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)：想讓兩個 AI 在同一個 repo 各做各的。

還在猶豫要用 Codex 還是 Claude Code 的話，可以先看〈[Codex 與 Claude Code 比較：同一個 bug 各修三次，差在哪](/posts/claude-code-vs-codex-hands-on-comparison/)〉裡的實測數字。

想同時跑好幾個 AI、讓它無人值守地跑，或把整個開發流程接上 AI，看這八篇：

- [Claude Code 子代理、Agent Teams、動態工作流怎麼選](/posts/claude-code-subagents-agent-teams-workflows/)：想讓 Claude Code 自己派好幾個 agent 分工。
- [Claude Code auto mode 與 /goal：讓它自己跑，會在哪裡停](/posts/claude-code-auto-mode-goal/)：想讓 Claude Code 自己跑完，再確認它真的做完。
- [herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)：在終端機同時跑好幾個 AI，想知道哪個在等你。
- [Herdr 桌面 App 入門：用 space 與分頁管理多個 AI](/posts/herdr-app-desktop-manage-ai-agents/)：想用桌面 App 管理多個 repo 的 AI。
- [agent-browser 入門：讓 AI 自己打開瀏覽器檢查成果](/posts/agent-browser-ai-test-web-pages/)：想讓 AI 改完網頁後自己打開瀏覽器驗收。
- [用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)：想在 PR 上加 AI 審查。
- [Claude Code /eval-builder 實測：11 個舊 bug 抓到 10 個](/posts/claude-code-eval-builder/)：想知道 `/code-review` 在自己的 repo 抓不抓得到 bug。
- [AI 寫程式變快了，產品為什麼還是交不出去？我怎麼理解 AI 原生開發流程](/posts/ai-native-sdlc-playbook/)：想先看懂整個 AI 開發流程，再決定要設哪些。

## 延伸閱讀

- [Codex CLI 完整教學：沙箱、核准、rules、codex exec](/posts/codex-cli-complete-guide/)：同時用 Codex 時，對照兩邊的沙箱、核准與 hook。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：plugin、skill 與 MCP 帶來的供應鏈風險。
- [OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十項風險逐一檢查整套設定。
