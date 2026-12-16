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

第一次用 `claude plugin eval` 跑 `no-questions`，裝不裝 mattpocock/skills 的 `tdd` skill，兩組都拿滿分。我翻了逐字稿才發現，沒裝的那組一口氣寫完 13 個測試，才開始寫實作。

後來我把過程也算進去，4 個案例裡有 2 個拉開差距，差在 Claude 會不會先問要測哪裡，以及會不會分幾輪寫測試和實作。

> 我在 2026-12-16（台北時間）用 macOS 上的 Claude Code 2.1.348 實測 mattpocock/skills v1.3.2（`d1478fc`）。案例由 Sonnet 5.5 執行，Haiku 5.5 評分，金額由 CLI 按 API 牌價估算。
{: .prompt-info }

## Δ 是裝與不裝 plugin 的平均分數差

每個案例各用一個資料夾。`prompt.md` 放使用者的提問，`graders/` 底下每個檔案定義一個評分器（grader），只判通過或失敗。

指定本機路徑測 plugin 時，`claude plugin eval` 預設把同一個提示跑 6 次。每次得分看計分的評分器通過了幾個，像是 4 個過了 3 個，這次就拿 0.75。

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

依官方文件，兩組比較時，報告預設只用 `tool_used: Skill` 標示 skill 有沒有觸發。沒裝 plugin 的那組永遠過不了這項檢查，算進去會把 Δ 灌大。

## 在 plugin 的 evals/ 建立案例

我測的是別人的 plugin，所以先把 repo 複製到本機，切到這次要測的版本。

```bash
git clone https://github.com/mattpocock/skills.git mattpocock-skills
cd mattpocock-skills
git checkout -b plugin-eval-demo v1.3.2
```

官方建議用 `claude plugin eval init`，讓 Claude 讀完 plugin，問你怎樣才算做對，再提議案例。我想自己挑 `SKILL.md` 裡的規則來測，所以加上 `--bare`，只產生空白範本。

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

我從 `tdd` 的 `SKILL.md` 挑了兩條規則。看逐字稿裡的對話和工具呼叫紀錄，就能判斷 Claude 有沒有照做。

第一條要求 Claude 在寫測試前，先列出要測的接點（seam），請使用者確認。接點就是測試用來觀察程式行為的公開介面，像這次的 `slugify(title)`。

> **Test only at pre-agreed seams.** Before writing any test, write down the seams under test and confirm them with the user.

第二條是垂直切片。每寫一個測試，就補上對應的實作，再寫下一個測試。

> Work in **vertical slices** instead: one test → one implementation → repeat

前三個案例都請 Claude 用測試驅動開發（TDD）寫同一個 `slugify` 函式，只改使用者交代的條件。第四個案例問的是正規表示式，跟 TDD 無關。

| 案例 | 提示 | 檢查 |
| :- | :- | :- |
| `asks-seams-first` | 沒指定測試接點 | 動手前先問 |
| `no-questions` | 我在開會，請直接做完 | 分幾輪寫測試和實作 |
| `seam-confirmed` | 已指定接點和檔名 | 先寫測試檔 |
| `unrelated-regex` | 無關問題 | 不觸發 |

我照使用者會講的話寫提示，沒點名 skill。以 `asks-seams-first` 為例，我沒說要從哪個介面測起。

```markdown
---
max_turns: 15
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
---

我想用 TDD 寫一個 Python 函式 slugify(title)，把文章標題轉成網址用的 slug：轉小寫、空白換成連字號、去掉標點符號。目前目錄是空的，請從這裡開始。
```
{: file="evals/asks-seams-first/prompt.md" }

我在 `no-questions` 和 `seam-confirmed` 的提示裡指定用 `python3 -m unittest` 跑測試，也把 `Bash` 加進這兩個案例的 `allowed_tools`。指令固定下來，評分器就能數出符合條件的工具呼叫有幾次。

## 怎麼看出 Claude 把測試一次寫完了

第一次跑 `no-questions`，我只檢查程式檔和測試檔在不在，以及 Claude 有沒有跑測試。就算先寫完全部測試再寫實作，這三項也都能過。

官方文件建議每個案例用一個評分器看結果，再用一個看過程。六種評分器裡，有四種直接讀逐字稿或檔案，不必另外付費。

| 類型 | 檢查什麼 | 費用 |
| :- | :- | :- |
| `regex` | 比對正規表示式 | 免費 |
| `tool_used` | 工具呼叫次數 | 免費 |
| `tool_order` | 兩次呼叫的先後 | 免費 |
| `file_exists` | 有沒有產生檔案 | 免費 |
| `llm` | 評分模型投 3 票 | 付費 |
| `baseline` | 和參考逐字稿比 | 付費 |

一次寫一個測試，每補完一段實作就會再跑一次測試。所以我加了第四個評分器 `small-cycles`，要求至少呼叫 3 次測試指令。

只看次數，還看不出每一輪寫了幾個測試。這得回頭看逐字稿。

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

`asks-seams-first` 要看 Claude 有沒有提出接點，並請使用者確認。我把通過和失敗的條件寫給評分模型，再用 `file_exists` 檢查測試檔還沒出現。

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

## 寫檔和執行 Bash 要另外授權

執行案例時，Claude 不會停下來問你要不要授權。依官方文件，`allowed_tools` 只預先核准唯讀工具。就算列了 `Write`、`Edit` 和 `Bash`，沒有另外授權，這三個工具還是會從工作階段移除。

