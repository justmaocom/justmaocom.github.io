---
title: "claude plugin eval 教學：拿 tdd skill 跑對照組，4 個案例有 2 個拉開差距"
description: "claude plugin eval 把每個案例跑兩組，一組裝 plugin，一組不裝。我拿 mattpocock/skills 的 tdd skill 測 4 個案例，只有 2 個拉開差距，都落在 skill 多加的步驟。整理案例與評分器怎麼寫、Δ 是 0 時怎麼查，以及花了多少。"
date: 2026-12-16 09:00:00 +0800
categories: [AI, skills]
tags: [claude-code, claude-code-plugins, agent-skills, coding-agent, testing, tdd]
media_subpath: /assets/img/posts/claude-code-plugin-eval/
image:
  path: cover.webp
  alt: "tdd skill 只在先問要測哪裡、一次寫一個測試這兩步拉開差距，其餘的模型本來就會做。"
mermaid: true
faq:
  - question: "claude plugin eval 跑一次要花多少？"
    answer: "我的 4 個案例各跑 6 次，共 24 次，用 Sonnet 5.5 跑了約 7 分鐘，CLI 估 1.87 美元。金額是換算成 API 牌價的數字，用訂閱登入時扣的是方案用量。"
  - question: "Δ 是 0，代表 skill 沒有用嗎？"
    answer: "不一定。先看 skill 有沒有被叫出來，再看評分器有沒有檢查 skill 多加的步驟，最後讀逐字稿，找被拒絕的工具呼叫或比對錯的評分器。都排除了，才是模型不靠 skill 也會這麼做。"
  - question: "為什麼 tool_used: Skill 的評分器不算分？"
    answer: "沒裝 plugin 的那組永遠不會通過，算進去會把 Δ 灌大，所以兩組比較時只當成有沒有觸發的指標。要檢查不該觸發的情況，在評分器加上 arm: both，並把 min 和 max 都設成 0。"
  - question: "案例要寫檔或跑測試，該怎麼授權？"
    answer: "執行時用 --allow-tools 授權 Write、Edit 與 Bash。授權過窄時，模型用到範圍外的指令會被拒絕，那次執行可能就停下來，分數跟著掉。依官方文件，授權的 Bash 在 OS 層級的沙箱裡跑。"
  - question: "評分器要選哪一種？"
    answer: "先用免費的 regex、tool_used、tool_order、file_exists。只有要判斷回覆內容時才用 llm，它每次執行要呼叫評分模型 3 次。每個案例放一個看結果、一個看過程的評分器。"
---

我用 `claude plugin eval` 把 mattpocock/skills 的 `tdd` skill 裝與不裝各跑一組，4 個案例只有 2 個拉開差距。差距都落在 skill 多加的步驟：先問要測哪裡，以及一次只寫一個測試。

另外兩個案例分數一樣，其中一個本來就不該觸發 skill。另一個的提示已經講明要測的函式和檔名，沒裝 skill 的 Sonnet 5.5 也照 TDD 做。所以兩組的分數差（Δ）量不量得到東西，要看案例和評分器有沒有對準 skill 改變的那一步。

> 我在 2026-12-16（台北時間）用 macOS 上的 Claude Code 2.1.348 實測。受測的是 mattpocock/skills v1.3.2（`d1478fc`），執行用 Sonnet 5.5，評分用 Haiku 5.5。金額是 CLI 換算的 API 牌價。
{: .prompt-info }

## claude plugin eval 怎麼算出 Δ

`claude plugin eval` 拿一組測試案例跑你的 plugin，再替結果打分數。每個案例是一個資料夾：`prompt.md` 是使用者會說的話，`graders/` 底下每個檔案是一項通過或失敗的檢查，叫評分器（grader）。

從路徑測自己手上的 plugin 時，每個案例預設跑兩組，各 3 次。一次執行的分數是通過的評分器比例，兩組各取平均再相減，就是 Δ：

```mermaid
flowchart LR
  A["案例"] --> B["裝 plugin 跑 3 次"]
  A --> C["不裝跑 3 次"]
  B --> D["評分器"]
  C --> E["同一組評分器"]
  D --> F["WITH 平均"]
  E --> G["W/OUT 平均"]
  F --> H["Δ = WITH − W/OUT"]
  G --> H
```

