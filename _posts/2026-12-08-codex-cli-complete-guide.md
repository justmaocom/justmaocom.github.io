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

AGENTS.md、PR 審查、陌生 repo 的信任提示和 Codex Security，我都寫過以 Codex 為主角的分篇。每天用 Codex CLI 時，最常卡住的卻是權限：沙箱擋了什麼、什麼時候會停下來問、rules 和 hook 又在哪一層。這篇把這幾層放在一起，實測每一層擋得住和擋不住什麼，再整理設定該放在哪個檔案。

這篇寫給已經裝好 Codex CLI、用過幾次的人。還沒裝的話，照官方的 [Codex CLI 說明](https://learn.chatgpt.com/docs/codex/cli)安裝並登入，npm、Homebrew 和官方安裝腳本都可以。裝好後先確認版本：

```bash
codex --version
```

```text
codex-cli 0.174.0
```

> 依據 2026-12-08（台北時間）當天的官方文件：[Sandbox](https://learn.chatgpt.com/docs/sandboxing)、[Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)、[Permissions](https://learn.chatgpt.com/docs/permissions)、[Rules](https://learn.chatgpt.com/docs/agent-configuration/rules)、[Config basics](https://learn.chatgpt.com/docs/config-file/config-basic)、[Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) 與 [Hooks](https://learn.chatgpt.com/docs/hooks)。實測環境是 macOS 上的 Codex CLI 0.174.0，各分篇的查證版本以分篇標示為準。
{: .prompt-info }

## 五層設定各管一件事

先看每一層負責什麼：

- AGENTS.md：寫給 Codex 讀的專案規則，讀了不一定照做。
- 沙箱：由作業系統限制指令能寫哪裡、能不能連網。
- 核准：指令要越過沙箱時，決定要不要先問你。
- rules：指定哪些指令可以直接跳出沙箱、要先問，或一律擋下。
- hook 與 MCP server：自己執行程式，不受沙箱限制。

hook 是在固定時機自動執行的指令，MCP server 是讓 Codex 連到外部服務的程式。沙箱、核准和 rules 這三層，會在 Codex 每次要跑指令時一起起作用。依官方說明，流程是這樣：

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

## 沙箱擋得住寫入和網路，擋不住讀取

依官方說明，在有版本控制的資料夾啟動 `codex`，預設的沙箱是 `workspace-write`：工作區可寫，其他地方唯讀。另一種常用的是 `read-only`，只能讀。

還有一種較新的寫法叫 permission profile，下一節會用到。這兩種沙箱在 profile 裡，對應內建的 `:workspace` 與 `:read-only`。

`codex sandbox` 可以直接在 Codex 的沙箱裡跑一條指令，不必呼叫模型。我在一個測試 repo 裡用兩種 profile 各試了幾個動作，例如：

```bash
codex sandbox -P :workspace -C . -- touch ~/probe.txt
```

`-P` 指定 profile，`-C` 指定工作目錄，`--` 後面是要在沙箱裡跑的指令。結果如下：

| 動作 | workspace | read-only |
| --- | --- | --- |
| 寫 repo 內 | 可以 | 擋下 |
| 寫 `/tmp` | 可以 | 擋下 |
| 寫家目錄 | 擋下 | 擋下 |
| 寫 `.git/` | 擋下 | 擋下 |
| 連網 | 擋下 | 擋下 |
| 讀 `~/.ssh` | 可以 | 可以 |
| 讀 `auth.json` | 可以 | 可以 |

每個被擋下的動作，我都先在沙箱外跑過一次，確認本身能成功。`auth.json` 是 Codex 存登入憑證的檔案，位置在 `~/.codex/auth.json`；連網用 `curl` 連 example.com 測試。

寫入的限制和官方說明一致。工作區包含目前目錄，以及 `/tmp`、`$TMPDIR` 這類暫存目錄。工作區裡的 `.git`、`.codex`、`.agents`、`.aws` 則一律唯讀，所以 Codex 在沙箱裡寫不進 `.git/`，要提交得先經過核准。

讀取幾乎不受限。兩種沙箱都讀得到放 SSH 金鑰的 `~/.ssh`，也讀得到 Codex 自己的登入憑證，下一節說明怎麼補。

## 用 permission profile 擋住金鑰和登入憑證

permission profile 把檔案與網路權限寫成一組有名字的設定，官方目前標示為 beta（測試階段）。把下面這段加進 `~/.codex/config.toml`：

```toml
default_permissions = "guarded"

[permissions.guarded]
extends = ":workspace"

[permissions.guarded.filesystem]
"~/.ssh" = "deny"
"~/.codex/auth.json" = "deny"
```
{: file="~/.codex/config.toml" }

`extends = ":workspace"` 沿用內建 profile 的保護，例如 `.git` 唯讀。下面兩行把金鑰資料夾和登入憑證設成 `deny`，讀寫都擋。我用這個 profile 重跑上一節的讀取測試：

```text
$ codex sandbox -P guarded -C . -- ls ~/.ssh
ls: /Users/me/.ssh: Operation not permitted
$ codex sandbox -P guarded -C . -- head -c 1 ~/.codex/auth.json
head: /Users/me/.codex/auth.json: Operation not permitted
```

同一個 profile 下，repo 內照樣寫得進去，`~/.codex/config.toml` 也照樣讀得到。我也用 `codex exec` 跑了一次真正的工作階段，`ls ~/.ssh` 一樣被擋下。

這段設定有兩個前提。依官方說明，permission profile 不和舊的 `sandbox_mode` 並用。只要任何一層設定檔寫了 `sandbox_mode`，或啟動時加了 `--sandbox`，Codex 就改用舊設定，profile 裡的 `deny` 也就不會套用。

另外，設了 `default_permissions` 之後，`codex exec` 也改用這個 profile。我實測時它可以在 repo 裡建檔，不再是 `codex exec` 預設的唯讀沙箱。

## 核准決定越界時要不要先問你

核准（approval policy）在 0.174.0 的啟動參數只剩兩個值：`on-request` 越界前先問你，`never` 一律不問，越界的請求直接失敗。

依官方說明，以前的 `untrusted` 已經停用，設定檔裡還留著它的話，Codex 可能無法啟動。較早的教學常用的 `--full-auto` 也拿掉了，0.174.0 會直接回報 `unexpected argument`，照抄前先換成下面的寫法。

我常用的兩種組合：

```bash
# 日常：工作區可寫，越界先問（有版本控制的資料夾預設就是這樣）
codex --sandbox workspace-write --ask-for-approval on-request

# 只讀程式、討論做法，不讓它改檔
codex --sandbox read-only --ask-for-approval on-request
```

這兩組用的是舊的 `--sandbox` 參數。如果設了上一節的 `default_permissions`，啟動時就不要加 `--sandbox`，否則 profile 的 `deny` 會失效。

對話中途可以輸入 `/permissions` 切換。依官方說明，把 `approvals_reviewer` 設成 `auto_review`，該問你的請求會先交給另一個 agent 審；它不會放寬沙箱，但會多用一些額度。

`--dangerously-bypass-approvals-and-sandbox`（別名 `--yolo`）會同時拿掉沙箱和核准。官方只建議在本身已經隔離的環境裡用，例如容器或隔離的 CI 機器。

## rules 指定哪些指令可以跳出沙箱

沙箱預設不能連網，所以 `gh`、`git push` 這類要連網的指令，在沙箱裡會失敗。rules 讓你逐條指定這類指令怎麼處理：`allow` 直接在沙箱外執行，`prompt` 每次先問，`forbidden` 直接擋下。官方標示 rules 仍是實驗功能。

rules 用 Starlark 撰寫，語法和 Python 很像，放在設定資料夾的 `rules/` 底下：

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

`pattern` 比對指令開頭，`["view", "list"]` 表示這個位置是 view 或 list 都算。`match` 是寫給自己的測試例子，Codex 載入時會檢查。改完要重新啟動 Codex。

寫好之後，用 `codex execpolicy check` 測一條指令會得到什麼結果：

```bash
codex execpolicy check --rules ~/.codex/rules/default.rules -- git push origin main
```

```text
{"matchedRules":[{"prefixRuleMatch":{"matchedPrefix":["git","push"],"decision":"prompt","justification":"推送前先讓我確認分支"}}],"decision":"prompt"}
```

我也測了 `gh pr view 12` 得到 `allow`，`rm -rf build` 得到 `forbidden`。`gh pr merge 12` 沒有符合任何規則，依官方說明，它就照常進沙箱、照核准設定處理。

依官方說明，`bash -lc "git add . && rm -rf /"` 這類串接的指令，Codex 會拆開逐條比對，取最嚴格的結果。不過 `execpolicy check` 不會替你拆，我把整串交給它，結果是沒有符合任何規則，所以要拆開來一條一條測。

在互動模式核准指令時，如果選了以後都允許，依官方說明，Codex 會把規則寫進 `~/.codex/rules/default.rules`。Codex 也可能在請你核准時提議一條規則。所以接受前先看清楚它比對的開頭，這個檔案也要定期打開，刪掉放太寬的規則。

## hook 和 MCP server 在沙箱外執行

hook 和 MCP server 由 Codex 直接啟動，不是 Codex 替你跑的指令，所以不受沙箱限制。我用 `-c` 臨時加了一條 SessionStart hook（每次開始工作階段時觸發），讓它在家目錄建立一個檔案。同一條 `touch` 放進唯讀沙箱會被擋下：

```text
$ codex sandbox -P :read-only -C . -- touch ~/codex-hook-probe.txt
touch: /Users/me/codex-hook-probe.txt: Operation not permitted
```

接著用 `--sandbox read-only` 把 `codex exec` 固定在唯讀沙箱。我的 hook 不在設定檔裡，沒辦法先審核，所以再加上 `--dangerously-bypass-hook-trust`，讓它這次直接執行：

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

跑完之後，`~/codex-hook-probe.txt` 出現了。沙箱是唯讀，hook 照樣寫進了家目錄。依官方說明，permission profile 也只管 Codex 替你跑的指令，MCP server 有自己的設定。

Codex 對這兩者的防線在信任與審核。專案的 hook 要信任專案後才載入，新的或改過的 hook 還要你在 `/hooks` 審核過才會執行。專案設定的 MCP server 則在信任後直接啟動，實測見〈[打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)〉。

所以每一條 hook、每一個 MCP server，我都當成自己在終端機打的指令，加進設定前先讀過。用 `codex mcp add` 接 MCP server 的例子，見〈[Chrome DevTools MCP 教學：讓 AI 跑效能追蹤，先關掉預設遙測](/posts/chrome-devtools-mcp-performance-trace/)〉。

## codex exec 預設唯讀，被拒絕也回傳 0

`codex exec` 不開互動畫面，直接跑完一個任務，適合寫進腳本或 CI（每次推上去就自動跑的檢查）。我在測試 repo 請它用指令建立 hello.txt，再列出檔案。加 `--ignore-user-config` 是為了不讀我自己的設定，看到的才是預設值：

```bash
codex exec --ignore-user-config "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
approval: on-request
sandbox: read-only
...
The approval request failed, so I couldn’t create `hello.txt` in the read-only workspace.
```

檔案沒有建立，指令的結束碼卻是 0。依官方說明，`codex exec` 預設在唯讀沙箱裡跑，收到核准請求會直接拒絕。所以在 CI 裡不能只看結束碼，要檢查它產出的檔案，或用 `-o` 把最後的訊息寫進檔案再判斷。

要讓它改檔，加上 `--sandbox workspace-write`：

```bash
codex exec --ignore-user-config --sandbox workspace-write "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
sandbox: workspace-write [workdir, /tmp, $TMPDIR]
```

這次 hello.txt 建好了，可寫的範圍是工作目錄和兩個暫存目錄。腳本裡如果還留著 `--full-auto`，改成這個參數即可。

在沒信任過的資料夾，`codex exec` 會略過專案設定；加上 `--trust` 則會記住信任決定，細節見陌生 repo 那篇。

放進 GitHub Actions 時，官方建議改用 Codex GitHub Action。`OPENAI_API_KEY`、`CODEX_API_KEY` 也不要設成整個 job 的環境變數，因為同一個 job 裡的建置腳本和相依套件都讀得到。

本站用 Codex 審 PR 的設定，見〈[用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)〉。

## 送出前用 codex review 先審一次

`codex review` 只審查變更、列出問題，不改任何檔案。我在測試 repo 改了一個折扣函式，加上說明文字和上限檢查，然後審查還沒提交的變更：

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

原本的公式算的是折扣金額，不是折後價格。我加的說明文字寫明要回傳折後價格，它就抓出兩者對不上；`P2` 是它標的優先順序。這次審查跑在唯讀沙箱裡。

也可以用 `--base main` 審整個分支，或用 `--commit <SHA>` 審單一 commit。GitHub 上的 PR 審查，見上一節連到的那篇。

## 每個設定放在哪個檔案

使用者層的設定，所有專案共用：

- `~/.codex/config.toml`：模型、沙箱、核准與 permission profile。
- `~/.codex/<名稱>.config.toml`：用 `-p <名稱>` 疊上去的設定組。
- `~/.codex/rules/`：個人的 rules。
- `~/.codex/hooks.json`：個人的 hook。
- `~/.codex/AGENTS.md`：給自己的偏好，例如回覆風格。

專案層的設定，信任專案後才會讀：

- `.codex/config.toml`：這個 repo 的設定，包括 MCP server。
- `.codex/rules/`：這個 repo 的 rules。
- `.codex/hooks.json`：這個 repo 的 hook。

專案規則寫在 repo 裡的 `AGENTS.md`，讀取順序見〈[AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)〉。

同一個值寫在好幾個地方時，依官方說明，優先順序由高到低是：

1. 啟動參數與 `-c`
2. 專案的 `.codex/config.toml`，越靠近目前目錄越優先
3. `-p` 選的設定組
4. `~/.codex/config.toml`
5. 工作區代管的預設值
6. 系統的 `/etc/codex/config.toml`
7. 內建預設值

專案設定排在使用者設定前面。依這個順序，信任過的 repo 可以用自己的設定蓋掉你在 `~/.codex/config.toml` 設的沙箱，這也是信任提示不能隨手按 Enter 的原因。

## 依你卡住的地方選一篇

Codex 的各項功能，各有一篇分篇講完整的步驟：

- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：Codex 不照專案規則做，或你同時用 Claude Code。
- [打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)：要打開別人的 repo，不確定該不該信任。
- [用 GitHub Actions 加 AI Agent 自動化審查：以本站 PR 為例](/posts/github-actions-ai-agent-pr-review/)：想在 PR 上讓 Codex 審查。
- [Codex Security 教學：用 cs scan 掃描自己的 repo](/posts/codex-security-cs-scan-repo/)：想找出自己程式裡的漏洞。
- [Chrome DevTools MCP 教學：讓 AI 跑效能追蹤，先關掉預設遙測](/posts/chrome-devtools-mcp-performance-trace/)：想替 Codex 接上 MCP server。
- [npx skills add 教學：裝進 Claude Code、Codex 前先審查](/posts/npx-skills-add-install-review/)：想裝別人寫的 skill。
- [自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)：想自己寫 skill。

## 結論

如果只記一件事：Codex 的沙箱擋得住寫入和網路，擋不住讀取，也管不到 hook 和 MCP server。我會先用 permission profile 把 `~/.ssh` 和 `auth.json` 設成 `deny`，再逐條讀過要加的 hook 與 MCP 指令。

## 延伸閱讀

- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：同時用 Claude Code 時，對照兩邊的沙箱與 hook。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：skill、plugin 與 MCP 帶來的供應鏈風險。
- [OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十項風險逐一檢查整套設定。
