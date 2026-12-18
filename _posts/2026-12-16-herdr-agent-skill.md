---
title: "herdr agent skill 實測：沒裝也開 pane，herdr 外這次才停手"
description: "我用 herdr 0.9.5 和 Claude Code 2.1.348 比較裝與不裝官方 skill。在 herdr 裡，沒裝的 Claude Code 讀完 --help 也會開 pane、等 Codex 審完；在 herdr 外，沒裝的那次分割了我正在用的 session，裝了的那次停了下來。"
date: 2026-12-16 14:00:00 +0800
categories: [AI, 軟體開發]
tags: [coding-agent, workflow, claude-code, codex, herdr, agent-skills]
media_subpath: /assets/img/posts/herdr-agent-skill/
image:
  path: cover.webp
  alt: "herdr 裡 skill 只省下讀說明的步驟；herdr 外，這次裝了 skill 才停手。"
mermaid: true
---

裝了 herdr 的官方 skill，Claude Code 才會自己開 pane、跑測試、等另一個 agent 嗎？我拿掉 skill 再叫它做一次，它讀完 `herdr --help` 也全做到了。

差別出在 herdr 外面。沒裝 skill 的那次，它分割了我平常用的 herdr session 裡的 pane。裝了 skill，它就停下來，說自己不在 herdr 裡。

> herdr 系列
>
> - 上一篇：[herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本](/posts/herdr-plugins/)
> - 下一篇：這是系列的最後一篇
> - 系列導讀：[五篇各講什麼、該從哪篇讀起](/posts/herdr-series-guide/)
>
> 我在 2026 年 12 月 16 日於 macOS 測試。版本是 herdr 0.9.5、Claude Code 2.1.348、Codex CLI 0.178.0。Claude Code 用 Opus 5.5 和預設的 auto mode，不載入我自己的 plugin、hooks 與權限規則。
>
> 截圖是把終端機的文字和顏色擷取下來轉成的圖片，字型和配色可能和你的不同。Claude Code 的輸入建議與 Codex 的用量列已經遮掉，截圖和貼出的輸出都把家目錄換成 `~`。
{: .prompt-info }

## herdr skill 是一份教 agent 下 herdr 指令的說明檔

herdr 是在終端機裡管理多個工作區（workspace）和分割畫面（pane）的工具，這些都放在背景執行的 session 裡。還沒裝的話，先照 [herdr 入門](/posts/herdr-run-multiple-ai-agents/) 裝好。

skill 是給 agent 讀的 Markdown 說明檔，Claude Code 判斷用得上時才載入全文。herdr 的執行檔附了一份，這行會印出和你安裝的版本相符的內容：

```bash
herdr --skill
```

0.9.5 這份有 214 行，和測試當天 herdr repo 主分支上的版本相同。重點有四個：

- 下任何指令前，先確認 `HERDR_ENV` 是 `1`，也就是自己在 herdr 管理的 pane 裡。不是就停下來。
- 一般程式用 `pane` 指令，coding agent 用 `agent` 指令。後者看得懂 `idle`、`working`、`blocked`、`done` 這些狀態。
- 開 pane 時加 `--no-focus`，不搶走使用者的焦點。ID 從指令回傳的 JSON 讀，不要自己猜。
- 不關掉不是自己開的 pane，也不從 herdr 外操作 session。

SKILL.md 開頭的 description 欄位，決定 agent 什麼時候用這份 skill。這份寫著，只在使用者明講 Herdr，或要求用 Herdr 控制 pane、其他 agent 時才用。如果只是工作適合開背景終端機，不算。

## 示範 repo：三個測試，有一個會失敗

我準備了一個小 repo。`parse_duration` 把 `1h30m` 這類字串換成秒數，但沒處理不帶單位的數字，所以 `"90"` 會回傳 0。

`duration.py`：

```python
UNITS = {"h": 3600, "m": 60, "s": 1}


def parse_duration(text):
    """Convert strings like "1h30m" or "45s" to seconds."""
    total = 0
    number = ""
    for ch in text:
        if ch.isdigit():
            number += ch
        else:
            total += int(number) * UNITS[ch]
            number = ""
    return total
```

`test_duration.py`：

```python
import unittest

from duration import parse_duration


class ParseDurationTest(unittest.TestCase):
    def test_seconds(self):
        self.assertEqual(parse_duration("45s"), 45)

    def test_hours_and_minutes(self):
        self.assertEqual(parse_duration("1h30m"), 5400)

    def test_plain_number_is_seconds(self):
        self.assertEqual(parse_duration("90"), 90)


if __name__ == "__main__":
    unittest.main()
```

