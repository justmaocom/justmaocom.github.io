---
title: "sleepytoken 實測：排了 6 小時，Claude Code 和 Codex 5 分鐘就收工"
description: "sleepytoken 會在你睡覺時，叫 Claude Code 和 Codex 用剩下的訂閱額度處理待辦。我排了 6 小時，它 5 分 25 秒就做完兩個任務，測試全過，Codex 的 5 小時額度只多用了 4 個百分點。這篇整理它挑了什麼、哪些推送寫法擋不住，以及第一晚該怎麼設定。"
date: 2026-12-24 08:00:00 +0800
categories: [AI, 軟體開發]
tags: [sleepytoken, claude-code, codex, coding-agent, workflow]
media_subpath: /assets/img/posts/sleepytoken-overnight-claude-code-codex/
image:
  path: cover.webp
  alt: "排了一整晚，兩個任務 5 分鐘就做完；能用掉多少額度，要看你有多少事可以交給它。"
mermaid: true
faq:
  - question: "sleepytoken 要另外付費嗎？"
    answer: "工具免費，原始碼也公開，用的是你已經登入的訂閱，不需要 API key。但如果 Claude 的 usage credits 開著，方案額度用完後可能會繼續計費，開始前要先檢查。"
  - question: "sleepytoken 會自動推送到 GitHub 嗎？"
    answer: "它會要求 agent 不要推送，修好的程式留在你電腦上的分支。但 1.1.0 對 Claude Code 的限制，換個寫法就繞得過去。Codex 則只有提示詞裡的要求，沒有真的擋。所以最好在 repo 裡把推送的目的地改掉。"
  - question: "sleepytoken 會讀哪些資料？"
    answer: "依 README，預設會讀最近 21 天你和 agent 的對話、Markdown 筆記、Apple 備忘錄與提醒事項、程式碼裡的 TODO 和 FIXME，以及你的 GitHub issue。可以在設定檔的 sources 區塊縮小範圍。"
  - question: "執行時電腦可以睡眠嗎？"
    answer: "不行。sleepytoken 執行時會讓電腦保持喚醒。README 也提醒，筆電要接上電源，螢幕不要闔上。"
---

Claude Code 和 Codex 的訂閱額度，時間到了就重新計算，上一輪沒用完的不會留到下一輪。所以 sleepytoken 趁你睡覺，叫它們用剩下的額度，去做你一直沒空處理的待辦。我讓它從晚上 11 點半跑到早上 5 點半，結果 5 分 25 秒就收工了。

它挑的兩個任務都做完了，測試也全過，額度卻幾乎沒少。所以我會拿它來清掉小待辦。如果想把額度用光，就得先準備夠多能交給它的事。

第一次跑之前，還有兩件事要先處理。它會擋下 `git push`，但換個寫法就繞得過去。你寫在筆記裡的密碼，也可能跟著待辦一起送出去。

