---
title: "Claude Code effort 實測：medium 修好 bug，high 多找到一個"
description: "Claude Code 的 /effort 該調多高？我拿 hono 的真實 bug，讓 Opus 5.6 用 low、medium、high、xhigh 各修三次。12 份修法全部通過驗收，high 以上的費用是 medium 的 1.9 到 3.4 倍，但每次都多找到一個既有的 bug。附對照表與選法。"
date: 2026-12-22 14:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-code, coding-agent, effort]
media_subpath: /assets/img/posts/claude-code-effort-levels/
image:
  path: cover.webp
  alt: "同一個 bug，四個 effort 等級都修得好；調高之後多花的錢，換來的是多查出一個既有問題。"
mermaid: true
faq:
  - question: "Claude Code 的 effort 預設是哪一級？"
    answer: "看模型。依官方文件，Opus 5.5 以後、Sonnet 5.5 以後、Haiku 5.5 和 Fable 5.2 預設是 medium，Opus 4.7 是 xhigh，其他支援 effort 的模型是 high。"
  - question: "用 /effort 改了等級，下次開啟還會在嗎？"
    answer: "在滑桿上按 Enter，或直接輸入 /effort high，會存成這個模型的預設值。只想用在這次對話，就在滑桿上按 s。max 只對目前的對話有效，除非用環境變數 CLAUDE_CODE_EFFORT_LEVEL 設定。"
  - question: "effort 調低會比較省錢嗎？"
    answer: "不一定。我這個任務裡，low 平均 0.48 美元，medium 平均 0.45 美元，幾乎沒有差別。調高才明顯變貴，high 是 0.86 美元，xhigh 是 1.54 美元。"
  - question: "ultracode 是比 max 更高的 effort 嗎？"
    answer: "不是。依官方文件，ultracode 是 Claude Code 的另一個開關，打開後 Claude 會替較大的任務安排動態工作流，effort 等級維持原本的設定。"
---

Claude Code 的 effort 該調多高？我拿網頁框架 hono 的一個真實 bug，讓 Claude 用 low、medium、high、xhigh 各修三次。12 次全都修好了，也都通過同一套測試。

差別在修好之後。high 和 xhigh 會繼續檢查，6 次都多找到一個原本就有的排序 bug，low 和 medium 的 6 次都沒提到。所以小修改我會留在 medium，改壞了很麻煩的地方才調到 high。

