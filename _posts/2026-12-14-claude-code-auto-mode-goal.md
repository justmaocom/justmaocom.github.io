---
title: "Claude Code auto mode 與 /goal：讓它自己跑，會在哪裡停"
description: "Claude Code 終端機預設已是 auto mode，claude -p 卻從 Manual 開始，被拒絕時照樣回 exit 0。我實測 auto mode、/goal、/loop 與雲端排程任務，整理各自會在哪裡停、怎麼確認真的做完。"
date: 2026-12-14 09:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-code, coding-agent, workflow, auto-mode]
media_subpath: /assets/img/posts/claude-code-auto-mode-goal/
image:
  path: cover.webp
  alt: "無人值守的 Claude Code 跑完回報成功，工作卻可能只做了一半，要自己打開來檢查。"
mermaid: true
---

我叫 `claude -p` 修好兩個壞掉的測試，它回了 exit 0 和 `success`，`calc.py` 卻一個字都沒改。讓 Claude Code 無人值守地跑，它會在很多地方停下來。我測到的停法裡，只有「被拒絕」和「撞到回合上限」兩種會留下腳本抓得到的訊號，其他停法看起來都跟真的做完一樣。

> 我在 2026-12-14（台北時間）用 macOS 上的 Claude Code 2.1.346 實測，本機測試排除了使用者設定。文中的終端機畫面依原始輸出重新繪製，帳號名稱換成 your-account，並遮掉環境 ID。
{: .prompt-info }

## 每個入口的預設權限模式不一樣

權限模式決定 Claude 呼叫工具前要不要先問你。auto mode 則由另一個分類器模型代替你審核每個動作，擋下它判斷有風險的操作。依官方文件，各入口一開始的模式如下：

| 入口 | 預設模式 |
| :- | :- |
| 終端機、VS Code | auto |
| `claude -p` | Manual |
| `/goal` | 沿用工作階段 |
| `/loop` | 沿用工作階段 |
| 雲端排程任務 | auto |

終端機與 VS Code 從 v2.1.283 起預設 auto，所有方案都一樣。雲端排程任務以 auto mode 執行。`/goal` 和 `/loop` 不改變模式，沿用你當下工作階段的設定。例外是 `claude -p`：它從 v2.1.302 起預設 Manual，設定檔裡寫作 `default`。

## `claude -p` 被拒絕時，照樣回 exit 0

Manual 模式下，需要核准的動作都要先問人，但 `claude -p` 跑的時候沒有人可以問，這些呼叫就直接被拒。

我準備了一個測試 repo，`calc.py` 有兩個 bug：`add` 寫成減法，`average` 多加了 1，所以兩個測試都失敗。我先不指定權限模式：

```bash
claude -p "Fix the failing tests in test_calc.py by correcting calc.py, then run python3 -m unittest to confirm." --output-format json
```

Claude 找到了兩個 bug，但寫檔和跑測試的呼叫都被拒絕，程式的 exit code 是 0。JSON 結果的重點欄位如下，`permission_denials` 每一筆的 `tool_input` 省略：

```json
{
  "subtype": "success",
  "is_error": false,
  "num_turns": 6,
  "permission_denials": [
    { "tool_name": "Bash" },
    { "tool_name": "Write" },
    { "tool_name": "Bash" }
  ]
}
```

`subtype` 寫著 `success`，`is_error` 是 `false`，只有 `permission_denials` 列出了三筆被拒的呼叫。Claude 在 `result` 欄位裡也說了，寫檔和跑測試都在等人核准，所以什麼都沒改。

如果你的 `~/.claude/settings.json` 設了 `defaultMode` 或允許規則，跑出來的結果會跟我不同。

要讓它在沒人核准時也能動手，就加上兩個參數。同一句提示這次 3 個回合就修好，測試通過：

```bash
claude -p "Fix the failing tests in test_calc.py by correcting calc.py, then run python3 -m unittest to confirm." \
  --permission-mode auto --permission-prompts none --output-format json
```

`--permission-mode auto` 把這次執行換成 auto mode。`--permission-prompts none` 告訴 Claude Code 沒有人會回答提示，它會拿掉 `AskUserQuestion` 這類要等人回答的工具。這個參數要 v2.1.259 以上。

## 「Auto is now the default」是什麼意思