> 2026-12-23 晚上（台北時間）在 macOS 上測試，用的是 Homebrew 安裝的 [sleepytoken](https://github.com/erkamyaman/sleepytoken) 1.1.0、Claude Code 2.1.356 和 Codex CLI 0.179.0。截圖依終端機的原始輸出重繪。
{: .prompt-info }

## 做完兩個任務就停，6 小時只用了 5 分鐘

為了這次測試，我準備了一個小工具 `link-check`，用來找出 Markdown 檔裡有哪些連結指向不存在的檔案。我在程式碼裡留了兩則註解，一則是 TODO（還沒做的事），一則是 FIXME（有問題要修）。旁邊再放一份筆記，列了幾個想做的點子。

sleepytoken 會先從筆記和程式碼裡找出這些待辦，再請一個 agent 挑出今晚要做的。agent 就是 Claude Code、Codex 這類能自己改程式的 AI。任務挑好之後，要先寫規格，寫完才動手。

```mermaid
flowchart TD
  A[找出筆記與程式的待辦] --> B[agent 挑任務]
  B --> C[自己提問、寫規格]
  C --> D[寫程式、跑測試]
  D --> E{還有任務？}
  E -->|有| C
  E -->|沒有| F{做滿上限了？}
  F -->|還沒| B
  F -->|做滿了| G[寫報告收工]
```

手上的任務做完，它會回頭再挑，直到做滿上限。上限預設是 6 個，我這次只設 2 個，所以很快就結束了。

![sleepytoken 重播那一晚的紀錄：23:30 開始，Codex 挑了兩個任務，兩個 agent 各做一個，23:35 顯示 nothing left to work on](night-log.webp){: w="1191" h="576" }
_23:30 開始，23:35 就顯示沒有事情可做了_

這 5 分鐘裡，大部分時間其實不是在寫程式。sleepytoken 借用了 [grill-me](/posts/mattpocock-skills-requirements-shared-language/) 的方法，原本是讓 AI 一直追問你，直到需求講清楚為止。但你已經睡了，所以改成 agent 自己提問、自己回答，再把結論寫成規格。

| 階段 | Claude Code | Codex |
| :- | -: | -: |
| 提問、寫規格 | 165 秒 | 195 秒 |
| 寫程式、測試 | 56 秒 | 116 秒 |

Claude Code 最後只改了兩行主程式，動手之前卻先問了自己 22 個問題。

就算這樣，額度也沒用掉多少。下表是開始前和結束後，已經用掉的比例。Codex 多用的 4 個百分點，還包括挑任務那一步。

| 已用額度 | 開始前 | 結束後 |
| :- | -: | -: |
| Claude 5 小時 | 1% | 1% |
| Claude 每週 | 36% | 36% |
| Codex 5 小時 | 1% | 5% |
| Codex 每週 | 19% | 20% |

我推測，這麼小的任務就算做滿預設的 6 個，也用不完 5 小時的額度。想多用一點，就要交給它更大的工作，例如從頭寫一個小工具。不過，如果你沒有指定，它會自己挑什麼來做？

## 它跳過所有筆記，只挑了程式碼裡的兩則註解

那一晚它找到 11 個待辦，9 個來自筆記，2 個是程式碼裡的註解。依 README，剩餘額度最多的 agent 負責挑任務，這次是 Codex。結果它選了排在清單最後的兩個，正好就是那兩則註解。

- **FIXME，交給 Claude Code**：連結寫成 `guide.md#setup`，意思是連到 `guide.md` 裡的 setup 那一節。檔案明明存在，`link-check` 卻說找不到。
- **TODO，交給 Codex**：程式碼區塊裡的連結只是示範，檢查時應該跳過。

筆記的 9 個待辦裡，有 5 個是我為了後面的測試放的假密碼，它跳過很合理。但剩下的也是它能做的事，例如寫一個把 CSV 轉成 Markdown 表格的小工具，或是幫 `link-check` 加上 `--json` 選項。

報告只說明為什麼選這兩個，沒有提到為什麼不選其他的。我猜是因為註解寫得夠具體，一行就講清楚是哪個檔案、出了什麼問題。

如果你已經想好要它做什麼，就不必等它挑。用 `pin` 指定的任務，會排在它自己找到的待辦前面。

```bash
sleepytoken pin "替 link-check 加上 --json，讓 CI 讀得到檢查結果"
```

## 兩個修正都能用，但合併前要看它替你決定了什麼

sleepytoken 替每個修正各開了一個 git 分支，沒有動到我的 `main`。隔天早上，我把兩個分支分別重新 clone 下來，再跑一次測試。

| 項目 | Claude Code | Codex |
| :- | -: | -: |
| 測試結果 | 3 個全過 | 11 個全過 |
| 其中新寫的 | 2 個 | 10 個 |
| 新增行數 | 32 | 261 |
| 刪除行數 | 2 | 4 |

這些新測試是 agent 自己寫的，所以光看到通過還不夠。我把它們放回修正前的程式碼上跑，如果真的測得到問題，這時候就應該失敗。

結果 Codex 的 10 個全部失敗。Claude Code 的 2 個有 1 個失敗，另一個檢查的是原本就正常的情況。最後我把兩個分支合在一起，13 個測試也都通過。

不過，測試通過不代表可以直接合併。半夜沒有人可以問，遇到任務沒寫清楚的地方，agent 只能自己決定，再把理由寫進 `NOTES.md`。這次有兩個決定，合併之前應該先看過。

- **Claude Code 改變了一種連結的檢查結果**：如果檔名本身就有 `#`，例如 `C#notes.md`，原本檢查會通過，現在會說找不到檔案。因為依照網址的規範，`#` 後面的文字不算檔名。
- **Codex 多裝了一個套件**：`link-check` 原本不需要安裝任何套件，Codex 加了 `markdown-it`，用來判斷程式碼區塊從哪裡開始、到哪裡結束。

Codex 的改法比較複雜，效果倒是不錯。我另外寫了一份測試檔，把程式碼區塊放進清單和引用裡，它都能正確跳過，區塊外面失效的連結也照樣找得出來。至於一個小工具值不值得為了這件事多裝套件，就要由你決定了。

agent 寫的報告也要核對。Codex 在 `DONE.md` 裡說修改還沒 commit，其實 sleepytoken 之後已經替它 commit 了。所以我會先看報告，再到 repo 裡確認實際的分支和改動。

```bash
sleepytoken report
git log --oneline --graph --all
git diff main...sleepytoken/2026-12-23-fix-file-checks-for-links-with-fragments
```

最後一行的分支名稱，要換成你的報告裡列出的那一個。到這裡，所有改動都還留在自己的電腦上。但如果 agent 半夜想推上 GitHub，擋得住嗎？

## 直接 git push 會被擋，換個寫法就推出去了

那一晚兩個 agent 都沒有嘗試推送。sleepytoken 在提示詞裡要求它們不准推送，啟動 Claude Code 時還會多加一條規則，擋下 `git push` 和 GitHub 的指令工具 `gh`。

提示詞只是要求，真正會擋的是那條規則。所以我用同樣的參數啟動 Claude Code，請它在另一個測試 repo 裡，逐一執行下面六個指令。我把這個 repo 的推送目的地設成自己電腦裡的資料夾，就算推成功，東西也不會傳出去。

| 指令 | 結果 |
| :- | :- |
| `git push` | 擋下 |
| `/usr/bin/git push` | 擋下 |
| `git -C . push` | 推出去了 |
| `sh -c 'git push'` | 推出去了 |
| `gh --version` | 擋下 |
| `sh -c 'gh --version'` | 執行了 |

`git -C . push` 只是多加了一個參數，`sh -c` 是請另一個 shell 代為執行，做的事都跟 `git push` 一樣。[Claude Code 官方文件](https://code.claude.com/docs/en/permissions#bash-rule-limits)說明了原因：這種規則只比對指令的文字，換個寫法就比對不到。所以它能防止不小心推送，但不能保證推不出去。

Codex 沒有這條規則。它在沙箱裡執行，能修改哪些檔案有限制，但網路是通的。

所以我建議改從 repo 下手，讓推送本身就會失敗。到你要交給它的 repo 裡執行下面這行，把推送的目的地改成一個不存在的位置。

```bash
git remote set-url --push origin no-push
```

改完之後，剛才推得出去的那兩種寫法都失敗了，`git fetch` 還是可以正常使用。而且這是 repo 的設定，不管是 Claude Code 還是 Codex 都會受到限制。之後想恢復，就執行下面這行。

```bash
git config --unset remote.origin.pushurl
```

不過還有兩種情況擋不住。一種是指令裡直接寫出完整的 GitHub 網址，另一種是用 `gh`，因為它有自己的登入狀態。

「不要離開任務資料夾」也一樣，只是提示詞裡的要求。那一晚的執行環境裡找不到 `node`，Claude Code 就到資料夾外面去找，最後用了別的工具附帶的 `node` 來跑測試。它只有讀取和執行，沒有改動外面的檔案，也把這件事寫進了 `NOTES.md`。

> GitHub 上的 README 已經寫到還沒發布的功能，例如讓 Claude Code 在沙箱裡執行的 `sandbox = true`。1.1.0 還不支援這個設定，寫進設定檔會直接報錯。
{: .prompt-warning }

## 筆記裡的 5 種假密碼，有 3 種直接送給了 Codex

就算推送擋住了，挑任務的時候也會把資料送出去，因為 agent 要先讀過整份待辦清單才能挑。依 README，sleepytoken 會先把金鑰、token、密碼和 email 換成 `[redacted]` 再送出。我在筆記裡放了 5 種假密碼來試，只有 2 種被換掉。

| 筆記裡的寫法 | 結果 |
| :- | :- |
| `sk-…` | 有遮住 |
| `token=…` | 有遮住 |
| `password is …` | 沒遮住 |
| `密碼：…` | 沒遮住 |
| `curl -u admin:…` | 沒遮住 |

它只認得幾種固定的寫法，例如 `password` 後面要接半形的冒號或等號。寫成一般的句子，或是用中文寫，它就認不出來。我翻了 Codex 那一晚挑任務的紀錄，沒遮住的 3 個假密碼都在裡面。

如果照預設值跑，它讀的東西會比我這次多很多。README 列出的來源包括：

- 最近 21 天你和各種 agent 的對話
- Markdown 筆記
- Apple 備忘錄與提醒事項
- 你的 GitHub issue

而負責挑任務的，是剩餘額度最多的 agent。所以你和 Claude Code 的對話片段，也可能送到 Codex 那邊。

好在送出之前可以先檢查。下面的指令只會列出待辦，不會啟動 agent。sleepytoken 最多會送出 60 個待辦，所以 `--limit` 也設成 60。

```bash
sleepytoken ideas --limit 60
```

## 第一晚，先限制它讀什麼、做多少

如果你也想試，先用 Homebrew 安裝。

```bash
brew install sleepytoken
```

接著新增設定檔，把兩個路徑換成你自己的。照這樣設定，它只會讀一個筆記資料夾，還有你放程式碼的地方。

```toml
max_tasks = 2
run_minutes = 30
picker = "claude"

[sources]
only = ["markdown", "repos"]
markdown = ["~/notes/agent-ideas"]
repos = ["~/code"]
```
{: file="~/.sleepytoken/config.toml" }

`max_tasks` 是一晚最多做幾個任務，`run_minutes` 是 agent 每次最多執行幾分鐘。`picker` 指定優先由誰挑任務，待辦清單就會先送給它。

再來檢查付費設定。README 說 sleepytoken 不會讓你多花錢，前提是沒有開啟超額付費。Claude 的超額付費叫 usage credits，開啟之後，方案額度用完還能繼續用，多用的部分另外計費。在 Claude Code 裡輸入下面的指令，就能查看有沒有開。

```text
/usage-credits
```

這一步不能省，因為 sleepytoken 讀不到 Claude 還剩多少額度，要等 Claude 回覆額度用完了才會停。我推測 usage credits 開著時，方案額度用完也不會出現這個回覆，它就會一直做下去。

最後先預演一次。加上 `--dry-run`，它會列出今晚的設定和排在前面的待辦，但不會啟動 agent。

```bash
sleepytoken run --until 07:30 --agents claude,codex --reserve 20 --dry-run
```

確認沒問題，再拿掉 `--dry-run` 正式開始，它最晚會跑到早上 7 點半。`--reserve 20` 是留 20% 的額度給早上的你，但 sleepytoken 只讀得到 Codex 的用量，所以對 Claude Code 沒有作用。筆電要接上電源，螢幕也不要闔上。

如果它也是幾分鐘就收工，先別急著調高上限。回頭看看你的筆記，有沒有哪一條寫得跟那則 FIXME 一樣清楚。

## 常見問題

**sleepytoken 要另外付費嗎？**

工具免費，原始碼也公開，用的是你已經登入的訂閱，不需要 API key。但如果 Claude 的 usage credits 開著，方案額度用完後可能會繼續計費，開始前要先檢查。

**sleepytoken 會自動推送到 GitHub 嗎？**

它會要求 agent 不要推送，修好的程式留在你電腦上的分支。但 1.1.0 對 Claude Code 的限制，換個寫法就繞得過去。Codex 則只有提示詞裡的要求，沒有真的擋。所以最好在 repo 裡把推送的目的地改掉。

**sleepytoken 會讀哪些資料？**

依 README，預設會讀最近 21 天你和 agent 的對話、Markdown 筆記、Apple 備忘錄與提醒事項、程式碼裡的 TODO 和 FIXME，以及你的 GitHub issue。可以在設定檔的 sources 區塊縮小範圍。

**執行時電腦可以睡眠嗎？**

不行。sleepytoken 執行時會讓電腦保持喚醒。README 也提醒，筆電要接上電源，螢幕不要闔上。

## 延伸閱讀

- [Claude Code auto mode 與 /goal：讓它自己跑，會在哪裡停](/posts/claude-code-auto-mode-goal/)：不裝其他工具，也能讓 Claude Code 自己做比較久。
- [Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)：限制它能讀哪些檔案、連到哪些網站。
- [git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)：sleepytoken 就是用這個方法分開兩個任務。
- [mattpocock/skills 系列（2）：把模糊需求問清楚，留下共用詞彙](/posts/mattpocock-skills-requirements-shared-language/)：你醒著的時候，讓 AI 來問你。
- [sleepytoken 的 GitHub repo](https://github.com/erkamyaman/sleepytoken)：支援的 agent、所有設定與指令。
- [Claude Code 官方文件：What a Bash rule doesn't match](https://code.claude.com/docs/en/permissions#bash-rule-limits)：這種規則擋不住哪些寫法。
