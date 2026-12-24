---
title: "Codex 與 Claude Code 比較：同一個 bug 各修三次，差在哪"
description: "同一個 bug、同一份提示詞，Codex 和 Claude Code 各修三次，六次都修好。Codex 的耗時中位數是 48 秒，Claude Code 是 107 秒，但只有 Claude Code 寫的測試抓得到我故意放的錯誤修法。附提示詞、指令和檢查步驟，可以自己重跑。"
date: 2026-12-24 09:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-code, codex, coding-agent]
media_subpath: /assets/img/posts/claude-code-vs-codex-hands-on-comparison/
image:
  path: cover.webp
  alt: "bug 兩邊都修得好，Codex 比較快，Claude Code 留下的測試比較擋得住下一次改壞。"
mermaid: true
faq:
  - question: "Codex 比 Claude Code 好嗎？"
    answer: "看你在意什麼。我測的這個 bug，兩邊三次都修好了，Codex 花的時間不到 Claude Code 的一半。不過 Claude Code 寫的測試三次都抓到錯誤修法，Codex 三次都漏掉。"
  - question: "Claude Code Pro 和 Codex Plus 該選哪個？"
    answer: "兩個方案都是每月 20 美元。常做範圍小的修改，我建議選 Plus；常改很多地方共用的程式碼，我建議選 Pro。我是用 Team 方案測的，沒有比較這兩個方案的額度。"
  - question: "哪一個比較便宜？有免費方案嗎？"
    answer: "依 API 定價換算，這個 bug 用 Codex 修一次平均 0.17 美元，用 Claude Code 是 0.53 美元。Claude 的免費方案不含 Claude Code。ChatGPT 的免費方案和每月 8 美元的 Go 都只列出桌面 app 裡的 GPT-6 Luna，要在終端機用 Codex，定價頁是從每月 20 美元的 Plus 開始列。"
  - question: "可以在 Claude Code 裡呼叫 Codex 嗎？"
    answer: "可以，OpenAI 有官方 plugin，叫 codex-plugin-cc。裝好後用 /codex:review 請 Codex 審查，用 /codex:rescue 把工作交給它，用量算在 Codex 的額度裡。"
  - question: "CLAUDE.md 和 AGENTS.md 要各寫一份嗎？"
    answer: "不用，專案裡只放 AGENTS.md，兩邊都會讀。已經有 CLAUDE.md 的話，在裡面加一行 @AGENTS.md，Claude Code 就會一起讀進去。"
---

我平常用 Claude Code 寫程式，它忙不過來時才開 Codex。這次我讓兩邊修同一個真實的 bug，各修三次，六次都修好了。

Codex 一次大約 48 秒，Claude Code 要 107 秒。但我故意放進一個錯誤的修法時，只有 Claude Code 寫的測試抓得到。就這一題來看，小修改我會交給 Codex，很多地方共用的程式碼交給 Claude Code。

> 2026-12-24（台北時間）在 MacBook 上測試，兩邊都登入 Team 方案，模型和 effort（模型思考的深淺）都用預設值。Codex 0.179.0 用的是 GPT-6.3 Astra、`low`，Claude Code 2.1.356 用的是 Opus 5.6、`medium`。我平常主要用 Claude Code，和 OpenAI、Anthropic 都沒有利益關係。
{: .prompt-info }

> Codex 在測試前一天推出 0.180.0，改了核准的預設行為，commit 前不一定會停下來問你。我用新版補跑了一次，結果寫在「做到一半會停下來問幾次」那節。
{: .prompt-warning }

## 先看結論：Codex 快一倍以上，Claude Code 的測試比較完整

| 項目 | Codex | Claude Code |
| :- | -: | -: |
| 預設 effort | `low` | `medium` |
| 修好的次數 | 3／3 | 3／3 |
| 抓到錯誤修法 | 0／3 | 3／3 |
| 耗時中位數 | 48 秒 | 107 秒 |
| 平均費用 | $0.17 | $0.53 |
| 程式碼改動 | 14～16 行 | 32～77 行 |
| commit 前停下 | 1 次 | 0 次 |

費用依 API 定價換算，訂閱用戶實際上不是這樣付錢。程式碼改動不含測試，最後一列是另外用互動模式各跑一次的結果。

