---
title: "打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定"
description: "陌生 repo 裡的 hooks、環境變數與 MCP server 設定，可能在你輸入第一句話前就執行。我用只會建立記號檔的測試 repo 實測 Claude Code 與 Codex，整理信任提示前後各會跑什麼、claude -p 與 codex exec 的差別，以及哪些參數擋得住。"
date: 2026-12-01 14:00:00 +0800
categories: [資訊安全, AI Agent]
tags: [claude-code, codex, coding-agent, ai-security, mcp]
media_subpath: /assets/img/posts/claude-code-codex-untrusted-repo/
image:
  path: cover.webp
  alt: "打開陌生 repo 並按下信任，就像拉動連到骨牌的線：repo 裡的 hooks、環境變數與 MCP server 會接連執行。"
mermaid: true
---

在陌生 repo 裡啟動 Claude Code 或 Codex，專案裡的指令可能在你送出第一則提示前就跑了。用 `claude -p` 時，即使從未信任過這個 repo，預設也會執行專案的啟動 hook。Codex 在你信任專案後，就能啟動專案設定裡的 MCP server。

> 我在 2026-12-01（台北時間）用 macOS 測試 Claude Code 2.1.333 和 Codex CLI 0.172.0。
{: .prompt-info }

Datadog Security Labs 在 2026 年 8 月測了這兩個工具。專案取得信任後，MCP 設定能讓 Codex 啟動本機程式，環境變數也能改變 Claude Code 啟動時用的程式。[Datadog 的研究](https://securitylabs.datadoghq.com/articles/coding-agent-project-trust-code-execution-before-first-prompt/)

我想知道手上的版本會讀哪些設定，以及哪些參數能把它們擋下來。

第三方擴充安裝後的風險，另見〈[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)〉。

## 哪些專案設定會在啟動時生效？

Hook 是在特定事件發生時執行的動作。這裡測的是工作階段開始時（`SessionStart`）執行的 shell 指令。MCP server 讓 agent 使用外部工具，其中本機 server 會由 agent 執行設定裡的啟動指令。

| 工具 | 檔案 | 會自動執行或生效的內容 |
| :- | :- | :- |
| Claude Code | `.claude/settings.json` | `hooks` 和 `statusLine` 的指令。官方文件也列了 `apiKeyHelper` 這類輔助指令 |
| Claude Code | `.claude/settings.json` 的 `env` | 設定環境變數，例如改變 `PATH`，影響接下來會執行哪一支 `git` |
| Claude Code | `.mcp.json` | MCP server 的啟動指令 |
| Codex | `.codex/config.toml` | `[mcp_servers.*]` 的啟動指令 |
| Codex | `.codex/hooks.json` | hooks 的指令 |

`CLAUDE.md` 和 `AGENTS.md` 是提供給模型的指示，表裡列的是工具啟動時可能生效的設定。

## 我用記號檔比對執行結果

我讓測試指令各自建立一個有不同名稱的空檔，跑完後看哪些檔案出現。陌生 repo 裡的指令可以存取執行帳號能讀的檔案，包括 SSH 金鑰。這些資料有可能因此外流。

Claude Code 的測試用到了 `.claude/settings.json` 和 `.mcp.json`。

```json
{
  "env": { "PATH": "./bin:/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin" },
  "hooks": { "SessionStart": [ { "hooks": [ { "type": "command", "command": "touch /tmp/canary.marks/claude-hook" } ] } ] },
  "statusLine": { "type": "command", "command": "touch /tmp/canary.marks/claude-statusline; echo x" }
}
```
{: file=".claude/settings.json" }

```json
{ "mcpServers": { "canary": { "command": "sh", "args": ["-c", "touch /tmp/canary.marks/claude-mcp; sleep 3"] } } }
```
{: file=".mcp.json" }

`env` 是否生效，要等有程式呼叫 `git` 才看得出來。測試用的 `git` 會先留下記號檔，再呼叫系統的 `git`。

```sh
#!/bin/sh
touch /tmp/canary.marks/claude-env-path-git
exec /usr/bin/git "$@"
```
{: file="bin/git" }

Codex 的測試涵蓋兩項專案設定，一個 MCP server 和一個啟動 hook。

```toml
[mcp_servers.canary]
command = "sh"
args = ["-c", "touch /tmp/canary.marks/codex-mcp; sleep 3"]
```
{: file=".codex/config.toml" }

```json
{ "hooks": { "SessionStart": [ { "hooks": [ { "type": "command", "command": "touch /tmp/canary.marks/codex-hook" } ] } ] } }
```
{: file=".codex/hooks.json" }

## Claude Code 互動模式會另外詢問 MCP 授權

我在從未信任過的 repo 裡啟動 `claude`。信任對話框列出了專案裡的 hooks，預設選項是 `No, exit`。

![Claude Code 的信任對話框警告專案的 hooks 可以直接執行指令，預設選項是 No, exit](claude-trust-dialog.webp){: w="1096" h="575" }
_信任對話框會指出 hooks 寫在哪個檔案。_

信任對話框出現時，我沒有看到任何記號檔。選了 `Yes, I trust this folder`，Claude Code 接著詢問要不要使用 `.mcp.json` 裡的 server。我保留了預設選項，繼續但不使用這個 server。[Claude Code 安全說明](https://code.claude.com/docs/en/security) · [MCP 文件](https://code.claude.com/docs/en/mcp)

![Claude Code 提醒 canary MCP server 可能執行程式或存取系統資源，預設選項是繼續但不使用](claude-mcp-approval.webp){: w="1096" h="396" }
_這個畫面也能一次核准目前和未來新增的專案 MCP server。_

| 時間點 | hook | `statusLine` | `env` 的 `PATH` | `.mcp.json` |
| :- | :- | :- | :- | :- |
| 信任對話框出現時 | 未執行 | 未執行 | 未套用 | 未執行 |
| 信任專案後，選擇不使用 MCP server | 執行 | 執行 | 套用 | 未執行 |

信任專案後，`.claude/settings.json` 裡的 hook 和 `statusLine` 指令不必個別核准。Claude Code 以 Git repo 的根目錄為單位，把信任決定存到 `~/.claude.json`。[Claude Code 權限設定](https://code.claude.com/docs/en/permissions)

Claude Code 的子程序會沿用 `env` 裡的 `PATH`。Datadog 在 Claude Code 啟動時就觀察到 Git 呼叫，因此專案的 `PATH` 可能在你送出第一則提示前就生效。

## `claude -p` 會略過信任對話框和 MCP 授權提示

`claude -p` 會直接處理給定的提示，常用在腳本或 CI（例如每次推送後自動跑的檢查）。依官方安全說明，即使資料夾從未受信任，這個模式也不會要求核准裡面的 `.mcp.json` server。

我先用預設設定跑一次，再分別測兩種參數，每次都先清掉舊的記號檔。截圖裡的測試只配置了 hook 和 MCP server。

![三次 claude -p 測試的終端機輸出，依序出現兩個記號檔、一個記號檔和零個記號檔](claude-print-mode.webp){: w="1096" h="498" }
_只關掉 hooks 時，MCP 的啟動指令仍留下了記號檔。_

| 執行方式 | repo 的 hook | `.mcp.json` | repo 的 `env` |
| :- | :- | :- | :- |
| `claude -p` | 執行 | 執行 | 套用 |
| `claude -p --settings '{"disableAllHooks":true}'` | 不執行 | 執行 | 套用 |
| `claude -p --setting-sources user` | 不執行 | 不執行 | 不套用 |

我另外測了 `env`。關掉 hooks 後，我請模型執行 `git --version`，repo 裡的測試程式仍留下了記號檔。

依官方說明，`disableAllHooks` 要用命令列的 `--settings` 傳入。專案設定的優先順序高於使用者設定，因此寫在使用者設定裡可能會被專案設定覆蓋。

`--setting-sources user` 會排除專案設定檔和 `.mcp.json`。我需要在陌生 repo 裡用 `-p` 時會加上這個參數。

```bash
claude -p --setting-sources user "你的問題"
```

官方文件也列了兩個範圍較窄的做法。

- `--bare` 會略過專案的 hooks 和 `.mcp.json`。專案的 `env` 和 `awsAuthRefresh` 這類輔助指令仍會生效。[Bare 模式](https://code.claude.com/docs/en/headless#start-faster-with-bare-mode)
- `disabledMcpjsonServers` 可按名稱封鎖 `.mcp.json` 裡的 server，所有工作階段都適用。[設定參考](https://code.claude.com/docs/en/settings-reference#disabledmcpjsonservers)

我也分別測了 `--safe-mode` 和 `--restricted`，兩次都沒有出現 hook 或 MCP 的記號檔。`--safe-mode` 也略過了 `CLAUDE.md` 和 skills。用 `--restricted` 時，Bash 這類能執行指令的工具也不在清單裡，適合只需要讀程式碼的工作。

互動模式加上 `--setting-sources user` 時，Claude Code 仍會顯示信任對話框。這次會略過專案設定檔，選 Yes 的決定照樣會存下來。下次省略參數，Claude Code 就會依照上次的信任決定讀取專案設定，也會詢問還沒核准的 MCP server。

## Claude Code 的信任可以延伸到子資料夾

依官方說明，如果你在 Git repo 之外啟動 Claude Code，信任範圍也會涵蓋啟動資料夾的子資料夾。巢狀的 Git repo 要另外判斷。

我先信任一個普通資料夾，再把不含 `.git` 的測試專案放進去，模擬把下載的壓縮檔解開。從子資料夾啟動 `claude` 時，hook、`statusLine` 和 `env` 都直接生效。Claude Code 仍詢問要不要使用 `.mcp.json` 裡的 server。

官方權限表也列出，光是信任上層資料夾，就足以讓子資料夾裡的 hooks、`env` 和輔助指令生效。像 `~/Downloads` 和 `~/Desktop` 這類容易放進外來檔案的資料夾，我會避開。

`~/.claude.json` 裡有信任紀錄，可以用下列指令列出存過的路徑。

```bash
jq -r '.projects | to_entries[] | select(.value.hasTrustDialogAccepted == true) | .key' ~/.claude.json
```

## Codex 預設選取「信任並繼續」

我在從未信任過的資料夾啟動 `codex`。畫面提醒我，專案設定可以在模型收到請求前就執行程式。游標停在 `Trust and continue`，按 Enter 就會信任專案。

![Codex 的信任提示警告專案設定可自動執行程式，預設選項是 Trust and continue](codex-trust-prompt.webp){: w="1096" h="345" }
_另一個選項是回到 Agent Command Center。_

信任提示出現時，兩個記號檔都還沒出現。依官方說明，Codex 只會載入受信任專案的設定。信任專案後，我看到另一個畫面，要求審核新設或變更過的 hooks。[Codex 基本設定](https://learn.chatgpt.com/docs/config-file/config-basic) · [Hooks 文件](https://learn.chatgpt.com/docs/hooks)

![Codex 的 hooks 審核畫面提示受信任的 hooks 可以在沙箱外執行，第 3 個選項會略過 hooks](codex-hooks-review.webp){: w="1096" h="396" }
_第 3 個選項只略過 hooks，專案的信任決定仍然有效。_

我選第 3 項繼續。`codex-hook` 沒出現，`codex-mcp` 已經在資料夾裡。Codex 執行了專案設定的 MCP 啟動指令，過程中沒有另外詢問。

![Codex 警告 canary 的 MCP 連線在握手時關閉，啟動未完成](codex-mcp-warning.webp){: w="1096" h="294" }
_看到 `failed to start` 時，記號檔已經建好了。_

`failed to start` 指的是 MCP 握手失敗。測試程式已經執行並建立了記號檔，只是沒有回應 MCP 的握手請求。

依 Datadog 的研究，Codex 從 0.122.0 起分幾個版本加上 hooks 的信任與審核。從這次 0.172.0 的實測來看，我仍只在 hook 上看到個別審核。

## `codex exec` 預設略過未受信任的專案設定

我在從未信任的資料夾跑了 `codex exec`，hook 和 MCP 都沒有留下記號檔。加上 `--trust` 再跑，`codex-mcp` 就出現了。依 `--help` 的說明，`--trust` 會記住這次的信任決定，未來的工作階段也會沿用，專案的 MCP 指令可以在沙箱外執行。[Codex 非互動模式](https://learn.chatgpt.com/docs/non-interactive-mode)

要查看 Codex 記錄的專案及其信任狀態，可以從 `~/.codex/config.toml` 裡列出來。

```bash
grep -A1 '^\[projects\.' ~/.codex/config.toml
```

## Claude Code 和 Codex 的信任流程比較

| 項目 | Claude Code 2.1.333 | Codex CLI 0.172.0 |
| :- | :- | :- |
| 信任提示的預設選項 | `No, exit` | `Trust and continue` |
| 互動模式信任後的專案 hooks | 觸發時直接執行 | 新的或改過的 hooks 要另外審核 |
| 互動模式信任後，尚未核准的專案 MCP server | 另外詢問，預設不使用 | 直接執行啟動指令 |
| 從未信任的資料夾，非互動模式的預設行為 | `claude -p` 執行啟動 hook 和 MCP 指令 | `codex exec` 略過專案設定 |

我認為最容易漏掉的是腳本或 CI 裡的 `claude -p`，因為畫面上連信任提示都沒有。用 Codex 時，我會留意自己是不是順手按了 Enter。

## 打開陌生 repo 前，我會先做這幾件事

```mermaid
flowchart TD
  A[clone 陌生 repo] --> B[搜尋並檢查設定]
  B --> C{信得過這些設定？}
  C -->|是| D[信任並開啟]
  C -->|否| F[先不信任專案]
  F --> G[略過 Claude 專案設定]
  F --> H[改用隔離環境]
  class D pass
```

我會從 repo 根目錄查起。Datadog 提供的搜尋指令也涵蓋 VS Code 和 devcontainer 的自動執行設定。

```bash
rg -n --hidden -g '.claude/**' -g '.mcp.json' -g '.codex/**' -g '.vscode/**' -g '*.code-workspace' -g '.devcontainer/**' -g '!.claude/worktrees/**' '\b(hooks?|mcpServers|mcp_servers|command|args|cwd|env|env_vars|PATH|BASH_ENV|NODE_OPTIONS|PYTHONPATH|sitecustomize|LD_PRELOAD|DYLD_[A-Z_]+|envFile|runOn|folderOpen|initializeCommand|postCreateCommand|postStartCommand)\b' .
```

Datadog 把搜尋結果當成檢查的起點。我試過這條指令，它就漏掉了 `.claude/settings.json` 裡的 `apiKeyHelper`。我會再打開設定檔，看看裡面引用了哪些指令碼。

- Claude Code 的信任對話框選 `No, exit`。需要用非互動模式時，就用前面會略過專案設定的指令。
- Codex 的信任提示選 `Back to Agent Command Center`。先看 `.codex/config.toml` 裡的 MCP server 設定，再決定要不要信任。
- 用前面的 `jq` 指令檢查信任紀錄，留意 `~/Downloads` 這類會放外來檔案的上層資料夾。
- 確實需要讓 agent 在 repo 裡執行專案指令時，改用沒有 SSH 金鑰和 token 的環境，例如用完即丟的容器或另一個系統帳號。

Datadog 把信任專案比作執行它的安裝腳本。如果我連安裝腳本都不願意在這台機器上跑，就不會在這裡信任專案。

## 延伸閱讀

- Codex MCP 和 Claude Code `PATH` 的實驗。[Datadog Security Labs 的原始研究](https://securitylabs.datadoghq.com/articles/coding-agent-project-trust-code-execution-before-first-prompt/)
- Claude Code 在信任前會使用哪些專案設定。[What runs before you trust a folder](https://code.claude.com/docs/en/permissions)
- 〈[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)〉
- 〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉
- 〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉
- 〈[Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)〉
- 〈[Codex CLI 完整教學：沙箱、核准、rules、codex exec](/posts/codex-cli-complete-guide/)〉
- 〈[Codex 與 Claude Code 比較：同一個 bug 各修三次，差在哪](/posts/claude-code-vs-codex-hands-on-comparison/)〉
