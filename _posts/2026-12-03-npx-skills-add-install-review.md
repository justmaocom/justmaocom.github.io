---
title: "npx skills add 教學：裝進 Claude Code、Codex 前先審查"
description: "用 npx skills add 把同一份 Agent Skill 裝給 Claude Code、Codex、Cursor。實測 1.10.0：檔案放在哪、在 agent 裡為何會全裝、裝之前看什麼，以及怎麼用 skills-lock.json 鎖版本。"
date: 2026-12-03 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, claude-code, codex, cursor, supply-chain-security, skills-cli]
media_subpath: /assets/img/posts/npx-skills-add-install-review/
image:
  path: cover.webp
  alt: "裝 skill 前先讀 SKILL.md、用 lock 檔鎖版本，同一份可給三個 agent 共用。"
mermaid: true
---

用 `npx skills add`，一行指令就能把同一份 Agent Skill 裝給 Claude Code、Codex 和 Cursor。我請 Claude Code 代跑時，CLI 跳過了確認，連評估結果標記要先審查的 skill 都裝了。裝之前先讀 `SKILL.md` 和隨附的檔案，再指定要裝哪個 skill、裝給哪些 agent。

> 本文以 skills 1.10.0（2026 年 12 月 2 日發布）實測，查證日期是 2026 年 12 月 3 日。CLI 需要 Node.js 22.20 以上，其他版本的指令和輸出可能不同。
{: .prompt-info }

## Vercel 的 `skills` CLI 支援近 80 個 agent

