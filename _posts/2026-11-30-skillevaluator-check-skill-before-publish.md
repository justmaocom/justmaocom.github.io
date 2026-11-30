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

我寫好一個 Agent Skill，在 Claude Code 裡用得好好的，想分享給同事。Agent Skill 是一個資料夾，裡面的 `SKILL.md` 告訴 AI 什麼時候用、怎麼做，寫法見我的前一篇〈[自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)〉。

問題是我只在自己的環境測過。同一份 `SKILL.md` 拿到 Codex，可能直接被丟掉，而且不會有任何錯誤訊息。

這篇示範發佈前怎麼用 NVIDIA 的 SkillEvaluator 先檢查一輪。你只要會開終端機、複製指令就行。

電腦上要有 Python 3.12–3.14，或有 uv 這個 Python 安裝工具。主線用到的檢查都不需要 API key（呼叫雲端模型用的金鑰），也不需要 GPU，或用來隔離執行環境的 Docker。

> 本文以 skillevaluator 1.2.1（2026 年 11 月發布）撰寫，工具仍在快速更新，指令和畫面可能和你看到的不同。官方標示它是實驗性質（experimental），由社群盡力支援，沒有 SLA（服務等級承諾）。
{: .prompt-info }

## SkillEvaluator 是什麼，什麼時候該用