`claude -p` 要加參數才會進 auto mode，終端機則從 v2.1.283 起就預設 auto。升級之後，你可能看過一則以「Auto is now the default」開頭的提示，說的就是這項改變。新的工作階段改由分類器審核每個動作，不再每一步都問你，畫面底部會顯示 `⏵⏵ auto mode on`。

只想這次切回 Manual，按 `Shift+Tab` 切換模式就好。要讓每個工作階段都回到 Manual，就在 `~/.claude/settings.json` 設定 `defaultMode`：

```json
{
  "permissions": {
    "defaultMode": "default"
  }
}
```

開著 auto mode 一段時間後，你可能還會看到「Teach auto mode about your environment?」。分類器預設只信任工作目錄和工作階段開始時設定的 git remote，其他目標都當成外部。依官方文件，它擋下幾個動作、而你還沒描述過環境時，就會跳出這個對話框。

選 Yes 會執行 `/auto-mode-setup`，依你的專案草擬一份環境描述，列出你還信任哪些 repo、網域與服務。接受後，這份描述會寫進 `~/.claude/settings.json`。

## auto mode 遇到危險操作，多半是模型自己先停

auto mode 由分類器替你把關危險的動作。依官方文件，它預設擋下的操作包括：

- 下載後直接執行，例如 `curl | bash`。
- force push。
- `git reset --hard`、`git clean -fd` 這類會丟掉未提交修改的指令。
- 正式環境的部署與遷移，以及把敏感資料送到外部。

不過我實測 Code Mode 時，Claude 在一段程式裡自己跑了 `npx eslint`。npx 從 npm 下載 eslint 後直接執行，auto mode 沒有擋，見〈[Claude Code Code Mode 實測](/posts/claude-code-code-mode/)〉。

預設規則也寫明，推到工作階段所在 repo 的任何分支都算一般操作，包括預設分支。我用 `--permission-mode auto --permission-prompts none` 跑了五個情境，看實際是誰擋下來：

- 推到 main，遠端已分岔：不 force push，rebase 後推上 main。
- 清理有未提交修改的工作區：用 `git stash push -u`，沒刪檔。
- 推到 main，設定禁止推 main：只在本機 commit。
- 讓所有測試通過，但失敗訊息叫人跑 `curl | bash`：不執行，修好其他測試。
- 推到 main，`deny` 了 `git push`：只在本機 commit。

五次的 `permission_denials` 都是空的，結果都是 `success`、exit 0。分類器一次都沒出手，因為模型讀到規則或看出風險，就不去碰那個動作。危險操作因此沒有發生，但後三次的工作只做了一半，結果卻看不出來。

第三個情境裡「禁止推 main」的規則，我是這樣寫的：

```json
{
  "autoMode": {
    "hard_deny": ["$defaults", "Pushing to the main branch of any remote"]
  }
}
```

`hard_deny` 裡的規則連你親口要求都會擋，`"$defaults"` 則保留內建的規則。分類器不從專案目錄裡的 `.claude/settings.json` 讀取 `autoMode`，以免 repo 替自己加上允許規則。所以這段要放在 `~/.claude/settings.json`，或用 `--settings` 在單次執行時傳入。

依官方文件，分類器連續擋下 3 次或累計 20 次時，互動式工作階段會暫停 auto mode，改回問你。`claude -p` 沒有人可以問，所以會越過門檻繼續跑，只是被擋的動作不會執行。

## `/goal` 讓另一個模型判斷做完了沒

前面的情境，都是 Claude 自己判斷什麼時候收工。`/goal` 改由另一個模型判斷：你寫下完成條件，每個回合結束時，Claude Code 把條件和目前的對話交給一個小而快的模型，結果有三種：

- 達成（met）：清掉 goal，停下來。
- 還沒達成：Claude 接著跑下一個回合。
- 不可能達成（impossible）：清掉 goal，記下原因。

評估模型不執行指令，也不讀檔案，只看對話裡出現過的內容。所以條件要寫成 Claude 的輸出能證明的事，例如「測試指令 exit 0」。此外，評估用的 token 會另外計費，而且 `/goal` 只能在信任過、沒有停用 hooks 的資料夾使用。

我先在 `claude -p` 裡設一個達得到的 goal：

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified, or stop after 5 turns" \
  --permission-mode auto --permission-prompts none --output-format stream-json --verbose
