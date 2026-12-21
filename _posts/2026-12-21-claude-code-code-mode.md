---
title: "Claude Code Code Mode 實測：沒有變快，輸入 token 少了 40% 到 59%"
description: "Code Mode 讓 Claude 寫一段 JavaScript 一次呼叫多個工具。我在 hono repo 用兩個任務，開與不開各跑三次：答案相同、沒有變快，累計輸入 token 少了 40% 到 59%，照 API 計價換算只省 6% 到 42%。也實測 deny 規則擋不擋得下程式裡的 npx。"
date: 2026-12-21 09:00:00 +0800
categories: [AI, 軟體開發]
tags: [claude-code, coding-agent, code-mode]
media_subpath: /assets/img/posts/claude-code-code-mode/
image:
  path: cover.webp
  alt: "Code Mode 把多次工具呼叫收進一段程式，Claude 回頭重讀對話的次數變少，速度則沒有變快。"
mermaid: true
faq:
  - question: "開了 Code Mode 會比較快嗎？"
    answer: "在我的兩個任務裡沒有。唯讀統計平均 33.1 秒對 27.9 秒，跨檔編輯 62.6 秒對 61.5 秒。變少的是主對話的請求次數和累計輸入 token。"
  - question: "Code Mode 能省多少費用？"
    answer: "看任務。照 API 計價換算輸入 token，唯讀統計少了 28% 到 42%，跨檔改註解只少 6%。省下的多半是本來就便宜的快取讀取。"
  - question: "Code Mode 要另外付費或申請嗎？"
    answer: "不用申請。依官方文件，有 Claude 訂閱、Console 帳號，或 Bedrock 這類雲端供應商就能用。透過 gateway 連線、設了 apiKeyHelper，或組織採用 HIPAA 設定時不能用。"
  - question: "可以在 VS Code 或 Desktop app 裡用 Code Mode 嗎？"
    answer: "不行。官方文件寫明只支援終端機裡的互動式 claude，VS Code 面板、Desktop app 和雲端工作階段都不支援。"
  - question: "可以只替某個專案打開 Code Mode 嗎？"
    answer: "不能寫在專案的設定檔裡。Claude Code 會忽略專案設定中的這個變數，避免 clone 下來的 repo 自己打開它。想只開一次，就在啟動指令前加上 CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1。"
  - question: "怎麼確認目前的工作階段有沒有開 Code Mode？"
    answer: "啟動畫面會出現 Code Mode (experimental) is on。沒有啟動時會寫出原因，執行 /status 也看得到同一個原因。"
---

統計 hono 裡 27 個資料夾的測試數，開了 Code Mode，模型請求從 5 次降到 3 次，平均卻多花了 5 秒。我另外試了跨檔改註解，兩個任務開、關各跑三次，答案和改動都一樣，也都沒變快。累計輸入 token 分別少了 59% 和 40%，但照 API 計價換算，改註解只省 6%。