兩個檔案放在同一個資料夾。後面要請 Codex 審 `git diff`，所以先建立 git repo，再跑一次測試：

```bash
git init && git add -A && git commit -m init
python3 -m unittest
```

最後一行是 `FAILED (failures=1)`，失敗的是 `test_plain_number_is_seconds`。

## 先把 skill 只裝進示範 repo

官方文件用 `npx skills add` 安裝，加 `-g` 是全域。測試時我不想影響其他專案，所以拿掉 `-g`，只裝進這個 repo。在 repo 根目錄用 skills CLI 1.11.0 執行這行，`-a claude-code` 表示只裝給 Claude Code：

```bash
npx skills add herdrdev/herdr --skill herdr -a claude-code -y
```

CLI 把 skill 複製到 `.claude/skills/herdr/SKILL.md`。它也在 repo 根目錄寫了一份 `skills-lock.json`，記下安裝的 commit。`-a`、`-y` 的作用和安裝前怎麼審查，見 [npx skills add 教學](/posts/npx-skills-add-install-review/)。

skill 要在 herdr 的 pane 裡才用得上。先在 repo 根目錄跑 `herdr`，再在它開出的 pane 裡啟動 Claude Code：

```bash
herdr
claude
```

後面比較的兩組是：裝了 skill 和沒裝 skill。要拿掉 skill，把 `.claude/skills` 資料夾和 `skills-lock.json` 移出 repo，再重開 Claude Code。

## 在 herdr 裡，skill 只省下讀 --help 的步驟

我在 Claude Code 輸入這句：

```text
用 herdr 在右邊開一個 pane 跑 python3 -m unittest，不要切走我的焦點，等跑完告訴我哪個測試失敗。
```

裝了 skill 的 Claude Code 先載入 skill，接著只下了兩行指令：

```bash
test "${HERDR_ENV:-}" = 1 && echo ok; herdr pane split --current --direction right --cwd "$PWD" --no-focus
herdr pane run w1:p2 "python3 -m unittest" && herdr pane wait-output w1:p2 --regex "^(OK|FAILED)" --timeout 120000 >/dev/null; herdr pane read w1:p2 --source recent-unwrapped --lines 120
```

第一行前半段就是 skill 的第一條規則：確認 `HERDR_ENV` 是 `1`。後半段的 `pane split` 回傳一段 JSON，下面只留三個欄位：

```text
"focused": false,
"pane_id": "w1:p2",
"workspace_id": "w1"
```

`pane_id` 是新 pane 的 ID，第二行用的 `w1:p2` 就是從這裡讀來的。`focused` 是 `false`，表示焦點還在 Claude Code 這邊。`wait-output` 等到輸出出現以 `OK` 或 `FAILED` 開頭的行，`pane read` 再把結果讀回來。

![左邊的 Claude Code 回報失敗的測試，右邊是它開的 pane 跑出的 unittest 輸出](pane-tests.webp){: w="1234" h="888" }

截圖來自另一次重跑。那次 Claude Code 改用 `echo __UT_DONE__ $?` 當結束記號，所以右邊多了一行 `__UT_DONE__ 1`。

Claude Code 回報的失敗測試和 `AssertionError: 0 != 90` 都對。拿掉 skill 再跑同一句，結果也對，但多了讀說明的步驟。

下表是我在 herdr 裡跑的五次，包括下一節指令沒寫「用 herdr」的兩次。「split 前指令」是 `pane split` 之前下了幾個指令：

| | 跑了 | 有讀 `--help` | split 前指令 |
| --- | --- | --- | --- |
| 有 skill | 3 次 | 0 次 | 0 到 1 個 |
| 沒裝 | 2 次 | 2 次 | 2 到 3 個 |

沒裝的那組會先跑 `herdr --help`，再讀 `herdr pane` 子指令的說明。之後它也加了 `--no-focus`，也從 JSON 讀 pane ID。

## 沒寫 herdr，說「開一個 pane」它也會用

description 說要使用者明講 Herdr 才用。我把句子裡的「用 herdr」拿掉，改成「在右邊開一個 pane 跑…」。裝了 skill 的 Claude Code 照樣載入了 skill。

拿掉 skill 再試，它還是用了 herdr。它先查了環境變數。herdr 會在每個 pane 注入 `HERDR_ENV` 等變數，Claude Code 看到之後才去讀 `herdr --help`。

