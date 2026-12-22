---
title: "Doufu 斗福：用 Claude Code 或 Codex 把照片做成新年斗方紅包"
description: "Doufu 是我做的 agent skill，能把人像、寵物、風景照或 Logo 做成農曆新年的斗方紅包圖。我用一張虎斑貓照片在 Claude Code 實測三種風格，看它怎麼依照片排版、自己抓出寫錯的字，以及一張要等多久。"
date: 2026-12-22 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, claude-code, codex, side-project, image-generation]
media_subpath: /assets/img/posts/doufu-doufang-red-envelope/
image:
  path: cover.webp
  alt: "一張貓照片做成三種斗方紅包，第一版的「未」像「末」，Doufu 自己退件重畫。"
mermaid: true
faq:
  - question: "Doufu 要付費嗎？"
    answer: "Doufu 本身免費，是採用 MIT 授權的開源 skill。我這次在 Claude Code 裡用 Codex 產圖，扣的是登入 Codex 那個帳號的額度。"
  - question: "一張圖要等多久？"
    answer: "我這次做了三張，從送出訊息到拿到成品，每張花了 8 到 15 分鐘。Codex 交圖前會自己改好幾版，第一張還被 Doufu 退回去改了一次，所以等得最久。"
  - question: "可以做下一個生肖的紅包嗎？"
    answer: "可以。跟 Doufu 說「明年春節要用」，或直接指定年份或生肖就好。Doufu 會查農曆，如果無法確認年份，就改用哪一年都適用的賀詞。"
  - question: "沒有裝 Codex 也能用嗎？"
    answer: "可以。如果沒有內建的圖像工具，也沒登入 Codex，Doufu 就會把完整的提示詞給你。把提示詞和照片一起貼到 ChatGPT 或其他支援參考圖的工具，就能產圖。"
---

我用同一張虎斑貓照片做了三款新年斗方紅包，第一張就被 Doufu 退件了，因為落款「丁未羊年」的「未」畫得像「末」。

我寫了一個叫「Doufu 斗福」的 agent skill，Claude Code 和 Codex 都能用。它會根據照片裡的姿勢和視線安排賀詞的位置，畫完再逐字檢查。

> 我在 2026-12-21（台北時間）用 macOS 實測 Doufu 1.2.0。當時用的是 Claude Code 2.1.353（Opus 5.5），產圖用 Codex CLI 0.179.0。
{: .prompt-info }

## Doufu 把一張照片做成菱形斗方

斗方是貼在門上或牆上的方形紅紙，常轉 45 度貼成菱形，上面寫「春」「福」或四字吉祥話。Doufu 做出來的是一張正方形的圖，米白底上有一張菱形紅紙，紙上是照片的主角、四字賀詞和小字落款。

人像、寵物、風景照或品牌 Logo 都可以拿來做斗方。Doufu 有 12 種風格，分成平面設計、繪畫與工藝、經典三組，你也可以直接說想畫成什麼樣子。賀詞和落款都用正體中文。

替家裡的貓做紅包圖，最花時間的是排版。拿這張照片來說，小貓側身望向左邊，四個大字要放在牠鼻尖前，還是頭頂上？

