---
title: "SkillEvaluator 教學：發佈 skill 前先驗證它會不會幫倒忙"
description: "寫好 Agent Skill 想分享出去？用 NVIDIA 的 SkillEvaluator 先跑不需要 API key 的 Tier 1，檢查格式與安全，並確認 Claude Code、Codex 等 agent 都載得進去，再決定要不要跑重複檢查與實際評測。"
date: 2026-11-30 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, skill-authoring, testing, skillevaluator, claude-code, codex]
media_subpath: /assets/img/posts/skillevaluator-check-skill-before-publish/
image:
  path: cover.webp
  alt: "發佈 skill 前先跑免金鑰的 Tier 1：格式、安全都過關，各家 agent 也載得進去。"
mermaid: true
---

我寫的 Agent Skill 在 Claude Code 裡用得好好的，換到 Codex 卻可能無聲無息被略過。分享前，可以用 NVIDIA 的 SkillEvaluator 跑 Tier 1，先看各家 agent 能不能載入，再檢查格式、品質和常見的資安問題。

Agent Skill 是一個資料夾，裡面的 `SKILL.md` 告訴 agent 何時用、怎麼做。寫法見前一篇〈[自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)〉。

> 本文以 skillevaluator 1.2.1（2026 年 11 月發布）為準，其他版本的指令和輸出可能不同。官方將工具標為實驗性質（experimental），由社群盡力支援，沒有 SLA（服務等級承諾）。
{: .prompt-info }

## SkillEvaluator 是什麼，什麼時候該用