> 2026-12-21（台北時間），我在 macOS 用 Claude Code 2.1.353 測試 [honojs/hono](https://github.com/honojs/hono) 的 `d21b2d8`（版本號 5.0.3）。模型是 Opus 5.5（xhigh effort），權限用我預設的 auto mode，終端機畫面依原始輸出重繪。
{: .prompt-info }

## 一段 JavaScript 可以呼叫很多次工具，最後才把結果交給 Claude

假設你要找出每 100 行原始碼裡，哪幾個資料夾的測試最少。Claude 可以先用 `Bash` 列出資料夾，讀完清單，再決定下一個指令。每次要 Claude 做決定，Claude Code 就得把對話送給模型一次。

依[官方文件](https://code.claude.com/docs/en/code-mode)，開了 Code Mode，Claude 可以把這幾步寫成一段 JavaScript。Claude Code 用 `REPL` 這個工具在工作階段裡執行它。

程式裡用的還是 `Bash`、`Read`、`Edit` 這些工具。它可以同時跑幾個指令，也可以拿剛才的清單逐一統計，最後只把排名交給 Claude。

```mermaid
sequenceDiagram
    participant M as Claude
    participant R as Claude Code
    participant T as 工具
    participant H as 對話紀錄
    Note over M,H: 一般模式
    M->>R: 呼叫 Bash
    R->>T: 執行
    T-->>H: 完整輸出寫入
    H-->>M: 下次請求整段重讀
    Note over M,H: Code Mode
    M->>R: 送出 JavaScript
    R->>T: 幾十次呼叫
    T-->>R: 結果交給程式
    R-->>H: 只寫入回傳值
    H-->>M: 下次請求重讀
```

讀下面的表格時，要分清楚兩種次數。**工具呼叫**算的是執行了幾次讀檔、跑指令之類的操作。**主對話請求**算的是 Claude Code 把對話送給模型幾次，一次請求產生的程式就能呼叫上百次工具。

## 先在終端機開一次 Code Mode

Code Mode 是預設關閉的實驗功能，需要 Claude Code 2.1.323 以上。依官方文件，唯一的開法是把環境變數 `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE` 設成 `1`。命令列沒有專用參數，`/config` 裡也沒有開關。

要跟著做，先取得我測的那一版 hono。v5.0.3 之後，`src/middleware` 又改了 6 個檔案，切到 `d21b2d8`，統計結果才會和下面一樣。

```bash
git clone https://github.com/honojs/hono.git
cd hono
git checkout d21b2d8
```

在 hono 的根目錄用下面這行啟動，變數只對這次啟動生效。

```bash
CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude
```

想每次都開，再把這個變數加到 `~/.claude/settings.json` 的 `env` 裡。已有 `env` 的話，只加裡面那一行，保留其他設定。

```json
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_CODE_MODE": "1"
  }
}
```
{: file="~/.claude/settings.json" }

寫在專案的 `.claude/settings.json` 沒有用。Claude Code 會忽略專案設定裡的這個變數，所以 clone 下來的 repo 沒辦法自己打開它。

第一次啟動先讀確認畫面的最後一段。用 auto mode 時，負責判斷風險的分類器只在執行前審一次整段程式，之後不會逐一審核裡面的工具呼叫。接受這個做法再選 **Yes, turn on Code Mode**。

![Code Mode 第一次啟動時的確認畫面，選項停在 Yes, turn on Code Mode](confirm.webp){: w="1107" h="567" }
_第一次啟動時的確認畫面_

看到 `Code Mode (experimental) is on` 就成功了。若啟動畫面顯示無法啟用，同一行和 `/status` 都會列出原因。可以先對照官方文件列的幾項限制。

- 只能在終端機互動執行 `claude`。VS Code 面板、Desktop app 和雲端工作階段都不支援。
- 支援的模型是 Opus 5.5、Sonnet 5.5、Haiku 5.5 和 Fable 5.2。用 `--model` 指定時要寫全名，例如 `claude-opus-5-5`。
- 透過 gateway 連線、設了 `apiKeyHelper`，或組織採用 HIPAA 設定時都不能用。
- 開啟後會停用 computer use。

要關掉，就移除這個變數，或設成 `0` 再開新的工作階段。只要有一處設成 `0`，其他地方的 `1` 就不生效。組織要統一停用，可在 managed settings 的 `env` 裡設成 `0`。

## 實測一：統計 27 個資料夾，模型請求從 5 次降到 3 次

hono 的 `src/middleware` 底下有 27 個資料夾，各放一個 middleware（中介軟體）。我想知道哪 5 個的測試密度最低，也就是每 100 行原始碼有幾個測試。我在根目錄開新工作階段，貼上這段要求。

```text
不要修改任何檔案。src/middleware 底下每個資料夾是一個 middleware。請算出每個 middleware 的：測試數（*.test.ts 與 *.test.tsx 裡符合正規表示式 ^\s*(it|test)(\.\w+)*\( 的行數）、原始碼行數（其他 .ts 與 .tsx 檔的總行數，以 wc -l 為準），以及每 100 行原始碼的測試數。用表格列出測試密度最低的 5 個 middleware，數字取到小數點後兩位。
```

我另外寫了腳本核對，六次的表格都算對了。最低的是 `ip-restriction`，279 行原始碼有 9 個測試，換算成每 100 行就是 9 ÷ 279 × 100 ≈ 3.23 個。

每次測試都從新的工作階段開始。表格的數字都取自 `~/.claude/projects/` 的對話紀錄，開、關兩欄各是三次的平均。

| 項目 | 開 | 不開 |
| :- | -: | -: |
| 耗時（秒） | 33.1 | 27.9 |
| 主對話請求 | 3 | 5 |
| 累計輸入 token | 10.9 萬 | 26.9 萬 |
| 輸出 token | 2,926 | 2,441 |
| 結束時的 context | 3.9 萬 | 5.6 萬 |

先看「累計輸入 token」。每次請求送給模型的內容都要算，包含從快取讀取和寫入快取的部分。同一段對話送了三次就算三次，所以這裡的 59% 不能直接當成費用降幅。

「結束時的 context」只看最後一次請求的輸入加上模型的回覆。開啟時，最後一輪約 3.9 萬 token，三輪的輸入加起來則是 10.9 萬。

兩邊的累計輸入差這麼多，有兩個原因：

- **來回次數少了。** 沒開時，Claude 叫了 4 次 `Bash`，連同最後回答，共發了 5 次模型請求。開了之後，前兩次請求各寫一段程式，第三次就能回答。
- **第一輪就少了 17,262 個 token。** 這個任務開啟時的第一筆輸入是 34,068，關閉時是 51,330。第二個任務分別是 34,027 和 51,289。12 次實測裡，兩個任務的起點不同，差額相同。

我推測差在工具說明。一般模式要帶上各個內建工具的說明，Code Mode 主要帶 `REPL` 的說明。這些數字也包含我的全域規則和外掛，換個環境，差額未必一樣。

請求少了兩次，怎麼還從 27.9 秒變成 33.1 秒？因為時間大多不是花在工具上。不開時，4 次 `Bash` 實際執行合計只有 2.4 到 3.0 秒，其餘二十幾秒都在等模型回覆。

開了 Code Mode，模型要寫的反而更多。JavaScript 比一行 shell 指令長，輸出 token 平均多了近 500 個。程式用 `for` 迴圈逐一讀資料夾，每次測試呼叫 89 到 220 次工具，但這些呼叫本身都很快。

那為什麼光是統計測試數，Claude 就得寫兩段程式？

## 按 Ctrl+O 展開 Code，才看到第一段程式跑失敗了

一般畫面只顯示一行摘要，例如 `Searched for 57 patterns, read 29 files`。光看這一行，還看不出 Claude 怎麼算。

按 `Ctrl+O` 打開完整對話紀錄，找到行數旁標著 `click to show` 的 `Code(...)`。用滑鼠點開那一列，就能讀到程式，下方還有每次工具呼叫和結果。

![Ctrl+O 對話紀錄裡展開的 Code 列，顯示用 find、rg、wc 計算測試密度的 JavaScript](code-expanded.webp){: w="1352" h="802" }
_實測一的第一段程式，取自另外重跑的一次_

程式裡用 `` $`...` `` 跑 shell 指令，用 `file()` 讀檔，用 `edit()` 改檔。同一個工作階段裡，前一段程式的變數下一段還能用。

看截圖裡的 `find` 那一行。`*.ts` 沒加引號，我的 zsh 先把它當成檔名萬用字元處理，找不到符合的檔案就回了 `no matches found`。

出錯之後，程式沒有停下來，還把這行錯誤訊息當成檔名，交給 `cat` 和 `wc` 計算行數。其中一次，27 個資料夾都這樣跑了一遍。Claude 要等整段程式結束才讀到錯誤，第二段程式改用陣列傳參數，才算出結果。

不開 Code Mode 時，Claude 每跑完一個指令都會先看結果。程式裡的呼叫之間少了這一步，前面錯了，後面照樣執行。統計錯了頂多重跑，換成改檔，同一個錯誤可能套用到每個檔案。

三次開 Code Mode 都遇到同一個錯誤，表格裡的耗時和 token 都算進了這次重試。

## 實測二：替 5 個檔案補上 7 個 `@see`，六次修改完全相同

這次要改檔案。hono 多數 middleware 的主函式都有 JSDoc 註解，裡面用 `@see` 連到官方文件。我請 Claude 比照 `cors/index.ts` 的格式，補上缺的連結。

```text
src/middleware 底下有些 middleware 的主函式，JSDoc 沒有連到官方文件的 @see。請找出這些函式，比照 cors/index.ts 的格式，在 JSDoc 加上 @see {@link https://hono.dev/docs/middleware/builtin/<資料夾名稱>}。只改 JSDoc，不要動其他程式碼。做完列出改了哪些檔案、哪些函式。
```

兩種模式都先查了連結能不能開。用 `curl` 檢查時，`powered-by` 和 `serve-static` 的網址都回 404，所以 Claude 跳過這兩個。

六次的 `git diff` 逐位元組相同，都改了 5 個檔案裡的 7 個函式，其中 3 個在 `combine`。

| 項目 | 開 | 不開 |
| :- | -: | -: |
| 耗時（秒） | 62.6 | 61.5 |
| 主對話請求 | 7.0 | 9.7 |
| 累計輸入 token | 35.2 萬 | 58.6 萬 |
| 輸出 token | 5,745 | 6,344 |
| 結束時的 context | 6.3 萬 | 7.0 萬 |

這次累計輸入少了 40%，降幅比唯讀統計的 59% 小。要改註解，Claude 得先看到原文。第一次開 Code Mode 測試時，第三段程式就把 9 個檔案的全文或片段傳回對話，後續請求也得帶上這些內容。

只跑一次，還可能看錯哪邊的請求比較少。開啟時三次各發了 6、6、9 次請求，關閉時是 10、8、11 次。單挑開啟的 9 次和關閉的 8 次來比，結果就跟平均值反過來。

沒開 Code Mode，Claude 也能批次改檔。第一次它逐檔呼叫 `Edit`，後兩次則在 `Bash` 裡用一段 Python 改完 5 個檔案。

開啟後，三次都是由一段 JavaScript 呼叫 5 次 `edit()` 完成修改。其中兩次還用 `Promise.all` 同時檢查 9 個網址。

## 照 API 計價換算，改註解只省 6%

累計輸入 token 大部分是從快取讀出來的。不開 Code Mode 時，唯讀統計有 86%、改註解有 93% 是快取讀取。依[官方的快取計價](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)，Opus 5.5 讀快取只算一般輸入的 0.05 倍，寫入 1 小時快取算 2 倍。

我這 12 次的快取寫入都是 1 小時的。把快取讀取、快取寫入和沒走快取的輸入照倍率加權，換算成一般輸入的 token 數，三次平均如下，輸出 token 不算在內。

| 任務 | 開 | 不開 | 差距 |
| :- | -: | -: | -: |
| 唯讀統計 | 5.2 萬 | 8.8 萬 | −42% |
| 改註解 | 10.7 萬 | 11.4 萬 | −6% |

改註解省得少，有兩個原因。開 Code Mode 省下的幾乎都是快取讀取，本來就只算 0.05 倍。寫入快取的量反而多了一點，平均 4.6 萬對 4.3 萬。

寫入變多，我推測跟讀原文的方式有關。不開的三次都只讀要改的那幾行，用 `Read` 指定行數，或用 `sed -n` 印出來。開啟的第一次，第三段程式卻一次傳回約 2 萬字元，這些新內容都得寫進快取。

唯讀統計的 −42% 也要打點折扣。不開的第一次寫入快取 5.6 萬 token，另外兩次約 3.0 萬，看起來是第一次還沒有可以沿用的快取。扣掉這一次，差距是 −28%。

## auto mode 審整段程式，hook 能記下裡面的每次呼叫

程式要改哪些檔案，auto mode 在審核時就知道嗎？依官方文件，auto mode 的分類器可以擋下有風險的程式，但看不到執行中才算出的值。比方說，程式先搜尋再決定路徑，審核時還沒有搜尋結果。

`deny` 和 `ask` 規則則照舊，按工具原名逐次比對。換成其他權限模式，遇到需要核准的呼叫，Claude Code 也會逐一詢問。

我用 `PreToolUse` hook 核對程式實際發出了哪些呼叫，它會在每次工具執行前跑一次。下面是簡化版，先確認有裝 `jq`，再把設定存成 hono 根目錄下的 `hook.json`。每次符合 `matcher` 的呼叫都會把工具名稱附加到 `/tmp/tool-calls.log`。

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash|Read|Edit|REPL",
        "hooks": [
          { "type": "command", "command": "jq -r '.tool_name' >> /tmp/tool-calls.log" }
        ]
      }
    ]
  }
}
```
{: file="hook.json" }

在同一個目錄用 `--settings` 載入這份設定，就不用改平常的設定檔。

```bash
CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude --settings hook.json
```

再跑一次實測一，就能到 `/tmp/tool-calls.log` 核對工具名稱。我另外測試時，hook 記下 3 次 `REPL`，也記下這 3 段程式合計呼叫的 111 次 `Bash` 和 29 次 `Read`。各項次數都和對話紀錄相符。

這個範例只記錄呼叫。要擋下特定指令，得另外寫 `deny` 規則，或讓 hook 判斷後拒絕執行。依官方文件，程式裡的指令送到 hook 時，前面可能多了 `cd 'app' &&` 這類前綴，所以 hook 要比對整段指令，不能只看開頭。

想自己逐段審核，就把 `REPL` 加進使用者設定的 `permissions.ask` 清單。這樣就算開著 auto mode，Claude Code 也會在執行前先問你。

```json
{
  "permissions": {
    "ask": ["REPL"]
  }
}
```
{: file="~/.claude/settings.json" }

核准畫面只有 Claude 寫的一行摘要，上面也註明，沒有任何機制會比對這行摘要和程式。先按 `Ctrl+O` 展開 `Code` 讀原文，再按一次回到核准畫面。依官方文件，在 auto mode 下親自核准後，即使分類器原本會擋下這段程式，它也會執行。

官方文件還提到，沙箱只管程式執行的 shell 指令。JavaScript 本身以及讀檔、網路和 MCP 工具呼叫都在沙箱外。

執行中按 `Esc` 可以停下程式，但已經改過的檔案不會還原，所以批次改檔前先把手上的修改 commit。

## 程式自己跑了 npx，deny 規則擋得下來

實測二我沒有要求檢查格式，開 Code Mode 的三次卻都在程式裡跑了 `npx eslint`，其中兩次還跑了 `npx prettier`。不開的三次裡，只有一次跑了 `npx prettier`。

測試用的 clone 沒有安裝相依套件，npx 就從 npm 下載了 eslint 10.17.0 和 prettier 3.10.3。auto mode 沒有攔，下載的套件就直接執行了。

不想讓程式自己下載套件來跑，就把 npx 加進 `deny`。`npm exec` 做的事和 npx 一樣，但規則比對的是指令文字，要另外列一條。

```json
{
  "permissions": {
    "deny": ["Bash(npx *)", "Bash(npm exec *)"]
  }
}
```
{: file="~/.claude/settings.json" }

我用 `--settings` 帶入這兩條規則，請 Claude 在一段程式裡依序執行下面三個指令。

```bash
npx prettier --version
cd src && npx prettier --version
npm exec -- prettier --version
```

三個都被擋下，錯誤訊息是 `Permission denied for Bash`，前面接了 `cd src &&` 的也一樣。

被擋下的呼叫不會讓程式停下來。程式用了 `.nothrow()`，被擋的指令只回傳結束碼 1 和這段錯誤訊息，接著就執行下一行。這和前面 `find` 出錯時一樣，程式得自己檢查結果。

規則只列 npx 時，Claude 會自己避開。我第一次沒說明這是測試，它看到規則，三個指令都不肯跑。說明之後，它仍判斷 `npm exec` 等於繞過規則，自己跳過。

這是模型的判斷，不是規則擋下的。等價的指令，還是要自己列進 `deny`。

## 關掉 Code Mode 再恢復對話，這個工作階段就切不回去了

想保留 Code Mode，恢復對話時就要讓它維持開啟。官方文件寫的是關掉後會拒絕恢復，但更新紀錄顯示 2.1.339 已經改了。我在 2.1.353 用剛才測 hook 的工作階段試了兩次。

**第一次恢復。** 我結束工作階段，把變數設成 `0`，再用 `claude --continue` 恢復。畫面提示，下一次回覆前會切換成一般工具，往後都沿用一般工具。

我接著問了一題，這次請求寫入快取的量從先前的一兩千個 token 增加到 56,695 個。切換工具後，連工具說明也變了，得重新快取大段對話。

**第二次恢復。** 我把變數改回 `1`，再恢復同一段對話，畫面仍顯示會繼續用一般工具。要再用 Code Mode，得另開工作階段。

## 我會在需要大量讀檔時才開 Code Mode

要掃整個 repo 做統計，我會開新的工作階段，用環境變數開啟 Code Mode。這類任務只需要把結果傳回來，照 API 計價換算也省了三到四成。要改很多檔案時，Claude 得先讀原文，換算後只省 6%，我就不特地開。

這些數字的範圍有限。每種情況只跑三次，只用 Opus 5.5，也只用內建工具。工具輸出很大的 MCP、子代理和背景執行，我都沒有測。

我不會把它寫進常用設定。這是隨時可能改動或移除的實驗功能，連恢復對話的行為都已經和文件不同。加上 auto mode 的分類器只審整段程式，我會另用 `deny` 規則擋下 npx 這類會下載套件的指令。

第一次試，可以先跑前面的唯讀統計。核對 `ip-restriction` 每 100 行是不是有 3.23 個測試，再按 `Ctrl+O` 看 Claude 怎麼算出來的。

## 常見問題

**開了 Code Mode 會比較快嗎？**

在我的兩個任務裡沒有。唯讀統計平均 33.1 秒對 27.9 秒，跨檔編輯 62.6 秒對 61.5 秒。變少的是主對話的請求次數和累計輸入 token。

**Code Mode 能省多少費用？**

看任務。照 API 計價換算輸入 token，唯讀統計少了 28% 到 42%，跨檔改註解只少 6%。省下的多半是本來就便宜的快取讀取。

**Code Mode 要另外付費或申請嗎？**

不用申請。依官方文件，有 Claude 訂閱、Console 帳號，或 Bedrock 這類雲端供應商就能用。透過 gateway 連線、設了 apiKeyHelper，或組織採用 HIPAA 設定時不能用。

**可以在 VS Code 或 Desktop app 裡用 Code Mode 嗎？**

不行。官方文件寫明只支援終端機裡的互動式 claude，VS Code 面板、Desktop app 和雲端工作階段都不支援。

**可以只替某個專案打開 Code Mode 嗎？**

不能寫在專案的設定檔裡。Claude Code 會忽略專案設定中的這個變數，避免 clone 下來的 repo 自己打開它。想只開一次，就在啟動指令前加上 CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1。

**怎麼確認目前的工作階段有沒有開 Code Mode？**

啟動畫面會出現 Code Mode (experimental) is on。沒有啟動時會寫出原因，執行 /status 也看得到同一個原因。

## 延伸閱讀

- [Claude Code auto mode 與 /goal：讓它自己跑，會在哪裡停](/posts/claude-code-auto-mode-goal/)：分類器擋什麼、什麼時候暫停。
- [Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)：`PreToolUse` hook 的寫法。
- [Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)：沙箱管得到哪些指令。
- [Claude Code 子代理、Agent Teams、動態工作流怎麼選](/posts/claude-code-subagents-agent-teams-workflows/)：子代理的 `tools` 加上 `REPL` 才會用 Code Mode。
- [Claude Code 官方文件：Code Mode](https://code.claude.com/docs/en/code-mode)：需求、限制與權限的完整說明。