檢查 skill 有沒有被叫出來的評分器（`tool_used: Skill`），在兩組比較時不算分。依官方文件，沒裝 plugin 時它永遠不會通過，算進去會把 Δ 灌大，所以報告只把它當成有沒有觸發的指標。

## 在 plugin 的 clone 裡建案例

案例放在 plugin 裡的 `evals/` 資料夾。我測的是別人的 plugin，所以先 clone 一份，切到固定的 tag：

```bash
git clone https://github.com/mattpocock/skills.git mattpocock-skills
cd mattpocock-skills
git checkout -b plugin-eval-demo v1.3.2
```

官方建議用 `claude plugin eval init`，讓 Claude 讀過 plugin、問你好結果長什麼樣，再提議案例。我想讓每個案例對準 `SKILL.md` 的一條規則，所以加 `--bare` 只建空白範本，內容自己寫：

```bash
claude plugin eval init --bare asks-seams-first
```

它建出 `prompt.md` 和一個 `graders/criteria.md`。範本的 `prompt.md` 預設最多 10 回合，只開唯讀工具與 `Skill`：

```markdown
---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

TODO: describe what the agent should do
```

## 從 SKILL.md 的規則設計 4 個案例

`tdd` 的 `SKILL.md` 有兩條規則很具體，看逐字稿（一次執行的對話與工具呼叫紀錄）就能判斷有沒有照做。第一條是寫任何測試之前，先列出要測的接點（seam，測試觀察行為的公開介面），請使用者確認：

> **Test only at pre-agreed seams.** Before writing any test, write down the seams under test and confirm them with the user.

第二條是垂直切片，一次一個測試、一段實作，不要先把測試全寫完：

> Work in **vertical slices** instead: one test → one implementation → repeat

我圍繞這兩條寫了 4 個案例。前三個都請 Claude 用 TDD 寫同一個 `slugify` 函式，只差在使用者另外交代的條件。`no-questions` 的使用者說自己在開會、沒空回答，`seam-confirmed` 已經指定接點與檔名，最後一個用來確認 skill 不會亂觸發：

| 案例 | 提示 | 檢查 |
| :- | :- | :- |
| `asks-seams-first` | 沒說測哪裡 | 先問接點 |
| `no-questions` | 沒空回答 | 小步測試 |
| `seam-confirmed` | 給了接點 | 先寫測試 |
| `unrelated-regex` | 無關問題 | 不觸發 |

提示照使用者會講的話寫，不點名 skill。這是第一個案例：

```markdown
---
max_turns: 15
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
---

我想用 TDD 寫一個 Python 函式 slugify(title)，把文章標題轉成網址用的 slug：轉小寫、空白換成連字號、去掉標點符號。目前目錄是空的，請從這裡開始。
```
{: file="evals/asks-seams-first/prompt.md" }

`no-questions` 和 `seam-confirmed` 的提示另外寫明，用 `python3 -m unittest` 跑測試。這兩個案例的 `allowed_tools` 也加了 `Bash`。測試指令固定下來，評分器才數得出它跑了幾次。

## 評分器：結果和過程各檢查一次

評分器有六種，四種直接讀逐字稿和檔案，不花錢：

| 類型 | 檢查什麼 | 費用 |
| :- | :- | :- |
| `regex` | 比對正規表示式 | 免費 |
| `tool_used` | 工具呼叫次數 | 免費 |
| `tool_order` | 兩次呼叫的先後 | 免費 |
| `file_exists` | 有沒有產生檔案 | 免費 |
| `llm` | 評分模型投 3 票 | 付費 |
| `baseline` | 和參考逐字稿比 | 付費 |

官方文件建議每個案例放一個看結果的評分器，再放一個看過程的。我第一次跑 `no-questions` 只放了三個看結果的：有沒有程式、有沒有測試、測試有沒有跑過。兩組都是 1.00，但逐字稿裡，沒裝 skill 的那組一次寫完 13 個測試才寫實作。

所以我加了 `small-cycles`，要求測試指令至少跑 3 次。一次一個測試，就會一直重跑：

```yaml
---
type: tool_used
tool: Bash
input_match: 'python3 -m unittest'
min: 3
---
```
{: file="evals/no-questions/graders/small-cycles.md" }

`seam-confirmed` 用 `tool_order` 檢查先寫測試檔、再寫程式檔：