![實測用的照片：戴紅項圈的虎斑小貓側身站在欄杆上，望向左邊](cat-photo.webp){: w="600" h="400" }
_[虎斑小貓](https://commons.wikimedia.org/wiki/File:Young_tabby_cat_keeping_watch.jpg)由 W.carter 在 Wikimedia Commons 以 CC0 釋出。_

## 在 Claude Code 或 Codex 安裝 Doufu

如果你用 Claude Code，在對話裡輸入這兩行，從外掛市集安裝 Doufu。

```text
/plugin marketplace add justmaocom/doufu
/plugin install doufu@doufu
```

如果用 Codex，在終端機執行這兩行。

```bash
codex plugin marketplace add justmaocom/doufu
codex plugin add doufu@doufu
```

想一次替好幾個 agent 裝好 Doufu，可以用 skills CLI。

```bash
npx skills add justmaocom/doufu
```

Claude.ai 和 Claude Desktop 要把 skill 資料夾壓成 ZIP 上傳，步驟見 [Doufu 的 README](https://github.com/justmaocom/doufu/blob/v1.2.0/README.zh-TW.md)。

## 產圖時，照片會送到哪裡？

照片會交給圖像模型處理。Doufu 會照下面的順序找能用的產圖工具。

1. 執行環境有內建的圖像工具，就直接用它產圖。
2. 沒有內建工具，但 Codex CLI 已登入，就用 `codex exec` 把提示詞和照片交給 Codex。
3. 兩種工具都用不了，Doufu 就把完整的提示詞給你。你可以把提示詞和照片一起貼到 ChatGPT 或其他支援參考圖的工具。

我這次用 Claude Code，Doufu 找不到內建的圖像工具，就改用 Codex 產圖。這樣一來，照片和提示詞都會送到 OpenAI。如果你也打算用 Codex 產圖，可以先在終端機確認自己有沒有登入。

```bash
codex login status
```

看到 `Logged in using ChatGPT` 就表示已經登入了。產圖會用到這個帳號的額度。

如果照片裡有人，Doufu 會在產圖前請你確認每個人都同意。

圖像模型會重畫 Logo，成品可能跟原始檔有差異。品牌規範要求原樣使用 Logo 時，Doufu 就不適合。

## 風格、賀詞和落款，Doufu 只問你沒指定的部分

我把照片存成 `cat.jpg`，在放照片的資料夾裡開啟 Claude Code，輸入這句話。

```text
幫我把 cat.jpg 這張貓咪照片做成新年斗方紅包，要給明年春節用。
```

我說「明年春節」，Doufu 查了農曆，確認 2027 年 2 月 6 日是丁未羊年的大年初一。沒指定年份時，它預設用目前的農曆年。

Doufu 看過照片，先列出要保留的特徵，像是紅項圈和尾巴上一圈圈的斑紋。我沒指定風格、賀詞和落款，它就一次問完這三件事。

![Doufu 列出照片特徵，推薦字構海報，並提供三句賀詞與預設落款](doufu-ask.webp){: w="1111" h="938" }
_終端機畫面依 tmux 擷取的文字重繪_

小貓的側臉輪廓俐落，Doufu 推薦用字構海報，讓牠的鼻尖幾乎碰到字。三句賀詞裡，它把「前程似錦」排在第一，因為小貓正往前看。落款預設「丁未羊年 新春大吉」，也可以自己寫，最多 10 個字。

我另外用英文和簡中各問了一次。英文那次推薦留紅水墨，簡中那次和繁中一樣推薦字構海報，首選賀詞卻換成了「喜氣洋洋」。

三張成品都來自繁中那次對話。我回「都用推薦的」，Doufu 就寫好提示詞，交給 Codex 產圖。

## 「未」改對了，留白還差 3 px

大約 10 分鐘後，Codex 把第一版交給 Doufu。Doufu 逐一檢查文字、閱讀方向、小貓的特徵和版面，發現兩個問題。

- 落款「丁未羊年」的「未」，第一橫畫得和第二橫一樣長，看起來像「末」。
- 菱形的四個尖角離畫布邊緣只有 53～54 px。規定的留白是畫布邊長的 5%，這張原圖要留 63 px。

![左右對照兩版落款，左邊的「未」上下兩橫等長，右邊的第一橫較短](signature-fix.webp){: w="560" h="170" }
_左：第一版。右：重試後的第二版_

Doufu 只請 Codex 修這兩處，重試花了約 4 分鐘。第二版的「未」對了，尖角留白變成 66 px，比規定多 3 px。

Doufu 判斷，再修也很難剛好留 63 px，而且每修一次，貓毛就得重畫一次。所以它停在這一版，交圖時告訴我差了多少。

![字構海報成品：去背的小貓側身朝左，鼻尖對著白色粗黑體的「前程似錦」](poster.webp){: w="600" h="600" }
_字構海報，從送出到交件約 15 分鐘_

「前程似錦」分成兩欄直排，先讀右欄的「前程」，再讀左欄的「似錦」。小貓的鼻尖幾乎碰到字，跟 Doufu 一開始說的一樣。

用 `codex exec` 產圖時，成品會存成目前資料夾裡的 `doufu.png`。要留下這張海報，換風格前先把檔案改名，例如 `poster.png`，免得下一張蓋掉它。

## 換風格，構圖跟著換

第二張我選懷舊招牌，指定把字排成弧形。這次對話裡，2 號賀詞是「喜氣洋洋」。如果你的選項順序不同，也可以直接回覆那四個字。

```text
換成懷舊招牌，賀詞改用 2，讓字在貓的上方排成弧形。
```

「喜氣洋洋」排成一道弧線，第一個字「喜」就在貓耳上方。小貓還是朝左平視，這次牠眼前只剩一片紅。

![懷舊招牌成品：奶油色手繪字「喜氣洋洋」排成弧線浮在水粉畫的小貓上方](retro.webp){: w="600" h="600" }
_懷舊招牌，約 10 分鐘，Doufu 沒有退件_

海報上的小貓像是從照片裡剪下來的，這張則是水粉畫。Doufu 檢查時也提到，畫裡用奶油黃打亮貓毛，毛色比照片裡更暖，偏金棕色。

第三張我選提花織錦，因為 Doufu 一開始就提到這種風格適合呈現斑紋。繁中對話裡的 3 號賀詞是「三陽開泰」。

```text
再做一張提花織錦，賀詞用 3。
```

這次小貓畫得更大，占了畫面的上半部。牠腳下多了一條人字紋織帶，織帶上的箭頭跟牠一樣朝左。「三陽開泰」就橫排在織帶下方。

![提花織錦成品：紅色織紋底上的小貓，腳下一排朝左的人字紋，下方是米白色的「三陽開泰」](jacquard.webp){: w="600" h="600" }
_提花織錦，約 8 分鐘，Doufu 沒有退件_

Doufu 說這張的字、小貓和留白都沒問題，但有兩處跟提示詞寫的不一樣。織紋原本要在靠近賀詞的地方散開，露出紅底，結果整條織帶都一樣密。貓毛也像是一針一針繡上去的，沒畫出提花織錦那種成片的色塊。

這次它沒有自己重畫，只問我要不要修這兩處。

## Doufu 沒退件，Codex 怎麼還畫了 10 張？

Doufu 會請 Codex 先核對文字和構圖，有問題就修好再交圖。懷舊招牌那次，等 Doufu 看到第一版，Codex 已經畫了 10 張。

我數了 `~/.codex/generated_images/` 裡的檔案。字構海報那次，Codex 交回第一版之前就畫了 11 張，Doufu 退件後又畫了 4 張。

| 風格 | 賀詞 | 總耗時 | Codex 產圖張數 | Doufu 退件次數 |
| --- | --- | ---: | ---: | ---: |
| 字構海報 | 前程似錦 | 15 分鐘 | 15 張 | 1 次 |
| 懷舊招牌 | 喜氣洋洋 | 10 分鐘 | 10 張 | 0 次 |
| 提花織錦 | 三陽開泰 | 8 分鐘 | 5 張 | 0 次 |

我從送出訊息開始計時，拿到成品才停，退件重畫的時間也算在內。Doufu 的說明檔 `SKILL.md` 估計，跑一次 `codex exec` 要 2 到 5 分鐘。這次光是海報第一版就跑了約 10 分鐘。

## Doufu 怎麼決定要不要重畫？

使用者會想把祝賀詞放在斗方上，所以我讓圖像模型把字和主角一起畫。拿字構海報來說，提示詞裡除了要寫清楚小貓的鼻尖離字多近，還得指定「前程」在右欄、「似錦」在左欄。

我在 `SKILL.md` 裡規定不用程式碼畫圖、裁切或合成。主角類型、風格、賀詞與構圖的細節分在四份參考檔裡，agent 需要時才讀。

把字交給圖像模型畫，代價是它可能寫錯字。下圖是 `SKILL.md` 規定的產圖和檢查流程。

```mermaid
flowchart TD
  A[看照片挑特徵] --> B[只問還沒選的項目]
  B --> C[寫提示詞]
  C --> D[圖像模型產圖]
  D --> E{逐項檢查}
  E -->|合格| F[交件]
  E -->|不合格| G[只改出錯的地方]
  G -->|最多重試兩次| D
  E -->|重試兩次仍不合格| H[交最好的一張並說明]
  class F pass
  class H fail
```

照規則，任何一項沒過就該重試，最多兩次。這次 Doufu 為了「未」退件一次，卻接受了多出來的 3 px。至於提花織錦，它就直接問我要不要重畫。

這套檢查靠 agent 看圖讀字。這次它看出「未」的兩橫一樣長，但我不會因此就跳過自己的檢查。印出來或傳給長輩之前，先逐字看一次落款。

## 常見問題

**Doufu 要付費嗎？**

Doufu 本身免費，是採用 MIT 授權的開源 skill。我這次在 Claude Code 裡用 Codex 產圖，扣的是登入 Codex 那個帳號的額度。

**一張圖要等多久？**

我這次做了三張，從送出訊息到拿到成品，每張花了 8 到 15 分鐘。Codex 交圖前會自己改好幾版，第一張還被 Doufu 退回去改了一次，所以等得最久。

**可以做下一個生肖的紅包嗎？**

可以。跟 Doufu 說「明年春節要用」，或直接指定年份或生肖就好。Doufu 會查農曆，如果無法確認年份，就改用哪一年都適用的賀詞。

**沒有裝 Codex 也能用嗎？**

可以。如果沒有內建的圖像工具，也沒登入 Codex，Doufu 就會把完整的提示詞給你。把提示詞和照片一起貼到 ChatGPT 或其他支援參考圖的工具，就能產圖。

## 延伸閱讀

- [Doufu 的 GitHub repo](https://github.com/justmaocom/doufu)：12 種風格的範例圖與各平台的安裝方式
- [自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)：`SKILL.md` 與參考檔怎麼拆
- [npx skills add 教學：裝進 Claude Code、Codex 前先審查](/posts/npx-skills-add-install-review/)：一次裝進多個 agent
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：裝 plugin 前要看的檔案
- [Codex CLI 完整教學：沙箱、核准、rules、codex exec](/posts/codex-cli-complete-guide/)：Doufu 產圖時呼叫的 `codex exec`
