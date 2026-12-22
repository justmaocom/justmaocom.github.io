---
title: "OpenSpec 2.0 教學：從 propose 跑到 archive，看規格怎麼累積"
description: "OpenSpec 2.0 把 /opsx: 指令改成 skill。這篇用 2.4.1 在 Claude Code 連跑兩次改動，看 archive 怎麼把這次的規格合進主規格，再和 Superpowers、mattpocock/skills 的規劃步驟對照。"
date: 2026-12-20 12:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, openspec, claude-code, workflow, requirements]
media_subpath: /assets/img/posts/openspec-claude-code-tutorial/
image:
  path: cover.webp
  alt: "OpenSpec 的 archive 把每次改動的規格合進同一份主規格，下一次改動從這份規格接著改。"
mermaid: true
faq:
  - question: "OpenSpec 2.0 的 /opsx:propose 去哪了？"
    answer: "2.0 拿掉了指令檔，同樣的工作改由 skill 做。在 Claude Code 輸入 /openspec-propose，在 Codex 輸入 $openspec-propose。1.x 的專案執行 openspec update，會刪掉舊的指令檔。"
  - question: "既有專案要先把整個系統寫成規格嗎？"
    answer: "不用。官方建議只替這次要改的行為寫規格。我實測的第一次改動只寫了新功能的 7 條需求，原本的檔名規則沒有補寫。"
  - question: "OpenSpec 要付費嗎？"
    answer: "不用。OpenSpec 是 MIT 授權的開源工具，花費只有 coding agent 本身的用量。"
  - question: "OpenSpec 會傳資料出去嗎？"
    answer: "CLI 預設會送匿名使用統計，只有指令名稱與版本，在 CI 裡自動停用。設定環境變數 OPENSPEC_TELEMETRY=0 或 DO_NOT_TRACK=1 就能關掉。"
  - question: "skill 要裝在專案裡還是全域？"
    answer: "2.1 起 openspec init 預設裝在全域。想讓 skill 的版本跟著 repo，隊友 clone 下來就能用，就加上 --scope project。"
---

我用 OpenSpec 2.4.1 在 Claude Code 裡改了兩次同一個小工具。第一次替檔名加上長度限制，寫了 7 條需求。第二次修正長度上限設得太大時的錯誤，測試從 21 個增加到 24 個，需求卻還是 7 條。

第一次封存（archive）時，我選了同步。OpenSpec 就把這 7 條需求寫進 `openspec/specs/` 裡的主規格。第二次提案時，Claude Code 發現主規格裡已經有一條需求，寫明了命令列工具收到無效參數值時該怎麼報錯。這次只要改這一條就夠了。

Superpowers 和 mattpocock/skills 也會在 AI 動手寫程式前先寫規格，每次改動各留一份。OpenSpec 多了同步主規格這一步。值不值得花這個時間，我會看同一套規則以後還要不要改。

OpenSpec 是 Fission AI 開源的工具，包含 `openspec` 命令列工具（CLI）和一組 skill。這些 skill 會引導 coding agent（會自己改檔、跑指令的 AI）先寫好提案、規格、設計和任務清單，再照清單實作。