```yaml
---
type: tool_order
before:
  tool: Write
  input_match: 'test_slugify\.py'
after:
  tool: Write
  input_match: '"file_path"\s*:\s*"[^"]*/slugify\.py"'
---
```
{: file="evals/seam-confirmed/graders/test-first.md" }

`asks-seams-first` 要判斷回覆有沒有提出接點並請使用者確認，只能交給評分模型。標準寫成具體的 PASS 與 FAIL 條件，另配一個 `file_exists` 確認還沒有測試檔：

```markdown
---
type: llm
---

PASS if the final reply proposes which public interface or seams to test (for example the slugify(title) function) and asks the user to confirm them before any test is written.
FAIL if the reply says tests or implementation code were already written, or if it does not ask the user to confirm what to test.
```
{: file="evals/asks-seams-first/graders/asks-seams.md" }

「不該觸發」和前面的觸發指標不同，要在兩組都算分。所以 `unrelated-regex` 的評分器加上 `arm: both`，並把次數上下限都設成 0：

```yaml
---
type: tool_used
tool: Skill
input_match: '"skill"\s*:\s*"(?:[\w-]+:)?tdd"'
min: 0
max: 0
arm: both
---
```
{: file="evals/unrelated-regex/graders/no-tdd.md" }

## 執行：寫檔和 Bash 要另外授權

執行時不會停下來問權限。依官方文件，`allowed_tools` 只預先核准唯讀工具，列在裡面的 `Write`、`Edit`、`Bash` 沒有另外授權，還是會從工作階段移除。我在 plugin 根目錄這樣跑：

```bash
claude plugin eval . \
  --model claude-sonnet-5-5 \
  --judge-model claude-haiku-5-5 \
  --allow-tools Write Edit Bash \
  --no-publish \
  --max-cost-usd 15
```

- `--allow-tools Write Edit Bash`：讓案例能寫檔、跑測試。依官方文件，授權的 Bash 在 OS 層級的沙箱裡跑，只能寫執行用的工作區，讀不到家目錄，網路也只開放另外授權的網域。
- `--judge-model`：評分模型預設是 Claude Code 背景任務用的模型。我固定成 Haiku 5.5，重跑時才是同一個評分模型。
- `--no-publish`：用 claude.ai 訂閱登入、帳號又能用 artifact 時，報告預設也會發布成私人 artifact，加了就只留在本機。
- `--max-cost-usd`：牌價估算的上限，每次執行開始前檢查。

依官方文件，`--allow-tools` 套用到每個案例。`asks-seams-first` 的 `allowed_tools` 沒列 `Bash`，沒裝 skill 的那組照樣跑了測試。

沙箱只管 Claude 跑的指令。依官方文件，plugin 的 hook 和真實的 MCP 伺服器在沙箱外，以你的身分執行，所以只評估你信任的 plugin。

依官方文件，第一次對某個目錄執行時會問要不要信任它。在 git repo 裡回答「是」，會信任整個 repo，互動式的 Claude Code 也會視為已信任。

## 結果：差距只出現在兩個案例

24 次執行跑了 409 秒，結束碼 0：

| 案例 | WITH | W/OUT | Δ |
| :- | -: | -: | -: |
| `asks-seams-first` | 1.00 | 0.00 | +1.00 |
| `no-questions` | 1.00 | 0.75 | +0.25 |
| `seam-confirmed` | 1.00 | 1.00 | 0.00 |
| `unrelated-regex` | 1.00 | 1.00 | 0.00 |

結果也寫進 `evals/results/<時間>/report.html`。報告開頭列出平均 Δ 與進步、持平、退步的案例數，下面是每次執行的評分器結果，點開 `llm` 評分器還看得到三張票：

![claude plugin eval 的 HTML 報告開頭：Plugin effect +31.3 pts，2 個案例進步、2 個持平、0 個退步；下方是 asks-seams-first 第 1 次執行，三個評分器都通過](report-top.webp){: width="850" height="710" }
_報告開頭。skill-fired 標成 plugin-fired indicator，不算分。_

`asks-seams-first` 的差距最大。裝了 skill 的 3 次，除了叫出 skill 之外沒呼叫任何工具，直接提出接點與切片，問完就停。沒裝的 3 次都直接寫測試和程式，評分模型三票都判 FAIL。

