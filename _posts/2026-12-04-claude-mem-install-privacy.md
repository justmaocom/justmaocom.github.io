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

[claude-mem](https://github.com/thedotmack/claude-mem) 把 Claude Code 的工作過程整理成筆記，讓新對話接得上前一次的進度。預設情況下，提示詞會原文存進本機資料庫，匿名遙測也開著。我用一個空的家目錄實測，看看哪些設定得先改，移除後又有哪些檔案要自己清。

> 我在 2026 年 12 月 4 日（台北時間）用 Claude Code 2.1.336 和 macOS 27.2 實測 claude-mem 17.2.1。這個專案三週內從 15.x 更新到 17.x，換了版本，指令、預設值和輸出都可能不同。
{: .prompt-info }

## claude-mem 怎麼把上一個對話的進度帶過來？

claude-mem 是 Alex Newman（@thedotmack）維護的開源擴充套件，採 Apache-2.0 授權。它透過 hooks 記下 Claude Code 讀檔、改檔和執行指令的過程。

Hook 是 Claude Code 在特定事件發生時自動執行的指令，寫法見〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉。

```mermaid
flowchart LR
  A[你送出提示詞] --> B[hooks 收到事件]
  B --> C[本機 worker]
  C --> D[觀察模型寫筆記]
  D --> E[("SQLite 資料庫")]
  E --> F[下次開工注入摘要]
```

worker 是在本機執行的背景服務。觀察模型（observer）負責把工具的輸入和輸出整理成筆記，提示詞則另存一份。依官方文件，同一個專案到第二個工作階段才會帶入先前的記憶。

我查了 17.2.1 的 `hooks.json`，與這個流程有關的事件如下。

| Hook 事件 | claude-mem 做的事 |
| --- | --- |
| `SessionStart` | 啟動 worker，把先前的記憶放進新對話 |
| `UserPromptSubmit` | 建立工作階段，存下提示詞 |
| `PreToolUse`（Read、Bash、Grep、Glob） | 工具執行前查找相關記憶 |
| `PostToolUse`、`PostToolUseFailure` | 把工具的輸入和輸出交給 worker 處理 |
| `Stop`、`SubagentStop`、`SessionEnd` | 在對話停止或結束時產生摘要、收尾 |

`PostToolUse` 的比對條件是 `*`，所以任何工具都可能觸發它。是否留下紀錄，還要看工具和專案有沒有被排除。

## 安裝前先關遙測

照預設設定，claude-mem 會透過 PostHog 傳送匿名使用資料（遙測）。互動式安裝會問你要不要開啟遙測。非互動式安裝沿用既有設定，沒有設定就照預設開啟遙測。關閉指令在安裝前就能用，我先關掉，再查狀態。詳見[遙測文件](https://docs.claude-mem.ai/telemetry)。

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

依官方文件，想看一筆遙測事件會帶哪些資料，可以先開 debug 模式。這個模式只把原本要送出的遙測內容印到終端機。

```bash
export CLAUDE_MEM_TELEMETRY_DEBUG=1
```

我實測了兩種順序。保留預設值做非互動式安裝，終端機印出了 `install_completed`。先關掉遙測再裝，這筆事件就沒出現。

我看到的 `install_completed` 包含以下資料。

- claude-mem 版本、作業系統和版本、CPU 架構
- 語系，我的是 `zh-TW`
- 安裝給哪個 agent，以及觀察模型的供應商（provider）
- Node.js、Bun、uv 和 Claude Code 的版本
- 安裝耗時及是否成功

這筆事件沒有檔案路徑、專案名稱或提示詞。官方文件也把這三項和原始碼列為不收集的資料。

依官方文件，程式按下表的順序讀取設定。上面的停用指令會把最後一列的 `enabled` 寫成 `false`。

| 設定 | 怎麼生效 |
| --- | --- |
| `DO_NOT_TRACK=1` | 通用的環境變數，優先於其他設定 |
| `CLAUDE_MEM_TELEMETRY` | 只影響 claude-mem。`0` 停用，`1` 啟用 |
| `~/.claude-mem/telemetry.json` | `enabled` 記錄你是否同意傳送遙測 |

我設了 `DO_NOT_TRACK=1` 再查狀態，`Decided by` 變成 `DO_NOT_TRACK environment variable`。

遙測開啟時，claude-mem 也會回報錯誤訊息和堆疊追蹤（stack trace，出錯時的函式呼叫紀錄）。依官方文件，送出前會遮蔽路徑、電子郵件地址和金鑰，送出後無法單獨刪除某筆回報。若只想停用錯誤回報，設 `CLAUDE_MEM_TELEMETRY_ERRORS=0`。

## 用 `--provider claude` 安裝可以跳過 cmem.ai 登入

在終端機互動安裝時，安裝程式會先問要不要留下電子郵件地址。按 Enter 就能跳過。填了的話，地址會和 claude-mem 版本、作業系統一起送到它的雲端服務 cmem.ai。詳見[安裝文件](https://docs.claude-mem.ai/installation)。

接著，安裝程式會開啟瀏覽器，讓你選擇把記憶留在本機，或試用 30 天的 Cloud Sync（付費的跨裝置同步）。我用參數直接指定安裝方式，整個流程都在終端機完成。

```bash
npx claude-mem install --ide claude-code --provider claude --no-auto-start
```

- `--ide claude-code` 只安裝 Claude Code 的擴充套件。
- `--provider claude` 用你已登入的 Claude 帳號執行觀察模型，預設用 Haiku，會計入你的 Claude 方案用量。選這個就可以跳過 cmem.ai 登入。
- `--no-auto-start` 讓安裝程式先別啟動 worker，留時間改設定。

我這次的安裝摘要裡，Cloud Sync 是關的，Claude Code 內建的自動記憶（auto memory）也照預設保留。

```text
  Version:     17.2.1
  Agents:      claude-code
  Account:     Not required (local provider)
  Cloud sync:  OFF (local)
  Auto-memory: left enabled (native Claude Code memory preserved)
```
{: .nolineno }

依安裝文件，Node.js 要用 20.x 的 20.19 以上版本，或 22.12 以上版本。Claude Code 至少要 2.1.139。缺少 Bun（JavaScript 執行環境）或 uv（Python 套件工具）時，安裝程式會補上。我這次看到它裝了 Bun 1.4.5。

`npm install -g claude-mem` 只會裝 SDK（供程式呼叫的函式庫）。官方文件提醒，這樣裝不會替 Claude Code 註冊 hooks。

也可以在 Claude Code 用 `/plugin` 從 marketplace（擴充套件目錄）安裝。安裝前可以對照〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉逐項檢查。

## 安裝程式改了哪些檔案？

裝完後，我比對了家目錄。除了 Claude Code 的設定和擴充套件，安裝程式還寫了自己的資料目錄和啟動器。

| 位置 | 變動 |
| --- | --- |
| `~/.claude/settings.json` | `enabledPlugins` 多了 `claude-mem@thedotmack` |
| `~/.claude/plugins/` | 新增擴充套件檔案，marketplace 登記為 `autoUpdate: true` |
| `~/.local/bin/claude-mem` | 新增 hooks 使用的啟動器（launcher） |
| `~/.zshrc` | 多兩行，把 `~/.local/bin` 加進 `PATH` |
| `~/.claude-mem/` | 存放資料庫、設定檔和記錄檔，目錄只有目前的使用者能存取 |
| `~/.bun/` | 安裝程式補裝的 Bun |

```bash
# Added by claude-mem installer for claude-mem
export PATH="$HOME/.local/bin:$PATH"
```
{: file="~/.zshrc" }

如果想自己管 `PATH`，可以在執行安裝前先設好環境變數 `CLAUDE_MEM_SKIP_SHELL_RC=1`。依官方設定文件，Claude Code 開啟工作階段時也會檢查這個變數。要讓 hooks 讀到它，可以從 shell 傳入，或放在 Claude Code `settings.json` 的 `env` 裡。

這麼做時，`~/.local/bin` 得自己加進 `PATH`。

## 第一次啟動 worker 前先打開自動遮蔽

自動遮蔽（auto-redaction）預設關閉。啟用後，claude-mem 會在存檔前把符合規則的金鑰或密碼換成佔位符。把下面兩個設定加進現有的 `~/.claude-mem/settings.json`。

```json
{
  "CLAUDE_MEM_REDACT_ENABLED": "true",
  "CLAUDE_MEM_REDACT_GENERIC_ENABLED": "true"
}
```
{: file="~/.claude-mem/settings.json" }

`CLAUDE_MEM_REDACT_ENABLED` 啟用 42 條辨識規則，涵蓋 AWS、GitHub 和 OpenAI 等固定格式的金鑰。`CLAUDE_MEM_REDACT_GENERIC_ENABLED` 再加 4 條通用規則，例如 `password=` 和 `Authorization: Bearer`。

Azure 和 GCP 服務帳號的 JSON 憑證要另外加自訂規則。可先對照[自動遮蔽文件](https://docs.claude-mem.ai/usage/auto-redaction)的清單，確認你用的憑證格式在不在裡面。

## 啟動前也可以排除專案、關掉截圖保留

我會先把客戶專案和受保密條款約束的 repo 加進排除清單。如果整台電腦都用來處理這類資料，我會乾脆不裝。

下表是[官方設定文件](https://docs.claude-mem.ai/configuration)和 17.2.1 原始碼裡的預設值。這些設定都在 `~/.claude-mem/settings.json`。worker 如果已經在跑，改完要重啟。

| 項目 | 預設 | 怎麼改 |
| --- | --- | --- |
| 排除整個專案 | 不排除 | 在 `CLAUDE_MEM_EXCLUDED_PROJECTS` 填入路徑樣式，用逗號分隔 |
| 保留工具回傳的截圖 | 開，存在本機 | 把 `CLAUDE_MEM_MEDIA_CAPTURE_ENABLED` 設成 `"false"` |
| 略過特定 shell 指令 | 不略過 | 在 `CLAUDE_MEM_SKIP_BASH_PATTERNS` 填入正規表示式 |
| 不記錄的工具 | `Skill`、`TodoWrite` 等五個 | 修改 `CLAUDE_MEM_SKIP_TOOLS` |
| claude-mem 自己的更新器 | 開，每天檢查，閒置時安裝 | 把 `CLAUDE_MEM_AUTO_UPDATE` 設成 `"false"` |

claude-mem 自己的更新器只安裝作者指定的版本。我在 12 月 4 日上午（台北時間）查證時，npm 上最新的是 17.2.2，作者指定的自動更新版本也是 17.2.2，比我實測的 17.2.1 新一版。兩個版號不同，是因為查證時已經有新版。

Claude Code 也會自動更新 marketplace 的擴充套件。我跑 `npx claude-mem doctor` 時，這個開關顯示為開啟。想手動決定何時更新，除了改上表的設定，也要到 `/plugin` 的 **Marketplaces** 關掉 claude-mem 所在目錄的自動更新。兩者的關係見[自動更新文件](https://docs.claude-mem.ai/auto-update)。

用 `--provider claude` 安裝時，Cloud Sync 是關的。日後如果開啟同步，觀察筆記和記錄下來的提示詞會上傳到你的 cmem.ai 帳號。仍開著截圖保留的話，截圖也會同步。資料範圍見 [Cloud Sync 文件](https://docs.claude-mem.ai/cloud-sync)。

記憶也可能混入錯誤資訊，之後又被帶進新對話。這類風險見〈[OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)〉的 ASI06。

## worker 預設只接受本機連線，API 可以加權杖

安裝好後，開新的 Claude Code 工作階段也會啟動 worker。改完上面的設定，再開 Claude Code。也可以用下面的指令手動啟動 worker 並確認狀態。

```bash
npx claude-mem start
npx claude-mem status
```

```text
Worker is running
  PID: 69733
  Port: 37701
  Version: 17.2.1
```
{: .nolineno }

我用 `lsof` 確認 worker 只聽 `127.0.0.1`，區域網路上的其他電腦無法直接連線。依官方文件，預設埠號是 `37700 + (uid % 100)`，`uid` 是作業系統配給你的使用者編號。我這次用的是 37701。

依官方文件，在瀏覽器開啟 `http://127.0.0.1:37701/viewer` 就能查看記憶和設定。請把 37701 換成 `status` 顯示的埠號。

預設情況下，能連到這個埠的本機程式都能讀取 API。我用下面的指令就讀到了已儲存的提示詞。

```bash
curl -s http://127.0.0.1:37701/api/prompts
```

在多人共用的主機上，可以在 `~/.claude-mem/settings.json` 加入一組隨機權杖（token），讓 API 檢查呼叫端有沒有帶上權杖。若 worker 已啟動，改完要重啟。

```json
{
  "CLAUDE_MEM_LOCAL_API_TOKEN": "換成一串夠長的隨機字串"
}
```
{: file="~/.claude-mem/settings.json" }

```bash
npx claude-mem restart
```

我加上權杖並重啟後，用原來的 `curl` 指令收到 `401`，hooks 仍能照常寫入。依官方文件，這時開啟 viewer 的網址要加上 `?token=<權杖>`。

## `<private>` 會在儲存前去掉標籤內的內容

claude-mem 把提示詞存在 `~/.claude-mem/claude-mem.db` 的 `user_prompts` 表。我在還沒打開自動遮蔽時，把下面的提示詞交給 `UserPromptSubmit` hook，再用 SQLite 查儲存結果。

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

資料庫裡少了標籤內的主機名稱和帳號，標籤外的假金鑰仍是原文。Claude 在當次對話依然看得到這些內容。依[隱私標籤文件](https://docs.claude-mem.ai/usage/private-tags)，工具輸入和輸出裡若帶有這個標籤，claude-mem 也會去掉標籤包住的部分。

如果是 `curl` 的回應自行印出一把金鑰，提示詞裡的標籤就包不到它。這時自動遮蔽可以比對工具回傳的文字。

## 實測自動遮蔽會擋下哪些內容？

我先只開 `CLAUDE_MEM_REDACT_ENABLED`，重啟 worker 後送出同一把假金鑰，加上一組測試用的資料庫密碼。這次 OpenAI 格式的假金鑰被 claude-mem 換成了佔位符 `<redacted type='openai_key'/>`，密碼還在。

```text
2|這把測試金鑰是 <redacted type='openai_key'/>，可以用嗎？資料庫密碼 DB_PASSWORD=hunter2hunter2
```
{: .nolineno }

再打開 `CLAUDE_MEM_REDACT_GENERIC_ENABLED`，`DB_PASSWORD` 的值也被遮住了。

```text
3|資料庫密碼 DB_PASSWORD=<redacted type='generic_password'/> 連不上
```
{: .nolineno }

自動遮蔽只處理啟用之後寫入的內容。我回去查第一筆提示詞，當時存下的假金鑰仍是原文。

## 移除後資料還在，要自己清理 `~/.claude-mem`

```bash
npx claude-mem uninstall
```

移除指令會逐一檢查支援的 agent，沒裝過的通常會顯示 `nothing to uninstall`。實測用的家目錄雖然是空的，但這台電腦本身裝了 Codex CLI。

所以輸出多了一行錯誤，說 Codex 的 marketplace `claude-mem-local` 沒有設定。我只為 Claude Code 安裝了 claude-mem，這行錯誤可以忽略，Claude Code 這邊照樣移除了。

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
| 擴充套件檔案與 `enabledPlugins` 裡的項目 | 已移除 |
| `~/.local/bin/claude-mem` 啟動器 | 已移除 |
| worker 程序 | 已停止 |
| `~/.claude-mem/` 裡的資料庫、設定和記錄檔 | 留著 |
| `~/.zshrc` 新增的兩行 | 留著，移除時會提示手動清理 |
| 安裝程式補裝的 Bun | 留著 |

確定不再需要保留任何本機記憶、提示詞或設定，再刪除整個資料目錄。

```bash
rm -rf ~/.claude-mem
```

如果曾開啟 Cloud Sync，cmem.ai 帳號裡的同步資料還要另外處理。

## 延伸閱讀

- [遙測收集的資料與停用方式](https://docs.claude-mem.ai/telemetry)
- [設定項目與預設值](https://docs.claude-mem.ai/configuration)
- 〈[Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)〉
- 〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉
- 〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉
- 〈[AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)〉
- 〈[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)〉