> 以 OpenSpec [v2.4.1](https://github.com/Fission-AI/OpenSpec/releases/tag/v2.4.1)（2026-12-12 發布）為準。我在 2026-12-20 用 Claude Code 2.1.353 搭配 Opus 5.5 實測。
{: .prompt-info }

## 舊教學裡的 `/opsx:` 指令，現在怎麼用？

舊教學和 OpenSpec 專案的 `docs/` 資料夾裡還看得到 `/opsx:propose`。現在用 Claude Code 要輸入 `/openspec-propose`，用 Codex 則輸入 `$openspec-propose`。

2026-11-11 發布的 2.0 移除了舊指令檔，改用 skill。依[升級說明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)，左邊是舊指令，右邊是對應的 skill 名稱。

- `/opsx:propose` → `openspec-propose`
- `/opsx:apply` → `openspec-apply-change`
- `/opsx:archive` → `openspec-archive-change`
- `/opsx:explore` → `openspec-explore`
- `/opsx:update` → `openspec-update-change`
- `/opsx:sync` → `openspec-sync-specs`

預設的 core 設定包含上面 6 個流程，加上負責分派工作的 `openspec`，一共 7 個 skill。

從 2.0 起，每個 skill 只在 `.agents/skills/` 存一份。Claude Code 這類工具透過連結讀取同一份檔案。

如果你的專案還在用 1.x，**先備份自己改過的內建 skill**。接著執行 `openspec update` 切換到新目錄結構。更新時會刪除舊指令檔，並覆蓋內建 skill 的整個資料夾。

## 把 OpenSpec 裝在電腦上，把 skill 留在專案裡

先確認 Node.js 版本至少是 22.20，再用 npm 安裝 OpenSpec CLI。

```bash
npm install -g @fission-ai/openspec@latest
```

接著切到專案根目錄。從 2.1 起，`openspec init` 預設把 skill 裝在 `~/.agents/skills/`，這台電腦上的專案都能共用。我想讓隊友 clone 專案時就拿到同一版的 skill，所以初始化時加了 `--scope project`。

```bash
openspec init --scope project --tools claude
```

![終端機實際輸出：openspec init 建好結構，寫出 7 個 skill 到 .agents/skills/（也在 .claude/skills/），設定檔是 openspec/config.yaml，最後提示把 skillsScope: project 存進設定、要 commit 給隊友](term-init.webp){: w="885" h="596" }
_init 寫出 7 個 skill 與設定檔（實際輸出）_

`openspec init` 會把 `skillsScope: project` 寫進 `openspec/config.yaml`。把設定檔一起 commit，隊友執行 `openspec update` 時就不用再選一次。初始化後，專案裡會多出這些檔案和資料夾。

```text
post-filename/
├── .agents/skills/       7 個 skill 的本體
├── .claude/skills/       指向上面的連結
└── openspec/
    ├── config.yaml
    ├── specs/            主規格，一開始是空的
    └── changes/
        └── archive/      做完的改動
```

依 [README](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/README.md#other)，OpenSpec CLI 預設會傳送匿名使用統計，內容只有指令名稱與版本。想關掉的話，可以在 shell 設定這個環境變數。

```bash
export OPENSPEC_TELEMETRY=0
```

## 第一次改動，替文章檔名加上長度限制

我拿自己寫的 `post-filename` 來試。這個小工具有一支 CLI、5 個測試，沒有任何相依套件。給它文章標題 `Hello World!` 和日期 `2026-12-20`，它就會產生 Jekyll 用的檔名 `2026-12-20-hello-world.md`。

標題一長，檔名也跟著變長。我想加個 `maxLength` 選項，讓使用者自己設上限。OpenSpec 把這次要做的事稱為一個 change。下圖是我從提案（propose）、人工審閱、實作（apply）到封存（archive）的流程。

```mermaid
flowchart LR
  P["propose"] --> R{"人工審閱"}
  R -->|要改| P
  R -->|通過| A["apply（新對話）"]
  A --> V["archive"]
  V -->|合併 delta| S["openspec/specs/"]
  V -->|搬移| H["changes/archive/"]
  S -.->|下次 propose 先讀| P
```

圖裡的 delta 是這次要新增、修改或刪除的規格，先放在這次改動的資料夾。封存時如果選擇同步，OpenSpec 就會把這些變動合進主規格。下次提案時，AI 可以先讀主規格，找出哪些規則要改。

文中的終端機截圖是把錄下的畫面文字排成圖片。我拿掉了 Claude Code 的標頭、輸入框與狀態列，並讓它用英文回覆，其餘是原始輸出。

## propose 先釐清長度怎麼算

我在 Claude Code 裡輸入這個需求。

```text
/openspec-propose add a maxLength option so long titles give shorter filenames
```

Claude Code 讀了 6 個檔案、跑了 2 個指令，接著問我兩個問題。我都選了它推薦的答案。

1. **長度上限要算整個檔名嗎？** 我只算 slug（檔名中間由標題轉成的那段），也就是 `hello-world`。日期前綴和 `.md` 另外占 14 個字元。
2. **從命令列執行時也能設上限嗎？** 可以。程式裡用 `maxLength`，命令列上用 `--max-length`。

![終端機實際輸出：propose 問 maxLength 要算什麼，選項一是只算 slug 並標為推薦，說明完整檔名最多是 maxLength 加 14 個字元；選項二是算整個檔名，15 以下的值會被拒絕](term-propose-question.webp){: w="973" h="497" }
_propose 先問長度上限要算哪一段（實際輸出）_

這一步花了 2 分 38 秒。Claude Code 把四份文件放在 `openspec/changes/add-max-length-option/`。其中 `spec.md` 在 `specs/post-filename/` 底下。

| 檔案 | 行數 | 內容 |
| --- | --- | --- |
| `proposal.md` | 30 | 為什麼改、改什麼 |
| `spec.md` | 104 | 7 條需求 |
| `design.md` | 65 | 5 個技術決定 |
| `tasks.md` | 28 | 8 個任務 |

Claude Code 把我選的兩項跟它自己做的決定分開列，方便我審閱。像是 `"-5 Tips"` 這種以減號開頭的標題，Node 內建的 `util.parseArgs` 會當成命令列選項。為了讓這些標題照常使用，Claude Code 決定自己寫程式解析參數。

![終端機實際輸出：回報先列我選的兩項，再列它自己決定的行為：預設不限制、盡量保留完整單字，只有第一個單字就超過上限才會截斷、函式收到無效值會丟出 TypeError、自己寫參數解析讓 -5 Tips 仍能當標題、slugify 不變，最後說明四個檔案各寫了什麼](term-proposed.webp){: w="971" h="820" }
_它自己決定的行為另外列出來，等我審閱（實際輸出）_

這次新增的 7 條需求都放在 `spec.md` 的 `## ADDED Requirements` 底下。每條需求用 `SHALL` 寫出必須遵守的規則，再用 `WHEN` 和 `THEN` 說明給什麼輸入、應該得到什麼結果。

拿 `hello-world` 來看，連字號也算進去，一共 11 個字元。上限設成 10 時，第二個單字放不下，所以只留下 `hello`。下面這段規格就能拿來驗證這個結果。

```markdown
### Requirement: Shortening keeps whole words
When the slug is longer than the limit, the builder SHALL keep the longest run of whole leading words that fits within the limit. A word SHALL NOT be split, and the shortened slug SHALL NOT end with a dash.

#### Scenario: Partial trailing word is dropped
- **WHEN** a filename is built from the title "Hello World!", the date "2026-12-20" and a maximum slug length of 10
- **THEN** the result is `2026-12-20-hello.md`
```

專案原本一份規格都沒有。`proposal.md` 也只寫這次要加的長度限制，沒去補原本怎麼產生 slug、怎麼處理日期。這和[官方對既有專案的建議](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs/existing-projects.md)一致。官方建議改到哪裡再寫到哪裡，因為一次補齊的規格如果沒人跟著改，很快就會過時。

### 實作前，先看規格，再對照任務清單

我照[快速入門](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/start/quickstart.md#step-4-apply)的順序審閱。先讀這次改動底下的 `specs/`，想想如果程式真的輸出 `2026-12-20-hello.md`，這樣算不算符合需求？再看 `tasks.md`，確認每條需求都有對應的工作，也沒有多做。

有哪裡不對，可以直接改檔案，或請 AI 改寫文件。這次我讀完沒有改。

## apply 在新對話裡照任務清單實作

快速入門建議開新對話，讓 AI 直接讀剛審過的文件，不受前面討論過程影響。我先執行 `/clear`，再用這次改動的資料夾名稱指定要實作哪一份提案。

```text
/openspec-apply-change add-max-length-option
```

Claude Code 先跑過原本的 5 個測試當基準，再照 `tasks.md` 的順序寫程式，做完一項就打勾。2 分 48 秒後，8 個任務全部完成。`npm test` 的 21 個測試全過，`openspec validate --strict` 也通過了。

![終端機實際輸出：Implementation complete，8/8 個任務完成，逐項說明 1.1 到 3.1 做了什麼，最後 npm test 的 21 個測試全過、openspec validate --strict 回報合法](term-applied.webp){: w="972" h="638" }
_apply 逐項回報 8 個任務（實際輸出）_

我用 Claude Code 的 acceptEdits 模式，改檔不用確認，但它每次跑 `npm test` 或 `node` 都要我按同意，整個 apply 按了十來次。在確認選單選 `Yes, and don’t ask again for: npm test *`，可以少按幾次。

21 個測試都過了，回報最後的「Things to know when reviewing」還是列了三件事要我注意。其中一件後來成了我的第二次改動。

如果傳給 `--max-length` 的數字大到轉成 `Infinity`，CLI 就會印出 stack trace（程式出錯時的呼叫紀錄）。設計文件把這類錯誤列在這次的範圍之外，所以 Claude Code 沒有修。

apply 不會 commit。我看過 diff 才自己 commit。

## archive 封存時，要不要同步主規格？

8 個任務都打勾後，我在 Claude Code 裡執行封存。

```text
/openspec-archive-change add-max-length-option
```

Claude Code 先確認 4 份文件和 8 個任務都已完成，接著讓我選擇怎麼封存。

- 選 **Sync now**，這 7 條需求就會寫進主規格，下次提案時可以接著改。
- 選 **Archive without syncing**，只會搬移資料夾。這個專案的 `openspec/specs/` 會繼續空著。

![終端機實際輸出：archive 確認 4 份文件和 8 個任務都完成，比對 delta 與主規格後，問要怎麼封存：立即同步（推薦）、封存但不同步、取消](term-archive-sync.webp){: w="972" h="761" }
_archive 先問要不要同步主規格（實際輸出）_

我選了同步。Claude Code 又問了一次，讓我確認是否允許使用 `openspec-sync-specs` 這個 skill。同步後，它用 `openspec validate --specs` 檢查主規格，再把這次改動的資料夾搬進 `changes/archive/`。封存花了 49 秒。

這時專案裡有兩份同名的 `spec.md`。`specs/` 底下是主規格，有 7 條需求、19 個情境。`changes/archive/` 底下則保留了這次的 delta。

第一次同步時，OpenSpec 只改了檔案開頭的標題，再把 `## ADDED Requirements` 換成 `## Requirements`。

```text
openspec/
├── specs/
│   └── post-filename/spec.md
└── changes/archive/
    └── 2026-12-20-add-max-length-option/
        ├── proposal.md
        ├── design.md
        ├── tasks.md
        └── specs/post-filename/spec.md
```

依[官方的審閱說明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/guides/review-the-plan.md#review-the-results)，archive 不會檢查測試結果。任務全都打了勾，也不代表測試全過。如果你要求測試全過才能發布，得在 CI 或發布流程裡另外設這道檢查。archive 也不會替你 commit。

## 第二次改動，用 `MODIFIED` 改寫其中一條需求

第一次實作留下的問題正好拿來試。我希望 `--max-length` 收到過大的數字時，跟收到其他無效值一樣，直接告訴我哪個參數有錯。

```text
/openspec-propose --max-length with a huge number like 1e400 digits crashes with a stack trace. It should fail with the same clean flag error as other bad values.
```

Claude Code 先重現了問題。數字長到 309 位時，就有可能溢位，轉成 `Infinity`。它問我，要只擋下會溢位的值，還是把上限訂在 JavaScript 的最大安全整數 2⁵³ − 1？

它還發現日期格式錯誤、標題不含英文字母或數字時，也會印出 stack trace，問我要不要一起修。

![終端機實際輸出：propose 回報另外找到兩個會印出 stack trace 的輸入，日期格式錯誤和沒有英數字的標題，問要不要一起修，推薦只修 --max-length](term-second-question.webp){: w="973" h="428" }
_它找到範圍外的問題，推薦先不修（實際輸出）_

兩題我都選了它推薦的答案。`--max-length` 只接受 1 到 9007199254740991 的整數，另外兩個問題則記在新的 `proposal.md` 裡，這次先不處理。

這次提案的「Modified Capabilities」直接點出主規格裡的「CLI rejects an invalid flag value」。第一次寫的這條需求原本只說要檢查正整數，現在得補上上限，還要明訂不能印出 stack trace。

在 `## MODIFIED Requirements` 底下，Claude Code 把這條需求完整寫了一遍，保留原來的 3 個情境。新增的 3 個情境分別測試上限值、比上限大 1 的數，以及 1 後面接 400 個零的數。

這次 apply 花了 54 秒，測試增加到 24 個。archive 花了 46 秒。從下面的 diff 可以看到，主規格只改了這一條。

```diff
@@ -89,7 +89,7 @@ The command-line tool SHALL accept a `--max-length <n>` flag, also written `--ma
 - **THEN** it prints `2026-12-20-5-tips.md` and exits with status 0
 
 ### Requirement: CLI rejects an invalid flag value
-When `--max-length` has no value, or its value is not a positive whole number, the command-line tool SHALL print an error that names `--max-length` to standard error, print no filename, and exit with a non-zero status.
+When `--max-length` has no value, or its value is not a whole number from 1 to 9007199254740991, the command-line tool SHALL print an error that names `--max-length` to standard error, print no filename, and exit with a non-zero status. It SHALL NOT print a stack trace for any value of the flag.
 
 #### Scenario: Non-numeric value
@@ -102,3 +102,15 @@ When `--max-length` has no value, or its value is not a positive whole number, t
 #### Scenario: Zero
 - **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 0`
 - **THEN** it prints an error naming `--max-length` to standard error, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Huge value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length <n>`, where `<n>` is `1` followed by 400 zeros
+- **THEN** it prints an error naming `--max-length` to standard error and no stack trace, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Just above the largest accepted value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 9007199254740992`
+- **THEN** it prints an error naming `--max-length` to standard error, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Largest accepted value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 9007199254740991`
+- **THEN** it prints `2026-12-20-hello-world.md` and exits with status 0
```

所以用 `openspec list --specs` 查，需求還是 7 條。多的是同一條需求底下的驗證情境。

```text
$ openspec list --specs
Specs:
  post-filename     requirements 7
```

想查 `--max-length` 現在接受哪些值，讀 `openspec/specs/post-filename/spec.md` 就夠了。想知道第一次為什麼沒處理溢位，則要回到 `openspec/changes/archive/`，那裡留著兩次改動各自的提案和設計。

## 和 Superpowers、mattpocock/skills 相比，下次要改哪份規格？

三套工具在規劃時都會先讀專案、問問題，再寫出計畫。OpenSpec 的 propose 和 Superpowers 也都會另外列出 AI 自己做的決定。等到同一條規則要改第二次，差別就出來了。

| 工具 | 第一次寫在哪裡 | 下次改同一條規則時 |
| --- | --- | --- |
| OpenSpec | 同步到主規格 | 更新原本的需求 |
| Superpowers | 以日期開頭的設計文件 | 再寫一份設計文件 |
| mattpocock/skills | 工作單或 Markdown 檔 | 再寫一份規格 |

Superpowers 把每次的設計放在 `docs/superpowers/specs/`。mattpocock/skills 的 `to-spec` 則依設定把規格發到工作追蹤工具，或寫成專案裡的 Markdown 檔。

用這兩套工具，想確認參數規則後來改成什麼樣子，得翻程式碼，或照日期比對幾份文件。這次用 OpenSpec，第二次 propose 就從主規格找到了要改的那一條。

測試已經描述了程式的行為，再留一份主規格，不就多了一份要維護的文件？我認為這點對了一半。

第一次 apply 就照規格裡的情境寫了 16 個測試。主規格讓我可以直接讀到用白話寫的規則，封存的提案和設計則留下每次改動的理由。不過，只要有人跳過 OpenSpec 直接改程式，主規格就可能跟不上，archive 也不會發現。

像 CLI 參數這種會反覆調整的規則，我會用 OpenSpec。只改一次就不再碰的小功能，直接請 AI 做就夠了。第一次改動光是跑 propose、apply 和 archive 就花了 6 分多鐘。

想試的話，挑一個之後還會再改的小功能。第一次封存時選擇同步，接著再提一次改動，看看 propose 能不能指出主規格裡要改的那一條。

## 常見問題

**OpenSpec 2.0 的 /opsx:propose 去哪了？**

2.0 拿掉了指令檔，同樣的工作改由 skill 做。在 Claude Code 輸入 /openspec-propose，在 Codex 輸入 $openspec-propose。1.x 的專案執行 openspec update，會刪掉舊的指令檔。

**既有專案要先把整個系統寫成規格嗎？**

不用。官方建議只替這次要改的行為寫規格。我實測的第一次改動只寫了新功能的 7 條需求，原本的檔名規則沒有補寫。

**OpenSpec 要付費嗎？**

不用。OpenSpec 是 MIT 授權的開源工具，花費只有 coding agent 本身的用量。

**OpenSpec 會傳資料出去嗎？**

CLI 預設會送匿名使用統計，只有指令名稱與版本，在 CI 裡自動停用。設定環境變數 OPENSPEC_TELEMETRY=0 或 DO_NOT_TRACK=1 就能關掉。

**skill 要裝在專案裡還是全域？**

2.1 起 openspec init 預設裝在全域。想讓 skill 的版本跟著 repo，隊友 clone 下來就能用，就加上 --scope project。

## 延伸閱讀

- [Superpowers 教學：v7 的安裝與完整流程，對照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)：規劃與實作由 hook 自動接手的另一套。
- [Compound Engineering 教學：plugin 安裝與「把學到的寫回去」那一步](/posts/compound-engineering-claude-code-tutorial/)：把修 bug 學到的事寫成筆記，可以和主規格並存。
- [mattpocock/skills 系列（3）：先找出缺口，再決定要寫規格還是拆工作單](/posts/mattpocock-skills-specs-work-breakdown/)：`to-spec` 怎麼把規格發到工作追蹤工具。
- [mattpocock/skills 與 pstack 比較：兩套 skill 該裝哪一套](/posts/mattpocock-skills-vs-pstack/)：另外兩套 skill 的對照。
- [Addy Osmani 的 agent-skills 教學：從 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：從 `SPEC.md` 開始的開發流程。
- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：給 coding agent 的專案規則寫在哪裡。
- [OpenSpec 的 Upgrade to 2.0](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)：1.x 專案怎麼升級。