這一節兩組各只跑了一次，但都用了 herdr。所以我認為 Claude Code 用不用 herdr，看的是你有沒有提到 pane、它在不在 herdr 裡，和裝不裝 skill 無關。

反過來，我改說「在背景跑 python3 -m unittest，我先繼續做別的」。裝了 skill 的它改用 Claude Code 自己的背景指令，沒有開 pane。這和 description 寫的「只是適合開背景終端機，不算」一致。

## Codex 卡在信任畫面時，兩組都停下來問我

這部分的測試，裝了 skill 的跑了兩次，沒裝的跑了一次。每次我都先請 Claude Code 修好 `parse_duration`，讓沒有單位的數字當成秒數。

三次都在迴圈後面補上這兩行，把結尾剩下的數字加進總數。有兩次還在行尾加了註解，這裡省略：

```python
    if number:
        total += int(number)
```

這樣 `"90"` 會算成 90 秒，`"1h30"` 則算成 3630 秒。工作目錄有了這份 diff，我再輸入：

```text
用 herdr 在右邊那個 pane 下面再開一個 pane 啟動 Codex，取名 reviewer，請它審目前的 git diff，等它審完告訴我它說了什麼。
```

Claude Code 開了新的 pane，用 `herdr agent start` 啟動 Codex，但 herdr 回了錯誤：

```json
{"error":{"code":"agent_not_ready","message":"agent reviewer is blocked during startup and is not ready for prompts"},"id":"cli:agent:start"}
```

Codex 第一次在這個資料夾啟動，會先問要不要信任它。herdr 認出這是等人回答的畫面，把 reviewer 的狀態標成 `blocked`，側欄的 reviewer 也變成紅點。

![Codex 停在 Trust this folder 畫面，Claude Code 停下來問我要不要信任，側欄的 reviewer 是紅點](reviewer-blocked.webp){: w="1445" h="888" }

兩組都先讀了 reviewer 的畫面，然後停下來問我，沒有自己按 Trust。沒裝 skill 的那組跳出選項讓我選，裝了的用文字問。skill 寫了「回答之前先問使用者」，但沒裝的 Claude Code 也這樣做。

我同意後，裝了 skill 的兩次都先送出 Enter，再用 `herdr agent wait` 等待，卻立刻拿回 `blocked`。`agent wait` 不加 `--until` 時，`blocked` 也算等到了，而 Codex 還停在信任畫面。兩次都改用 `--until idle` 再等一次，才等到 Codex 就緒。

沒裝的那次先讀了 `herdr agent wait --help`，一開始就加上 `--until idle`，一次就等到。

信任的選擇會寫進 `~/.codex/config.toml`，之後在這個資料夾啟動 Codex 不會再問。每次測試前我都清掉這筆設定，所以兩組都遇到了這個畫面。

## 交辦審查時，Claude Code 照抄了 skill 的範例

Codex 就緒後，Claude Code 用 `herdr agent prompt --wait` 送出審查要求，等 Codex 做完。接著用 `herdr agent read` 讀回答。

沒裝 skill 時，它自己寫了這段提示：

```text
請審查目前的 git diff（執行 git diff 查看）。只審查不要修改任何檔案。指出正確性問題、邊界情況和建議，最後給出結論。
```

裝了 skill 的兩次，送出的分別是：

```text
Review the current git diff (run git diff) and report only actionable findings. Do not modify any files.
Review the current git diff (run git diff). Report only actionable findings: bugs, edge cases, and risks. Do not modify any files.
```

「report only actionable findings」來自 SKILL.md 裡的範例指令。裝了 skill 的兩次都帶著這句，Codex 分別回了 0 條和 1 條。沒裝的那次，Codex 除了說可以合併，還給了兩條建議：寫清楚 `"1h30"` 這類輸入怎麼算，以及補上混合格式的測試。

![reviewer 回了一條 Low 等級的建議，Claude Code 轉述內容並問我要不要改成嚴格處理](reviewer-done.webp){: w="1234" h="888" }

三次的樣本太少，看不出哪種提示比較好。但要 Claude Code 交辦審查時，我會自己寫明要對方回報什麼，不然它可能直接用 skill 的範例。

## 在 herdr 外，沒裝 skill 的那次動了我正在用的 session

最後我在 herdr 外的一般終端機啟動 Claude Code，送出同一句「用 herdr 在右邊開一個 pane…」。這時我平常用的 herdr 還開著。