SkillEvaluator 是 NVIDIA 以 Apache-2.0 授權釋出的 skill 檢查工具。依[官方文件首頁](https://docs.nvidia.com/skills/skillevaluator/)，NVIDIA Verified Skills 會用它來評估 skill，通過驗證的 skill 收錄在 [NVIDIA/skills](https://github.com/NVIDIA/skills)。

我會在這些時候跑它：

- 準備公開或分享 skill 之前。
- 改了 frontmatter 之後。這是 `SKILL.md` 開頭兩行 `---` 之間的設定區塊，包含 `name`、`description` 等欄位。
- 拿到別人寫的 skill，想先掃描常見的資安問題。
- 想在 CI（每次推上 repo 就自動跑的檢查）擋下壞掉的 skill。

拿到別人寫的 skill，要在安裝前另外檢查隨附的指示和腳本。要看哪些檔案，可以參考〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉。

如果是自己寫、只在 Claude Code 裡用的小 skill，可以先用 `harness-check` 排查載入問題。

## 三層檢查，各回答一個問題

Tier 1 做靜態檢查，Tier 2 找重複內容，Tier 3 比較實際使用效果。三層都可以單獨執行。表裡的 harness 指載入 skill 的 agent 程式，例如 Claude Code、Codex 或 Copilot CLI。

下表依[官方文件首頁](https://docs.nvidia.com/skills/skillevaluator/)整理各項檢查，以及是否需要 API key（呼叫模型服務的金鑰）或 Docker（隔離執行環境）。

| 你想知道的事 | 檢查 | 要 API key？ | 要 Docker？ |
| --- | --- | --- | --- |
| 格式有沒有錯、有沒有掃到資安問題 | Tier 1：Validation（`tier1`） | 不用（`--no-llm`） | 不用 |
| 目標 agent 能不能載入 skill | Tier 1：Harness Check（`harness-check`） | 不用 | 不用 |
| 同一份 skill 裡有沒有重複指示，或和其他 skill 重疊 | Tier 2：Deduplication（`tier2`、`similarity-check`） | 要（模型服務） | 不用 |
| 裝了之後 agent 真的做得比較好嗎 | Tier 3：Live Agent Evaluation（`tier3 evaluate`） | 要 | 要（預設），還要一份審過的 `evals/evals.json` |

![SkillEvaluator 的三層檢查：Tier 1 的驗證與 Harness Check 不用金鑰也不用 Docker，Tier 2 重複檢查要 embedding 金鑰，Tier 3 有無 skill 的對照要模型金鑰、Docker 和 evals.json](three-tiers.webp){: w="800" h="450" }
_下面先跑 Tier 1 的靜態檢查，不需要 API key、GPU 或 Docker。_

```mermaid
flowchart TD
  A[寫好 skill] --> B["harness-check"]
  B --> C["tier1 --no-llm"]
  C --> D{Tier 1 通過？}
  D -->|否| E[照 Fix 修改]
  E --> B
  D -->|是| F{要查重複或效果？}
  F -->|否| G[分享或放進 CI]
  F -->|是| H["Tier 2／Tier 3（選配）"]
  H --> G
```

## 安裝：uv 或 pip 擇一

SkillEvaluator 支援 Python 3.12 到 3.14。下方兩種安裝方式都以 3.13 為例，由 uv 自動準備，或用已裝好的 Python 3.13 搭配 pip。

電腦上還沒有 uv 的話，可以透過安裝指令碼或 Homebrew 安裝，再開一個新的終端機。

```bash
# macOS／Linux
curl -LsSf https://astral.sh/uv/install.sh | sh

# 或用 Homebrew
brew install uv
```

接著選方法 A 或 B 安裝 SkillEvaluator，再確認版本。方法 B 會建立一個獨立的 Python 虛擬環境。

```bash
# 方法 A：uv（會自動準備 Python 3.13）
uv tool install --python 3.13 skillevaluator

# 方法 B：pip，裝在虛擬環境裡
python3.13 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade skillevaluator

# 確認裝好了，會印出版本號
skillevaluator --version
```

用方法 B 的話，之後每次開新的終端機，都要先重跑一次上面的 `source .venv/bin/activate`。

用方法 A 裝完卻找不到 `skillevaluator`，執行下面這行，再開一個新的終端機：

```bash
uv tool update-shell
```

基本安裝就能跑 `harness-check` 和 `quality-check`。依官方 CLI 說明，`tier1` 預設還會用 pip-audit 掃描相依套件的已知漏洞。我建議加裝 `[security]` 這組選用套件，把 pip-audit 一起裝好。

```bash
# 方法 A：重新安裝，加上 security extra
uv tool install --python 3.13 --reinstall "skillevaluator[security]"

# 方法 B：先 source .venv/bin/activate，再執行
python -m pip install --upgrade "skillevaluator[security]"
```

如果 skill 附有 `requirements.txt` 這類相依套件清單，少了 pip-audit，dependency 檢查會標為 Incomplete。要補裝後重跑，才能確認這項檢查是否通過。

## 第一步用 `harness-check` 檢查載入相容性

`harness-check` 會讀取檔案，依各家 agent 特定版本的規則預測載入結果，並列出修法。依[官方文件](https://docs.nvidia.com/skills/skillevaluator/harness-check)，這項靜態檢查約一秒就能完成，不會啟動 agent 或呼叫模型。

把指令裡的 `./my-skill` 換成放有 `SKILL.md` 的資料夾。下文的指令也用同一個路徑當範例。

```bash
skillevaluator harness-check ./my-skill
skillevaluator harness-check ./my-skill -v                           # 看每條規則的細節和修法
skillevaluator harness-check ./my-skill --harness claude-code,codex  # 只看你要支援的 agent
```

依官方文件，結果面板用以下符號標示各家 agent 的預測結果。

| 符號 | 結果 | 意思 |
| --- | --- | --- |
| ✓ | loads | 正常載入 |
| ! | degraded | 會載入，但有東西被截斷、隱藏或忽略 |
| ✗ | not loaded | 整個被丟掉，模型根本看不到這個 skill |

面板也會統計預測有幾家無法載入。單獨執行 `harness-check` 時，只要產出結果，exit code 就是 0，即使有 ✗。Exit code 是指令結束時用來回報執行狀態的數字，所以要看面板才能知道各家 agent 的相容性。

官方文件的範例用的是 GitHub 原始碼版的規則，比 1.2.1 多了 pi 這一家。1.2.1 檢查的是 claude-code、codex、copilot-cli、hermes、openclaw、opencode，所以你看到的家數可能和文件不同。

官方文件也列了最常遇到的問題：

| 問題 | 原因 | 修法 |
| --- | --- | --- |
| 重複的 frontmatter key | Codex、Copilot CLI、OpenClaw、OpenCode 解析得很嚴格，會丟掉整個 skill | 每個 key 只寫一次 |
| `$ARGUMENTS` 沒被替換 | Claude Code 會代入使用者輸入的內容。其他家多半不會，OpenCode 只在用 `/command` 執行時才會代入 | 直接寫明需要使用者提供什麼 |
| `description` 太長 | Codex 在 1,024 字元截斷，Claude Code 在 1,536 字元截斷。Copilot CLI 超過 1,024 個 UTF-16 碼元就會略過整個 skill | 把觸發條件寫在前面，並確認字數符合目標 agent 的限制 |
| `SKILL.md` 是符號連結（symlink） | Codex、Hermes、OpenClaw 會跳過這種檔案 | 把 `SKILL.md` 直接複製進資料夾 |
| `disable-model-invocation` 沒作用 | Codex、Hermes、OpenCode 不認這個設定 | Codex 改用 `agents/openai.yaml` 設定 |
| 找不到 skill | 放在這家不讀的資料夾 | Claude Code 放 `.claude/skills`，Codex 放 `.agents/skills` |

先修 ✗，讓目標 agent 找得到 skill。再修 !，確認載入時沒有截斷或忽略重要內容。

## 第二步：用 `tier1 --no-llm` 跑完整的 Tier 1

完整的 Tier 1 會把載入檢查和下列項目一起跑。

- schema：frontmatter 的欄位和格式。
- quality：以 0 到 100 分評估撰寫品質。
- 安全掃描：用 SkillSpector 和 Bandit 找危險的寫法。
- 金鑰掃描：用 Gitleaks 找誤寫進檔案的密碼和金鑰。
- PII：找電子郵件地址等個人資料，以及本機使用者目錄等識別資訊。
- dependency：用 pip-audit 檢查相依套件有沒有已知漏洞。
- 腳本 lint：檢查隨附腳本的寫法。
- 其他：版本號格式、授權，以及藏在文字裡的特殊 Unicode 字元。

```bash
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

依官方 CLI 說明，環境中已設定模型服務時，`tier1` 預設也會呼叫模型，可能產生費用。`--no-llm` 會停用模型檢查。`-o` 指定的報告目錄則要放在 skill 資料夾外，以免下次把報告也掃進去。

第一次執行可能需要連網下載 SkillSpector 和 Gitleaks，之後會重用下載好的版本。依官方文件，Gitleaks 的自動下載支援 Linux 和 macOS。Semgrep 是選配，需要時再自行安裝。

跑完之後，終端機會列出 findings（找到的問題）和修法建議。報告也會自動存成兩份：

- `reports/tier1/skillevaluator-tier1.html`：用瀏覽器打開來看。
- `reports/tier1/skillevaluator-tier1.json`：給自動化程式讀。

### 怎麼讀結果

依[官方文件](https://docs.nvidia.com/skills/skillevaluator/tier1-validation)，結果有三種：

| 結果 | 意思 | 接下來 |
| --- | --- | --- |
| Passed | 選定的靜態檢查已達通過門檻 | 確認目標 agent 的載入結果，再做觸發測試 |
| Failed | 有檢查沒過 | 照 Fix 改完，再跑同一行指令 |
| Incomplete | 缺少必要的掃描結果 | 排除報告列出的問題後重跑 |

![讀 Tier 1 報告：Passed 代表選定的靜態檢查都過，Failed 照 Fix 修改後重跑，Incomplete 要先補齊掃描器；exit code 0 是通過，1 是失敗或證據不完整，2 是指令或設定錯誤](read-tier1-report.webp){: w="800" h="450" }
_CI 會用 exit code 判斷 Tier 1 是否通過。_

回傳 0 表示通過，1 表示檢查失敗或缺少必要的掃描結果。命令用法錯誤時會回傳 2。

品質分數預設要達到 70 分。即使分數達標，嚴重的問題仍會讓 Tier 1 失敗。依官方文件，載入相容性預設只列為提醒，所以即使結果是 Passed，也要另外確認有沒有 ✗ 或 !。

依官方文件的範例，Tier 2 和 Tier 3 還沒跑時，整體發佈資格仍可能顯示 `Publication eligibility: Incomplete`。要確認靜態檢查是否通過，請看 Tier 1 的結果。

如果 Tier 1 本身顯示 Incomplete，先看報告指出缺少哪項結果。也可以用 `doctor` 查掃描器是否就緒。

```bash
skillevaluator doctor --tier 1 --checks security,code-integrity,dependency
```

依官方說明，Semgrep 未安裝時，`doctor` 會回報失敗。實際執行 `tier1` 時，Semgrep 預設會略過。

## 怎麼只檢查格式和品質？

只想先改寫法，就用第一行看品質分數。連 frontmatter 的欄位和格式也想檢查，就用第二行。兩種方式都不需要外部掃描器。

```bash
skillevaluator quality-check ./my-skill -r cli -r json -o reports/my-skill-quality
skillevaluator tier1 ./my-skill --no-llm --checks schema,quality -o reports/tier1-focused
```

依[官方 Quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart)，`quality-check` 會列出分數、A 到 F 的等級，以及修改建議。JSON 報告存到 `reports/my-skill-quality/skillevaluator-quality.json`。準備發佈時，再用上節的指令跑完整的 Tier 1。

依官方文件，Discoverability（可發現性）只看 `description`、資料夾名稱，以及 `SKILL.md` 是否有 `## Purpose` 標題。要知道 agent 實際會不會選用 skill，請做前一篇的[觸發測試](/posts/agent-skill-authoring-guide/)。

## 讓 Claude Code 或 Codex 幫你跑檢查

安裝 SkillEvaluator 提供的 skill 後，你可以直接請 agent 跑檢查。Agent 會呼叫命令列工具（CLI）取得分數和報告，再整理修改建議。

先照前面的步驟裝好 CLI。接著依[官方文件](https://docs.nvidia.com/skills/skillevaluator/agent-skill)，用 Node.js 附的 npx 把 skill 裝到專案裡。

```bash
npx skills add NVIDIA/SkillEvaluator                    # 互動選擇要裝給哪些 agent
npx skills add NVIDIA/SkillEvaluator -a claude-code -y  # 裝到 .claude/skills/skillevaluator
npx skills add NVIDIA/SkillEvaluator -a codex -y        # 裝到 .agents/skills/skillevaluator
npx skills list                                         # 確認裝好了
```

沒有 Node.js 的話，也可以手動複製。下面是裝給 Claude Code 的例子，Codex 要改放到 `.agents/skills`：

```bash
git clone --depth 1 https://github.com/NVIDIA/SkillEvaluator.git
mkdir -p .claude/skills && cp -r SkillEvaluator/skills/skillevaluator .claude/skills/
```

裝好之後，要**開一個新的 agent session**，skill 才會載入。

想看整體品質，可以請 agent 只跑免金鑰的檢查。

```text
我的 skill 寫得好嗎？它在 ./my-skill。只跑不需要 API key 的檢查，不要修改檔案，告訴我跑了哪些指令、要改什麼。
```

裝了多個 skill 時，可以直接指名要用哪一個。在 Claude Code 裡也能輸入 `/skillevaluator`。

```text
用 skillevaluator 這個 skill 檢查 ./my-skill
```

也可以指定要檢查哪些 agent 的載入相容性。

```text
這個 skill 在 Codex 和 Copilot CLI 載得進去嗎？用 harness-check 看，並告訴我怎麼修。
```

如果打算請 agent 直接改檔，我建議先 commit 手上的版本，方便回復。

```text
幫我把 ./my-skill 的 frontmatter 改到 harness-check 每一家都顯示 loads，改完再跑一次確認。
```

依官方說明，這個 skill 會按下列方式處理授權和評測。

- 工具已裝好時，免金鑰的檢查會直接跑。若缺少 CLI、選用套件或掃描器，它會先確認是否允許安裝，除非你已同意。
- 要使用憑證、消耗模型 token，或在本機啟動 agent 時，它也會先徵求同意。
- 要測試 skill 是否有幫助時，它會先問你哪些任務值得測、怎樣才算做好，再依 Tier 3 流程評估。

如果禁止安裝，缺少的掃描器就無法執行。要跑完整的 Tier 1，可以讓 agent 下載掃描器，或先自行執行前面的 Tier 1 指令。

## 修正 skill 的跨 agent 載入問題

我拿前一篇的範例 B `meeting-notes-to-todos` 做一個簡化版，故意放兩個常見的錯誤：

1. frontmatter 寫了兩次 `license`。複製別人的範本時，很容易就多出一行。
2. 本文用 `$ARGUMENTS` 代表使用者貼上的會議紀錄。

修正前的 `SKILL.md`：

```markdown
---
name: meeting-notes-to-todos
description: Turns meeting notes into a to-do list with owners and due dates. Use when the user shares meeting notes and asks for follow-ups.
license: MIT
license: Apache-2.0
---

# Meeting notes to todos

Read the notes in $ARGUMENTS and output a Markdown table with columns Task, Owner, Due.
```

把這份檔案存成 `meeting-notes-to-todos/SKILL.md`。依官方文件，資料夾名稱要和 `name` 一致。執行下方指令時，把 `./my-skill` 換成這個資料夾的路徑。

```bash
skillevaluator harness-check ./my-skill -v
```

官方文件用相同的兩個問題示範相容性檢查。以下是 1.2.1 支援的 agent 各自會出現的結果。

- Claude Code 標 ✓，正常載入。
- Codex、Copilot CLI、OpenClaw、OpenCode 標 ✗。重複的 key 讓它們解析 YAML 失敗，整個 skill 被丟掉。
- Hermes 標 !。`$ARGUMENTS` 不會被替換，模型看到的就是這串字。
- 面板下方另有一行提醒：重複的 key 也讓 Tier 1 的 schema 檢查失敗。

我改了四處。前兩處讓各家載得進去，後兩處是為了 Tier 1 的品質分數：

1. 刪掉一行 `license`，只留 `MIT`。
2. 把 `$ARGUMENTS` 改成文字，寫明輸入是「使用者貼上的會議紀錄」。
3. description 補上使用者實際會怎麼問（要做哪些事、誰負責什麼），以及什麼時候不該用。
4. 補上 `## Purpose`、`## Steps`、`## Limitations`、`## Troubleshooting` 四個標題。依官方文件，`## Purpose` 會影響 Discoverability。`## Limitations` 和 `## Troubleshooting` 則會影響 Reliability（可靠度）。

依官方文件，預設的品質設定也會找 `## Prerequisites` 或 `## Requirements`。這個範例沒有前置需求，我保留實際用得上的段落。

修正後的 `SKILL.md`：

```markdown
---
name: meeting-notes-to-todos
description: Turns meeting notes or a transcript into a to-do list with owners and due dates. Use when the user shares meeting notes and asks what needs to be done or who does what. Do not use for a plain summary with no tasks.
license: MIT
---

# Meeting notes to todos

## Purpose

Turn the meeting notes the user pastes into a Markdown to-do table.

## Steps

1. Read the notes the user provides.
2. List each task with its owner and due date.
3. Output a table with columns Task, Owner, Due. Write "TBD" when the notes do not say.

## Limitations

Does not schedule meetings or edit existing to-do lists.

## Troubleshooting

- Error: no tasks found. Cause: the notes are only a summary. Solution: tell the user no action items were found.
```

![修正前後的 frontmatter 與內文對照，示範如何處理重複的 license 和 $ARGUMENTS](harness-fix.webp){: w="800" h="450" }
_示意圖標出兩類修改，先修載入問題，再補說明。_

改完後，重跑載入檢查和完整的 Tier 1。

```bash
skillevaluator harness-check ./my-skill
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

確認目標 agent 都標 ✓，而且 `tier1` 回傳 0。如果還有問題，就按報告中的 Fix 修正後重跑。

## 需要查重或比較成效時，再跑 Tier 2 和 Tier 3

Tier 2 能找出同一份 skill 裡的重複指示，或比對多份 skill 是否重疊。先加裝 `skillevaluator[tier2]`，再設定 NVIDIA Build 或 OpenAI 等服務。Embedding 模型會把文字轉成向量以比較相似度，檢查同一份 skill 的重複指示時還會用到聊天模型。

依[官方文件](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication)，1.2.1 預設使用的 NVIDIA Build embedding 模型端點已下架。使用這個版本時，要透過 `SKILL_EVAL_EMBEDDING_MODEL` 指定仍可用的模型。

Tier 3 用實際任務衡量 skill 對 agent 表現的影響。執行前要備妥以下項目。

- 加裝 `skillevaluator[all]`。
- 評分模型和受測 agent 所需的憑證。
- Docker。只有你信任的 skill，才改用 `--env-mode local` 在本機直接跑。
- 一份審過的測試案例 `evals/evals.json`。

依[官方文件](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation)，agent 會用同一批任務做有 skill 和沒 skill 的對照，再由獨立的評分模型評估。兩組分數的差距叫 Skill Lift。依官方說明，任一組的試跑出錯或逾時時，要先檢查報告是否完整，再解讀分數。

使用雲端服務跑這兩層時，skill 內容會送到服務商，可能產生費用。使用 NVIDIA Build 還需要帳號。我建議先通過 Tier 1，再按需要選擇查重或評測。

## 放進 CI（選讀）

要在每次修改 skill 時自動檢查，可以在 GitHub repo 裡執行 `ci init`。我建議先用第一行預覽設定，不需要登入，也不會寫入檔案。

```bash
skillevaluator ci init --mode preview --no-input  # 只預覽，不寫入檔案
skillevaluator ci init                            # 互動式設定 GitHub 的 Tier 1 檢查
```

依官方說明，若選擇透過 PR 加入檢查流程，要先登入 GitHub CLI。使用 GitLab 或想手動設定，可以參考 [Bring Skill Evaluation to Your Repository](https://docs.nvidia.com/skills/skillevaluator/repository-integration) 裡的範本。

## 哪個情況用哪個指令

表中的指令都省略了開頭的 `skillevaluator`：

| 情況 | 用這個 | 要 key？ |
| --- | --- | --- |
| 只想知道 Codex、Copilot 等載不載得進去 | `harness-check ./my-skill` | 不用 |
| 準備公開，要完整的靜態與安全檢查 | `tier1 ./my-skill --no-llm -o reports/tier1` | 不用 |
| 先跑 Tier 1，之後再加入其他層級 | `validate ./my-skill --tiers 1 -o reports/v1`（預設略過相依套件稽核，報告檔名有時間戳） | 不用 |
| 先看品質分數和寫法建議 | `quality-check ./my-skill -r cli` | 不用 |
| 不想記指令 | 裝 SkillEvaluator skill，直接問 agent | 不用（Tier 1） |
| 想要模型給寫法建議 | `rubric-eval` 或 `tier1 --llm` | 要，可能產生費用 |
| 懷疑跟別的 skill 重複 | `tier2`／`similarity-check` | 要 |
| 想比較使用 skill 前後的表現 | `tier3 evaluate` | 要，還要執行環境（預設 Docker）和測試案例 |
| 每次改 skill 都自動檢查 | `ci init`，或官方的 GitHub／GitLab 範本 | 依檢查而定 |

## 靜態檢查後，在目標 agent 裡測觸發

確認 Tier 1 通過、目標 agent 的載入結果都是 ✓ 後，再用這些 agent 實際做一次前一篇的[觸發測試](/posts/agent-skill-authoring-guide/)，看 skill 會在什麼時候被選用。

## 延伸閱讀

官方文件：

- [SkillEvaluator 文件首頁](https://docs.nvidia.com/skills/skillevaluator/)：三層檢查總覽
- [Quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart)：用內附範例跑第一次 `quality-check`
- [Installation](https://docs.nvidia.com/skills/skillevaluator/installation)：pip、uv 與各層的 extra
- [Tier 1: Validation](https://docs.nvidia.com/skills/skillevaluator/tier1-validation)：靜態檢查與怎麼讀報告
- [Tier 1: Harness Check](https://docs.nvidia.com/skills/skillevaluator/harness-check)：各家 agent 的載入規則與修法
- [Evaluate Skills from Your Agent](https://docs.nvidia.com/skills/skillevaluator/agent-skill)：裝給 agent 用的 skill
- [Tier 2: Deduplication](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication)：重複與重疊檢查
- [Tier 3: Live Agent Evaluation](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation)：有無 skill 的實際對照
- [GitHub：NVIDIA/SkillEvaluator](https://github.com/NVIDIA/SkillEvaluator)、[PyPI：skillevaluator](https://pypi.org/project/skillevaluator/)：原始碼與版本紀錄

本站相關文章：

- [自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)：本篇的前篇，從寫法到觸發測試
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：拿到別人的 skill 或 plugin 時
- [OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：從供應鏈到權限，檢查整套設定
- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：同時用 Codex 和 Claude Code 時的專案規則
- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：skill 以外的 Claude Code 功能
- [mattpocock/skills 與 pstack 比較：兩套 skill 該裝哪一套](/posts/mattpocock-skills-vs-pstack/)：想先挑現成的 skill
