---
title: "Codex CLI 完整教學：沙箱、核准、rules、codex exec"
description: "已經會用 Codex CLI、想放心讓它改程式的人，常分不清沙箱、核准和 rules 各擋什麼。這篇用 0.174.0 實測沙箱擋得住與擋不住的動作、hook 為何在沙箱外、codex exec 的預設權限，以及設定該放哪個檔案。"
date: 2026-12-08 10:00:00 +0800
categories: [AI, 軟體開發]
tags: [codex, coding-agent, workflow]
media_subpath: /assets/img/posts/codex-cli-complete-guide/
image:
  path: cover.webp
  alt: "Codex 沙箱擋得住寫入與網路，擋不住讀取和 hook，金鑰要用 permission profile 另外擋。"
mermaid: true
---

讓 Codex CLI 改程式時，我最常碰到的是權限問題。同一個 repo 裡，Codex 能直接改檔，想提交卻得先取得核准。下面用幾個實測說明什麼時候會遇到沙箱、核准和 rules，以及要去哪裡改設定。

如果還沒裝，可以照 [Codex CLI 說明](https://learn.chatgpt.com/docs/codex/cli)，從 npm、Homebrew 或官方安裝腳本擇一安裝並登入。裝好後，在終端機確認版本。

```bash
codex --version
```

```text
codex-cli 0.174.0
```

> 我在 macOS 上用 Codex CLI 0.174.0 實測，官方文件的查證日期是 2026-12-08（台北時間）。內文標明 0.180.0 的測試，是 2026-12-31 在 macOS 上補做的。文末連到的文章各自標有查證版本。
>
> [Sandbox](https://learn.chatgpt.com/docs/sandboxing) · [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security) · [Permissions](https://learn.chatgpt.com/docs/permissions) · [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules) · [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic) · [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) · [Hooks](https://learn.chatgpt.com/docs/hooks)
{: .prompt-info }

## Codex 會在哪一步問你？

要回答這個問題，先認識和權限有關的五個設定。

- **AGENTS.md** 寫的是給 Codex 看的專案指示，例如測試要怎麼跑。Codex 會讀取這些指示，實際執行時仍可能沒照做。
- **沙箱** 由作業系統限制指令能讀寫哪些檔案、能不能連網。
- **核准** 決定指令需要在沙箱外執行時，Codex 能不能提出請求，等同意後再執行。
- **rules** 可以針對指定的指令放行、要求核准或擋下。
- **hook** 是 Codex 在指定時機自動執行的程式，**MCP server** 則提供 Codex 可呼叫的工具。兩者的程式都在指令沙箱之外執行，所以沙箱擋不住它們。

其中沙箱、核准和 rules 會一起決定指令怎麼執行。依官方說明，Codex 要執行 shell 指令時會先比對 rules。下圖畫的是能互動核准，也沒有用 `deny` 禁止讀取檔案的情況。

```mermaid
flowchart TD
  A[Codex 要跑指令] --> B{rules 比對}
  B -->|forbidden| X[擋下]
  B -->|allow| E[在沙箱外執行]
  B -->|prompt| P{核准}
  B -->|沒有符合| S[在沙箱內執行]
  S -->|需要越界| P
  P -->|同意| E
  P -->|拒絕| X
  class X fail
```

## 預設沙箱限制寫入和連網，仍可讀取檔案

依官方說明，在有版本控制的資料夾啟動 `codex` 時，預設會採用 `workspace-write`：可以寫入工作區，也讀得到工作區外的檔案。另一個常用的 `read-only` 只能讀取。如果還沒信任這個資料夾，Codex 可能會先以唯讀模式啟動（[官方說明](https://learn.chatgpt.com/docs/agent-approvals-security)，2026-12-31 查證）。

沙箱也能改用 permission profile 設定，這兩個模式分別對應內建的 profile `:workspace` 和 `:read-only`。

`codex sandbox` 可以直接在沙箱裡執行一條指令，不必呼叫模型。我在測試 repo 裡用它比較這兩個 profile。

```bash
codex sandbox -P :workspace -C . -- touch ~/probe.txt
```

`-P` 選擇 profile，`-C` 設定工作目錄，`--` 後面接要測試的指令。結果如下。

| 動作 | workspace | read-only |
| --- | --- | --- |
| 寫入 repo | 允許 | 擋下 |
| 寫入 `/tmp` | 允許 | 擋下 |
| 寫入家目錄 | 擋下 | 擋下 |
| 寫入 `.git/` | 擋下 | 擋下 |
| 連網 | 擋下 | 擋下 |
| 讀取 `~/.ssh` | 允許 | 允許 |
| 讀取 `auth.json` | 允許 | 允許 |

`~/.ssh` 存放 SSH 金鑰，`~/.codex/auth.json` 存放 Codex 的登入憑證，連網則是用 `curl` 連 example.com。表裡被擋下的動作，我都先在沙箱外跑過，確認原本能成功。

依官方說明，`:workspace` 預設允許寫入目前目錄、`/tmp` 和 `$TMPDIR`。工作區裡的 `.git`、`.codex`、`.agents` 和 `.aws` 仍受唯讀保護。

在預設的核准設定下，`git commit` 要到沙箱外寫入 `.git`，所以得先取得核准。

依官方[發布說明](https://github.com/openai/codex/releases/tag/rust-v0.180.0)，0.180.0 起，符合條件時，這類請求預設由自動審核（Auto-review）決定。審的是另一個 AI，所以 Codex 不一定會先問你。要符合哪些條件，見後面的核准設定一節。

## 用 permission profile 保護金鑰和登入憑證

兩個內建 profile 都讀得到 `~/.ssh` 和 `auth.json`。要擋住讀取，可以自己定義一個 permission profile，把檔案和網路權限存成一組有名字的設定。官方目前仍把這項功能列為 beta（測試階段）。

把下面這段加進 `~/.codex/config.toml`。

```toml
default_permissions = "guarded"

[permissions.guarded]
extends = ":workspace"

[permissions.guarded.filesystem]
"~/.ssh" = "deny"
"~/.codex/auth.json" = "deny"
```
{: file="~/.codex/config.toml" }

`guarded` 繼承 `:workspace`，所以 `.git` 等目錄仍是唯讀；新增的兩條 `deny` 則禁止讀寫 SSH 金鑰目錄和登入憑證。用這個 profile 重跑讀取測試，兩個都被擋下了。

```text
$ codex sandbox -P guarded -C . -- ls ~/.ssh
ls: /Users/me/.ssh: Operation not permitted
$ codex sandbox -P guarded -C . -- head -c 1 ~/.codex/auth.json
head: /Users/me/.codex/auth.json: Operation not permitted
```

套用 `guarded` 後，repo 內仍可寫入，`~/.codex/config.toml` 也讀得到。我再用 `codex exec` 實際跑了一次，`ls ~/.ssh` 同樣被擋下。

在 0.180.0 設了 `deny` 之後，指令就算獲得放行，也不會完全離開沙箱。依這一版的原始碼，核准[只會放寬寫入範圍](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/orchestrator.rs#L211-L244)，rules 的 `allow` 則[什麼都不放寬](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/sandboxing.rs#L261-L275)，`deny` 和網路設定都照舊。

這部分我只實測了連線：放行後，連自己的電腦都連不上（見後面的 rules 一節）。放行後能不能讀到設了 `deny` 的檔案，我沒有測到。

依官方說明，只要載入的設定檔裡有舊的 `sandbox_mode`，或啟動時指定了 `--sandbox`，Codex 就會改用舊式沙箱設定。這時 `guarded` 裡的 `deny` 就不會生效。

要確認自己有沒有中招，在 repo 根目錄執行下面這行，找個人和專案的設定檔裡有沒有 `sandbox_mode`。

```bash
grep -sn sandbox_mode ~/.codex/config.toml .codex/config.toml
```

如果沒有任何輸出，啟動 Codex 的指令也沒加 `--sandbox`，`guarded` 的 `deny` 才會生效。

`codex exec` 預設是唯讀的，但設定檔裡的 `default_permissions` 也會套用到它。我設了 `default_permissions = "guarded"` 再跑 `codex exec`，它就能在 repo 裡建立檔案。如果你的腳本靠 `codex exec` 預設唯讀來保護自己，設了這個 profile 後要重新確認。

## 核准設定決定 Codex 能不能先問你

在 0.174.0，核准設定（approval policy）的啟動參數 `--ask-for-approval` 只接受兩個值。`on-request` 讓 Codex 需要到沙箱外執行時能提出核准請求，但不一定由你審。`never` 不會跳出核准提示，需要核准的動作直接失敗。

依官方說明，舊的 `untrusted` 核准設定已停用，留在設定檔裡可能讓 Codex 無法啟動。0.174.0 也已移除 `--full-auto`，傳入這個參數會收到 `unexpected argument`。

沒有設 permission profile 時，我常用這兩種組合。

```bash
# 日常：工作區可寫，越界先問（有版本控制的資料夾預設就是這樣）
codex --sandbox workspace-write --ask-for-approval on-request

# 只讀程式、討論做法，不讓它改檔
codex --sandbox read-only --ask-for-approval on-request
```

如果已經照前一節設了 `default_permissions`，啟動時要拿掉這裡的 `--sandbox`，profile 裡的 `deny` 才會生效。工作階段開始後，也能輸入 `/permissions` 切換權限。

依官方說明，設定 `approvals_reviewer = "auto_review"` 後，本來要停下來問你的核准請求，改由另一個 AI 決定放行或拒絕。要到沙箱外執行的指令就屬於這類，已經能直接執行的動作則不經過它。

沙箱的範圍不會因此改變。用 ChatGPT 方案時，符合條件的審查不計入 Codex 的用量上限（[官方說明](https://learn.chatgpt.com/docs/sandboxing/auto-review)，2026-12-29 查證）。

依官方發布說明，0.180.0 起，像前面第一種組合這樣的 `workspace-write` 工作階段，符合條件時預設就是自動審核，不必自己設定。條件有好幾項，例如沒有自己指定過審核者、連的是 OpenAI 官方端點（服務的連線位址）。

想改回自己審，設定值是 `approvals_reviewer = "user"`。完整條件和做法見〈[Codex 自動審核擋得住刪檔和外傳嗎？四種動作實測](/posts/codex-auto-review-tested/)〉。

`--dangerously-bypass-approvals-and-sandbox`（別名 `--yolo`）會關掉沙箱和核准。官方只建議在已經隔離的環境使用，例如容器或隔離的 CI 執行環境。

## 用 rules 為常用指令設定例外

`gh`、`git push` 這類指令要連網，在沙箱裡會失敗。如果你想讓 Codex 直接用 `gh pr view` 查 PR，`git push` 則要先經過核准，就可以用 rules。`allow` 會讓符合的指令在沙箱外執行（沒有設 `deny` 的話），`prompt` 要求核准，`forbidden` 則直接擋下。

如果照前面設了 `guarded`，在 0.180.0 只加 `allow` 還是連不上網。要連網的指令，我建議你自己在終端機執行，`guarded` 就不用改。代價是 Codex 不能自己查 PR。

下表是我在 2026-12-31 用 0.180.0 的 `codex exec` 跑 6 次的結果，核准由預設的自動審核決定。每次都請 Codex 執行同一支腳本，腳本只會向我自己的電腦（本機，`127.0.0.1`）送一個請求。有 `deny` 的跑 4 次，沒有的跑 2 次，兩邊的其他設定相同。

| 放行方式 | 有 `deny` | 沒有 `deny` |
| --- | --- | --- |
| `allow` 規則 | 2 次都連不上 | 1 次，連上 |
| 自動審核 | 3 次都連不上 | 1 次，連上 |

表格裡的次數加起來是 7，實際只跑了 6 次。多出來的 1 次，是因為其中一次兩種放行方式都用到，兩列各算了一次。那次設了 `deny`，先由規則放行，連不上後 Codex 又申請審核，獲准後還是連不上。

這 6 次都只試連本機，沒有測外網，也沒有用真的 `gh` 或 `git push` 測。測試用的 `guarded` 擋的是一個假的金鑰檔，不是真的 `~/.ssh`。這個 profile 用啟動參數 `-c` 帶入，規則放在測試專案裡，兩者都沒有寫進 `~/.codex/`。

`prompt` 規則和由人核准的情況，我也沒有測。不過依 0.180.0 的[原始碼](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/orchestrator.rs#L211-L244)，只要設了 `deny`，核准後一樣不會開網路。

從表格看，拿掉 `deny` 就連得上，但我不建議為了連網這麼做。拿掉之後，沙箱裡的指令又能讀到金鑰，放行的指令也不再受沙箱限制。

如果一定要讓 Codex 自己連網，可以在 `guarded` 裡開網路。把下面這段加進 `~/.codex/config.toml`，放在 `guarded` 原本的設定後面。

```toml
[permissions.guarded.network]
enabled = true
```
{: file="~/.codex/config.toml" }

代價是沙箱裡的指令都能直接連網，不用先經過核准，所以沒被 `deny` 擋住、讀得到的檔案，都可能被傳出去。依官方 [Permissions](https://learn.chatgpt.com/docs/permissions) 文件（2026-12-31 查證），網路代理可以限制能連到哪些網站，但要另外啟用。沒有啟用時，連線不受限制。

我另外用 0.180.0 的 `codex sandbox` 試過這個設定（同樣用 `-c` 帶入），連得上本機，設了 `deny` 的檔案還是讀不到。

照這樣看，走 SSH 的 `git push` 讀不到 `~/.ssh` 的金鑰，開了網路可能還是會失敗。這是我的推測，沒有實測。`gh` 在沙箱裡能不能拿到登入資料，我也沒測過。

依官方說明，rules 仍是實驗功能。規則檔放在設定目錄的 `rules/` 裡，用 Starlark 撰寫，語法和 Python 很像。下面範例裡的 `gh pr view` 和 `git push` 兩條，適用於沒有設 `deny` 的情況。

```python
# 推送前先問我
prefix_rule(
    pattern = ["git", "push"],
    decision = "prompt",
    justification = "推送前先讓我確認分支",
    match = ["git push origin main"],
)

# 看 PR 不必問
prefix_rule(
    pattern = ["gh", "pr", ["view", "list"]],
    decision = "allow",
)

# 不准直接 rm -rf
prefix_rule(
    pattern = ["rm", "-rf"],
    decision = "forbidden",
    justification = "用 git clean -n 先列出要刪的檔案",
)
```
{: file="~/.codex/rules/default.rules" }

0.180.0 起，符合條件時（見上一節），設成 `prompt` 的指令可能會交給自動審核（[官方說明](https://learn.chatgpt.com/docs/sandboxing/auto-review)，2026-12-31 查證）。所以範例裡的 `git push`，可能是由另一個 AI 代替你審，不一定會問你。

想改回自己審，就在 `~/.codex/config.toml` 加一行 `approvals_reviewer = "user"`。這一行要放在檔案最前面，在 `[permissions.guarded]` 這類中括號開頭的行之前。寫在後面，就會被當成那一段的設定。

`pattern` 比對指令開頭，`["view", "list"]` 表示這個位置兩個值都接受。`match` 是測試案例，Codex 載入規則時會檢查它是否符合。改完要重新啟動 Codex。

寫好後，可以用 `codex execpolicy check` 確認一條指令會套用哪條規則。

```bash
codex execpolicy check --rules ~/.codex/rules/default.rules -- git push origin main
```

```text
{"matchedRules":[{"prefixRuleMatch":{"matchedPrefix":["git","push"],"decision":"prompt","justification":"推送前先讓我確認分支"}}],"decision":"prompt"}
```

我也測了 `gh pr view 12` 和 `rm -rf build`，分別得到 `allow` 和 `forbidden`。`gh pr merge 12` 沒有符合的規則，依官方說明，會照一般的沙箱和核准設定處理。

依官方說明，用 `&&` 等運算子串接的簡單指令，Codex 會拆開逐條比對，採用最嚴格的結果。嚴格程度依序是 `forbidden`、`prompt`、`allow`，所以只要有一段被擋下，整串都不會執行。`execpolicy check` 卻不會拆：我把整串交給它，結果沒比對到任何規則，所以要把每一段分開測。

Codex 在互動模式請你核准時，有時會提議以後都允許同類指令。依官方說明，選了這個選項，規則會寫進 `~/.codex/rules/default.rules`。接受前先看它會放行哪些指令，日後也可以從這個檔案刪掉範圍過廣的規則。

## hook 和 MCP server 在指令沙箱外執行

hook 和 MCP server 是 Codex 自己啟動的程式，不是它替你執行的指令。我用一個在家目錄建檔的 `touch` 驗證這點，先確認唯讀沙箱會擋下它。

```text
$ codex sandbox -P :read-only -C . -- touch ~/codex-hook-probe.txt
touch: /Users/me/codex-hook-probe.txt: Operation not permitted
```

接著用 `-c` 把同一個 `touch` 暫時設成 `SessionStart` hook，它會在工作階段開始時觸發。再用 `--sandbox read-only` 在唯讀沙箱裡跑 `codex exec`。這條 hook 只在這次啟動時帶入，所以另外加上 `--dangerously-bypass-hook-trust` 略過信任檢查。

```bash
codex exec --sandbox read-only \
  -c 'hooks.SessionStart=[{hooks=[{type="command",command="touch /Users/me/codex-hook-probe.txt"}]}]' \
  --dangerously-bypass-hook-trust "Reply with the single word ok."
```

```text
sandbox: read-only
hook: SessionStart
hook: SessionStart Completed
```

跑完後，家目錄裡出現了 `~/codex-hook-probe.txt`：沙箱是唯讀，hook 照樣寫得進去。依官方說明，permission profile 也只管沙箱內的指令，MCP server 另有自己的權限設定。

Codex 對這兩者的把關在信任和審核。專案的 hook 要先信任專案才會載入，新增或修改的 hook 還要在 `/hooks` 審過才會執行。專案裡設定的 MCP server 則在信任後直接啟動，實測見〈[打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)〉。

所以我會像檢查自己準備在終端機執行的指令一樣，先看清楚 hook 和 MCP server 會執行什麼，再把它們加進設定。

要用 `codex mcp add` 接上 MCP server，可以參考〈[Chrome DevTools MCP 教學：讓 AI 跑效能追蹤，先關掉預設遙測](/posts/chrome-devtools-mcp-performance-trace/)〉。

## codex exec 預設唯讀，寫入失敗也可能回傳 0

`codex exec` 可以在腳本或 CI（例如每次推送後自動跑的檢查）裡執行任務，過程不會開啟互動畫面。我請它在測試 repo 建立 `hello.txt`，再列出檔案。加上 `--ignore-user-config` 是為了略過我自己的設定檔，看到的才是預設行為。

```bash
codex exec --ignore-user-config "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
approval: on-request
sandbox: read-only
...
The approval request failed, so I couldn’t create `hello.txt` in the read-only workspace.
```

輸出顯示的核准設定是 `on-request`，但這次非互動執行的核准請求被拒絕了。`hello.txt` 沒有出現，`codex exec` 的結束碼卻是 `0`。

依官方說明，`codex exec` 預設在唯讀沙箱裡跑。所以在 CI 裡不能只看結束碼：任務應該產生檔案的話，就檢查檔案是否真的建立、內容是否正確。也可以用 `-o` 把 Codex 的最後一則訊息存起來，交給腳本判斷。

如果腳本需要寫入工作區，可以加上 `--sandbox workspace-write`。原本用 `--full-auto` 取得工作區寫入權限的腳本，也可以改用這個參數。

```bash
codex exec --ignore-user-config --sandbox workspace-write "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
sandbox: workspace-write [workdir, /tmp, $TMPDIR]
```

這次 `hello.txt` 建立成功。輸出也列出了可寫入的位置，包括工作目錄、`/tmp` 和 `$TMPDIR`。

依官方發布說明，0.180.0 起，加了 `--sandbox workspace-write` 的 `codex exec`，符合條件時預設會把核准請求交給自動審核。前面那次唯讀測試是用 0.174.0 跑的，核准請求直接被拒。自動審核放行後，指令會在沙箱外執行，所以可能動到剛才列出的位置以外的檔案。

另外，`codex exec` 只會載入已信任專案的設定；加上 `--trust` 會保存信任決定，之後的工作階段也會沿用。信任後會載入哪些設定，見前面連到的陌生 repo 實測。

在 GitHub Actions 上，官方建議用 Codex GitHub Action。把 `OPENAI_API_KEY` 或 `CODEX_API_KEY` 只交給需要金鑰的步驟，因為設成整個 job 的環境變數後，建置腳本和相依套件也讀得到。

本站用 Codex 審 PR 的實例見〈[用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)〉。

## 提交前用 codex review 檢查變更

`codex review` 會列出它在變更裡找到的問題，留給你決定怎麼改。我在測試 repo 的折扣函式加了一段說明，也新增了折扣上限，再請 Codex 審查尚未提交的變更。

```bash
codex review --uncommitted
```

```text
- [P2] Return zero when the discount is capped at 100% — discount.py:3-4
  For discounts above 100%, the new cap sets `percent` to 100, but the return
  expression then gives back the full original price. The function now promises
  to return the price after the discount, so a capped discount should make the
  item free.
```

我加的說明寫著函式會回傳折後價格，但公式算的是折扣金額。Codex 指出，折扣封頂為 100% 時，這個公式會回傳原價，折後價格應該是 0。這次審查在唯讀沙箱裡執行，`P2` 是 Codex 標的優先順序。

也能用 `--base main` 審查目前分支相對於 `main` 的變更，或用 `--commit <SHA>` 審查單一 commit。要在 GitHub 上審 PR，見上一節連到的本站實例。

## 使用者設定和專案設定放在哪裡

所有專案共用的設定放在 `~/.codex/`。

- `~/.codex/config.toml` 存放模型、沙箱、核准與 permission profile。
- `~/.codex/<名稱>.config.toml` 是用 `-p <名稱>` 選取的設定組。
- `~/.codex/rules/` 和 `~/.codex/hooks.json` 分別放個人的 rules 和 hook。
- `~/.codex/AGENTS.md` 放跨專案的個人偏好，例如回覆風格。

信任專案後，Codex 也會讀取 repo 裡的設定。

- `.codex/config.toml` 放專案設定，包括 MCP server。
- `.codex/rules/` 和 `.codex/hooks.json` 分別放專案的 rules 和 hook。

給 Codex 看的專案指示放在 repo 裡的 `AGENTS.md`。讀取順序見〈[AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)〉。

同一個值如果設了好幾次，依官方說明，Codex 會按下列優先順序取用。

1. 啟動參數與 `-c`
2. 專案的 `.codex/config.toml`，越靠近目前目錄越優先
3. `-p` 選的設定組
4. `~/.codex/config.toml`
5. 工作區代管的預設值
6. 系統的 `/etc/codex/config.toml`
7. 內建預設值

專案設定的優先順序比 `~/.codex/config.toml` 高，可能蓋掉你設好的沙箱。所以信任 repo 之前，先看它的 `.codex/config.toml`。

## 按使用情境找範例

- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)｜讓 Codex 和 Claude Code 共用專案指示
- [Codex 與 Claude Code 比較：同一個 bug 各修三次，差在哪](/posts/claude-code-vs-codex-hands-on-comparison/)｜決定手上的工作要交給 Codex 還是 Claude Code
- [打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)｜確認信任 repo 之後會載入什麼
- [用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)｜讓 Codex 在 GitHub 上審 PR
- [Codex Security 教學：用 cs scan 掃描自己的 repo](/posts/codex-security-cs-scan-repo/)｜掃描自己的程式碼
- [Chrome DevTools MCP 教學：讓 AI 跑效能追蹤，先關掉預設遙測](/posts/chrome-devtools-mcp-performance-trace/)｜替 Codex 接上 MCP server
- [npx skills add 教學：裝進 Claude Code、Codex 前先審查](/posts/npx-skills-add-install-review/)｜檢查第三方 skill
- [自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)｜撰寫和測試自己的 skill

## 改完設定後，在實際工作的 repo 再測一次

Codex 的沙箱擋得住寫入和連網，擋不住讀取，也管不到 hook 和 MCP server。所以我會先用 permission profile 擋住 `~/.ssh` 和 `auth.json`。擋住之後，要連網的指令，我建議你自己在終端機執行（原因見 rules 一節）。

設好後，到平常工作的 repo 重跑讀取測試，確認實際載入的設定真的擋住了這兩個路徑。

## 延伸閱讀

- 對照 Claude Code 的沙箱與 hook。見[Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)。
- 檢查第三方擴充帶來的供應鏈風險。見[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)。
- 用 OWASP 的清單檢查整套設定。見[OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)。