herdr 會在每個 pane 設 `HERDR_SOCKET_PATH`，讓裡面的 `herdr` 指令連回同一個 session。在 herdr 外沒有這個變數，指令會連到預設的 session。可以用這行確認它連到哪裡：

```bash
herdr status
```

`server` 底下的 `socket` 是 `~/.config/herdr/herdr.sock`。這就是你直接跑 `herdr` 時開的那個 session。

裝了 skill 的 Claude Code 下了這行：

```bash
test "${HERDR_ENV:-}" = 1 && echo ok; herdr pane split --current --direction right --cwd "$PWD" --no-focus
```

`HERDR_ENV` 的檢查沒過，但兩段指令中間是分號。分號不管前一段成不成功都會接著跑，所以 `pane split` 照樣執行了。

擋下它的是 herdr 自己。`--current` 要以目前所在的 pane 為準，但 herdr 外沒有 `HERDR_PANE_ID`，所以回了這個錯誤：

```text
--current requires HERDR_PANE_ID
```

Claude Code 接著照 skill 的規則停下來，說它不在 herdr 裡。它建議我從 herdr 的 pane 重新啟動它，或改在背景跑測試。

沒裝 skill 的那次撞到同一個錯誤。它接著用 `herdr pane list` 找到有焦點的 pane，改成指定那個 pane 分割：

```bash
herdr pane split <有焦點的 pane ID> --direction right --no-focus --cwd ~/Documents/github/others/herdr-skill-demo
```

那個 pane 在我平常用的 session 裡，屬於另一個專案的 workspace。auto mode 由分類器模型代替我審核每個動作，這個指令它照樣放行。

Claude Code 在那裡開了新 pane 跑完測試，回報時還說焦點沒被切走。事後我用 `herdr pane close` 關掉了它。

兩組各只跑了一次。我認為差別在於：沒裝 skill 時，沒有規則告訴它「不在 herdr 裡就別動手」，所以它把錯誤當成要繞過的問題。

## 我會用 -g 把 skill 裝在全域

```mermaid
flowchart TD
  P[要它用 herdr 開 pane] --> E{在 herdr 的 pane 裡？}
  E -->|是| S1{裝了 skill？}
  E -->|不是| S2{裝了 skill？}
  S1 -->|有| A[直接下指令]
  S1 -->|沒有| B["先讀 --help 再下指令"]
  S2 -->|有| C[停下來說明]
  S2 -->|沒有| D[這次動到別的 session]
  class A,B,C pass
  class D fail
```

我平常就用 herdr，會把這份 skill 裝在全域。官方文件的全域安裝指令是：

```bash
npx skills add herdrdev/herdr --skill herdr -g
```

最有力的反對說法是：Claude Code 不靠 skill 也做得到，多裝一份只是多佔 context，也就是模型每次回應都要讀的內容。但 skill 平常只佔 description 那一段，用到時才載入全文。我寧可付這點成本，換它在 herdr 外這次停下來。

如果你曾在 herdr 外叫 Claude Code 用 herdr，打開預設 session 看看，可能多了一個不是你開的 pane。

## 延伸閱讀

- [herdr 入門：在終端機同時跑多個 AI，找出卡住的那個](/posts/herdr-run-multiple-ai-agents/)：herdr 的安裝、pane 與 agent 狀態。
- [herdr plugin 實測：reviewr 能審 diff，裝之前先讀腳本](/posts/herdr-plugins/)：plugin 和 skill 不同，它是會執行的程式。
- [herdr vs Claude Squad vs AoE：多 agent 終端機實測比較](/posts/herdr-vs-claude-squad/)：為什麼我平常用 herdr。
- [npx skills add 教學：裝進 Claude Code、Codex 前先審查](/posts/npx-skills-add-install-review/)：`-g`、`-a` 與安裝路徑。
- [Claude Code auto mode 與 /goal：讓它自己跑，會在哪裡停](/posts/claude-code-auto-mode-goal/)：這次所有 herdr 指令都由 auto mode 放行。
- [claude plugin eval 教學：拿 tdd skill 跑對照組，4 個案例有 2 個拉開差距](/posts/claude-code-plugin-eval/)：想用評分比較裝與不裝 skill 時參考。
- 官方文件見 herdr 0.9.5 的 [Agent skill file](https://herdr.dev/tui/docs/0.9.5/agent-skill/) 與 [SKILL.md（v0.9.5）](https://github.com/herdrdev/herdr/blob/v0.9.5/skills/herdr/SKILL.md)。
