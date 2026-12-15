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

AGENTS.md、hooks、沙箱、plugin 和 worktree，我都各寫過一篇教學。真的放進同一個專案時，問題卻常出在功能之間：規則寫了 Claude 不一定照做，沙箱管不到 hook，plugin 又會帶進新的 hook。這篇把五個功能放在一起，說明各自負責什麼、彼此管不到哪裡，以及設定該放在哪個檔案。

這篇寫給已經裝好 Claude Code、用過幾次的人。安裝與第一次啟動，請看官方的 [Quickstart](https://code.claude.com/docs/en/quickstart)。

> 依據 2026-11-29（台北時間）當天的官方文件：[Worktrees](https://code.claude.com/docs/en/worktrees)、[Settings](https://code.claude.com/docs/en/settings)、[Sandboxing](https://code.claude.com/docs/en/sandboxing)、[Memory](https://code.claude.com/docs/en/memory)、[Plugin components](https://code.claude.com/docs/en/plugins/components) 與 [CLI reference](https://code.claude.com/docs/en/cli-reference)。實測環境是 macOS 上的 Claude Code 2.1.332，各分篇的查證版本以分篇標示為準。
{: .prompt-info }

## 五個功能各管一層

先用一張表看分工。表格由上到下，從每天都用得到的排到需要時才加的，我建議照這個順序設定。

| 功能 | 負責什麼 | 管不到什麼 | 分篇 |
| --- | --- | --- | --- |
| AGENTS.md | 把專案規則寫給 Claude 讀 | Claude 讀了不一定照做 | [AGENTS.md 怎麼寫](/posts/agents-md-project-rules-for-coding-agents/) |
| hooks | 在固定時機自動跑指令，例如排版、跑測試 | 只比對工具名稱：掛在 Edit、Write 上的 hook，Claude 改用 Bash 改檔就不會觸發 | [Claude Code hooks 教學](/posts/claude-code-hooks-automate-checks/) |
| 沙箱 | 由作業系統限制 Claude 跑的指令能讀寫哪裡、連到哪裡 | Read 等內建工具、hook、MCP server | [Claude Code 沙箱設定教學](/posts/claude-code-sandbox-setup/) |
| plugin | 一次裝進 skill、hook、MCP server 等元件 | 帶進來的 hook 和 MCP server 不受沙箱限制 | [Claude Code plugin 安全安裝](/posts/claude-code-plugin-safe-install/) |
| worktree | 讓每個 session（一次對話）有自己的工作目錄 | 被 gitignore 的檔案不會跟過去 | [git worktree 教學](/posts/git-worktree-parallel-ai-agents/) |

MCP server 是讓 Claude 連到外部服務的程式。被 gitignore 的檔案，指列在 `.gitignore`、不進版本控制的檔案。

Claude 每次要動手時，前三層依序起作用：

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

PreToolUse 和 PostToolUse 是 hook 的兩個觸發時機，分別在工具執行前與執行後。plugin 會往這張圖裡加 hook 和 MCP server，worktree 則決定這一切發生在哪個資料夾。下面幾節逐一說明功能之間容易出問題的銜接處。

## 規則寫進 AGENTS.md，每次都要做的事交給 hook

AGENTS.md 是給 Claude 參考的規則，hook 是時機一到就執行的指令。所以我的分法是：Claude 偶爾忘記也沒關係的，例如命名和寫法偏好，寫進 AGENTS.md；每次都要發生的，例如排版和跑測試，改寫成 hook。

![AGENTS.md 的規則 Claude 可能漏掉；hook 在 PreToolUse、PostToolUse、Stop 等固定時機自動執行，測試失敗時錯誤會交回 Claude](hook-timing.webp){: w="800" h="450" }

例如 AGENTS.md 寫了「送出前跑測試」，Claude 還是可能漏掉。改成 Stop hook（Claude 結束回覆時觸發的 hook）之後，每次 Claude 結束回覆，hook 都會跑測試；失敗就把錯誤交回給 Claude，讓它繼續修。做法見〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉。

接 AGENTS.md 時有一個陷阱：只要工作目錄或上層有 CLAUDE.md 或 CLAUDE.local.md，Claude Code 預設就不讀 AGENTS.md。我會在 CLAUDE.md 第一行寫 `@AGENTS.md` 把它引進來，細節見〈[AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)〉。

## 沙箱只包指令，hook 和 MCP server 在沙箱外

依官方說明，沙箱只管 Bash、PowerShell 和 Monitor 工具跑的指令，以及這些指令再啟動的程式。沙箱外的東西分兩類，各有各的補法：

| 在沙箱外的 | 誰管 | 補法 |
| --- | --- | --- |
| Read、Edit、Write、WebFetch 等內建工具 | 權限規則 | 加 `Read(~/.ssh/**)` 這類拒絕規則 |
| hook、本機 MCP server、plugin 的 monitor 與 LSP server | 沒有任何機制限制，以你的完整權限執行 | 加進設定前，先讀過它要跑的指令 |

monitor 是在背景持續執行的指令，LSP server 是提供程式碼跳轉與錯誤提示的背景程式。

hooks 那篇說 hook 不是安全邊界，沙箱那篇說沙箱管不到 hook。我的結論是：每一條 hook，不論是自己寫的還是 plugin 帶來的，都要當成你親手在終端機執行的指令來看。

開沙箱、擋金鑰和 token 的步驟，以及我實測 Read 工具繞過沙箱的結果，見〈[Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)〉。

## plugin 會一次帶進 hook 和 MCP server

plugin 是打包好的擴充套件。依官方的元件說明，一個 plugin 可以同時帶進好幾種元件，我把它們分成兩類：

- 給 Claude 讀的：skill、subagent（Claude 派去處理子任務的助手）
- 自己執行程式的：hook、MCP server、LSP server、monitor

第二類全都在沙箱外。

![plugin 帶進兩類元件：skill、subagent 給 Claude 讀；hook、MCP server、LSP server、monitor 自己執行程式，在沙箱外以你的完整權限執行](plugin-parts.webp){: w="800" h="450" }

所以裝一個 plugin，等於在上一節表格的第二列多加幾段你沒讀過的程式。我裝之前一定先打開 `hooks/hooks.json` 和 `.mcp.json`，逐項檢查的方法見〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉。

以 claude-mem 為例，它會透過 hooks 收集工具呼叫的資料，預設也會把提示詞原文存進本機資料庫。安裝前可以先看〈[claude-mem 安裝教學：隱私設定、關閉遙測與完整移除](/posts/claude-mem-install-privacy/)〉裡的隱私設定。

裝了幾個 plugin、加了幾條 hook，Claude 的行為開始變得奇怪時，我會先用安全模式啟動：

```bash
claude --safe-mode
```

依官方說明，這個模式不載入 CLAUDE.md、skill、plugin、hook、MCP server 等自訂內容，組織代管的設定則照常有效。

我在同一個資料夾用兩種模式各跑一次：一般模式載入了 `~/.claude/rules/` 的規則檔和自動記憶，安全模式兩者都沒有。如果問題在安全模式下消失，就代表出在自訂內容裡；接著回到一般模式，逐一停用 plugin、hook 等項目，找出是哪一個。

## worktree 分開了檔案，個人設定不一定跟著走

worktree 是同一個 repo 的另一個工作目錄，裡面只有已提交的檔案；原本 clone 下來的那個資料夾叫主工作目錄。本站的 repo 把 CLAUDE.md 列在 `.gitignore`，所以我手動開的 worktree 裡沒有它：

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

依官方說明，這個檔案只對 Claude Code 自己建立的 worktree 有效，例如 `claude -w` 和 subagent 的 worktree。

我建了幾個測試用的 repo，在 `.gitignore` 列了 CLAUDE.md、CLAUDE.local.md、`.env` 和 `.claude/settings.local.json`。沙箱則在 `settings.local.json` 裡開啟。

CLAUDE.md 和 CLAUDE.local.md 各放一句不同的暗號。我開了兩種 worktree，用 `claude -p` 在裡面問暗號是什麼，答得出來就算讀得到：

| 主工作目錄被 gitignore 的檔案 | `.claude/worktrees/` 裡的 worktree | repo 外手動開的 worktree |
| --- | --- | --- |
| `CLAUDE.md` | 讀不到；`.worktreeinclude` 列了它，`claude -w` 才會複製過去 | 讀不到 |
| `CLAUDE.local.md` | 檔案沒有複製，但讀得到 | 讀不到 |
| `.claude/settings.local.json` | 檔案沒有複製，沙箱仍然有效 | 檔案沒有複製，沙箱仍然有效 |
| `.env` | `.worktreeinclude` 列了它，`claude -w` 才會複製過去 | 沒有 |

CLAUDE.md 的結果最需要注意。我測到的是：連 `.claude/worktrees/` 裡的 worktree 也讀不到主工作目錄那份 CLAUDE.md，只讀 worktree 自己那一份。

CLAUDE.md 有提交時，兩份內容一樣，不會有差別。像本站這樣把它 gitignore，worktree 裡的 session 就讀不到專案規則。我測過把 CLAUDE.md 列進 `.worktreeinclude`，`claude -w` 開的 worktree 就讀得到；我建議這樣做，或乾脆提交它。

CLAUDE.local.md 的結果和官方文件不太一樣。文件說被 gitignore 的 CLAUDE.local.md 只存在建立它的那個 worktree。我測到的是 `.claude/worktrees/` 裡讀得到，repo 外讀不到。

要讓每個 worktree 都穩定讀到個人補充，我會照官方建議改用 import。在 CLAUDE.md 裡引用家目錄的檔案，例如 `@~/.claude/my-project-instructions.md`。前提是 CLAUDE.md 本身進得了 worktree，也就是有提交，或列進了 `.worktreeinclude`。

依官方說明，worktree 裡的 session 一律用主工作目錄的 `settings.local.json`。所以你在主工作目錄用 `/sandbox` 面板開的沙箱、按過「不再詢問」的指令核准，都會跟到每個 worktree。我測了沙箱的部分：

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

上一節的測試就是例子。`claude -w` 開的 worktree 在 `.claude/worktrees/<名稱>/`，往上三層的 `../../../probe-wt.txt` 正好落在主工作目錄裡。隔離檢查讓這條 `touch` 跑了，擋下它的是沙箱。

![在 claude -w 的 worktree 執行 touch ../../../probe-wt.txt：worktree 隔離檢查只看路徑所以放行，沙箱回報 Operation not permitted，主工作目錄沒有被寫入](isolation-vs-sandbox.webp){: w="800" h="450" }

反過來，沙箱也會影響 worktree。沙箱那篇提過，在沙箱裡跑 `git worktree add`、`remove` 會失敗，所以請 Claude 用 git 指令開 worktree 行不通。我的測試裡，主工作目錄開了沙箱時，`claude -w` 照樣建好了 worktree。

所以開了沙箱，我就用 `claude -w` 啟動，或自己在終端機建 worktree。依官方說明，沙箱那篇的 `blockWritesOutsideWorkingDirectories` 還會拿掉 Claude 進出 worktree 的工具。開了它，就只剩這兩種方式。

hook 也要注意路徑。依官方說明，Claude 在對話中途進入 worktree 後，hook 裡的 `${CLAUDE_PROJECT_DIR}` 仍指向原本的主工作目錄。要取得 worktree 的路徑，得讀 hook 輸入 JSON 的 `cwd` 欄位。

照官方的說法，hooks 那篇的 Stop hook 用 `CLAUDE_PROJECT_DIR` 進專案跑測試，在這種情況下測到的會是主工作目錄的程式碼。

## 每個設定放在哪個檔案

把前面幾節合起來，我建議這樣放。有提交的檔案，worktree 裡用的就是分支上的那一份；沒提交的檔案，最後一欄整理自前兩節的實測與官方說明：

| 檔案 | 放什麼 | 提交進 repo | 在 worktree 裡 |
| --- | --- | --- | --- |
| `AGENTS.md` | 跨工具共用的規則 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.md` | 第一行 `@AGENTS.md`，下面寫 Claude 專屬規則 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.local.md` | 只給自己的補充 | 否 | 不一定讀得到，改用 import 家目錄的檔案 |
| `.claude/settings.json` | 團隊共用的 hook 與權限規則 | 是 | 用 worktree 分支上的那份 |
| `.claude/settings.local.json` | 個人的指令核准、`/sandbox` 面板的設定 | 否 | 一律用主工作目錄那份 |
| `.worktreeinclude` | 要複製進 worktree 的 gitignore 檔案 | 是 | Claude Code 建立 worktree 時使用 |
| `~/.claude/settings.json` | 所有專案的預設值，例如沙箱 | 不在 repo 裡 | 一樣套用 |

這些設定檔有優先順序。依官方說明，由高到低是：

1. 組織代管設定
2. `--settings` 帶入的檔案
3. `.claude/settings.local.json`
4. `.claude/settings.json`
5. `~/.claude/settings.json`

專案設定排在使用者設定前面，所以 repo 裡的 `.claude/settings.json` 可以覆寫、放寬你在使用者層級開的沙箱。沙箱那篇的對策，是把沙箱設定另存一份，用 `--settings` 帶入。

![設定檔優先順序由高到低：組織代管設定、--settings 帶入的檔案、.claude/settings.local.json、.claude/settings.json、~/.claude/settings.json；repo 的設定可以放寬使用者層級的沙箱](settings-precedence.webp){: w="800" h="450" }

## 依你卡住的地方選一篇

五個功能各有一篇分篇，講完整的設定步驟：

- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：Claude 不照專案規則做，或你同時用 Codex。
- [Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)：每次都要提醒它排版、跑測試。
- [Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)：擔心它讀到 SSH 金鑰或 token。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：想裝別人寫的 plugin。
- [git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)：想讓兩個 AI 在同一個 repo 各做各的。

想同時跑好幾個 AI、讓它無人值守地跑，或把整個開發流程接上 AI，看這八篇：

- [Claude Code 子代理、Agent Teams、動態工作流怎麼選](/posts/claude-code-subagents-agent-teams-workflows/)：想讓 Claude Code 自己派好幾個 agent 分工。
- [Claude Code auto mode 與 /goal：讓它自己跑，會在哪裡停](/posts/claude-code-auto-mode-goal/)：想讓 Claude Code 自己跑完，再確認它真的做完。
- [herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)：在終端機同時跑好幾個 AI，想知道哪個在等你。
- [Herdr 桌面 App 入門：用 space 與分頁管理多個 AI](/posts/herdr-app-desktop-manage-ai-agents/)：想用桌面 App 管理多個 repo 的 AI。
- [agent-browser 入門：讓 AI 自己打開瀏覽器檢查成果](/posts/agent-browser-ai-test-web-pages/)：想讓 AI 改完網頁後自己打開瀏覽器驗收。
- [用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)：想在 PR 上加 AI 審查。
- [Claude Code /eval-builder 實測：hono 的 11 個舊 bug，/code-review 抓到 10 個](/posts/claude-code-eval-builder/)：想知道 `/code-review` 在自己的 repo 抓不抓得到 bug。
- [AI 寫程式變快了，產品為什麼還是交不出去？我怎麼理解 AI 原生開發流程](/posts/ai-native-sdlc-playbook/)：想先看懂整個 AI 開發流程，再決定要設哪些。

## 結論

如果只記一件事：hook、MCP server 和 plugin 帶來的程式，都以你的完整權限在沙箱外執行。每加一條 hook、每裝一個 plugin，都先讀過它要跑的指令。

## 延伸閱讀

- [Codex CLI 完整教學：沙箱、核准、rules、codex exec](/posts/codex-cli-complete-guide/)：同時用 Codex 時，對照兩邊的沙箱、核准與 hook。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：plugin、skill 與 MCP 帶來的供應鏈風險。
- [OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十項風險逐一檢查整套設定。
