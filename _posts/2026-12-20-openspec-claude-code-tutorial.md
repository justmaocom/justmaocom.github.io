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

Superpowers 和 mattpocock/skills 都會先寫規格再讓 AI 實作，那 OpenSpec 多做了什麼？我用 OpenSpec 2.4.1 在一個小專案連跑兩次改動，差別出在最後一步 archive。它把這次的規格合進 `openspec/specs/` 裡的主規格，下一次改動直接改寫其中的條目。

另外兩套的規格只描述一次改動，寫完就留在那次改動裡，不會合成一份。所以要判斷 OpenSpec 值不值得多走這一步，得先看你的專案會不會反覆改同一塊行為。

OpenSpec 是 Fission AI 開源的規格流程工具。它由一支 `openspec` CLI 和一組 skill 組成。裝好之後，coding agent（會自己改檔、跑指令的 AI）會先把每次改動寫成四份文件，再照其中的任務清單實作。

> 以 OpenSpec [v2.4.1](https://github.com/Fission-AI/OpenSpec/releases/tag/v2.4.1)（2026-12-12 發布）為準。我在 2026-12-20 用 Claude Code 2.1.353 搭配 Opus 5.5 實測。
{: .prompt-info }

## 2.0 起 `/opsx:` 指令改成 skill，名稱也換了

2.0 以前的 OpenSpec 教學都寫 `/opsx:propose`，OpenSpec repo 裡舊的 `docs/` 資料夾到現在也還這樣寫。2026-11-11 發布的 2.0 拿掉了這些指令檔，同樣的工作改由 skill 做。依[升級說明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)，對照如下：

- `/opsx:propose` → `openspec-propose`
- `/opsx:apply` → `openspec-apply-change`
- `/opsx:archive` → `openspec-archive-change`
- `/opsx:explore` → `openspec-explore`
- `/opsx:update` → `openspec-update-change`
- `/opsx:sync` → `openspec-sync-specs`

在 Claude Code 輸入 `/openspec-propose` 就能叫出 skill，在 Codex 則寫成 `$openspec-propose`。

skill 的位置也變了。2.0 只在 `.agents/skills/` 放一份，Claude Code 這類工具另外拿到指向它的連結。1.x 的專案執行 `openspec update` 就會換成新結構，但它會整個覆蓋內建的 skill 資料夾，你改過的內容要先存起來。

預設裝的 core 設定有 6 個流程：explore、propose、apply、update、sync、archive。再加上一個負責分派的 `openspec` skill，一共 7 個。

## 安裝時加上 `--scope project`，skill 才會留在 repo 裡

OpenSpec 的 npm 套件需要 Node.js 22.20 以上。我用 npm 安裝：

```bash
npm install -g @fission-ai/openspec@latest
```

接著在專案根目錄初始化。2.1 起 `openspec init` 預設把 skill 裝在全域的 `~/.agents/skills/`，這台電腦的每個專案都會用到。我想讓 skill 的版本跟著 repo、隊友 clone 下來就能用，所以加上 `--scope project`：

```bash
openspec init --scope project --tools claude
```

![終端機實際輸出：openspec init 建好結構，寫出 7 個 skill 到 .agents/skills/（也在 .claude/skills/），設定檔是 openspec/config.yaml，最後提示把 skillsScope: project 存進設定、要 commit 給隊友](term-init.webp){: w="885" h="596" }
_init 寫出 7 個 skill 與設定檔（實際輸出）_

這個選擇存在 `openspec/config.yaml`，commit 之後隊友執行 `openspec update` 就不會再被問一次。初始化完的結構如下：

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

OpenSpec 的 CLI 預設會送匿名使用統計，依 [README](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/README.md#other)，內容只有指令名稱與版本。不想送的話，在 shell 設定這個環境變數：

```bash
export OPENSPEC_TELEMETRY=0
```

## 一次改動走四步，規格最後合進 `openspec/specs/`

我用自己寫的小工具 `post-filename` 實測，它把文章標題和日期轉成 Jekyll 的文章檔名。例如 `Hello World!` 和 `2026-12-20` 會變成 `2026-12-20-hello-world.md`。它有一支 CLI 和 5 個測試，沒有任何相依套件。

這次要加的功能是 `maxLength`，讓很長的標題產生比較短的檔名。OpenSpec 把一次改動叫做 change，一個 change 會依序走過下面這幾步：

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

圖中的 delta 指這次改動對規格的增、刪、改，放在 change 資料夾裡。archive 把 delta 合進主規格，主規格因此一直描述程式目前的行為。

文中的終端機截圖是把錄下的畫面文字排成圖片。我拿掉了 Claude Code 的標頭、輸入框與狀態列，並讓它用英文回覆，其餘是原始輸出。

## propose：先問兩個問題，再寫出四份文件

在 Claude Code 輸入：

```text
/openspec-propose add a maxLength option so long titles give shorter filenames
```

它讀了 6 個檔案、跑了 2 個指令，然後問我兩件事：長度上限只算 slug（檔名中間由標題轉成的那段），還是整個檔名；CLI 要不要一起加參數。

![終端機實際輸出：propose 問 maxLength 要算什麼，選項一是只算 slug 並標為推薦，說明完整檔名最多是 maxLength 加 14 個字元；選項二是算整個檔名，15 以下的值會被拒絕](term-propose-question.webp){: w="973" h="497" }
_propose 先問長度上限要算哪一段（實際輸出）_

兩題我都選了它推薦的答案。2 分 38 秒後，它在 `openspec/changes/add-max-length-option/` 寫出四份文件，規格放在其中的 `specs/post-filename/` 底下：

| 檔案 | 行數 | 內容 |
| --- | --- | --- |
| `proposal.md` | 30 | 為什麼改、改什麼 |
| `spec.md` | 104 | 7 條需求 |
| `design.md` | 65 | 5 個技術決定 |
| `tasks.md` | 28 | 8 個任務 |

它的回報把我做的兩個選擇，和它自己決定的細節分開列。例如它決定自己寫參數解析，不用 Node 內建的 `util.parseArgs`，因為內建的會把 `"-5 Tips"` 這種開頭是減號的標題當成參數。

![終端機實際輸出：回報先列我選的兩項，再列它自己決定的行為：預設不限制、不拆開單字、不合法的值丟 TypeError、自己寫參數解析讓 -5 Tips 仍能當標題、slugify 不變，最後說明四個檔案各寫了什麼](term-proposed.webp){: w="971" h="820" }
_它自己決定的行為另外列出來，等我審閱（實際輸出）_

`spec.md` 裡每條需求用 SHALL 寫規則，底下用 WHEN、THEN 寫可以驗證的情境。這次的 delta 都是新增，所以放在 `## ADDED Requirements` 底下，其中一條是：

```markdown
### Requirement: Shortening keeps whole words
When the slug is longer than the limit, the builder SHALL keep the longest run of whole leading words that fits within the limit. A word SHALL NOT be split, and the shortened slug SHALL NOT end with a dash.

#### Scenario: Partial trailing word is dropped
- **WHEN** a filename is built from the title "Hello World!", the date "2026-12-20" and a maximum slug length of 10
- **THEN** the result is `2026-12-20-hello.md`
```

這個專案原本沒有任何規格，`proposal.md` 寫明這次只規範新的長度限制，沒有順手補寫既有的 slug 與日期規則。這和[官方對既有專案的建議](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs/existing-projects.md)一致：只替要改的行為寫規格，不要回頭補寫整個系統。官方的理由是，補寫的規格沒有改動推著它更新，很快就會過時。

審閱的順序照[快速入門](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/start/quickstart.md#step-4-apply)：先讀 `specs/`，判斷這些需求做到了能不能算完成；再看 `tasks.md` 有沒有剛好涵蓋規格。要修改的話，直接改檔案，或告訴 AI 哪裡不對，它會改寫文件。這次我讀完沒有改。

## apply：開新對話，照 `tasks.md` 一項一項打勾

快速入門建議 apply 開新的對話，讓實作從乾淨的上下文開始。我先執行 `/clear`，再輸入：

```text
/openspec-apply-change add-max-length-option
```

它先跑一次既有測試當基準，再照 `tasks.md` 的順序寫程式，每做完一項就把那項的方框打勾。2 分 48 秒後 8 個任務全部完成，測試從 5 個變成 21 個，`openspec validate --strict` 也通過。

![終端機實際輸出：Implementation complete，8/8 個任務完成，逐項說明 1.1 到 3.1 做了什麼，最後 npm test 的 21 個測試全過、openspec validate --strict 回報合法](term-applied.webp){: w="972" h="638" }
_apply 逐項回報 8 個任務（實際輸出）_

我用 Claude Code 的 acceptEdits 模式，改檔不用確認，但它每次跑 `npm test` 或 `node` 都要我按同意，整個 apply 按了十來次。在確認選單選 `Yes, and don’t ask again for: npm test *`，可以少按幾次。

回報最後有一段「Things to know when reviewing」，列出三件事要我注意。其中一件是缺口：`--max-length` 給一個幾百位數的值時，會變成 `Infinity`，最後印出 stack trace（程式出錯時的呼叫紀錄）。設計文件把這類錯誤列為不處理，所以它沒有修。

apply 不會 commit。我看過 diff 才自己 commit。

## archive：把 delta 合進主規格，再把 change 收進 archive

所有任務打勾之後，輸入：

```text
/openspec-archive-change add-max-length-option
```

它先確認 4 份文件與 8 個任務都完成，再問要不要把 delta 同步進主規格。選第二項會只搬資料夾，`openspec/specs/` 維持空的。

![終端機實際輸出：archive 確認 4 份文件和 8 個任務都完成，比對 delta 與主規格後，問要怎麼封存：立即同步（推薦）、封存但不同步、取消](term-archive-sync.webp){: w="972" h="761" }
_archive 先問要不要同步主規格（實際輸出）_

我選了同步。它接著叫出另一個 skill `openspec-sync-specs`，Claude Code 因此跳出一次確認，問要不要讓它使用這個 skill。同步完，它用 `openspec validate --specs` 檢查，再把 change 資料夾搬進 archive，花了 49 秒。

主規格的內容就是 delta，只改了檔案開頭的標題，並把 `## ADDED Requirements` 改成 `## Requirements`。它共有 7 條需求、19 個情境，`openspec/` 變成這樣：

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

依[官方的審閱說明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/guides/review-the-plan.md#review-the-results)，archive 不會檢查測試有沒有通過，任務打勾也不代表測試真的過了。要以測試結果為準，得在 CI 或發布流程裡另外擋。archive 同樣不會 commit。

## 第二次改動：MODIFIED 只改寫主規格裡的一條

主規格有了內容，下一次改動才看得出累積的效果。我拿 apply 回報的那個缺口提一個新改動：

```text
/openspec-propose --max-length with a huge number like 1e400 digits crashes with a stack trace. It should fail with the same clean flag error as other bad values.
```

它先重現問題：309 位數以上的值會變成 `Infinity`。接著問兩題。第一題是上限要設在 2^53−1，還是只擋會溢位的值。第二題提到它另外找到兩個也會印出 stack trace 的輸入，問要不要一起修。

![終端機實際輸出：propose 回報另外找到兩個會印出 stack trace 的輸入，日期格式錯誤和沒有英數字的標題，問要不要一起修，推薦只修 --max-length](term-second-question.webp){: w="973" h="428" }
_它找到範圍外的問題，推薦先不修（實際輸出）_

兩題我都選推薦的答案，新的 `proposal.md` 因此把另外兩個問題列為不處理。

提案的「Modified Capabilities」寫明，要改的是既有需求「CLI rejects an invalid flag value」。它能指出這一條，是因為主規格已經有了。

這次的 delta 放在 `## MODIFIED Requirements` 底下。它把整條需求重寫一遍，原本的 3 個情境照抄，再加 3 個新的。apply 花了 54 秒，測試變成 24 個。archive 花了 46 秒，主規格只改了這一條：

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

需求數量還是 7 條：

```text
$ openspec list --specs
Specs:
  post-filename     requirements 7
```

兩次改動的提案與設計都留在 `changes/archive/`，各自記下當時為什麼這樣改。程式現在的行為只要讀 `openspec/specs/` 這一份。

## 和 Superpowers、mattpocock/skills 比：差在規格寫完之後

規劃那一步三套很像，都會先讀 repo、問問題，再寫出計畫。OpenSpec 的 propose 也和 Superpowers 一樣，會把自己決定的細節另外列出來。差別在規格寫完之後放在哪裡：

| | 規格放哪 | 下次改動 |
| --- | --- | --- |
| OpenSpec | 主規格 | 改同一份 |
| Superpowers | 每次一份 | 再寫一份 |
| mattpocock | issue 或檔案 | 再寫一份 |

表上的 mattpocock 指 mattpocock/skills。Superpowers 把設計寫成 `docs/superpowers/specs/` 底下以日期開頭的檔案，一次改動一份。mattpocock/skills 的 `to-spec` 把規格發到工作追蹤工具，或依設定寫成專案資料夾裡的 Markdown 檔。

這兩套要知道程式目前的行為，得讀程式碼，或依日期翻好幾份文件。OpenSpec 的主規格就是答案，第二次 propose 也直接從它找出要改哪一條。

最有力的反對說法是：測試已經描述了行為，主規格只是多一份要同步的文件。我認為這點對了一半。

這次 apply 照規格裡的情境寫了 16 個測試，規格多出來的是用白話寫的規則，以及 archive 裡每次改動的理由。但只要有人跳過 OpenSpec 直接改程式，主規格就會落後，archive 也不會發現。

會反覆修改同一塊行為的專案，例如 CLI 工具的參數規則，我會用 OpenSpec。只改一次就不再碰的小功能，直接請 AI 做就夠了，因為這次第一個改動光是三步就花了 6 分多鐘。

想試的話，挑一個之後還會再改的小功能，跑完 archive 再提第二個改動。看 propose 有沒有指出要改主規格的哪一條，就知道規格有沒有在累積。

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
- [mattpocock/skills 系列（3）：先找出缺口，再決定要寫規格還是拆工作單](/posts/mattpocock-skills-specs-work-breakdown/)：`to-spec` 怎麼把規格發到工作追蹤工具。
- [mattpocock/skills 與 pstack 比較：兩套 skill 該裝哪一套](/posts/mattpocock-skills-vs-pstack/)：另外兩套 skill 的對照。
- [Addy Osmani 的 agent-skills 教學：從 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：從 `SPEC.md` 開始的開發流程。
- [AGENTS.md 怎麼寫：讓 Coding Agent 讀懂你的專案規則](/posts/agents-md-project-rules-for-coding-agents/)：給 coding agent 的專案規則寫在哪裡。
- [OpenSpec 的 Upgrade to 2.0](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)：1.x 專案怎麼升級。