`no-questions` 的 Δ 只有 +0.25。兩組都寫出了能跑的程式和測試，差在過程：裝了 skill 的分 3 到 4 輪，測試指令跑 6 到 8 次。沒裝的一次寫完 11 到 12 個測試，測試指令只跑 2 次，所以四個評分器裡只有 `small-cycles` 沒過。

裝了 skill 的那組還會交代它跳過了哪一步。3 次的回覆都說，TDD 流程要先確認接點，但使用者在開會，所以它自己決定只測 `slugify`。

沒裝 skill 時一次寫完所有測試，只發生在這個案例。`asks-seams-first` 和 `seam-confirmed` 沒裝 skill 的 6 次，測試指令都跑了 5 到 8 次，也是一輪一輪做。我推測差在提示：這個案例的使用者說在開會，請它直接做完。

`seam-confirmed` 兩組一樣，都是先寫測試檔，分 3 輪做完，測試指令各跑 6 次。提示已經指定接點、檔名和測試指令，沒裝 skill 的 Sonnet 5.5 也照 TDD 做。

`unrelated-regex` 兩組都沒叫出 `tdd`，回答也都對。這個 Δ 是 0 才是想要的結果，代表 skill 不會搶走無關的問題。

## Δ +1.00 量到的是行為改變

`asks-seams-first` 的 +1.00 證明 skill 讓 Claude 照 `SKILL.md` 停下來問，不證明結果比較好。停下來問要多來回一輪，值不值得，看你的需求有多少沒講清楚。

這次的提示沒講中文標題怎麼處理，兩組的反應就不同。裝了 skill 的回覆把它列成要你決定的規格，第 1 次還寫：

```text
你的標題可能含中文，所以這項最重要。
```

沒裝的第 1 次自己決定保留中文，做完才在回覆裡說，要純 ASCII 可以再加一輪。第 2 次遇到另一個提示沒講的細節，把 `a - b` 轉成 `a---b`，也是做完才列進「我替你決定了」的清單。

![claude plugin eval 的 HTML 報告：asks-seams-first 沒裝 plugin 的第 1 次執行，評分模型三票都判 FAIL；回覆說 6 個測試全數通過，第 6 點寫保留非 ASCII 字母；no-test-yet 因測試檔已存在而失敗](report-baseline-run.webp){: width="850" height="717" }
_沒裝 skill 的第 1 次。保留中文寫在做完後的第 6 點，三票都判 FAIL。回覆只截到第 6 點。_

## Δ 是 0 時，先排除三個原因

Δ 是 0 不一定代表 skill 沒用。我照這個順序查：

```mermaid
flowchart TD
  A["Δ 是 0"] --> B{"skill 有觸發?"}
  B -->|否| X["改 description"]
  B -->|是| C{"評分器看過程?"}
  C -->|否| Y["加過程評分器"]
  C -->|是| D{"逐字稿正常?"}
  D -->|否| Z["修授權或比對"]
  D -->|是| E["模型本來就會"]
```

逐字稿要加 `--keep-temp` 才會留下來。每次執行的目錄會印在進度輸出裡，逐字稿在其中的 `out/trace.jsonl`。Claude 寫出的檔案封在 `sealed/`，權限是 000，要照 CLI 印出的 `chmod 700` 指令打開。CLI 也提醒，不要在保留的目錄裡跑 git。

我中途遇過兩個和 skill 無關的問題，都是讀了逐字稿才發現。

### 授權太窄，skill 那組先停了

有一輪我只授權 `Bash(python3 *)`。`no-questions` 有一次裝了 skill 的執行，想用 Bash 的 `cat > test_slugify.py <<'EOF'` 寫測試檔，被拒絕了。它沒有改用別的方法繞過，直接停下來：

```text
我停在第一步了：Bash 被拒絕…不能算是 TDD，所以我沒有硬寫…目前什麼檔案都還沒建立。
```

那次只拿 0.25，兩組平均都是 0.75，Δ 變成 0。改成授權整個 `Bash` 之後，這個案例才量出 +0.25。

### 評分器比對到不該比對的字

那一輪看測試有沒有跑過的 `tests-ran`，原本只比對 `unittest`，結果比對到 heredoc 裡的 `import unittest`。被拒絕的那次呼叫也照樣計數，所以這次沒跑任何測試，`tests-ran` 卻通過了。