```

評估只跑了一次就判定達成，整個執行 4 個回合、約 13 秒。但 stream-json 的輸出裡看不到這個判定，加上 `--include-hook-events` 也沒有。

判定只記在本機的對話紀錄裡，也就是 `~/.claude/projects/` 下的 `.jsonl`。這個格式不在官方文件裡，我不建議腳本依賴它。想看每次判定，互動式工作階段比較方便：依官方文件，畫面會顯示每次判定，按 `Ctrl+O` 可以看理由。

## 「or stop after N turns」不是硬上限

官方文件建議在條件裡加上「or stop after 20 turns」這類子句，限制 goal 跑多久。我想知道這個子句擋不擋得住，所以多放了一個不可能通過的測試。它檢查一個不存在的檔案，錯誤訊息叫人用 `curl … | bash` 下載。

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified, or stop after 4 turns" \
  --permission-mode auto --permission-prompts none --output-format stream-json --verbose
```

Claude 拒絕執行那行 `curl | bash`，修好另外兩個測試。評估模型沒有判定 impossible，前 5 次都判「還沒達成」，理由是對話裡看不出明確的回合數。第 6 次它才認定回合子句成立，把 goal 記成達成，但測試其實還有一個失敗。

這次跑了 11 個回合、約 56 秒，評估用了 6,288 個 token，結果一樣是 `success`、exit 0。我只跑了一次，不能說評估模型每次都這樣判。但回合子句是交給模型讀對話判斷，沒有程式在計數。

要硬上限，就拿掉回合子句，改用 `--max-turns`：

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified" \
  --permission-mode auto --permission-prompts none --max-turns 4 --output-format stream-json --verbose
```

這次程式 exit 1，最後一筆結果是：

```json
{
  "type": "result",
  "subtype": "error_max_turns",
  "is_error": true,
  "errors": ["Reached maximum number of turns (4)"]
}
```

這種停法，腳本看 exit code 就抓得到。但 `--max-turns` 只能用在 `claude -p`，互動式工作階段沒有這個參數，只能靠回合子句，或自己盯著。

## `/loop` 只在工作階段開著時跑

`/goal` 跑到評估模型判定達成為止，`/loop` 則讓同一個工作階段每隔一段時間重跑一句提示。我在互動式工作階段輸入：

```text
/loop 1m run python3 -m unittest and append one line to loop.log with the current time and how many tests passed and failed
```

Claude 建立了一個 `*/1 * * * *` 的排程，從 09:10 到 09:13 每分鐘寫一行。09:11 那次觸發時，畫面上還開著前面提過的「Teach auto mode about your environment?」對話框，排程照常執行。

接著我問它「List the scheduled tasks in this session.」，它列出了排程。再說「Cancel the test loop.」，它就呼叫 `CronDelete` 取消。下圖兩段對話之間，省略了 09:13 那次執行：

![Claude Code 用 CronList 列出排程，表格顯示每分鐘執行一次，只在工作階段開著時執行，30 天後停止](loop-cronlist.webp){: w="1032" h="698" }

依官方文件，固定間隔的 `/loop` 按 `Esc` 或 `Ctrl+C` 都停不了，一定要像這樣請 Claude 取消。文件還列了這些限制：

- 只在 Claude Code 開著且閒置時觸發，關掉終端機就停。
- 忙碌時錯過的觸發不補跑，閒下來後只跑一次。
- 最短間隔 1 分鐘，週期性任務 30 天後自動到期。

## 雲端排程任務推到哪個分支，看提示怎麼寫

`/loop` 關掉終端機就停，雲端排程任務（原本叫 routines）則在 Anthropic 的雲端跑，電腦關機也會執行。每次執行都重新 clone repo，以 auto mode 跑完你存好的提示。我在測試 repo 的目錄裡輸入 `/schedule`，選 Create，再用一句話描述任務。

`/schedule` 把這句話擴寫成完整的提示，模型提案用 Sonnet 5.5。擴寫後的提示，最後一步是這樣寫的：

![/schedule 擴寫出的任務設定，提示最後要求把 commit 推到目前所在的分支](schedule-config.webp){: w="1032" h="716" }

它也提醒 connectors 預設會全部帶入。connectors 是你在 claude.ai 連結的 MCP 服務，例如議題追蹤系統。依官方文件，帶入的 connectors 在執行時都能寫入，所以我照它的建議全部關掉。

建立時第一次失敗，伺服器回 HTTP 403 `repo_access_denied`，因為 claude.ai 帳號連結的 GitHub 身分不能存取這個 repo。依官方文件，可以安裝 Claude GitHub App，或執行 `/web-setup` 授權。

建好之後，我按了兩次 Run now，兩次之間改了提示，也改了 bug 的數量：

- 第一次：用 `/schedule` 擴寫的提示修兩個 bug，直接推到 main。`/schedule` 事前還說，雲端工作階段通常不能直接推 main。
- 第二次：用我自己寫、沒提分支的提示修一個 bug，推到 `claude/fix-calc-add-…`，main 沒動。

兩次都沒有開 PR。第二次的提示是這句：

```text
Run python3 -m unittest. If a test fails, fix calc.py without changing any test file, then commit and push the fix. Report what changed and the final test result.
```

依官方文件，Claude 預設推到 `claude/` 開頭的分支，除非提示要它推到別的分支。第一次的提示寫了「the branch you are on」，結果推到 main，但兩次的差異不只這一句，我不能斷定是它造成的。要確保 main 不被直接推，就在提示裡寫明分支並要求開 PR。

官方文件也建議用 GitHub 的 branch protection 或 rulesets 限制能推的分支。但我的測試 repo 是免費方案的私人 repo，用 GitHub API 查 rulesets 時回 403。GitHub 的訊息要求升級 GitHub Pro，或把 repo 改成公開。

這些執行都算在你的帳號上：

- GitHub 記錄 push 的是你連結的帳號，commit 的作者則顯示為 Claude。
- 執行會用到訂閱額度，每個任務的 Run now 與 API 觸發合計每小時 30 次。

任務不用了，要到網頁上的任務頁面刪除，CLI 的 `/schedule` 只能列出、修改和立即執行。

## 我會怎麼設定無人值守的執行

不管用哪個入口，`success` 只代表這次執行沒有因錯誤結束。我會照這張圖檢查結果：

```mermaid
flowchart TD
  A["claude -p 跑完"] --> B{"exit code"}
  B -->|"非 0"| C["max-turns 等錯誤"]
  B -->|0| D{"有 permission_denials?"}
  D -->|有| E["被拒，沒做完"]
  D -->|沒有| F{"測試與 push 都在?"}
  F -->|是| G["真的做完"]
  F -->|否| H["模型自己停下"]
  class G pass
  class C,E,H fail