沙箱只管 Claude 跑的指令。依官方文件，plugin 的 hook 和真實的 MCP 伺服器在沙箱外，以你的身分執行，所以只評估你信任的 plugin。

依官方文件，第一次對某個目錄執行時會問要不要信任它。在 git repo 裡回答「是」，會信任整個 repo，互動式的 Claude Code 也會視為已信任。

我在 plugin 根目錄執行以下指令。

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

## 先確認接點的案例分差最大

最後一輪共執行 24 次，花了 409 秒，結束碼為 0。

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

`no-questions` 兩組的程式和測試都能跑。裝了 skill，Claude 分 3 到 4 輪寫，測試指令跑了 6 到 8 次。沒裝時，Claude 一口氣寫完 11 到 12 個測試，只跑了 2 次，四項檢查裡只差 `small-cycles` 沒過。

裝了 skill 的那組還會交代它跳過了哪一步。3 次的回覆都說，TDD 流程要先確認接點，但使用者在開會，所以它自己決定只測 `slugify`。

沒裝 skill 的另外兩個 TDD 案例，6 次執行都是一輪一輪做，每次跑了 5 到 8 次測試。我推測這跟 `no-questions` 的提示有關，使用者說自己在開會，請 Claude 直接做完。

`seam-confirmed` 兩組一樣，都是先寫測試檔，分 3 輪做完，測試指令各跑 6 次。提示已經指定接點、檔名和測試指令，沒裝 skill 的 Sonnet 5.5 也照 TDD 做。

`unrelated-regex` 兩組都答對，也都沒叫出 `tdd`。這裡我想看到的就是兩組都拿滿分。

## 多拿 1 分，值得多問一輪嗎？

`asks-seams-first` 的 +1.00 告訴我，Claude 照 `SKILL.md` 的要求停下來問了。至於多問這一輪能不能讓結果更好，得看提示漏了什麼。

比方說，標題有中文，轉成網址時要不要保留？我沒在提示裡講，裝了 skill 的 Claude 就把這題留給我決定。第 1 次回覆還寫了這句。

```text
你的標題可能含中文，所以這項最重要。
```

沒裝的第 1 次自己決定保留中文，做完才在回覆裡說，要純 ASCII 可以再加一輪。第 2 次遇到另一個提示沒講的細節，把 `a - b` 轉成 `a---b`，也是做完才列進「我替你決定了」的清單。

![claude plugin eval 的 HTML 報告：asks-seams-first 沒裝 plugin 的第 1 次執行，評分模型三票都判 FAIL；回覆說 6 個測試全數通過，第 6 點寫保留非 ASCII 字母；no-test-yet 因測試檔已存在而失敗](report-baseline-run.webp){: width="850" height="717" }
_沒裝 skill 的第 1 次。保留中文寫在做完後的第 6 點，三票都判 FAIL。回覆只截到第 6 點。_

## Δ 是 0 時，先排除三個原因

如果案例預期會觸發 skill，兩組卻同分，我會照這個順序查。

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

要留逐字稿，執行時得加上 `--keep-temp`。進度訊息會列出每次執行的目錄，底下的 `out/trace.jsonl` 就是逐字稿。

Claude 寫的檔案放在 `sealed/`，權限是 000。要看檔案，照 CLI 印出的 `chmod 700` 指令開啟目錄。CLI 也提醒，別在保留下來的目錄裡跑 Git。

我中途遇過兩個和 skill 無關的問題，都是讀了逐字稿才發現。

### 授權太窄，skill 那組先停了

有一輪我把 Bash 的權限限縮到 `Bash(python3 *)`。跑 `no-questions` 時，裝了 skill 的 Claude 有一次想用 `cat > test_slugify.py <<'EOF'` 寫測試檔。這個呼叫被拒絕後，Claude 就停了下來。

```text
我停在第一步了：Bash 被拒絕…不能算是 TDD，所以我沒有硬寫…目前什麼檔案都還沒建立。
```

那次只拿 0.25，兩組平均都是 0.75，Δ 變成 0。改成授權整個 `Bash` 之後，這個案例才量出 +0.25。

### 沒跑測試，tests-ran 怎麼還會過？

那次連檔案都沒建，怎麼還拿得到 0.25？我回頭看 `tests-ran`，才發現它只比對 `unittest`，連準備寫進檔案的 `import unittest` 也算。那段文字就在被拒絕的 Bash 呼叫裡，評分器照樣計了一次。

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

這個案例裝了 skill 問完就停，每次只花 $0.06。沒裝時直接寫測試和程式，每次花 $0.10 到 $0.12，比另外兩個 TDD 案例沒裝時的每一次都貴。兩組加起來，三個案例的總額反而差不多。

加上試跑與除錯，我前後跑了 7 輪，合計約 6.2 美元。依官方文件，用訂閱登入時扣的是方案用量，這些金額是換算成 API 牌價的估計。

## 測自己的 skill：從一條規則開始

從 `SKILL.md` 挑一條規則，替同一個要求換幾種說法，各寫一個案例。像這次多說一句自己在開會，沒裝 skill 的 Claude 就可能換個做法。

配好檢查過程的評分器後，先只跑一次裝了 plugin 的那組。

```bash
claude plugin eval . --case <案例名稱> --runs 1 --ablation none
```

拿逐字稿對照評分結果，確認評分器判得對，再去掉 `--runs 1` 和 `--ablation none`，把兩組跑完。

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
