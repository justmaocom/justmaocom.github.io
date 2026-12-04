---
title: "claude-mem 安裝教學：隱私設定、關閉遙測與完整移除"
description: "claude-mem 讓 Claude Code 記得上次做到哪，但提示詞會原文存進本機，匿名遙測預設開啟。實測 17.2.1：先關遙測再安裝、資料存在哪、用 private 標籤和自動遮蔽擋金鑰，以及移除後還留下什麼。"
date: 2026-12-04 10:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-mem, claude-code, claude-code-plugins, coding-agent, agent-memory, privacy, telemetry]
media_subpath: /assets/img/posts/claude-mem-install-privacy/
image:
  path: cover.webp
  alt: "裝 claude-mem 前先關遙測，啟動 worker 前打開自動遮蔽，移除後記得刪掉 ~/.claude-mem。"
mermaid: true
---

Claude Code 每開一個新對話就忘了上次做到哪，[claude-mem](https://github.com/thedotmack/claude-mem) 的做法是記下它的工作過程，下次開工先給一份摘要。代價是提示詞會原文存進本機資料庫，匿名遙測也預設開啟。我在一個空的家目錄裝了一次，記下該先改的設定，以及移除後還留下什麼。

> 本文以 claude-mem 17.2.1 實測，發布與查證日期都是 2026 年 12 月 4 日（台北時間）。環境是 Claude Code 2.1.336 與 macOS 27.2；這個專案三週內從 15.x 出到 17.x，其他版本的指令、預設值和輸出可能不同。
{: .prompt-info }

## claude-mem 用 hooks 記下每一次工具呼叫

claude-mem 是 Alex Newman（@thedotmack）維護的開源專案，採 Apache-2.0 授權。裝進 Claude Code 後它是一個 plugin（擴充套件），靠 hooks 記下 agent 讀檔、改檔和執行指令的過程。

hooks 是 Claude Code 在固定時機自動執行的指令，寫法見〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉。

```mermaid
flowchart LR
  A[你送出提示詞] --> B[hooks 收到事件]
  B --> C[本機 worker]
  C --> D[觀察模型寫筆記]
  D --> E[("SQLite 資料庫")]
  E --> F[下次開工注入摘要]
```

worker 是常駐在本機的背景服務。觀察模型（observer）是另外跑的一個模型，負責把工具的輸入和輸出整理成短筆記。依官方文件，同一個專案要到第二個工作階段才會開始注入記憶。

我讀了 17.2.1 的 `hooks.json`，它註冊了這些事件。

| Hook 事件 | claude-mem 做的事 |
| --- | --- |
| `SessionStart` | 啟動 worker，把先前的記憶放進新對話 |
| `UserPromptSubmit` | 建立工作階段，存下你的提示詞 |
| `PreToolUse`（Read、Bash、Grep、Glob） | 工具執行前，先查有沒有相關記憶 |
| `PostToolUse`、`PostToolUseFailure` | 把工具的輸入和輸出交給 worker |
| `Stop`、`SubagentStop`、`SessionEnd` | 產生摘要，結束工作階段 |

`PostToolUse` 的比對條件是 `*`，所以每一次工具呼叫都會經過它。

依官方文件，用 `--provider claude` 安裝時，觀察模型用的是你自己的 Claude 方案用量。預設模型是 Haiku。Claude Code 本身也有自動記憶（auto memory），安裝程式預設會保留它。

## 先關遙測再安裝，安裝事件就不會送出

依[官方文件](https://docs.claude-mem.ai/telemetry)，claude-mem 的匿名使用分析（telemetry，透過 PostHog 送出）預設開啟。互動式安裝會讓你選一次。非互動的安裝不會問，例如請 agent 代跑，遙測就維持開啟。

關閉指令不需要先裝好 claude-mem，所以我先關再裝。

```bash
npx claude-mem telemetry disable
npx claude-mem telemetry status
```

```text
Telemetry: DISABLED
Decided by: telemetry.json config file
Install ID: none recorded
Config file: ~/.claude-mem/telemetry.json
Docs: https://docs.claude-mem.ai/telemetry
```
{: .nolineno }

想看它會送什麼，先設這個環境變數。依官方文件，debug 模式只把內容印到終端機，不會送出。

```bash
export CLAUDE_MEM_TELEMETRY_DEBUG=1
```

兩種順序我都在這個模式下試了。沒先關就用非互動模式安裝，輸出的結尾有一筆 `install_completed` 事件。先關再裝，就沒有這筆事件。

那筆 `install_completed` 帶的主要是這些欄位。

- claude-mem 的版本、作業系統與版本、CPU 架構
- 語系，我的是 `zh-TW`
- 安裝給哪個 agent、觀察模型用哪個 provider（模型來源）
- Node.js、Bun、uv 和 Claude Code 的版本
- 安裝花了多久、有沒有成功

裡面沒有路徑、專案名稱或提示詞。官方文件另外列了一張不會收集的清單，包含提示詞、檔案路徑、原始碼和專案名稱。

關閉遙測有四種做法。

| 做法 | 說明 |
| --- | --- |
| `DO_NOT_TRACK=1` | 通用的環境變數，優先於其他設定 |
| `CLAUDE_MEM_TELEMETRY=0` | 只針對 claude-mem 的環境變數 |
| `~/.claude-mem/telemetry.json` | `enabled` 是 `false`，`telemetry disable` 寫的就是這個檔 |
| `npx claude-mem telemetry disable` | 前面用的指令 |

官方文件說這四種依序檢查，第一個符合的生效。我設了 `DO_NOT_TRACK=1` 再查狀態，`Decided by` 就變成 `DO_NOT_TRACK environment variable`。

遙測開著時，錯誤訊息和 stack trace（程式出錯時的呼叫紀錄）也會送出。依官方文件，送出前會遮蔽路徑、email 和金鑰，但送出後無法單獨刪除。只想關掉這一項，可以設 `CLAUDE_MEM_TELEMETRY_ERRORS=0`。

## 用 `--provider claude` 安裝，不需要登入 cmem.ai

依[官方安裝文件](https://docs.claude-mem.ai/installation)，直接跑 `npx claude-mem install` 會先在終端機問 email。按 Enter 可以跳過，填了會連同版本和作業系統送到 cmem.ai（claude-mem 的雲端服務）。

接著它會開瀏覽器設定頁，讓你選本機記憶，或 Cloud Sync（付費的跨裝置同步）的 30 天試用。

我改用參數指定，整個流程留在終端機。

```bash
npx claude-mem install --ide claude-code --provider claude --no-auto-start
```

`--ide claude-code` 只設定 Claude Code。`--provider claude` 讓觀察模型用你已登入的 Claude 方案，不需要 claude-mem 帳號。`--no-auto-start` 先不啟動 worker，讓我有時間改設定。

以下是安裝摘要的其中幾行。

```text
  Version:     17.2.1
  Agents:      claude-code
  Account:     Not required (local provider)
  Cloud sync:  OFF (local)
  Auto-memory: left enabled (native Claude Code memory preserved)
```
{: .nolineno }

依官方文件，需要 Node.js 20.19 以上（或 22.12 以上）和 Claude Code 2.1.139 以上。缺少 Bun（JavaScript 執行環境）或 uv（Python 套件工具）時，安裝程式會自動補上。我這次它裝了 Bun 1.4.5。

`npm install -g claude-mem` 只會裝 SDK（給程式呼叫的函式庫），不會註冊 hooks，官方文件特別提醒不要用這個方式。

也可以在 Claude Code 裡用 `/plugin` 從 marketplace（plugin 的來源目錄）安裝。裝 plugin 前該看哪些檔案，見〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉。

## 安裝程式會改 `~/.claude`、`~/.zshrc` 和 `~/.local/bin`

裝完後，我逐一看了家目錄多了什麼。

| 位置 | 內容 |
| --- | --- |
| `~/.claude/settings.json` | `enabledPlugins` 多了 `claude-mem@thedotmack` |
| `~/.claude/plugins/` | plugin 檔案，marketplace 登記為 `autoUpdate: true` |
| `~/.local/bin/claude-mem` | 啟動器（launcher），每個 hook 都透過它執行 |
| `~/.zshrc` | 多兩行，把 `~/.local/bin` 加進 `PATH` |
| `~/.claude-mem/` | 資料庫、設定檔與記錄檔，權限是只有自己能讀寫 |
| `~/.bun/` | 安裝程式補裝的 Bun |

```bash
# Added by claude-mem installer for claude-mem
export PATH="$HOME/.local/bin:$PATH"
```
{: file="~/.zshrc" }

不想讓它動 shell 設定檔，可以設環境變數 `CLAUDE_MEM_SKIP_SHELL_RC=1`。依官方設定文件，安裝程式和每次開工時的檢查都會讀它，所以要設在 shell 或 Claude Code `settings.json` 的 `env` 裡。

這時要自己把 `~/.local/bin` 放進 `PATH`。

## worker 只聽 `127.0.0.1`，但本機的程式都能讀 API

設定改好後啟動 worker，再看它的狀態。

```bash
npx claude-mem start
npx claude-mem status
```

以下是 `status` 輸出的前幾行。

```text
Worker is running
  PID: 69733
  Port: 37701
  Version: 17.2.1
```
{: .nolineno }

我用 `lsof` 確認它只聽 `127.0.0.1`，區域網路上的其他電腦連不到。依官方文件，預設埠號是 `37700 + (uid % 100)`，uid 是你在這台電腦的使用者編號，所以我的是 37701。

依官方文件，用瀏覽器打開 `http://127.0.0.1:37701/viewer` 可以看記憶和設定，埠號換成你自己的。

同一台電腦上的任何程式都能呼叫這個 API，不需要密碼。我直接用 curl 就讀到了存下來的提示詞。

```bash
curl -s http://127.0.0.1:37701/api/prompts
```

在多人共用的主機上，或不想讓其他本機程式讀到，可以在設定檔加一組權杖（token），再重啟 worker。

```json
{
  "CLAUDE_MEM_LOCAL_API_TOKEN": "換成一串夠長的隨機字串"
}
```
{: file="~/.claude-mem/settings.json" }

```bash
npx claude-mem restart
```

我設好並重啟後，同一行 curl 回了 `401`，hooks 送進來的資料仍然照常存入。依官方文件，這時 viewer 的網址要加上 `?token=<權杖>`。

## 提示詞會原文存進資料庫，`<private>` 包住的不會

每一句提示詞都會存進 `~/.claude-mem/claude-mem.db` 的 `user_prompts` 資料表。我把下面這段提示詞直接餵給 `UserPromptSubmit` hook，再查資料庫。

```text
幫我看這個連線錯誤。
<private>
Host: internal-db.example.com
User: admin_user
</private>
另外這把測試金鑰是 sk-proj-FAKEFAKEFAKEFAKEFAKE1234，可以用嗎？
```
{: .nolineno }

```bash
sqlite3 ~/.claude-mem/claude-mem.db "SELECT id, prompt_text FROM user_prompts ORDER BY id DESC LIMIT 1;"
```

```text
1|幫我看這個連線錯誤。

另外這把測試金鑰是 sk-proj-FAKEFAKEFAKEFAKEFAKE1234，可以用嗎？
```
{: .nolineno }

`<private>` 裡的主機和帳號沒有存進去，標籤外的那把假金鑰原文照存。依[官方文件](https://docs.claude-mem.ai/usage/private-tags)，工具的輸入和輸出也會套用同一個標籤，而 Claude 在當次對話裡仍然看得到標籤內的內容。

這個標籤要你自己記得加。依官方文件，像 `curl` 回應裡印出來的金鑰，這類不是你自己打的內容，要靠下一節的自動遮蔽。

## 自動遮蔽預設關閉，開了才會擋常見金鑰

自動遮蔽（auto-redaction）用規則比對常見的金鑰格式，存進資料庫前換成佔位符。它預設關閉，要在設定檔打開。

```json
{
  "CLAUDE_MEM_REDACT_ENABLED": "true",
  "CLAUDE_MEM_REDACT_GENERIC_ENABLED": "true"
}
```
{: file="~/.claude-mem/settings.json" }

我先只開第一個鍵，重啟後送出同一把假金鑰，外加一組資料庫密碼。

```text
2|這把測試金鑰是 <redacted type='openai_key'/>，可以用嗎？資料庫密碼 DB_PASSWORD=hunter2hunter2
```
{: .nolineno }

`sk-` 開頭的金鑰被換掉了，密碼還在。第二個鍵也打開後，密碼才被遮住。

```text
3|資料庫密碼 DB_PASSWORD=<redacted type='generic_password'/> 連不上
```
{: .nolineno }

依[官方文件](https://docs.claude-mem.ai/usage/auto-redaction)，第一個鍵啟用 42 種有固定格式的金鑰規則，例如 AWS、GitHub 和 OpenAI。第二個鍵再加 4 種通用規則，例如 `password=` 和 `Authorization: Bearer`。Azure 與 GCP 服務帳號的 JSON 不在內建規則裡，要自己加自訂規則。

遮蔽只作用在開啟之後存入的內容。我先前存的第一筆提示詞，金鑰還是原文。

## 自動更新和截圖保留也預設開啟

下表的預設值來自[官方設定文件](https://docs.claude-mem.ai/configuration)和 17.2.1 的原始碼。這些鍵都寫在 `~/.claude-mem/settings.json`，改完要重啟 worker。

| 項目 | 預設 | 怎麼改 |
| --- | --- | --- |
| 自動更新 | 開，每天檢查，閒置時安裝 | `CLAUDE_MEM_AUTO_UPDATE` 設成 `"false"` |
| 保留工具回傳的截圖 | 開，存在本機 | `CLAUDE_MEM_MEDIA_CAPTURE_ENABLED` 設成 `"false"` |
| 排除整個專案 | 不排除 | `CLAUDE_MEM_EXCLUDED_PROJECTS` 填路徑樣式，用逗號分隔 |
| 略過特定指令 | 不略過 | `CLAUDE_MEM_SKIP_BASH_PATTERNS` 填正規表示式 |
| 不記錄的工具 | `Skill`、`TodoWrite` 等五個 | 改 `CLAUDE_MEM_SKIP_TOOLS` |
| Cloud Sync | 用 `--provider claude` 安裝時關閉 | 維持關閉 |

自動更新有兩條路。claude-mem 自己的更新器每天檢查一次，只安裝作者指定的版本。我查證時 npm 上最新的是 17.2.1，作者指定的是 17.2.0。

另一條是 Claude Code 的 marketplace 自動更新，我跑 `npx claude-mem doctor` 時它顯示為開啟。依[官方文件](https://docs.claude-mem.ai/auto-update)，開關在 `/plugin` 的 Marketplaces 裡。想自己決定何時更新，兩邊都要關。

依[官方文件](https://docs.claude-mem.ai/cloud-sync)的警告，開了 Cloud Sync 之後，觀察筆記和完整的提示詞都會上傳到你的 cmem.ai 帳號。截圖保留開著時，截圖也會一起上傳。

我會把客戶專案和有保密條款的 repo 放進排除清單，或乾脆不在那台電腦上裝。記憶本身也可能被寫進錯的內容，風險見〈[OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)〉的 ASI06。

## 移除後資料還在，要自己刪 `~/.claude-mem`

移除只要一行指令。

```bash
npx claude-mem uninstall
```

移除指令會掃過所有支援的 agent，沒裝過的會顯示 nothing to uninstall。我的電腦有 Codex CLI，但只裝了 Claude Code 的整合。輸出因此多了一行錯誤，說 Codex 的 marketplace `claude-mem-local` 沒有設定。

輸出的結尾是這段提示。

```text
◇  Note ────────────────────────────────────────────────╮
│                                                       │
│  Your data directory at ~/.claude-mem was preserved.  │
│  To remove it manually: rm -rf ~/.claude-mem          │
│                                                       │
├───────────────────────────────────────────────────────╯
```
{: .nolineno }

我比對了移除前後的家目錄。

| 項目 | 移除後 |
| --- | --- |
| plugin 檔案與 `enabledPlugins` 的設定 | 已移除 |
| `~/.local/bin/claude-mem` 啟動器 | 已移除 |
| worker 程序 | 已停止 |
| `~/.claude-mem/`（資料庫、設定、記錄檔） | 留著 |
| `~/.zshrc` 的 `PATH` 那兩行 | 留著，輸出會提醒你自己刪 |
| 安裝程式補裝的 Bun | 留著 |

資料庫裡有你所有提示詞的原文。確定不再需要這些記憶，再刪掉整個資料目錄。

```bash
rm -rf ~/.claude-mem
```

## 啟動 worker 前先把設定改好

我照下面的順序做。這樣第一筆記憶存進去之前，該擋的都已經擋好。

1. 關閉遙測
2. 用 `--no-auto-start` 安裝
3. 打開自動遮蔽，設好排除清單
4. 啟動 worker

## 延伸閱讀

- claude-mem 收集哪些遙測資料、怎麼退出。[Telemetry](https://docs.claude-mem.ai/telemetry)
- 所有設定鍵與預設值。[Configuration](https://docs.claude-mem.ai/configuration)
- 〈[Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)〉
- 〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉
- 〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉
- 〈[AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)〉
- 〈[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)〉
