---
title: "Addy Osmani 的 agent-skills 教學：從 spec 跑到 ship"
description: "agent-skills 是 Addy Osmani 寫的開發流程 skill 套件，有 26 個 skill 和 10 個指令。這篇用 0.6.19 在 Claude Code 跑完 spec、build、review 到 ship，也記下指令要加前綴、白話請求沒觸發 skill 這兩件事。"
date: 2026-12-11 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, addyosmani, claude-code, workflow, code-review]
media_subpath: /assets/img/posts/addyosmani-agent-skills-tutorial/
image:
  path: cover.webp
  alt: "agent-skills 教學。小功能像船過船閘，每道閘門都要有人轉動轉輪才會打開，一路從規格走到上線。"
mermaid: true
---

我在裝了 agent-skills 的 Claude Code 輸入 `/spec`，得到的是 `Unknown command`，要打成 `/agent-skills:spec` 才會動。打對之後，它照流程從寫規格一路做到上線前檢查 ship。

ship 的結論是 GO 或 NO-GO，NO-GO 代表不准上線。這次它判了兩次 NO-GO，第二次抓到的正是上一輪修正帶進的效能問題。但改用白話提需求時，它兩次都沒有叫出任何 skill，所以這套要靠你自己下指令。

> 以 agent-skills [0.6.19](https://github.com/addyosmani/agent-skills/tree/57d90c8b288b6d87787e6451f24af6e095ef4488)（2026-12-03 發布）為準，Claude Code 的 marketplace 安裝的就是這個 commit。我在 2026-12-11 用 Claude Code 2.1.345 搭配 Sonnet 5.5（預設的 medium effort）實測。
{: .prompt-info }

## agent-skills 把開發拆成六個階段，每個階段有對應的 skill

agent-skills 是 Addy Osmani 寫的一套 skill，讓 coding agent（會自己改檔、跑指令的 AI）照資深工程師的流程開發。skill 是寫給 AI 看的操作說明，平時只露出描述，用到時才載入全文。README 說內容取材自 Google 的工程文化。

README 把開發分成 Define、Plan、Build、Verify、Review、Ship 六個階段。26 個 skill 裡有 25 個依階段分組，例如 Define 有 `spec-driven-development`，Review 有 `code-review-and-quality`。第 26 個 `using-agent-skills` 負責指出哪個階段該用哪個 skill。

skill 之外還有兩樣東西：

- **10 個指令**：例如 `spec`、`plan`、`build`、`test`、`review`、`ship`，每個指令會載入對應的 skill。指令都設了 `disable-model-invocation: true`，只有你打了才會跑，AI 不會自己叫。
- **5 個 persona**：子代理（另外開一個 AI 去做子任務）的角色設定，例如 code-reviewer、security-auditor、test-engineer。`ship` 會同時派這三個去審查。

它的 skill 有一個共同寫法：26 個裡有 25 個附了「Common Rationalizations」表，列出 AI 想跳過步驟時常用的藉口，並逐條反駁。例如 [`test-driven-development`](https://github.com/addyosmani/agent-skills/blob/57d90c8b288b6d87787e6451f24af6e095ef4488/skills/test-driven-development/SKILL.md) 的第一條是「等程式能跑再補測試」，旁邊的回答是「你不會補的」。

## 安裝：Claude Code 用 plugin，裝了不會在背景跑任何東西

在 Claude Code 裡輸入這兩行，先登記 marketplace，再安裝 plugin：

```text
/plugin marketplace add addyosmani/agent-skills
/plugin install agent-skills@addy-agent-skills
```

我實測時改在終端機裝，並把範圍限定在測試用的 repo：

```bash
claude plugin marketplace add addyosmani/agent-skills
claude plugin install agent-skills@addy-agent-skills --scope local
```

plugin 只裝在這個 repo，但 marketplace 的登記寫進了使用者層級的 `~/.claude/settings.json`。裝好後打 `/skills`，清單裡就有 26 個 `agent-skills:` 開頭的 skill。

這個 plugin 沒有註冊任何 hook（在固定時機自動執行的 shell 指令）。repo 的 `hooks/` 目錄仍有幾支腳本，要自己寫進設定才會執行。

依 [0.6.10 的 release notes](https://github.com/addyosmani/agent-skills/releases/tag/0.6.10)，它原本會在每次對話開始時塞入 `using-agent-skills`，後來拿掉了。release notes 寫的理由是 Claude Code 已經會依 skill 的描述自己挑 skill。`using-agent-skills` 是一份教 AI 挑 skill 的說明，再塞進來等於有兩套機制在挑，每次對話還多花約 3.5k token。

裝之前要看哪些檔案、三種安裝範圍各寫進哪裡，見〈[Claude Code plugin 安全安裝](/posts/claude-code-plugin-safe-install/)〉。其他工具可以用 README 列的 `npx skills add` 一次裝 26 個 skill，做法見〈[npx skills add 教學](/posts/npx-skills-add-install-review/)〉。Codex、Gemini CLI 等工具，README 另外列了各自的安裝方式。

## 指令一律加上 agent-skills: 前綴

README 只提醒 `/review` 和 Claude Code 內建的指令同名，要改打 `/agent-skills:review`。我實際打了 `/spec`，Claude Code 直接回 `Unknown command`，改打完整名稱才載入 skill：

![終端機實際輸出：打 /spec 時顯示 Unknown command，改打 /agent-skills:spec 後載入 spec-driven-development 這個 skill](term-unknown.webp){: w="1117" h="286" }
_只打 /spec 不會動，要打 /agent-skills:spec（實際輸出）_

打 `/review` 時，自動完成清單的第一項是內建的 `/code-review`，agent-skills 的版本排在後面。另外兩個名稱也被內建功能佔走，直接打會跑到別的地方：

| 直接打 | 對應到 |
| --- | --- |
| `/review` | 內建 `/code-review` |
| `/plan` | 內建 plan mode |
| `/ship` | 內建開 PR 流程 |

所以下面每個指令，我都打完整名稱。

## 一次完整流程：替 readtime 加上中文支援

我準備了一個 Node.js 小工具 readtime，附兩個測試。它讀 Markdown 檔，用空白切出英文詞，再除以每分鐘 200 個詞，印出閱讀時間。問題是中文沒有空白，一整段中文會被算成 1 個詞。

我要它做的事是「中文字要另外算，程式碼區塊不要算進閱讀時間」。我依序用了 spec、build、review、ship 四個指令，流程如下圖，圖中省略了 `/agent-skills:` 前綴：

```mermaid
flowchart TD
  A["spec"] --> B{核准 SPEC？}
  B -->|否| A
  B -->|是| C[自動寫計畫]
  C --> D["build auto"]
  D --> E["review"]
  E --> F["ship"]
  F --> G{有 blocker？}
  G -->|有| N[NO-GO]
  N --> H[修正後再跑 ship]
  H --> F
  G -->|沒有| I[GO]
  class I pass
  class N fail
```

文中的終端機截圖是把錄下的畫面文字排成圖片。除了拿掉 Claude Code 的標頭和輸入框，並用 `⋮` 代表省略的段落，其餘都是原始輸出。執行 shell 指令前 Claude Code 會先問要不要允許，下面的時間都含這段等待。

## spec：先寫出 SPEC.md，再問三個問題

我輸入：

```text
/agent-skills:spec 幫 readtime 加上中文支援：中文字要另外算，程式碼區塊不要算進閱讀時間
```

它先確認專案裡沒有 `SPEC.md`，讀完五個檔案，就寫出 90 行的 `SPEC.md`。內容有目標、7 條假設、要做與不做的邊界、7 條可測試的成功條件，以及這版先不處理的項目。寫完才回頭問我三個問題：

![終端機實際輸出：已將 spec 存成 SPEC.md，摘要寫中文每分鐘 300 字、英文每分鐘 200 詞、程式碼區塊整段排除，再請我確認中文速度、行內 code 是否計入、要不要 --wpm 參數](term-spec.webp){: w="1117" h="430" }
_先寫好 SPEC.md，再請我確認三點（實際輸出）_

指令的說明寫的是先問清楚需求，再產出規格。但它這次是先用預設值寫完，再把不確定的地方列成問題，每個問題後面都附上它的預設答案。

我回覆：

```text
300 字/分可以，行內 code 照算，不用 --wpm。核准這份 spec。
```

它把我的決定寫回 `SPEC.md`，標上 `Status: approved`。接著它自己叫出 `planning-and-task-breakdown`，寫出 `tasks/plan.md` 和 `tasks/todo.md`，我沒有打 `/agent-skills:plan`。它會自己往下接，是因為 `spec-driven-development` 本身就規定了 Specify、Plan、Tasks、Implement 四個步驟，每一步都要你核准才往下走。

計畫分成 3 個 phase、4 個 task，每個 task 都先寫測試，每個 phase 結束時有一個檢查點。

## build auto：把下指令當成核准，4 個 task 各一個 commit

`/agent-skills:build` 一次做一個 task。加上 `auto`，它就把整份計畫做完，中間不停下來：

```text
/agent-skills:build auto
```

依指令說明，`auto` 只有一個關卡：拿出計畫，等你明確回覆 approve、go 或 yes。我還沒核准計畫就直接打了這行，它卻把打指令這個動作當成核准，並在開頭和結尾各說了一次。

接著它先把規格和計畫 commit 起來，再依序做 4 個 task。前 3 個 task 都先寫測試、確認會失敗，才寫程式讓它通過，第 4 個 task 補上 CLI 測試和 README。每個 task 跑完全部測試就 commit：

![終端機實際輸出：build auto 說明把執行指令當作核准、先提交規劃檔，載入 incremental-implementation 與 test-driven-development，最後列出 4 個 task 的 commit、12 個測試全過，並提醒我還沒明確核准 plan](term-build.webp){: w="1117" h="808" }
_4 個 task 各一個 commit，結尾提醒我沒有明確核准（實際輸出）_

這一步約 3 分鐘。12 個測試全過，拿 readtime 附的範例檔 `sample.md` 跑，也印出 `1 min read`。

但它漏了一個 bug。我自己試了 `wordCount('中文，測試。')`，結果是 2 個詞：全形標點被當成英文詞，用每分鐘 200 詞計入。規格的第 5 條成功條件寫著中文標點不增加字數，它卻只替漢字計數寫了測試，沒測英文詞那一邊。

## review：抓到違反規格的 bug，還用變異測試找出測試漏洞

```text
/agent-skills:review
```

它載入 `code-review-and-quality`，先確認工作目錄乾淨，再拿可疑的輸入實際跑一次。結論是 Request changes，第一項就是標點的 bug，附上實際和預期的數字：

![終端機實際輸出：審查結論為 Request changes，Required 第 1 項是中文標點被當成英文詞計算、違反 spec 成功條件 5，表格列出實際與預期的字數和分鐘數，並建議英文詞只計含字母或數字的 token](term-review.webp){: w="1117" h="736" }
_審查抓到違反 spec 第 5 條成功條件的 bug（實際輸出）_

它還在暫存副本上做了變異測試，也就是故意把程式改壞，看測試會不會失敗。它試了三種改法，測試全都沒擋下，於是把這三處列成要補的測試。整個審查約 1 分鐘。

我回「第 1、2、3 點都修，照 TDD」。第 2 點是判斷程式碼區塊結尾的條件太寬鬆，第 3 點就是這三處缺測。它先補上會失敗的測試再改程式，測試增加到 19 個，重跑變異測試時試了五種改法（含上次那三種），每一種都會讓測試失敗。

## ship：平行派三個 persona，第一輪判 NO-GO

```text
/agent-skills:ship
```

依指令說明，改動在 2 個檔案、50 行以內，而且沒碰到身分驗證、金流、資料存取或設定時，可以不派 persona。這次改了 6 個檔案、約 300 行，所以它在背景同時派出 code-reviewer、security-auditor 和 test-engineer：

![終端機實際輸出：ship 說明 diff 涵蓋 6 個檔案約 300 行，平行派出三個 persona，三個分別在 41 秒、56 秒、1 分 51 秒完成，結論是 NO-GO，blocker 是透過 symlink 執行 CLI 時沒有輸出](term-ship.webp){: w="1117" h="772" }
_三個 persona 平行審查，結論是 NO-GO（實際輸出）_

報告列出一個 blocker（ship 前必須修的問題）和三項建議修正：

- **blocker**：用 `npm link` 安裝後，CLI 透過 symlink 執行，什麼都不印，exit code 卻是 0。這個 bug 是我寫 readtime 時就有的，這次的改動沒有碰到。
- **假的程式碼區塊**：像 <code>&#96;&#96;&#96;x&#96;&#96;&#96; ok</code> 這種行會被當成區塊開頭，後面整份文件都不算。code-reviewer 和 test-engineer 都各自找到。
- **英文詞數變了**：review 後為了排除標點，`a - b --- c` 從 5 個詞變成 3 個，和規格「純英文行為不變」不符。它建議保留新算法，改寫規格。
- **錯誤訊息**：沒給檔名、檔案不存在或路徑是目錄時，會印出一大串堆疊。

security-auditor 有一項誤報：它說 `.claude/settings.local.json` 被 commit 了。主對話（派出三個 persona 的那個對話）沒有照單全收，先用 `git ls-files`、`git log` 和 `git check-ignore` 查證。這個檔案從沒進過版控，還被我的全域 gitignore 排除，所以主對話把這項剔掉。

NO-GO 的報告裡也附了 rollback 計畫：出問題時要 `git revert` 哪幾個 commit、多久能恢復。依指令規則，沒有 rollback 計畫就不能給 GO。

我請它照建議全修，測試增加到 26 個。為了擋下假的程式碼區塊，它在判斷區塊開頭的 regex 多加了一段檢查。它接著自己把結論改成 GO，但沒有重派三個 persona，只重跑了之前的檢查，這點它自己有說明。

## 沒下指令時，兩次白話請求都沒有觸發 skill

README 說 skill 也會依你在做的事自動啟用，前面提到 0.6.10 拿掉開場注入的理由也是這一點。修到這裡，我先清掉對話，用白話提了一個新功能：

```text
幫 readtime 加一個 --json 參數，輸出分鐘數、漢字數和英文詞數
```

這次沒有出現任何 `Skill(agent-skills:…)`。它讀完檔案就直接改程式，改完才更新測試，也沒有 commit：

![終端機實際輸出：用白話請它加上 --json 參數後，它直接讀檔並用 Bash 改程式，沒有載入任何 agent-skills 的 skill](term-plain.webp){: w="1117" h="340" }
_白話提需求時，它沒有載入任何 skill（實際輸出）_

`test-driven-development` 的描述明明寫著「實作任何邏輯時使用，就算請求沒提到測試」。接著我說：

```text
merge 前幫我 review 這次 --json 的改動
```

`code-review-and-quality` 的描述也寫著「merge 之前使用」，結果同樣沒觸發。這次的審查說可以 merge，附了五點建議，但沒有照這個 skill 規定的五個面向分類，也沒有拿輸入實際跑。

## 修完後再跑一次 ship，才抓到修正帶進的新問題

試完之後，我把 --json 的改動還原，用 `claude --resume` 回到原本的對話，再打一次 `/agent-skills:ship`。主對話這次派 persona 時特別交代，要查上一輪的修正有沒有帶進新問題，例如前面改過的那個 regex 的效能。結果又是 NO-GO：

![終端機實際輸出：第二次 ship 判 NO-GO，blocker 是 fence 開頭的 regex 有二次方時間複雜度，表格列出 2.5 萬、5 萬、10 萬個反引號分別耗時 183、731、2,944 毫秒，修正前同樣的輸入是 0 毫秒](term-ship2.webp){: w="1117" h="592" }
_第二次 ship：上一輪的修正讓 regex 變慢（實際輸出）_

security-auditor 發現，一行裡的反引號一多，處理時間會隨反引號數量的平方增加，10 萬個反引號就要 2.9 秒。主對話也承認，上一輪的檢查只驗證行為對不對，沒有量時間。

我再請它照建議全修。它改成線性的寫法並補上效能測試，又一次自己改判 GO，同樣沒有重派 persona。第三次打 `/agent-skills:ship`，三個 persona 都沒找到 Medium 以上或 Required 的問題，這次才是 GO：

![終端機實際輸出：第三次 ship 的三個 persona 分別在 32 秒、1 分 29 秒、3 分 10 秒完成，結論是 GO，三份報告都沒有 Critical、High、Medium 或 Required，blocker 為無](term-ship3.webp){: w="1117" h="502" }
_第三次 ship，三個 persona 都看過才給 GO（實際輸出）_

這次 GO 仍附了四項建議修正：一項是檔名裡少數控制字元沒有跳脫，屬於 Low，其餘三項都是測試要補強的地方。重跑的兩次 ship 各花約 4 分鐘。

裝好之後，照 spec、build、review、ship 的順序自己打指令，plan 不用打，spec 核准後會自己接上。NO-GO 修完後它會自己改判 GO，這時要再打一次 `/agent-skills:ship`，讓三個 persona 重看一次。

## 延伸閱讀

- [Superpowers 教學：v7 的安裝與完整流程，對照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)：另一套開發流程 skill 的安裝與實測。
- [OpenSpec 2.0 教學：從 propose 跑到 archive，看規格怎麼累積](/posts/openspec-claude-code-tutorial/)：同樣從規格開始，封存時合進主規格。
- [Compound Engineering 教學：plugin 安裝與「把學到的寫回去」那一步](/posts/compound-engineering-claude-code-tutorial/)：把修 bug 學到的事寫成筆記，下次規劃先讀。
- [mattpocock/skills 與 pstack 比較：兩套 skill 該裝哪一套](/posts/mattpocock-skills-vs-pstack/)：另外兩套 skill 怎麼選。
- [npx skills add 教學：裝進 Claude Code、Codex 前先審查](/posts/npx-skills-add-install-review/)：在其他 agent 安裝的方式。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：安裝範圍與要先讀的檔案。
- [agent-skills 的 release notes](https://github.com/addyosmani/agent-skills/releases)：每一版改了什麼。