SkillEvaluator 是 NVIDIA 開源的 skill 檢查工具，授權是 Apache-2.0。依[官方文件首頁](https://docs.nvidia.com/skills/skillevaluator/)，它是 NVIDIA Verified Skills 的一部分，也屬於 [NVIDIA/skills](https://github.com/NVIDIA/skills) 這個 skill 目錄。

我會在這些時候跑它：

- 準備公開或分享 skill 之前。
- 改了 description 或 frontmatter 之後。frontmatter 是 `SKILL.md` 最上面兩條 `---` 之間的設定，像 `name`、`description`。
- 從別人那裡拿到 skill，想先看它安不安全。
- 想在 CI（每次推上 repo 就自動跑的檢查）擋下壞掉的 skill。

拿到別人的 skill 時，SkillEvaluator 只是其中一道檢查。裝之前還要親自看哪些檔案，見〈[Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)〉。

反過來說，只給自己用、也只在 Claude Code 裡用的小 skill，不必跑整套。跑一次後面的 `harness-check` 就夠了。

## 三層檢查，各回答一個問題

SkillEvaluator 把檢查分成 Tier 1、Tier 2、Tier 3 三層，每一層回答一個問題，可以單獨跑。表裡的 harness，指的是載入並執行 skill 的那個 agent 程式，例如 Claude Code、Codex、Copilot CLI。每家讀 skill 的規則都不一樣。

下表前兩欄取自[官方文件首頁](https://docs.nvidia.com/skills/skillevaluator/)，後兩欄是各層要準備的東西：

| 你想知道的事 | 檢查 | 要 API key？ | 要 Docker？ |
| --- | --- | --- | --- |
| skill 格式對不對、安不安全 | Tier 1：Validation（`tier1`） | 不用（`--no-llm`） | 不用 |
| 各家 agent 載不載得進去 | Tier 1：Harness Check（`harness-check`） | 不用 | 不用 |
| 有沒有跟別的 skill 重複，或自己內部重複 | Tier 2：Deduplication（`tier2`、`similarity-check`） | 要（embedding 模型） | 不用 |
| 裝了之後 agent 真的做得比較好嗎 | Tier 3：Live Agent Evaluation（`tier3 evaluate`） | 要 | 要（預設），還要一份審過的 `evals/evals.json` |

Tier 1 是靜態檢查：只讀檔案，不呼叫模型，也不執行 skill。Tier 2 用的 embedding 模型，會把文字轉成數字向量來比對相似度。Tier 3 的 `evals/evals.json`，則是你寫好、審過的測試案例。

![SkillEvaluator 的三層檢查：Tier 1 的驗證與 Harness Check 不用金鑰也不用 Docker，Tier 2 重複檢查要 embedding 金鑰，Tier 3 有無 skill 的對照要模型金鑰、Docker 和 evals.json](three-tiers.webp){: w="800" h="450" }
_只有 Tier 1 完全不用金鑰和 Docker，這篇的主線就停在這一層。_

發佈前的流程是這樣：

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

用 uv 最省事，它會自動準備 Python 3.13。還沒有 uv 的話，先用下面任一行裝好，再開一個新的終端機：

```bash
# macOS／Linux
curl -LsSf https://astral.sh/uv/install.sh | sh

# 或用 Homebrew
brew install uv
```

接著安裝 SkillEvaluator。方法 B 用 pip 裝在虛擬環境裡，也就是一個只給這個專案用的 Python 環境：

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

這是基本安裝，後面的 `harness-check` 和 `quality-check` 都夠用。主線的 `tier1` 不一樣：依官方 CLI 說明，它預設還會跑 dependency（相依套件漏洞稽核），要用到 pip-audit，而 pip-audit 不在基本安裝裡。所以我建議再加裝 security 這個 extra（選配的套件組）：

```bash
# 方法 A：重新安裝，加上 security extra
uv tool install --python 3.13 --reinstall "skillevaluator[security]"

# 方法 B：先 source .venv/bin/activate，再執行
python -m pip install --upgrade "skillevaluator[security]"
```

沒加裝的話，skill 附有 `requirements.txt` 這類相依套件清單時，dependency 這項會因為 pip-audit 跑不了而變成 Incomplete，`tier1` 就不能當作通過。Tier 2、Tier 3 要加裝的 extra，後面再說。

## 第一步：用 harness-check 看各家 agent 載不載得進去

`harness-check` 只讀檔案，不呼叫模型，也不執行 agent。它依照各家 agent 特定版本的規則，判斷你的 skill 在每一家會被載入、降級，還是丟掉，並附上修法。依[官方文件](https://docs.nvidia.com/skills/skillevaluator/harness-check)，大約一秒就跑完。

```bash
skillevaluator harness-check ./my-skill
skillevaluator harness-check ./my-skill -v                           # 看每條規則的細節和修法
skillevaluator harness-check ./my-skill --harness claude-code,codex  # 只看你要支援的 agent
```

依官方文件，你會看到一個面板，每家 agent 一行，各標一個符號：

| 符號 | 結果 | 意思 |
| --- | --- | --- |
| ✓ | loads | 正常載入 |
| ! | degraded | 會載入，但有東西被截斷、隱藏或忽略 |
| ✗ | not loaded | 整個被丟掉，模型根本看不到這個 skill |

面板角落會統計有幾家沒載入。這個結果只是參考，不影響通過與否。

exit code 是指令結束時回傳的數字，CI 就是看它決定過不過。`harness-check` 只要有產出結果，exit code 就是 0。

官方文件的範例用的是 GitHub 原始碼版的規則，比 1.2.1 多了 pi 這一家。1.2.1 檢查的是 claude-code、codex、copilot-cli、hermes、openclaw、opencode，所以你看到的家數可能和文件不同。

官方文件也列了最常遇到的問題：

| 問題 | 原因 | 修法 |
| --- | --- | --- |
| 重複的 frontmatter key | Codex、Copilot CLI、OpenClaw、OpenCode 解析得很嚴格，會丟掉整個 skill | 每個 key 只寫一次 |
| `$ARGUMENTS` 沒被替換 | Claude Code 會把 `$ARGUMENTS` 換成使用者輸入的內容，其他家多半不會；OpenCode 只有用 /command 執行時才會換 | 改用文字描述輸入是什麼 |
| description 被截斷 | Codex 在 1,024 字元截斷，Claude Code 在 1,536；Copilot CLI 超過 1,024 個 UTF-16 單位，會直接丟掉 skill | 觸發條件寫在最前面，整段控制在 1,024 字元內 |
| 用 symlink 連過去的 `SKILL.md` 被跳過 | Codex、Hermes、OpenClaw 不讀 symlink（捷徑）指過去的 `SKILL.md` | 把 `SKILL.md` 直接複製進資料夾 |
| `disable-model-invocation` 沒作用 | Codex、Hermes、OpenCode 不認這個設定 | Codex 改用 `agents/openai.yaml` 設定 |
| 找不到 skill | 放在這家不讀的資料夾 | Claude Code 放 `.claude/skills`，Codex 放 `.agents/skills` |

修的順序是先 ✗、再 !。標 ✗ 的那幾家根本看不到你的 skill，其他問題都要等它載得進去才有意義。

## 第二步：用 `tier1 --no-llm` 跑完整的 Tier 1

`harness-check` 只管載入。完整的 Tier 1 還會跑這些檢查：

- schema：frontmatter 的欄位和格式。
- quality：0–100 的品質分數。
- 安全掃描：用 SkillSpector 和 Bandit 找危險的寫法。
- 密鑰掃描：用 Gitleaks 找不小心寫進檔案的密碼、金鑰。
- PII：個人資料和本機識別資訊，例如 email、你電腦上的使用者路徑。
- dependency：用 pip-audit 檢查 skill 附帶的相依套件有沒有已知漏洞，需要前面加裝的 `[security]`。
- 腳本 lint：附帶腳本的寫法問題。
- 其他：版本號格式、授權，以及藏在文字裡的特殊 Unicode 字元。
- 前一步的 harness 檢查。

```bash
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

`--no-llm` 讓它完全不呼叫模型。依官方的 CLI 說明，沒加這個旗標時，只要環境裡設了模型金鑰，`tier1` 就會順便跑模型檢查。模型檢查可能產生費用。

跑之前有兩件事要知道：

- 第一次執行會自動下載 SkillSpector 和 Gitleaks 兩個掃描器，需要網路，之後就用下載好的版本。依官方文件，Gitleaks 的自動下載支援 Linux 和 macOS。第三個掃描器 Semgrep 是選配，要自己裝。
- `-o` 指定的報告資料夾要放在 skill 資料夾外面。官方文件特別提醒，否則下一次掃描會把報告也一起掃進去。

跑完之後，終端機會列出 findings（找到的問題）和修法建議。報告也會自動存成兩份：

- `reports/tier1/skillevaluator-tier1.html`：用瀏覽器打開來看。
- `reports/tier1/skillevaluator-tier1.json`：給自動化程式讀。

### 怎麼讀結果

依[官方文件](https://docs.nvidia.com/skills/skillevaluator/tier1-validation)，結果有三種：

| 結果 | 意思 | 接下來 |
| --- | --- | --- |
| Passed | 選定的靜態檢查都過了 | 可以分享。但這不代表 agent 用了會做得更好 |
| Failed | 有檢查沒過 | 照 Fix 改完，再跑同一行指令 |
| Incomplete | 有掃描器沒跑成，證據不完整 | 不能當作通過，補好掃描器再跑 |

![讀 Tier 1 報告：Passed 代表選定的靜態檢查都過，Failed 照 Fix 修改後重跑，Incomplete 要先補齊掃描器；exit code 0 是通過，1 是失敗或證據不完整，2 是指令或設定錯誤](read-tier1-report.webp){: w="800" h="450" }
_Incomplete 不等於通過，它和 Failed 一樣回傳 exit code 1。_

exit code 也對應這些結果：0 是 Tier 1 的關卡通過，1 是有檢查失敗或證據不完整，2 是指令打錯或設定有誤。品質分數的門檻預設是 70／100。分數過了，嚴重的 finding 仍然會讓結果失敗。

如果結果框裡另有一行「Publication eligibility: Incomplete」，不用緊張。依官方文件的範例，只跑 Tier 1 時，Tier 2、Tier 3 沒跑，就會顯示這個狀態。它和 Tier 1 本身有沒有通過是兩回事。

看到 Incomplete，多半是掃描器沒準備好，例如第一次執行時沒有網路。想先確認掃描器的狀態，可以跑：

```bash
skillevaluator doctor --tier 1 --checks security,code-integrity,dependency
```

依官方說明，沒裝 Semgrep 時這個指令會回報失敗，但正式跑 `tier1` 時，缺 Semgrep 預設只會標成略過。另外要記得，`tier1` 預設就包含 dependency，它用的 pip-audit 要加裝 `skillevaluator[security]` 或 `skillevaluator[all]` 才有。後面表格裡的 `validate --tiers 1` 則預設不跑 dependency。

## 只想先看格式和品質分數：quality-check

不想等掃描器下載，或只想先改寫法，可以只跑格式和品質。下面兩行擇一，都不需要外部掃描器：

```bash
skillevaluator quality-check ./my-skill -r cli -r json -o reports/my-skill-quality
skillevaluator tier1 ./my-skill --no-llm --checks schema,quality -o reports/tier1-focused
```

依[官方 Quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart)，`quality-check` 會給 0–100 的分數、A 到 F 的等級，以及該改的地方。JSON 報告存在 `reports/my-skill-quality/skillevaluator-quality.json`。第二行則是只跑 Tier 1 裡的 schema 和 quality 兩項。

這兩種都只是部分檢查，通過不代表整個 Tier 1 都通過。

品質分數裡的 Discoverability（容易被找到的程度）要特別說明。依官方文件，它只看 description、`SKILL.md` 裡有沒有 `## Purpose` 標題，以及資料夾名稱。它**不能預測** agent 會不會真的把 skill 叫出來，這要靠前一篇的[觸發測試](/posts/agent-skill-authoring-guide/)。

## 不想記指令：讓 Claude Code 或 Codex 幫你跑

SkillEvaluator 也提供一個給 agent 用的 skill。裝好之後，你用一般的話問 agent，它會挑對的檢查、呼叫 CLI、讀報告，再告訴你要改什麼。依官方說明，分數來自 CLI，不是 agent 自己的意見。

這個 skill 是去呼叫 CLI 的，所以要先照前面的「安裝」裝好 CLI。依[官方文件](https://docs.nvidia.com/skills/skillevaluator/agent-skill)，用 Node.js 附的 npx 安裝：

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

問整體品質，而且只跑免金鑰的檢查：

```text
我的 skill 寫得好嗎？它在 ./my-skill。只跑不需要 API key 的檢查，不要修改檔案，告訴我跑了哪些指令、要改什麼。
```

裝了很多 skill 時，直接指名比較穩。在 Claude Code 裡，也可以打 `/skillevaluator`：

```text
用 skillevaluator 這個 skill 檢查 ./my-skill
```

只看載入問題：

```text
這個 skill 在 Codex 和 Copilot CLI 載得進去嗎？用 harness-check 看，並告訴我怎麼修。
```

讓它直接修。這會改檔案，我建議先 commit 一次，改壞了才能退回：

```text
幫我把 ./my-skill 的 frontmatter 改到 harness-check 每一家都顯示 loads，改完再跑一次確認。
```

依官方說明，這個 skill 會這樣做事：

- 不需要金鑰的檢查，工具已經裝好時會直接跑。
- 要安裝 CLI、extra 或掃描器之前會先問你。用到憑證、花模型 token，或在你的電腦上執行 agent 之前也會問。
- 問到「裝了有沒有幫助」時，它會導向真正的 Tier 3，不讓同一個 agent 自己出題、自己評分。

下載掃描器也算安裝。如果你在提問裡要求「不要安裝任何東西」，需要掃描器的安全檢查就跑不了。想要完整的 Tier 1，就允許它下載，或先自己跑一次前面的 `tier1` 指令。

## 示範：修好一個只有 Claude Code 載得進去的 skill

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

在 Claude Code 裡，這份 skill 看起來完全正常。用 `-v` 跑一次 harness-check，看每家的細節：

```bash
skillevaluator harness-check ./my-skill -v
```

`./my-skill` 代表這個 skill 的資料夾。依官方文件，資料夾名稱必須和 `name` 一致，所以實際的資料夾要叫 `meeting-notes-to-todos`。

官方文件的範例正好是同樣兩個問題。依那份說明，你會看到：

- Claude Code 標 ✓，正常載入。
- Codex、Copilot CLI、OpenClaw、OpenCode 標 ✗。重複的 key 讓它們解析 YAML 失敗，整個 skill 被丟掉。
- Hermes 標 !。`$ARGUMENTS` 不會被替換，模型看到的就是這串字。
- 面板下方另有一行提醒：重複的 key 也讓 Tier 1 的 schema 檢查失敗。

我改了四處。前兩處讓各家載得進去，後兩處是為了 Tier 1 的品質分數：

1. 刪掉一行 `license`，只留 `MIT`。
2. 把 `$ARGUMENTS` 改成文字，寫明輸入是「使用者貼上的會議紀錄」。
3. description 補上使用者實際會怎麼問（要做哪些事、誰負責什麼），以及什麼時候不該用。
4. 補上 `## Purpose`、`## Steps`、`## Limitations`、`## Troubleshooting` 四個標題。依官方文件，Discoverability 會找 `## Purpose`，Reliability（可靠度）會找 Limitations、Troubleshooting 這類標題。

依官方文件，預設的品質設定還會找 `## Prerequisites`（或 `## Requirements`）。這個 skill 沒有前置需求，我沒有硬補；`quality-check` 若提醒你，可以自己決定要不要加。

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

![修正前後對照：刪掉重複的 license、把 $ARGUMENTS 改成文字描述、補上 Purpose、Limitations、Troubleshooting 三個段落後，各家 agent 從 ✗ 或 ! 變成 ✓](harness-fix.webp){: w="800" h="450" }
_示意圖，不是實際輸出：先修讓 skill 被丟掉的問題，再補品質相關的標題。_

改完再跑一次兩個檢查：

```bash
skillevaluator harness-check ./my-skill
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

目標是 `harness-check` 每一家都標 ✓，`tier1` 的 exit code 是 0。還有沒過的，就照報告裡的 Fix 再改一輪。

## Tier 2 和 Tier 3：可能要花錢，需要證據時再跑

Tier 2（重複檢查）回答的是：這個 skill 內部有沒有重複的指示，或和一整批 skill 互相重疊。它要加裝 `skillevaluator[tier2]`，並設定一個 embedding 服務，例如 NVIDIA Build 或 OpenAI。檢查 skill 內部的重複時，還會用到聊天模型。

依[官方文件](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication)，在 1.2.1 用 NVIDIA Build 時，要自己指定 `SKILL_EVAL_EMBEDDING_MODEL` 這個環境變數。原因是 1.2.1 預設的 embedding 模型，服務端已經下架了。

Tier 3（實際評測）回答的是：裝了 skill 之後，agent 真的做得比較好嗎？它要準備這些：

- 加裝 `skillevaluator[all]`。
- 模型的 API key。
- Docker。只有你信任的 skill，才改用 `--env-mode local` 在本機直接跑。
- 一份審過的測試案例 `evals/evals.json`。

依[官方文件](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation)，它會讓同一批任務有 skill 跑一次、沒 skill 跑一次，再由獨立的評審模型打分，兩者的差距叫 Skill Lift。依官方說明，只要有任何一次嘗試出錯或逾時，結果就是 INCOMPLETE，不會給分數。

這兩層都會把 skill 的內容送到模型服務，可能產生費用；用 NVIDIA Build 還要先註冊帳號。我的建議是等 Tier 1 都過了、而且真的需要證據時再跑。

## 放進 CI（選讀）

想讓每次改 skill 都自動檢查，可以在 GitHub repo 的資料夾裡跑 `ci init`。我建議先用第一行預覽，它不必登入，也不會寫入任何檔案：

```bash
skillevaluator ci init --mode preview --no-input  # 只預覽，不寫入檔案
skillevaluator ci init                            # 互動式設定 GitHub 的 Tier 1 檢查
```

依官方說明，要它直接開 PR 把檢查流程加進 repo，需要已登入的 GitHub CLI。用 GitLab 或想手動設定，見官方的 [Bring Skill Evaluation to Your Repository](https://docs.nvidia.com/skills/skillevaluator/repository-integration)，裡面有 GitHub 和 GitLab 的範本。

## 哪個情況用哪個指令

表中的指令都省略了開頭的 `skillevaluator`：

| 情況 | 用這個 | 要 key？ |
| --- | --- | --- |
| 只想知道 Codex、Copilot 等載不載得進去 | `harness-check ./my-skill` | 不用 |
| 準備公開，要完整的靜態與安全檢查 | `tier1 ./my-skill --no-llm -o reports/tier1` | 不用 |
| 想用同一個指令，之後再加上 Tier 2、Tier 3 | `validate ./my-skill --tiers 1 -o reports/v1`（同樣只跑 Tier 1，但預設不含 dependency，要稽核相依套件請用上一列的 `tier1`；報告檔名帶時間戳） | 不用 |
| 先看品質分數和寫法建議 | `quality-check ./my-skill -r cli` | 不用 |
| 不想記指令 | 裝 SkillEvaluator skill，直接問 agent | 不用（Tier 1） |
| 想要模型給寫法建議 | `rubric-eval` 或 `tier1 --llm` | 要，可能產生費用 |
| 懷疑跟別的 skill 重複 | `tier2`／`similarity-check` | 要 |
| 想證明裝了 skill 真的有幫助 | `tier3 evaluate`（有 skill 和沒 skill 各跑一次） | 要，還要 Docker 和測試案例 |
| 每次改 skill 都自動檢查 | `ci init`，或官方的 GitHub／GitLab 範本 | 依檢查而定 |

## 接下來：Tier 1 過了，再測它會不會被叫出來

Tier 1 過了，代表 skill 載得進去、格式乾淨，也沒掃到明顯的安全問題。它會不會在對的時候被叫出來，SkillEvaluator 的靜態檢查回答不了。下一步是照前一篇的[觸發測試](/posts/agent-skill-authoring-guide/)，在真的 agent 裡跑過一輪。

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