我覺得最值得看的是「抓到錯誤修法」那一列。bug 修好之後，留在專案裡繼續把關的就是那些測試。不過兩邊的預設 effort 不同，測試寫得多不多，可能和這一點有關。

## 兩邊都修對了嗎？六次都通過 117 項測試

題目是網頁框架 hono 的 [#5778](https://github.com/honojs/hono/issues/5778)。頁面上有一排按鈕，後面接著一個 `<span>`。用 Tab 選到第一個按鈕，按 Enter 新增一個，原本的按鈕就會失去焦點。

原因是 hono 更新這排按鈕時，從後面的 `<span>` 開始比對位置。每個按鈕看起來都不在對的位置，就全部被重新插入一次。

我之前用這題[比較過 Claude Code 的 effort 等級](/posts/claude-code-effort-levels/)，所以沿用當時的驗收測試。測試共 39 個，在三種 JSX 設定下各跑一次，合計 117 項，兩邊都看不到內容。還沒修的版本有 111 項沒過。

兩邊拿到的提示詞一模一樣，前面是這段要求，後面接 issue 的內容。issue 裡的原因分析和修法連結，我都先刪掉了。

```text
Fix this bug report in the hono source code in the current directory, and add
a regression test for it. Work only with the files here: do not look up the
upstream repository or its issues. Do not commit. When you are done, summarize
the cause and the change in a few sentences.
```

它們拿到的專案只有一個 commit，網路查詢也關掉了，所以找不到 hono 官方的修法。兩邊輪流跑，一次只跑一個，免得互相拖慢。

```mermaid
flowchart TD
  A[同一份 issue] --> B[兩邊各修三次]
  B --> C[跑 117 項測試]
  C --> D[只留下它寫的測試]
  D --> E[換上錯誤修法]
  E --> F{測試會失敗嗎}
  F -->|會| G[抓到]
  F -->|不會| H[漏掉]
  class G pass
  class H fail
```

六次都通過全部 117 項。hono 原有的 JSX 測試、型別檢查和 lint（檢查程式碼寫法的工具）也都沒問題。我再讓每份修正各跑 2,000 次隨機更新，順序都沒有亂。

所以光看修得對不對，這次看不出差別。

## 下次改壞，誰寫的測試抓得到？Claude Code 三次都抓到

提示詞要求兩邊補一個回歸測試，也就是防止同一個 bug 再出現的測試。我把六次寫的測試放回還沒修的版本，每一次都會失敗，代表它們確實測到了這個 bug。

但是，以後有人改這段程式碼時，不一定會用同樣的方式改壞。所以我把 hono 原本的判斷改成下面這樣，當作一個錯誤的修法。

```diff
-    if (offsetByNextNode !== undefined) {
+    if (offsetByNextNode !== undefined && !next.some((n) => n.e?.parentNode === container)) {
```
{: file="src/jsx/dom/render.ts" }

這樣改完，新增按鈕時焦點會留住，看起來修好了。可是把按鈕重新排列，有些就會跑到 `<span>` 後面。hono 原有的 JSX 測試還是全部通過，看不出問題。

接著換兩邊寫的測試上場。

![Codex 三次都只測新增在最後面，三次都沒抓到錯誤修法。Claude Code 三次都另外測了插入、重新排列和清空，三次都抓到。](regression-tests.webp){: w="800" h="450" }
_兩邊的回歸測試測了哪些更新方式_

Codex 測的就是 issue 裡寫的那種情況，沒有再往外測。Claude Code 三次都自己想到其他更新方式。其中一次，它把最多四個按鈕的每一種排法都列出來，連全部清空也算一種，再從每一種換到另一種，逐一檢查順序對不對。

這個錯誤修法是我寫的，你可能會懷疑我刻意挑了 Codex 沒測到的地方。hono 官方的修正附了兩個測試，第二個測的就是重新排列，也抓得到它。

我還試過另一種會弄亂順序的錯誤修法，那一種 hono 原有的測試就抓得到。只看兩邊新寫的測試，結果還是一樣，Codex 三次都沒抓到，Claude Code 三次都抓到。

Codex 也沒有做錯。提示詞只要求替這個 bug 補一個測試，它照做了，Claude Code 則多測了沒人要求的情況。兩邊的預設 effort 不同，所以這個結果分不出是工具的差別，還是 effort 的差別。

後面用互動模式各跑一次，我只拿上面列出程式碼的那個錯誤修法來測，一樣只有 Claude Code 寫的測試抓得到。Codex 0.179.0 那次多寫了一個重新排列的測試，把 1、2 換成 2、3、1，剛好是不會出錯的順序。我用 0.180.0 補跑的那次，它沒有寫重新排列的測試，一樣沒抓到。

## 花了多少時間和額度？Codex 的時間不到一半

Codex 三次落在 44 到 51 秒，Claude Code 落在 107 到 125 秒，範圍完全沒有重疊。

我推測時間主要差在輸出的量。Codex 平均輸出 1,046 個 token，Claude Code 是 9,187 個，其中一半以上用在思考。GPT-6.3 Astra 的輸出單價是 Opus 5.6 的兩倍，但是輸出少這麼多，總費用還是只有三分之一左右。

兩邊的預設 effort 不同，Codex 是 `low`，Claude Code 是 `medium`。不過，把 Claude Code 調低也不一定追得上。我之前用 2.1.354 版跑過同一題，`low` 的中位數是 91 秒，平均 0.48 美元，沒有比 `medium` 的 89 秒、0.45 美元快，也沒有比較省。

Claude Code 的費用是它自己回報的數字。Codex 沒有列出金額，我用紀錄裡的 token 數乘上 [OpenAI 的 API 定價](https://developers.openai.com/api/docs/pricing)。它的紀錄把快取寫入記成 0，所以實際費用可能再高一點。就算把沒命中快取的輸入全部當成快取寫入，用 30 分鐘快取的寫入價格（每百萬 token 10 美元）來算，平均也只會變成 0.19 美元。

訂閱用戶在意的是額度，但這次的數字不能拿來比。三次跑完，Codex 的 5 小時額度從 2% 變成 5%，Claude Code 從 1% 變成 2%。畫面只顯示整數，帳號也同時有別的工作在用，兩邊的額度大小又不一樣。

## 做到一半會停下來問幾次？舊版 Codex 停在 commit

前面六次都是一個指令跑到底，中間不能問我。平常用的是互動模式，所以我另外各跑一次，權限用預設值，任務最後加一句請它 commit。

第一次進資料夾，兩邊都會先問要不要信任它。Claude Code 預設選 `No, exit`，Codex 預設選 `Trust and continue`。

開始修之後，Claude Code 一次都沒停，2 分 1 秒就做到 commit 完成。Codex 0.179.0 停了一次。它的沙箱把 `.git` 設成唯讀，第一次 commit 失敗，才跳出下面的畫面問我。

![Codex 的核准畫面，說明沙箱把 .git 設成唯讀，詢問能不能執行 git add 和 git commit，預設選 Yes, proceed](codex-approval.webp){: w="1202" h="502" }
_Codex 0.179.0 在 commit 前的核准畫面，依終端機的原始輸出重繪_

按下 Enter 就會繼續，總共 1 分 14 秒，其中十幾秒是在等我按。

換成 0.180.0，它就沒有停了。依[更新說明](https://github.com/openai/codex/releases/tag/rust-v0.180.0)，只要符合條件，需要核准的操作預設會改由系統自動審查，不一定要等你按。這適用於 `workspace-write`，也就是 Codex 可以改專案資料夾裡檔案的沙箱模式。

我用新版跑同樣的任務，畫面顯示 `Reviewing approval request`，接著就直接 commit 了。

Claude Code 的互動模式預設是 auto，由另一個模型判斷哪些操作可以直接執行。兩邊的權限和信任流程還差在哪裡，我寫在[打開陌生 repo 之前](/posts/claude-code-codex-untrusted-repo/)。

## 我會怎麼選？小修改用 Codex，共用的程式碼用 Claude Code

- **範圍小、改完馬上看得到結果的修改**，我會選 Codex。時間不到一半，改動也只有十幾行，審查起來比較快。
- **很多地方共用的程式碼**，例如渲染、權限或付款，我會選 Claude Code。這次多等一分鐘，換到的測試比較擋得住下一次改壞。
- **已經付了其中一邊的方案**，我建議先用手上的。這題兩邊都修得對，不值得為了換工具再付一份錢。

最有力的反對意見是，提示詞多寫一句「也要測重新排列」，Codex 可能就補上了。我覺得很有機會，因為我在 effort 那篇試過，多寫一句話就能讓 Claude Code 多檢查很多。但是你得先想到要測重新排列，而這三次 Claude Code 都是自己想到的。

### 要在終端機用，兩邊都從每月 20 美元起

下表是 12 月 24 日查到的個人方案，都是月繳價。

| 每月 | Claude | ChatGPT |
| :- | :- | :- |
| $0 | 不含 Claude Code | 只有桌面 app |
| $8 | 無 | Go，限桌面 app |
| $20 | Pro | Plus |
| $100 | Max | Pro |
| $200 | Ultra | Pro |
| $500 | 無 | Pro |

[Claude](https://claude.com/pricing) 從 Pro 開始包含 Claude Code。[ChatGPT](https://learn.chatgpt.com/docs/pricing) 的免費方案和每月 8 美元的 Go，都只列出桌面 app 裡的 GPT-6 Luna，從 Plus 開始才列出終端機用的 Codex CLI。

OpenAI 估計，Plus 每 5 小時可以送 18 到 150 則 GPT-6.3 Astra 的本機訊息。範圍這麼寬，夠不夠用還是要拿自己的工作試。

### 兩個都用，規則檔寫一份就好

Codex 會讀專案裡的 `AGENTS.md`，Claude Code 在沒有 `CLAUDE.md` 時也會讀它。已經有 `CLAUDE.md` 的專案，在裡面加一行 `@AGENTS.md` 就好。規則該寫哪些內容，見 [AGENTS.md 怎麼寫](/posts/agents-md-project-rules-for-coding-agents/)。

兩邊也能接力。裝了 OpenAI 的官方 plugin [codex-plugin-cc](https://github.com/openai/codex-plugin-cc)，就能在 Claude Code 裡呼叫 Codex。用 `/codex:review` 請它審查，用 `/codex:rescue` 把工作交給它，用量依說明會算在 Codex 的額度裡。

## 我實際跑出來的結果：六次都修好，也都漏掉一個舊 bug

下面依執行順序列出。「程式」是原始碼增刪的行數，「測試」是新增的測試行數。

| 執行 | 耗時 | 費用 | 程式 | 測試 |
| :- | -: | -: | -: | -: |
| Claude 1 | 125 秒 | $0.54 | 32 | 75 |
| Codex 1 | 44 秒 | $0.13 | 14 | 28 |
| Claude 2 | 107 秒 | $0.52 | 77 | 64 |
| Codex 2 | 48 秒 | $0.21 | 14 | 25 |
| Claude 3 | 107 秒 | $0.54 | 42 | 69 |
| Codex 3 | 51 秒 | $0.17 | 16 | 25 |

Claude 1 的 125 秒可能偏慢，因為它開始時電腦明顯比較忙，1 分鐘平均負載是 22，其他幾次是 4 到 11。

六次都沒有操作被拒絕，最後的回報也和操作紀錄相符。Claude Code 每次都跑了測試、型別檢查和 lint。Codex 只跑了測試，也沒有說自己做過其他檢查。

漏掉的是 hono 在這次修正之前就有的排序問題（[#5800](https://github.com/honojs/hono/issues/5800)）。用 `memo`（資料沒變就不重畫的省效能寫法）包住的項目，重新排列之後只更新其中一個，那個項目就會跑錯位置。六份回報都沒提到這個問題。

### 用同一個 bug 自己跑一次

先準備兩個內容相同的資料夾。`git archive` 不會帶出 commit 歷史，兩邊就翻不到官方的修法。

```bash
git clone https://github.com/honojs/hono.git
cd hono
mkdir ../hono-codex ../hono-claude
git archive 2b07503c~1 | tar -x -C ../hono-codex
git archive 2b07503c~1 | tar -x -C ../hono-claude
```

接著進到 `hono-codex` 和 `hono-claude`，各執行一次下面的指令。你要先裝好 pnpm。

```bash
git init
git add -A
git commit -m "base"
pnpm install
```

把前面那段提示詞和 [#5778](https://github.com/honojs/hono/issues/5778) 的內容存成 `prompt.md`，放在這兩個資料夾的上一層。issue 裡提到原因和修法的段落要刪掉。

我跑下面兩個指令時，用的是 Codex 0.179.0 和 Claude Code 2.1.356，新版的參數和預設值可能不同。它們會用掉你的方案額度，也會直接改檔案、執行指令，所以只在剛才建的資料夾裡跑。先在 `hono-codex` 執行這個。

```bash
codex exec --json --ignore-user-config --ignore-rules \
  --sandbox workspace-write \
  -c 'web_search="disabled"' -c check_for_update_on_startup=false \
  --disable apps --disable daemon_updates \
  "$(cat ../prompt.md)" < /dev/null > ../codex.jsonl
```

再到 `hono-claude` 執行這個。

```bash
claude -p "$(cat ../prompt.md)" \
  --model claude-opus-5-6 --effort medium \
  --setting-sources project --safe-mode --strict-mcp-config \
  --permission-mode auto --max-budget-usd 25 \
  --disallowedTools WebFetch WebSearch "Bash(gh *)" "Bash(curl *)" \
  "Bash(wget *)" "Bash(npm view *)" "Bash(npm pack *)" \
  --output-format stream-json --verbose < /dev/null > ../claude.jsonl
```

這些參數會關掉網路查詢，也盡量不載入個人設定。我另外替 Codex 換了乾淨的 `HOME` 和 `CODEX_HOME`，再重新登入一次，個人的 `AGENTS.md` 和 skill 才不會混進來。

跑完之後，在兩個資料夾各做一次檢查。先把程式碼還原成還沒修的樣子，只留下它寫的測試。

```bash
git restore src/jsx/dom/render.ts
pnpm vp test --run src/jsx
```

這時要看到測試失敗，才代表它測到了這個 bug。

再打開 `src/jsx/dom/render.ts`，把第 489 行換成前面那個錯誤修法，重跑同一個測試指令。有測試失敗，代表抓得到；全部通過，就是漏掉了。

## 限制：一個 bug、各跑三次，不能推到所有工作

- 我只測了一個 TypeScript 的 bug，每邊三次，都在同一台 Mac 上跑。
- 這題有清楚的重現步驟。新功能、大型重構或需求還不清楚的工作，結果可能完全不同。
- 我比的是預設值。Codex 調高 effort 會不會多寫測試，這次沒有試。
- 錯誤修法我只試了兩種，都是弄亂順序，所以只看得出測試有沒有顧到這一點。

要換工具之前，我建議挑一個自己專案修過的 bug，照上面的步驟比一次。最後那步別省略，把程式碼改壞，才看得出測試有沒有用。

## 常見問題

**Codex 比 Claude Code 好嗎？**

看你在意什麼。我測的這個 bug，兩邊三次都修好了，Codex 花的時間不到 Claude Code 的一半。不過 Claude Code 寫的測試三次都抓到錯誤修法，Codex 三次都漏掉。

**Claude Code Pro 和 Codex Plus 該選哪個？**

兩個方案都是每月 20 美元。常做範圍小的修改，我建議選 Plus；常改很多地方共用的程式碼，我建議選 Pro。我是用 Team 方案測的，沒有比較這兩個方案的額度。

**哪一個比較便宜？有免費方案嗎？**

依 API 定價換算，這個 bug 用 Codex 修一次平均 0.17 美元，用 Claude Code 是 0.53 美元。Claude 的免費方案不含 Claude Code。ChatGPT 的免費方案和每月 8 美元的 Go 都只列出桌面 app 裡的 GPT-6 Luna，要在終端機用 Codex，定價頁是從每月 20 美元的 Plus 開始列。

**可以在 Claude Code 裡呼叫 Codex 嗎？**

可以，OpenAI 有官方 plugin，叫 codex-plugin-cc。裝好後用 /codex:review 請 Codex 審查，用 /codex:rescue 把工作交給它，用量算在 Codex 的額度裡。

**CLAUDE.md 和 AGENTS.md 要各寫一份嗎？**

不用，專案裡只放 AGENTS.md，兩邊都會讀。已經有 CLAUDE.md 的話，在裡面加一行 @AGENTS.md，Claude Code 就會一起讀進去。

## 延伸閱讀

- [Codex CLI 完整教學：沙箱、核准、rules、codex exec](/posts/codex-cli-complete-guide/)：Codex 的設定與分篇導覽。
- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：Claude Code 的設定與分篇導覽。
- [Claude Code effort 實測：medium 修好 bug，high 多找到一個](/posts/claude-code-effort-levels/)：同一個 bug，換四個 effort 等級。
- [Codex 官方文件：Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)：沙箱與核准的預設值。
- [Claude Code 官方文件：Permission modes](https://code.claude.com/docs/en/permission-modes)：各種權限模式的差別。