[vercel-labs/skills](https://github.com/vercel-labs/skills) 是 Vercel Labs 以 MIT 授權釋出的 CLI，npm 套件名稱是 `skills`。它會從 Git 儲存庫（例如 GitHub 或 GitLab）或本機路徑找出 skill，再放到 agent 會讀取的目錄。

每個 skill 都有一份 `SKILL.md`，寫明何時使用、要做什麼。寫法見〈[自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)〉。

Vercel 在 [1.10.0 版的 README](https://github.com/vercel-labs/skills/blob/v1.10.0/README.md) 列了支援清單，OpenCode 也在裡面。要找公開的 skill，可以到 [skills.sh](https://skills.sh) 搜尋。

搜尋時別只看名次和安裝數。2026 年 12 月 21 日，安裝數很不自然的惡意 skill 登上了榜首，用的還是官方 skill 的名稱。手法和檢查方式見〈[skills.sh 榜首是惡意 skill：LeaderboardCoup 手法與檢查方法](/posts/skills-sh-leaderboardcoup-check/)〉。

| 指令 | 做什麼 |
| --- | --- |
| `add <來源> --list` | 列出來源裡有哪些 skill，不安裝 |
| `use <來源>@<skill>` | 印出要交給 agent 的完整 prompt，不安裝 |
| `add <來源> --skill <skill> -a <agent>` | 選擇要安裝的 skill 和安裝目標 |
| `list` | 列出已安裝的 skill，並將專案內的 skill 和 `skills-lock.json` 比對 |
| `check` | 檢查上游更新，以及專案內的 skill 有沒有被改過 |
| `install` | 依 `skills-lock.json` 還原 skill |
| `remove` | 移除 skill |

放進 CI（每次推上去就自動跑的檢查）或團隊腳本時，我會把指令裡的 `npx skills` 換成 `npx skills@1.10.0`，固定用這一版 CLI。

## 裝之前先用 `--list` 看來源裡有哪些 skill

我拿 Vercel 的 [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) 當例子，先在專案根目錄列出可用的 skill。

```bash
npx skills add vercel-labs/agent-skills --list
```

這次列出 9 個 skill 的名稱和簡介，專案裡沒有新增 skill 檔案。下面是其中兩個。

```text
◇  Found 9 skills
│
◇  Available Skills
│
│    web-design-guidelines
│
│      Review UI code for Web Interface Guidelines compliance. Use when asked to "review my UI", ...
│
│    writing-guidelines
│
│      Review docs/prose for Writing Guidelines compliance. Use when asked to "review my docs", ...
│
└  Use --skill <name> to install specific skills
```
{: .nolineno }

從簡介大致看得出 skill 的用途。要知道它會叫 agent 做什麼，得打開 `SKILL.md` 和裡面提到的檔案。

## 讀 `SKILL.md`，看 agent 會執行哪些指令

我會先在 GitHub 打開 skill 的資料夾，例如 `skills/writing-guidelines/`。要看 CLI 會交給 agent 的提示詞，可以用 `use` 印出來。

```bash
npx skills use vercel-labs/agent-skills@writing-guidelines | less
```

我跑完後確認專案裡沒有多出任何 skill。審查時把 `--agent` 留掉，這個選項會讓 CLI 啟動 agent，並把剛產生的提示詞交給它。

agent 採用 skill 裡的指示時，會用它當下的權限執行。我會先看這幾處。

- 叫 agent 執行的指令，以及隨附的腳本，例如 `scripts/` 或 `.sh` 檔。
- 哪些步驟會從網路取得內容，再把內容當作指示。
- agent 會讀寫哪些檔案，以及需要哪些憑證或環境變數。

同一個 repo 裡，`web-design-guidelines` 把檢查規則跟 skill 一起打包。`writing-guidelines` 每次審查都會重新下載規則。

| | `web-design-guidelines` | `writing-guidelines` |
| --- | --- | --- |
| 規則從哪來 | 隨 skill 附上的 `references/command.md` | 每次執行用 WebFetch 抓 GitHub `main` 分支上的 `command.md` |
| 怎麼固定規則版本 | 附上上游 commit 與 SHA-256（內容雜湊），並要求使用隨附的檔案 | 每次讀取當時的 `main` |
| 12 月 3 日的 Snyk 評估 | Low Risk | Med Risk，2 個問題 |

`writing-guidelines` 的 `SKILL.md` 寫著「Fetch fresh guidelines before each review」。因此 GitHub 上的 `command.md` 一改，即使你沒有重新安裝 skill，agent 下次也會讀到新的規則。

Snyk 在 Vercel 的這個 skill 上標了兩個問題。

- 第三方內容可能帶來間接提示注入（prompt injection，把指令藏在 agent 會讀到的內容裡）。
- skill 沒有固定外部規則的版本，事前無法從安裝的檔案核對下次會讀到什麼。

我會把這類評估當成審查線索。結果也會變，我在 12 月 22 日再看，skills.sh 上 `writing-guidelines` 的 Snyk 結果已經變成 Fail。

就算用後面的 `skills-lock.json` 固定 `writing-guidelines` 的版本，也只鎖住裝進專案的檔案。

## 指定 `--skill` 和 `-a`，一份 skill 裝給三個 agent

我看完後選了 `web-design-guidelines`，用 `--skill` 指定名稱，再用 `-a` 列出安裝目標。

```bash
npx skills add vercel-labs/agent-skills --skill web-design-guidelines -a claude-code -a codex -a cursor
```

在終端機跑這行，CLI 會先問要裝在 Project（專案）還是 Global（全域）。選好範圍後，再選 Symlink（符號連結，指向另一個路徑的捷徑）或 Copy（複製檔案）。預設是 Symlink。

我選了 Project 和 Symlink。看完安裝摘要和安全評分後，CLI 會問「Proceed with installation?」，這次預設是 Yes。以下是我跑出的摘要與評分，路徑已縮短。

```text
◇  Installation Summary
│  ./.agents/skills/web-design-guidelines
│    universal: Codex, Cursor
│    symlink → Claude Code
│
◇  Security Risk Assessments
│                         Gen     Socket     Snyk
│  web-design-guidelines  Safe    0 alerts   Low Risk
│
└  Done!  Review skills before use; they run with full agent permissions.
```
{: .nolineno }

安裝完又多了一個問題，問我要不要順便裝 `find-skills`，預設是 Yes。

![安裝完成後，CLI 問要不要另外安裝 find-skills，預設選在 Yes](find-skills-prompt.webp){: w="921" h="522" }
_CLI 只會詢問一次是否加裝 `find-skills`。_

我按 Enter 後，CLI 把 `find-skills` 裝進全域目錄 `~/.agents/skills/`，也在 `~/.claude/skills/` 建了連結。Snyk 把它評為 Med Risk，但這次 CLI 沒有再問我是否確認安裝。不需要這個 skill，第一次就選 No。

## 檔案放在共用目錄，Claude Code 透過連結讀取

回到剛裝好的 `web-design-guidelines`。我看了專案裡的兩個 skill 目錄，只有一份實際的檔案。

```bash
ls -la .claude/skills .agents/skills
```

```text
.agents/skills:
drwxr-xr-x  web-design-guidelines

.claude/skills:
lrwxr-xr-x  web-design-guidelines -> ../../.agents/skills/web-design-guidelines
```
{: .nolineno }

```mermaid
flowchart LR
  A["vercel-labs/agent-skills"] --> B[".agents/skills/"]
  B --> C["Codex、Cursor 直接讀"]
  B -->|symlink| D[".claude/skills/"]
  D --> E["Claude Code 讀"]
  A --> F["skills-lock.json"]
```

CLI 把 Codex 和 Cursor 這類能直接讀 `.agents/skills/` 的 agent 稱為 `universal`。在 `.claude/skills/` 裡，CLI 用相對路徑把連結指向那份共用檔案。

| Agent | 專案範圍（預設） | 全域範圍（`-g`） |
| --- | --- | --- |
| Claude Code | `.claude/skills/`（符號連結） | `~/.claude/skills/`（符號連結） |
| Codex | `.agents/skills/` | `~/.agents/skills/` |
| Cursor | `.agents/skills/` | `~/.agents/skills/` |

我也測了這三個 agent 的全域安裝。CLI 把 skill 放在 `~/.agents/skills/`，再從 `~/.claude/skills/` 建連結。

Vercel 的 [agent 對照表](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)把 Cursor 的全域路徑寫成 `~/.cursor/skills/`，但我測的 1.10.0 沒有建立這個目錄。`~/.agents/skills/` 也是 Cursor 會讀的目錄，撰文時的 [Cursor 文件](https://cursor.com/docs/context/skills)和 [Cursor 團隊在論壇上的回覆](https://forum.cursor.com/t/skills-in-agents-skills-are-not-loaded-by-the-cli/155358/11)都有提到這個路徑。

只要其他 agent 也讀 `.agents/skills/`，就能找到這份 skill。我跑 `npx skills list` 時，清單就多了 Gemini CLI 等安裝時沒指定的 agent。

```text
Agents: Antigravity CLI, Claude Code, Codex, Cursor, Gemini CLI +1 more
```
{: .nolineno }

我改用 `-a claude-code`，只裝給 Claude Code。這次 CLI 直接把檔案放進 `.claude/skills/<skill>`，`.agents/skills/` 是空的。

環境不支援符號連結時，可以加 `--copy`。我用三個 agent 的指令再試一次，CLI 把 `.claude/skills/<skill>` 建成一般目錄，用複製的方式把檔案放進各個目標目錄。

## 在 agent 裡執行會跳過所有確認

我請 Claude Code 跑 `npx skills add` 時，CLI 一開頭就印出這行。

```text
●   claude-code_2-1-335_agent  Agent detected — installing non-interactively
```
{: .nolineno }

CLI 偵測到 agent 後，就像加了 `-y`，會跳過終端機裡的選擇和確認。我交給 Claude Code 的指令只寫了來源。

```bash
npx skills add vercel-labs/agent-skills
```

CLI 直接把 9 個 skill 全裝進 `.agents/skills/`，再替 Claude Code 建連結。安裝摘要列出 20 個能讀取共用目錄的 agent。

```text
universal: Amp, Cline, Codex, Cursor, Deep Agents +15 more
```
{: .nolineno }

這 9 個 skill 裡有 4 個列在「Review before installing」，CLI 也照樣裝了。

```mermaid
flowchart TD
  A["npx skills add 來源"] --> B{跳過確認？}
  B -->|否| C[逐項詢問再確認]
  B -->|"是（-y 或在 agent 裡）"| D{"有 --skill？"}
  D -->|否| E[來源裡的 skill 全裝]
  D -->|是| F{"有 -a？"}
  F -->|否| G[由 CLI 選安裝目標]
  F -->|是| H[依指定目標安裝]
  class C,H pass
  class E fail
```

請 agent 代跑或自己加 `-y` 時，把 `--skill` 和 `-a` 都寫進指令，才不會把選擇留給 CLI。

## 安全評分會擋下安裝嗎？

> **2026 年 12 月 22 日更新**：下面是 1.10.0 的結果。依 [1.12.1 的發布說明](https://github.com/vercel-labs/skills/releases/tag/v1.12.1)，在 agent 裡或沒有終端機互動時，評為 `CRITICAL` 的 skill 會被擋下，中、高風險只警告。加上 `-y` 或 `--bypass-audit` 會略過這道檢查，用 `skills install` 從 lock 檔還原時也不審查。
{: .prompt-info }

在這次測試裡，風險標記只影響確認畫面的預設選項。跳過確認時，CLI 還是會安裝。安全評分來自 skills.sh，彙整了 Gen Agent Trust Hub、Socket 和 Snyk 的結果。

- 我在終端機試著裝 Snyk 評為 Med Risk 的 `writing-guidelines`。確認畫面預設選 No，按 Enter 就取消了安裝。
- 我攔下 CLI 對 skills.sh 的連線再試一次。拿不到評估結果時，CLI 省略評分表，安裝確認也改回預設 Yes。
- 依原始碼，CLI 只查經 GitHub 確認公開的 repo，所以私有 repo 和其他 Git 服務的來源不會顯示評分。我也用本機資料夾和 `file://` 的本機 Git repo 測過，兩次都沒有評分表。

![在終端機安裝 writing-guidelines：Snyk 標為 Med Risk，確認問題預設選在 No](flagged-skill-confirm.webp){: w="1008" h="774" }
_有風險標記時，評分表下會出現「Review before installing」區塊。_

點 Review 連結可以看評估內容和日期。Snyk 在 2026 年 6 月 12 日的評估裡指出，`writing-guidelines` 每次使用都會從 GitHub 下載規則。

依[官方說明](https://github.com/vercel-labs/skills/blob/main/docs/troubleshooting.md#telemetry)，CLI 預設會送匿名使用資料，包含公開 GitHub repo 和 skill 的名稱。其他類型的遠端來源也可能送出名稱。可以設 `DISABLE_TELEMETRY=1` 或 `DO_NOT_TRACK=1`，兩種寫法都會一起停用安全評估查詢。我在 1.12.1 試過，關掉遙測後加上 `--audit`，CLI 還是會查評分。

```bash
DO_NOT_TRACK=1 npx skills add vercel-labs/agent-skills --skill writing-guidelines -a codex
```

我跑了上面這行，輸出裡果然沒有評分表。裝公司內部 Git 服務上的 skill 時，我會關掉遙測，再自己讀 `SKILL.md`。

## 用 `skills-lock.json` 鎖版本，`check` 抓出被改過的 skill

裝進專案時，CLI 會把來源和版本記在 `skills-lock.json`。我在來源後用 `@` 接上完整的 commit 雜湊來指定版本，也可以接 Git tag。

```bash
npx skills add vercel-labs/agent-skills@5a37a6329fbad3666c3207392a6a7c0110e92efb --skill web-design-guidelines -a claude-code -a codex
```

```json
{
  "skills": {
    "web-design-guidelines": {
      "commit": "5a37a6329fbad3666c3207392a6a7c0110e92efb",
      "computedHash": "5994e4cfd86144903d2ba750f862b9e36af15e3297aac983679e347b99f6cb71",
      "ref": "5a37a6329fbad3666c3207392a6a7c0110e92efb",
      "skillPath": "skills/web-design-guidelines/SKILL.md",
      "source": "vercel-labs/agent-skills",
      "sourceType": "github"
    }
  },
  "version": 2
}
```
{: file="skills-lock.json" }

`commit` 是 CLI 安裝的上游 commit，`computedHash` 用來核對裝進 `.agents/skills/<skill>` 的檔案內容。`ref` 是安裝時透過 `@` 指定的版本。省略 `@` 時，lock 檔還是會記下 `commit`。

提交 `skills-lock.json` 後，團隊成員或 CI 就能用它還原同一版 skill。

```bash
npx skills install --frozen-lockfile
```

我刪掉測試專案的 `.agents/` 和 `.claude/` 再跑一次。CLI 從 lock 檔記錄的 commit 下載檔案，並重建 Claude Code 的連結。

我換成空的家目錄模擬新環境時，CLI 只還原了 `.agents/skills/`。我建了空的 `~/.claude` 再試，它就認出 Claude Code，也建立了 `.claude/skills/` 裡的連結。

CI 環境通常沒有 `~/.claude`。如果流程需要 Claude Code 的連結，還原時就明確指定 `-a claude-code`。

```bash
npx skills install --frozen-lockfile -a claude-code
```

我在同一個乾淨環境試了這行，CLI 就在 `.claude/skills/` 補上了連結。

`--frozen-lockfile` 會核對下載內容的雜湊。我把 `computedHash` 改成一串 0 再還原，CLI 拒絕安裝。

```text
■  Failed to restore web-design-guidelines from vercel-labs/agent-skills/…: Cannot install with --frozen-lockfile because skills-lock.json is not up to date:
│    web-design-guidelines has changed since skills-lock.json was written
│  Run again with --no-frozen-lockfile to update it.
```
{: .nolineno }

CLI 回傳 1（exit code，也就是指令結束時回報的狀態碼）。它沒有改寫 lock 檔，也沒有建立兩個 skill 目錄。

只設 `CI=true` 也會啟用同樣的檢查。我拿掉 `--frozen-lockfile` 和 `CI=true` 再跑，這次 CLI 裝好了 skill，也用下載內容的雜湊更新了 lock 檔。

裝好之後可以用 `check` 看專案裡的檔案有沒有被改過。我用前面沒加 `@` 安裝的 skill 試了一次。

```bash
npx skills check
echo $?
```

剛裝好時，`check` 回報「All project skills are up to date」，回傳 0。我在 `SKILL.md` 末尾加一行再跑了一次。

```text
✓ All project skills are up to date
✎ web-design-guidelines has local changes

1 skill(s) differ from skills-lock.json; run npx skills install --force to restore them
```
{: .nolineno }

這次回傳 1。`npx skills list` 也把這份 skill 標成「modified (differs from the lock)」。

本機檔案比對只適用於專案範圍。我在全域安裝的 `SKILL.md` 末尾加了一行，`check` 和 `check -g` 都回報「All global skills are up to date」，回傳 0。

對沒固定版本的 skill，`check` 也會在上游有更新時回傳 1。我裝了 11 月 9 日的舊 commit，再從 lock 檔拿掉 `ref`，模擬安裝後才有上游更新的情況。`check` 這時印出了版本差異的連結。

```text
↑ web-design-guidelines has an update
  Repository changes: https://github.com/vercel-labs/agent-skills/compare/f766b64a952cd9bd5595c8d00f56cdb5c0b61ae2..5a37a6329fbad3666c3207392a6a7c0110e92efb

1 skill(s) can be updated; run npx skills update to install
```
{: .nolineno }

如果 CI 有跑 `check`，偵測到更新也會讓檢查失敗。我把它當成提醒，先看差異，再決定要不要更新這份 skill。

```bash
npx skills update web-design-guidelines
```

我用同一個舊 commit 保留 `ref` 再測，`check` 回報「All project skills are up to date」，回傳 0。固定在某個 commit 後，要自己去看上游有沒有新版本。

## `remove` 會移除 skill 檔案和連結

```bash
npx skills remove web-design-guidelines
```

我跑完後，`.agents/skills/` 裡的 skill 檔案和 `.claude/skills/` 裡的連結都移除了。CLI 把 `skills-lock.json` 更新成 `{"skills": {}, "version": 2}`。

`npx skills remove --all` 只會移除 lock 檔記錄的 skill。另一次測試，我在兩個目錄各放了一份手寫的 `my-notes`。CLI 移除了 `web-design-guidelines`，並提示 `my-notes` 已略過。

```text
▲  [SKILLS_REMOVE_UNTRACKED_SKIPPED] Skipped 1 untracked skill(s) not recorded in the lock file: my-notes
│  ╰▶ fix: Remove them by name, e.g. skills remove <name>
```
{: .nolineno }

換成 plugin，移除後留下的東西可能更多。例如我實測 [claude-mem](/posts/claude-mem-install-privacy/) 時，它的資料庫就沒有被刪掉，還留在 `~/.claude-mem`。

## 把審過的版本留在專案裡

替團隊裝 skill 時，我會指定自己讀過的 commit，把 `skills-lock.json` 跟專案一起提交。遇到會執行腳本或讀取憑證的 skill，我會再對照〈[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)〉裡的檢查清單。

## 延伸閱讀

- 〈[skills.sh 榜首是惡意 skill：LeaderboardCoup 手法與檢查方法](/posts/skills-sh-leaderboardcoup-check/)〉
- skills CLI 的完整指令與選項。[CLI reference](https://github.com/vercel-labs/skills/blob/main/docs/commands.md)
- 〈[自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)〉
- 〈[SkillEvaluator 教學：發佈 skill 前先驗證它會不會幫倒忙](/posts/skillevaluator-check-skill-before-publish/)〉
- 〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉
- 〈[打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)〉
- 〈[mattpocock/skills 系列（1）：先設定專案規則，再用 ask-matt 找下一步](/posts/mattpocock-skills-setup-routing-guide/)〉