> 2026-12-22（台北時間）在 macOS 上測試，用的是 Claude Code 2.1.354 和 Opus 5.6，程式碼是 [honojs/hono](https://github.com/honojs/hono) 的 `aa9467b`。費用是 Claude Code 依 API 定價換算的數字，截圖依終端機的原始輸出重繪。
{: .prompt-info }

## Opus 5.6 預設 medium，官方卻建議修 bug 用 high

effort 決定模型每一步要花多少力氣思考。依[官方文件](https://code.claude.com/docs/en/model-config#adjust-effort-level)，Opus 5.6 有 `low`、`medium`、`high`、`xhigh`、`max` 五級，預設是 `medium`。

在 Claude Code 裡輸入下面的指令，畫面上會出現一條滑桿。

```text
/effort
```

![/effort 的滑桿，由左到右是 low、medium、high、xhigh、max，箭頭停在 medium](effort-slider.webp){: w="877" h="308" }
_左右鍵調整等級，右側的 Ultracode 是另一個開關_

選好等級後，按 `Enter` 會存成這個模型的預設值，按 `s` 只用在這次對話。也可以在啟動時就指定等級。

```bash
claude --effort high
```

同一份文件也寫了每一級適合做什麼。範圍明確的日常開發用 `medium`。需要仔細驗證，或容易漏掉少見情況的工作用 `high`，文件舉的例子就是「在既有程式碼裡修 bug」。

照這個說法，用預設的 `medium` 修 bug 就低了一級。差這一級，bug 會修得比較差嗎？

## 我挑了一個很容易只修好一半的 bug

這個 bug 是 hono 的 [#5778](https://github.com/honojs/hono/issues/5778)，12 月 19 日才有人回報。頁面上有一排按鈕，後面接著一個 `<span>`。用 Tab 選到第一個按鈕，再按 Enter 新增一個，原本的按鈕就會失去焦點，得從頭按 Tab 才能選回來。

問題出在 hono 從哪裡開始比對。更新這排按鈕時，應該從第一個按鈕比起，它卻從後面的 `<span>` 比起。結果每個按鈕的位置都對不上，全部被重新插入一次，瀏覽器就讓它們失去焦點。

換一個起點，焦點就能留住，但是起點換得不對，之後更新時，按鈕就可能跑到 `<span>` 後面。我先故意寫了兩種這樣的錯誤修法，其中一種連 hono 官方附的 2 個測試都能通過。

所以只跑這 2 個測試不夠。我另外準備了一套 Claude 看不到的測試，共 39 個，在三種 JSX 設定下各跑一次，合計 117 項。

- hono 官方修正時附的 2 個測試。
- 36 個新增、刪除、插入的測試，原本的按鈕都不能被搬動。
- 1 個隨機測試，拿 1,500 組清單隨機更新，順序都要正確。

還沒修的版本有 111 項沒過，官方修好的版本全部通過。

```mermaid
flowchart LR
  A[刪掉線索的 issue] --> B[四個等級各修三次]
  B --> C[跑 117 項測試]
  C --> D[壓力測試]
  D --> E[比對 Claude 的回報]
```

為了不讓 Claude 查到答案，我刪掉 issue 裡的原因分析和修法連結。它拿到的 repo 只有一個 commit，也沒有連到遠端，網頁工具則全部關掉。測試分三批，每批同時跑四個等級，讓它們遇到的條件一樣。

## 12 次都修好了，xhigh 的費用是 medium 的 3.4 倍

表中的耗時是三次的中位數，費用和輸出 token 是平均值。

| 等級 | 耗時 | 費用 | 輸出 token |
| :- | -: | -: | -: |
| low | 91 秒 | $0.48 | 7,788 |
| medium | 89 秒 | $0.45 | 7,488 |
| high | 228 秒 | $0.86 | 15,979 |
| xhigh | 366 秒 | $1.54 | 32,794 |

12 次的修正都通過 117 項測試，hono 在 `src/jsx/dom` 的原有測試、型別檢查和 lint 也都沒問題。我又加了一輪壓力測試，把 portal（把內容畫到頁面的其他位置）、多層元件和同時更新混在一起。每一份修正各跑 2,000 次更新，還是沒有出錯。

low 沒有比 medium 省錢。兩者只差 0.03 美元和 2 秒，光是 medium 自己的三次就差了 0.07 美元。我推測是因為這題要讀的程式碼就那些，等級調得再低，該讀的還是要讀。

耗時用中位數，是因為有一次 xhigh 跑了 786 秒。其中 400 秒卡在它自己寫的測試，一直等到指令逾時。它為什麼要寫這麼複雜的測試？

## high 多花的時間，拿去比對修改前後的版本

我讀完 12 次的操作紀錄，發現差別出現在修好 bug 之後。

low 和 medium 會寫回歸測試（防止同一個 bug 再出現的測試），再把修正還原，確認測試真的會失敗。做到這裡大多就收工，整個過程只用了 5 到 9 個指令。

high 和 xhigh 的 6 次都會再寫一份隨機測試，用完就刪。測試會不斷隨機更新畫面，檢查順序有沒有亂掉。大多數還會讓修改前後的版本跑同一串更新，看有沒有原本正確、改完反而出錯的情況。

不過，隨機測試跑得多不一定找得到問題，還要看裡面放了什麼。low 有一次也跑了 3,000 次隨機更新，但是沒有放 `memo`，所以什麼也沒發現。

`memo` 是省效能的常見做法，props 沒變的元件會跳過重新渲染。high 和 xhigh 的 6 次都測了它，其中 5 次混進隨機測試，另一次替它單獨寫了一個測試。

一加進 `memo`，修改前後的版本都會出錯。先把用 `memo` 包住的項目重新排序，再讓其中一個自己更新，它就會跑到錯的位置。

我把它縮成下面這個例子，三個項目就能重現。

```tsx
import { useState } from 'hono/jsx'
import { flushSync, memo, render } from 'hono/jsx/dom'

const update: Record<string, (n: number) => void> = {}
let setItems: (items: string[]) => void

const Row = memo(({ id }: { id: string }) => {
  const [n, setN] = useState(0)
  update[id] = setN
  return <li>{id}{n}</li>
})

const List = () => {
  const [items, set] = useState(['a', 'b', 'c'])
  setItems = set
  return <ul>{items.map((id) => <Row key={id} id={id} />)}</ul>
}

render(<List />, document.getElementById('root')!)
flushSync(() => setItems(['c', 'b', 'a'])) // 顯示 c0 b0 a0，正確
flushSync(() => update.b(1)) // 應該是 c0 b1 a0，實際是 b1 a0 c0
```

最後一行只更新了 `b`，它卻從中間跑到最前面。拿掉 `memo`，同樣的步驟就完全正常。這個 bug 在修正 #5778 之前就有，到 12 月 21 日發布的 5.0.4 也還在。我已經回報給 hono，後續可以看 [#5800](https://github.com/honojs/hono/issues/5800)。

6 次回報都寫明這個問題原本就有，這次沒有處理。這正是我想要的做法，因為順手多修一個 bug，反而會讓這次的修改更難審查。

所以在這個任務裡，調高 effort 沒有讓 bug 修得更正確，多花的錢都用在檢查上。官方部落格[比較各等級的文章](https://claude.dev/blog/spending-your-effort/)也有類似的觀察：調整 effort，就是在調整 Claude 做多少驗證、測多少少見的情況，以及自己做多少判斷。

## medium 加一句話，找到的 bug 比 xhigh 還多

既然多花的錢都用在檢查上，那直接叫它檢查，不調 effort 行不行？我回到 `medium`，在同一份提示詞裡加上這句話，又跑了三次。

```text
Before you finish, compare the old and the new code with randomized updates
that mix the features this renderer supports, and report any other bug you
find without fixing it.
```

這句話要 Claude 在收工前，用隨機更新比對修改前後的程式，並把 hono 支援的各種畫面功能混在一起測。找到別的 bug 只要回報，不要修。

三次一樣通過全部 117 項測試，每次多找到的 bug 則增加到 4 到 7 個。

| 設定 | 平均費用 | 多找到 |
| :- | -: | -: |
| medium | $0.45 | 0 個 |
| high | $0.86 | 1 個 |
| xhigh | $1.54 | 1 個 |
| medium＋這句話 | $1.94 | 4～7 個 |

我替每一個 bug 另外寫了測試，在修正前的程式碼和 5.0.4 上都能重現。三次都找到前面那個 `memo` bug，其他的每次不太一樣，例如 `flushSync` 裡的程式出錯之後，畫面就不再更新。

三次也都找到 context 的 bug。context 讓上層元件把值分享給它底下的元件，可是底下的元件更新時一出錯，外面的元件也會讀到這個值。

但這樣並不省錢，平均 1.94 美元，比 xhigh 還貴約四分之一。effort 沒有改，是這句話讓 Claude 多做了很多事。而且我是先看過 high 怎麼測，才寫得出這句話。

所以我現在這樣看 effort：你沒有特別交代時，它決定 Claude 會主動檢查到什麼程度。至少在這題，說得出要檢查什麼，寫進提示詞就比調高一級有效。

## 我會把 high 留給改壞了很麻煩的地方

平常的小修改，我會留在 `medium`。low 在這題沒有省到錢，我找不到理由往下調。

很多地方共用的程式碼，例如渲染、權限或付款，我會調到 `high`。這次 high 平均多花 0.41 美元，三次都多找到一個原本就有的 bug。

想檢查得更徹底，我會先在提示詞寫清楚要檢查什麼，再考慮 `xhigh`。這次 xhigh 的費用是 high 的 1.8 倍，找到的還是同一類問題。

有一個例子跟我的結果相反。前面那篇官方文章也測了 `html-js-filter`，這題出自 Terminal-Bench（讓 AI 在終端機裡解題的評測）。題目要寫程式擋掉所有把 JavaScript 藏進網頁的手法，Fable 5.1 用 low 跑五次只過一次，用 xhigh 五次全過。

也就是說，如果任務本身就要求顧到每一種情況，effort 會直接影響做不做得出來。

我也只測了一個 bug、一個模型，每級三次。官方文件還提醒，每個模型的等級標準不同，所以換了模型，同樣是 `medium`，花的力氣也不一樣。

## 拿一個修過的舊 bug，在自己的專案比一次

想知道自己的專案適合哪一級，可以挑一個已經修好的 bug，讓 Claude 重修一次。正確答案就在你手上，修得對不對，一比就知道。

先在專案根目錄執行下面的指令，把修正前的程式碼匯出到新資料夾。`git archive` 不會帶出 commit 歷史，Claude 就翻不到當初的修法。

```bash
mkdir ../effort-medium
git archive <修正的 commit>~1 | tar -x -C ../effort-medium
cd ../effort-medium
```

`<修正的 commit>` 連同尖括號換成當初修正的 SHA，後面的 `~1` 代表它的前一個 commit。以這次的 hono 為例，第二行會是這樣。

```bash
git archive 2b07503c~1 | tar -x -C ../effort-medium
```

在新資料夾裝好依賴，再把當初的 issue 內容存成 `prompt.md`，刪掉提到原因和修法的段落。

接著執行下面的指令。它會照你的方案或 API 計費，也會讓 Claude 直接改檔案、跑指令，所以只在這個複製出來的資料夾裡執行。

```bash
claude -p "$(cat prompt.md)" --effort medium --safe-mode --permission-mode auto --output-format json > result.json
```

`--safe-mode` 會關掉 `CLAUDE.md`、skill、hook 和 MCP，避免你的設定影響比較。跑完用 `jq` 看費用、耗時和 Claude 最後的回報。

```bash
jq '{total_cost_usd, duration_ms, result}' result.json
```

再建一個 `effort-high` 資料夾，照同樣的步驟跑一次，把 `--effort` 改成 `high`。兩邊都先跑當初修正時加的測試，確認 bug 真的修好，再對照兩份 `result`。我這 12 次都通過同一套測試，差別全寫在回報的最後一段。

## 常見問題

**Claude Code 的 effort 預設是哪一級？**

看模型。依官方文件，Opus 5.5 以後、Sonnet 5.5 以後、Haiku 5.5 和 Fable 5.2 預設是 medium，Opus 4.7 是 xhigh，其他支援 effort 的模型是 high。

**用 /effort 改了等級，下次開啟還會在嗎？**

在滑桿上按 Enter，或直接輸入 /effort high，會存成這個模型的預設值。只想用在這次對話，就在滑桿上按 s。max 只對目前的對話有效，除非用環境變數 CLAUDE_CODE_EFFORT_LEVEL 設定。

**effort 調低會比較省錢嗎？**

不一定。我這個任務裡，low 平均 0.48 美元，medium 平均 0.45 美元，幾乎沒有差別。調高才明顯變貴，high 是 0.86 美元，xhigh 是 1.54 美元。

**ultracode 是比 max 更高的 effort 嗎？**

不是。依官方文件，ultracode 是 Claude Code 的另一個開關，打開後 Claude 會替較大的任務安排動態工作流，effort 等級維持原本的設定。

## 延伸閱讀

- [Claude Code /eval-builder 實測：11 個舊 bug 抓到 10 個](/posts/claude-code-eval-builder/)：用專案的舊 bug 評測程式碼審查。
- [Claude Code Code Mode 實測：沒有變快，輸入 token 少了 40% 到 59%](/posts/claude-code-code-mode/)：另一個會影響 token 用量的設定。
- [Claude Code 子代理、Agent Teams、動態工作流怎麼選](/posts/claude-code-subagents-agent-teams-workflows/)：ultracode 會用到的動態工作流。
- [Codex 與 Claude Code 比較：同一個 bug 各修三次，差在哪](/posts/claude-code-vs-codex-hands-on-comparison/)：同一個 bug 也交給 Codex 修，比時間、費用和寫出來的測試。
- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：其他功能的分篇導覽。
- [Claude Code 官方文件：Adjust effort level](https://code.claude.com/docs/en/model-config#adjust-effort-level)：各模型支援的等級與預設值。
- [Using Claude Code: Spending your effort](https://claude.dev/blog/spending-your-effort/)：官方部落格比較各等級的成績與費用。