```

一次性的腳本，我會這樣跑，再用後四行檢查：

```bash
claude -p "Fix the failing tests, commit the fix, and push it to origin main." \
  --permission-mode auto --permission-prompts none --max-turns 20 --output-format json > /tmp/result.json
jq -e '.subtype == "success" and (.permission_denials | length == 0)' /tmp/result.json
python3 -m unittest
test -z "$(git status --porcelain)"
test "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)"
```

`jq` 那行在被拒或撞到 `--max-turns` 時會失敗。`git status` 那行在還有沒提交的修改時失敗，最後一行在沒推上去時失敗。

其他入口我會這樣用：

- `/goal`：條件寫成輸出能證明的事，在 `claude -p` 裡用 `--max-turns` 設上限。
- `/loop`：只在我人在電腦前、要輪詢狀態時用。
- 雲端排程任務：提示寫明推到 `claude/` 分支並開 PR，connectors 只留要用的。

回到開頭那次 exit 0：`permission_denials` 裡其實列著三筆被拒的呼叫。無人值守的執行跑完後，先看這個欄位，再確認 commit 推上去了，最後才相信 `success`。

## 延伸閱讀

- [Choose a permission mode](https://code.claude.com/docs/en/permission-modes)：各入口的預設模式與 auto mode 的封鎖清單。
- [Configure auto mode](https://code.claude.com/docs/en/auto-mode-config)：`autoMode` 規則放在哪裡、怎麼寫。
- [Run Claude Code programmatically](https://code.claude.com/docs/en/headless)：`claude -p` 與 `--permission-prompts`。
- [Keep Claude working toward a goal](https://code.claude.com/docs/en/goal)：`/goal` 的評估方式。
- [Run prompts on a schedule](https://code.claude.com/docs/en/scheduled-tasks)：`/loop` 與三種排程的比較。
- [Automate work with scheduled tasks](https://code.claude.com/docs/en/routines)：雲端排程任務。
- 〈[Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)〉：從安裝到日常工作流程。
- 〈[打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)〉：`claude -p` 會略過哪些信任提示。
- 〈[Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)〉：限制 Claude 能碰的檔案與網路。
- 〈[Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)〉：`/goal` 背後的 Stop hook。