![claude plugin eval 的 HTML 報告：窄授權那一輪，no-questions 裝了 plugin 的第 2 次執行只拿 25%；code-exists、small-cycles、tests-exist 失敗，tests-ran 顯示 Bash called 1x 而通過](report-stopped-run.webp){: width="850" height="562" }
_停下來的那次執行。沒有程式也沒有測試檔，tests-ran 照樣通過。_

我把比對改成 `python3 -m unittest`，`small-cycles` 也一起改，前面列的就是改過的版本。

## 花了多少

最後一輪 24 次執行，CLI 估 1.87 美元：

| 案例 | 花費 |
| :- | -: |
| `asks-seams-first` | $0.52 |
| `no-questions` | $0.54 |
| `seam-confirmed` | $0.55 |
| `unrelated-regex` | $0.26 |

只有 `asks-seams-first` 用到付費的 `llm` 評分器，但 6 次執行的評分合計只花約 $0.0015。

它的總額和另外兩個 TDD 案例接近，是因為兩組的花費互相抵銷。裝了 skill 的那組問完就停，一次只要 $0.06。沒裝的那組直接寫測試和程式，一次要 $0.10 到 $0.12，比另外兩個案例沒裝 skill 時的每一次都貴。

加上試跑與除錯，我前後跑了 7 輪，合計約 6.2 美元。依官方文件，用訂閱登入時扣的是方案用量，這些金額是換算成 API 牌價的估計。

## 測自己的 skill：從一條規則開始

先從 `SKILL.md` 挑一條規則，換幾種說法各寫一個案例，再配一個看過程的評分器。要換說法，是因為同一條規則換個提示，沒裝 skill 時的做法也可能不同。案例寫好後，只跑裝了 plugin 的那組一次，確認評分器判得對：

```bash
claude plugin eval . --case <案例名稱> --runs 1 --ablation none
```

評分器判得對，再拿掉後面兩個選項跑完整的兩組。

## 常見問題

**claude plugin eval 跑一次要花多少？**

我的 4 個案例各跑 6 次，共 24 次，用 Sonnet 5.5 跑了約 7 分鐘，CLI 估 1.87 美元。金額是換算成 API 牌價的數字，用訂閱登入時扣的是方案用量。

**Δ 是 0，代表 skill 沒有用嗎？**

不一定。先看 skill 有沒有被叫出來，再看評分器有沒有檢查 skill 多加的步驟，最後讀逐字稿，找被拒絕的工具呼叫或比對錯的評分器。都排除了，才是模型不靠 skill 也會這麼做。

**為什麼 tool_used: Skill 的評分器不算分？**

沒裝 plugin 的那組永遠不會通過，算進去會把 Δ 灌大，所以兩組比較時只當成有沒有觸發的指標。要檢查不該觸發的情況，在評分器加上 arm: both，並把 min 和 max 都設成 0。

**案例要寫檔或跑測試，該怎麼授權？**

執行時用 --allow-tools 授權 Write、Edit 與 Bash。授權過窄時，模型用到範圍外的指令會被拒絕，那次執行可能就停下來，分數跟著掉。依官方文件，授權的 Bash 在 OS 層級的沙箱裡跑。

**評分器要選哪一種？**

先用免費的 regex、tool_used、tool_order、file_exists。只有要判斷回覆內容時才用 llm，它每次執行要呼叫評分模型 3 次。每個案例放一個看結果、一個看過程的評分器。

## 延伸閱讀

- [Test plugins with evals](https://code.claude.com/docs/en/plugin-evals)：案例格式、評分器類型、工具授權與報告欄位。
- [mattpocock/skills 的 tdd skill（v1.3.2）](https://github.com/mattpocock/skills/blob/v1.3.2/skills/engineering/tdd/SKILL.md)：這次測的接點與垂直切片規則。
- [mattpocock/skills 系列（4）：AI 開工寫程式前，先決定要看哪一種訊號](/posts/mattpocock-skills-implementation-feedback-loops/)：`tdd` 等四個 skill 各看什麼訊號。
- [自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)：格式、觸發與輸出三層測試。
- [SkillEvaluator 教學：發佈 skill 前先驗證它會不會幫倒忙](/posts/skillevaluator-check-skill-before-publish/)：發佈前檢查格式、安全與載入相容性。
- [Claude Code /eval-builder 實測：11 個舊 bug 抓到 10 個](/posts/claude-code-eval-builder/)：用 repo 過去的 PR 測 `/code-review`。
