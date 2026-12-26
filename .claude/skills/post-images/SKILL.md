---
name: post-images
description: 本站文章封面與文內插圖的風格規則與製作流程。先讀懂文章，用繪圖模型畫無字插畫，再用 HTML 範本排三語文字、輸出 WebP，最後填好三個語系的 front matter。文章寫完要配圖、要畫或重畫封面（cover、og:image）或插圖（figure、illustration），或要查封面與插圖的風格、配色、版面規則時使用。替截圖加上漸層背景與視窗外框時也用它。
---

# 文章封面與插圖

這份 skill 規定文章封面與文內插圖怎麼畫。先讀完規則，再照最後的「製作流程」做。

一張圖由兩層組成：

- **插畫**：繪圖模型畫的無字插畫，用在封面右側、概念圖與情境圖。三個語系共用同一張。
- **文字**：HTML 範本排的標題、說明與膠囊，三個語系各一張。範本負責字型與版面檢查。

繪圖模型常把字畫錯，三個語系也對不齊，所以插畫裡一個字都不放。繪圖模型用 Codex CLI 的圖片產生工具，提示詞會經 Codex 送到 OpenAI。

文字欄、配色與字型以 Claude Code 完整教學（`_posts/2026-11-29-claude-code-complete-guide.md`）為準。米白底、低飽和配色，和網站的社群預覽圖 `assets/img/social-preview.png` 同一個調性（原始檔是 `.claude/skills/post-images/templates/social-preview.html`，輸出指令在檔頭）。動手前用 Read 看一次範例：

- 封面：`assets/img/posts/claude-code-complete-guide/cover.webp`
- 插圖：`assets/img/posts/claude-code-complete-guide/hook-timing.webp`

範例比這份規則早做。封面右側是 SVG 方塊，不是插畫，事實膠囊的色點順序也不同。兩者不同時，以這份 skill 和範本為準。

範本與腳本和這份 skill 放在同一個資料夾，下面的路徑都從 repository 根目錄算起：

- `.claude/skills/post-images/templates/cover.html`：封面範本。同資料夾的 `art.png` 是範例插畫
- `.claude/skills/post-images/templates/figure.html`：插圖範本
- `.claude/skills/post-images/scripts/generate-art.sh`：用繪圖模型畫插畫並去背
- `.claude/skills/post-images/scripts/render-image.sh`：輸出三語 WebP
- `.claude/skills/post-images/scripts/frame-screenshot.sh`：替截圖加上漸層背景與視窗外框

圖片格式、`image` 欄位與 `alt` 的寫法見 `docs/chirpy-post-authoring.md` 的「圖片與媒體」。圖上文字的簡中與英文用詞見 `docs/translation-guide.md`。

## 先讀懂文章

畫任何一張圖之前，先讀完整篇文章，回答這五個問題：

1. 文章解決什麼問題？
2. 作者的核心觀點是什麼？
3. 文章談到哪些技術概念或機制？
4. 哪些概念適合變成視覺隱喻？
5. 文章原本的圖各想說明什麼？

畫面取自這篇文章獨有的觀點、問題、差異與機制。一張圖換到別篇文章也能用，代表它只畫了標題。

## 哪些圖要畫

| 種類 | 用途 | 怎麼畫 |
| --- | --- | --- |
| 封面 `cover.webp` | 整篇的結論。也是 `og:image` 與首頁卡片的縮圖 | 封面範本排文字，右側放插畫 |
| 概念圖 | 用視覺隱喻說明一個抽象概念 | 插圖範本，主體放插畫 |
| 情境圖 | 讀者會遇到的問題或流程 | 插圖範本，主體放插畫 |
| 比較圖 | 兩種以上做法、工具或架構的差異 | 插圖範本的卡片元件 |
| 技術圖 | 架構、流程、資料流 | 只有節點和箭頭時用 Mermaid，成功與失敗的結果節點用 `class` 上色。要並排、畫出失敗後退回的路徑，或強調其中一格時，用插圖範本的卡片元件 |
| 截圖、終端機畫面、測試證據 | 讓讀者看真實的介面或輸出 | 照實擷取，不換成繪圖模型的圖，再加上外框，見「截圖」 |

- 比較圖與技術圖上的每個名稱都要準確，所以由範本排字，不交給繪圖模型。
- Mermaid 的文字寫在 Markdown 裡，跟著各語系的文章走，不必畫三張。顏色由 `assets/js/mermaid-render.js` 決定，寫法見 `docs/post-writing-style.md` 的「圖」。
- `mermaid-render.js` 的線條與文字用這份 skill 的色票，填色比 `-tint` 更淡，另外有一套深色。改了色票，要一起改 `mermaid-render.js`。
- 技術事實優先於美感。元件、流程與資料的關係照文章畫。
- 每張插圖對應一個小節，不重複封面已經畫過的內容。

## 風格的組成

低飽和淺紙底、深灰藍字、八個低飽和的強調色。封面支援五種冷暖紙底以拉開首頁卡片色調；文內插圖固定用暖米紙（`warm`）。範本排的元件只有扁平的卡片、膠囊與箭頭，邊緣用細框線。插畫的規則在下一節。

### 顏色

| Token | 色碼 | 用途 | 可以當字色 |
| --- | --- | --- | --- |
| `paper` | `#F5F2EA`（預設 `warm`） | 整張圖的底色 | 否 |
| `paper-2` | `#EDE6D6`（預設 `warm`） | 封面右上角的裝飾圓 | 否 |
| `card` | `#FFFFFF` | 卡片、膠囊的底 | 否 |
| `line` | `#E2DDD3`（預設 `warm`） | 卡片與膠囊的框線 | 否 |
| `ink` | `#24313B` | 大標、內文、結論膠囊的底、插畫的外框線 | 是 |
| `ink-2` | `#5E6971` | 副標、說明文字、插圖的 eyebrow | 是 |
| `mute` | `#9AA1A6` | 箭頭、中性卡片的頂條 | 否 |
| `sage` | `#3A7569` | 強調色（鼠尾草綠） | 是 |
| `ochre` | `#876830` | 強調色（暖赭黃） | 是 |
| `clay` | `#A0574F` | 強調色（陶紅） | 是 |
| `plum` | `#655D8E` | 強調色（梅紫） | 是 |
| `blue` | `#456C8C` | 強調色（石板藍） | 是 |
| `rust` | `#9E5329` | 強調色（赤陶橘） | 是 |
| `olive` | `#566D36` | 強調色（橄欖綠） | 是 |
| `mauve` | `#8C4967` | 強調色（暮紫紅） | 是 |

每個強調色都有一個淺色，名稱加上 `-tint`：`sage-tint` `#C1D6CA`、`ochre-tint` `#EDDDB5`、`clay-tint` `#E8BFB2`、`plum-tint` `#D0C9E3`、`blue-tint` `#BCD2E3`、`rust-tint` `#E9C3AC`、`olive-tint` `#CEDBB9`、`mauve-tint` `#E2C0CF`。

封面可另外切換 `PAPER` 底色預設（會同步切換 `--paper`、`--paper-2`、`--line`），共五組冷暖紙張：

| `PAPER` | `--paper` | `--paper-2` | `--line` | 調性 |
| --- | --- | --- | --- | --- |
| `warm` | `#F5F2EA` | `#EDE6D6` | `#E2DDD3` | 經典暖米紙（文內插圖固定用這組） |
| `mist` | `#EDF2F6` | `#DDE6EE` | `#D5DFE8` | 冷霧藍灰紙 |
| `sage` | `#EEF3EF` | `#DEE8E0` | `#D5E0D7` | 淡鼠尾草紙 |
| `sand` | `#F4EFE6` | `#E9E0CF` | `#E2D9C8` | 暖燕麥沙紙 |
| `lilac` | `#F2EFF6` | `#E5DFEE` | `#DDD6E8` | 淡薰衣草灰紙 |

- 淺色只當填色，例如封面左下角的裝飾圓、插畫的色塊。淺色上的字一律用 `ink`。
- 「可以當字色」的顏色，在五種 `PAPER` 底上的對比度都在 4.5 以上（`ink` ≥ 11.6、`ink-2` ≥ 4.9，八個強調色 4.52 到 5.62）。`mute` 只有 2.3，不能拿來寫字。
- 強調色當底、上面放白字（例如插圖的 `tag`）時，對比度也在 5.1 以上。`mute` 當底放白字只有 2.6，不能當 `tag` 的底。
- 輸出的 WebP 都是不透明的紙張底，在網站的深色模式下也是一張完整的淺色圖。

圖上只用這張表的顏色。範本的 `:root` 定義了全部 token，畫圖時引用 token，不寫新的色碼。

### 強調色與底色怎麼選

封面的 `ACCENT` 與 `PAPER` **不鎖死在第一層分類**（因為 `AI` 文章佔多數，只看第一層會讓首頁連續多張都變成綠色暖底）。改依**二級主題或主角工具**挑選，並**避開最近 2 篇文章剛用過的 `ACCENT` 與 `PAPER`**：

| 主題／二級分類／主角 | `ACCENT` 候選 | `PAPER` 候選 |
| --- | --- | --- |
| Claude Code／Anthropic 工作流 | `rust`、`sage`、`mauve` | `warm`、`sand`、`sage` |
| Skills／Plugin／評測（eval）／規格 | `plum`、`ochre`、`mauve` | `lilac`、`sand`、`warm` |
| 多 Agent／CLI／工作流工具（herdr、Codex、browser 等） | `blue`、`olive`、`sage` | `mist`、`sage`、`warm` |
| 資訊安全／CVE／供應鏈／權限隔離 | `clay`、`rust`、`ochre` | `sand`、`warm`、`mist` |
| 軟體開發／Web／架構／實作 | `blue`、`ochre`、`sage` | `mist`、`warm`、`sage` |
| 軟體工程／方法論／文件維護 | `ochre`、`mauve`、`plum` | `sand`、`lilac`、`warm` |

挑選順序：
1. 先看最近 2–3 篇已發布文章的封面，記下它們剛用過的 `ACCENT` 與 `PAPER`。
2. 從上表對應主題的候選中，挑一個**和上一篇不同 `ACCENT` 且不同 `PAPER`** 的組合（冷暖底交替更好，例如上一篇 `warm` 這篇改 `mist` 或 `lilac`）。
3. `ACCENT` 用在封面的三個地方：eyebrow、大標第二行、左下角裝飾圓；`cover.html` 的 `CHIP_TRIOS` 會自動讓第一個事實膠囊圓點跟著 `ACCENT`，其餘兩個配對比色。封面插畫的主色也用這個 `ACCENT`。

插圖（`figure.html`）固定使用 `warm` 底，卡片與事實膠囊的色點不跟分類走。並列的項目要分顏色時，依 `sage`、`ochre`、`clay`、`plum`、`blue`（有需要再接 `rust`、`olive`、`mauve`）的順序取色。一張文內插圖最多四個主色。

插畫、插圖與 Mermaid 圖裡有「通過」與「失敗」時，固定用 `sage` 表示通過、`clay` 表示失敗、風險或被擋下，不受順序影響。這個意思只在插畫、插圖與 Mermaid 圖裡成立。資訊安全文章的大標用 `clay`，不代表失敗。Mermaid 僅用核心語意色，新增封面色票與紙底時不需修改 `assets/js/mermaid-render.js`。

### 字型

| 用途 | 繁中 | 簡中 | 英文 |
| --- | --- | --- | --- |
| 標題與內文 | Noto Sans TC | Noto Sans SC | Noto Sans |
| 指令、檔名、eyebrow | JetBrains Mono | JetBrains Mono | JetBrains Mono |

- 字重：Noto Sans 只用 500、700、900，JetBrains Mono 只用 700、800。
- 簡中一定要用 Noto Sans SC。同一個字碼在 TC 與 SC 的寫法可能不同，例如「骨」。
- 字型在渲染時從 Google Fonts 下載。斷網時 Chrome 會改用系統字型，字寬不同，範本會偵測並報錯。

## 插畫

插畫是當代 editorial illustration。`generate-art.sh` 會把風格、色票、底色、無字與禁用元素附在提示詞後面，提示詞檔只寫這張圖的概念、畫面與主色。

### 風格

- 極簡、幾何、像工程圖一樣乾淨的線條，用概念隱喻說明想法。
- 清楚的 `ink` 外框線、扁平色塊，色塊內有很淡的印刷顆粒。
- 調性成熟、理性、克制，可以有一點幽默。
- **封面插畫走「單主色」**：以該篇的 `ACCENT` 為主色，搭配它的 `-tint`、白色與 `ink`。只有概念本身需要對比（例如安全 vs 風險）時才多加 1 個輔色（最多 2 個強調色），讓每張封面的色調主次分明。
- **文內插圖插畫**可用 1 到 3 個強調色（最多 4 個），從八個強調色挑，加上它們的淺色與白色。色彩低飽和，整張圖沒有漸層。
- 需要人物時，畫成沒有五官細節的扁平人形。
- 風格一致，構圖各自設計。同一系列可以共用一個母題，例如同一種物件，但每張的構圖不同。

### 封面插畫

- 一個核心視覺概念、一個主構圖。用隱喻表達整篇的結論，不把標題畫出來。
- 可以用物件、抽象結構、機制、模組、空間或人物。
- 主體焦點清楚，四周留白。縮到 350px 寬時還認得出主體。
- 用直式（`portrait`）產生。範本把插畫等比縮放，置中放進 740×890 的方框，主體略高於寬最能填滿。

### 概念圖與情境圖的插畫

- 用橫式（`landscape`）產生，主體排成寬度約為高度三倍的橫帶。範本把插畫等比縮放，放進 1472×500 的主體區。
- 標題與結論膠囊由範本排字，插畫只畫概念本身。

### 重畫舊圖

- 保留原圖的資訊目的，構圖重新設計。先找出原圖想說明什麼，再重新決定版面、配色與表現方式。
- 原圖和文章對不上時，以文章為準。
- 畫面只放文章提到的元件、流程、數據與結論。
- 舊文章的封面不追溯。要重畫時，三個語系一次重畫。

### 不要畫的東西

下面這些元素出現在舊封面或常見的 AI 配圖裡。提示詞不寫，產生的圖裡有就重畫：

- 人形機器人、機器人與人握手。
- 發光大腦、AI 晶片、全像投影。
- 沒有意義的程式碼背景、二進位數字。
- 藍紫色霓虹科技背景、漸層、光暈、發光效果，例如 `github-actions-ai-agent-pr-review`。
- 深色底，例如 `gh-actions-lock-workflow-lockfile`、`npm-trusted-publishing-github-actions` 的封面。
- 用到浮濫的盾牌、鎖頭、齒輪、雲朵。
- 廉價的企業圖庫插畫、擬真人物、吉祥物、照片場景，例如 `agents-md-project-rules-for-coding-agents`、`mattpocock-skills-setup-routing-guide`。
- 過度複雜的 3D 渲染。
- 星星、閃光、彩色紙屑、波浪線、點陣底紋這類裝飾，例如 pstack 系列的封面。
- 手繪素描線條，例如 `modern-web-guidance-coding-agent`。
- 陰影、產品 logo。
- 任何字，包括無意義的英文、錯誤的技術名詞、假的終端機輸出。
- 和本站其他圖重複的構圖。

## 封面

封面是 2000×1050 的 WebP。

### 版面

左欄放文字，右邊放插畫：

- 裝飾只有兩個圓：右上角一個 `paper-2` 的圓，部分超出畫面；左下角一個強調色淺色、透明度 35% 的圓。不加其他裝飾。
- 左欄從 x=120 開始，每一行文字的右緣都不能超過 x=1100。
- 插畫放在 x=1160 到 1900、y=80 到 970 的方框內。
- eyebrow、大標與副標不能壓在左下角的圓上，壓到時對比度會低於 4.5。事實膠囊有白底，可以壓到。
- 封面上所有的字至少 26px。

除了第一條，範本都會檢查。

封面維持 Chirpy 的 40:21。被裁成 16:9 時左右各少約 66px，左欄與插畫都還在畫面內。

左欄由上到下有四樣東西，範本會自動垂直置中：

| 元素 | 繁中、簡中字級 | 英文字級 | 字重 | 顏色 |
| --- | --- | --- | --- | --- |
| eyebrow | 32px JetBrains Mono，字距 6px | 同左 | 800 | 強調色，前面一條 64px 的短線 |
| 大標第一行 | 150px（一行 7 字時 140px） | 118px | 900 | `ink` |
| 大標第二行 | 同上 | 同上 | 900 | 強調色 |
| 副標 | 50px | 42px | 700 | `ink-2` |
| 事實膠囊 | 30px | 26px | 700 | `ink`，白底、`line` 框線，前面一個色點 |

### 文案

eyebrow 寫 `<主角> · <文章類型>`。主角是工具或產品，CVE 文章用 CVE 編號，產品名稱改寫進大標。範本會把英文字母自動轉成大寫。文章類型從下表選：

| 繁中 | 簡中 | 英文 |
| --- | --- | --- |
| 教學 | 教程 | TUTORIAL |
| 實測 | 实测 | HANDS-ON |
| 導讀 | 导读 | GUIDE |
| 比較 | 比较 | COMPARISON |
| 漏洞修補 | 漏洞修补 | PATCH |
| 拆解 | 拆解 | DEEP DIVE |
| 系列 N | 系列 N | PART N |

例如 `CLAUDE CODE · 完整教學`、`CVE-2026-123007 · 漏洞修補`、`PSTACK · 系列 2`。

大標固定兩行：

- 第一行寫情境或主題，第二行寫讀者得到的結論。第二行用強調色。
- 大標要說出這篇的用途。只寫指令或工具名稱，沒用過的人看不懂，例如 Codex Security 那篇從 `cs scan .` 改成「用 AI 掃描 repo，找出資安漏洞」。
- 不必等於文章標題，可以更短。
- 繁中、簡中一行最多 6 字；7 字時字級降到 140px；超過 7 字就改寫。英文一行約 15 個字元。中英混排時不必數字數，以範本的寬度檢查為準。

副標是一行，補充大標沒說的範圍，繁中約 18 字、英文約 45 字元以內。

事實膠囊最多三個，排成一行，寫讀者在意的事實，例如實測的版本號、文章附了什麼。色點依 `cover.html` 的 `CHIP_TRIOS[ACCENT]` 自動配對，第一個圓點與該篇 `ACCENT` 同色。英文三個加起來約 48 字元以內放得下，最後以寬度檢查為準。

### 縮圖

首頁卡片的圖片欄桌機上大約 350px 寬。這個寬度下大標必須讀得出來，插畫的主體必須認得出來，製作流程第 8 步會檢查。

## 文內插圖

插圖是 1600×900 的 WebP，文章裡以一半大小顯示：

```markdown
![一句話說明這張圖的重點](hook-timing.webp){: w="800" h="450" }
```

檔名用英文 kebab-case 描述內容，例如 `hook-timing`、`settings-precedence`。

### 版面

插圖分成固定的三段，右下角另有網域文字：

| 區域 | 位置 | 內容 |
| --- | --- | --- |
| eyebrow | 頂端置中，y=58 | `<主角> · <這張圖的主題>`，24px JetBrains Mono，`ink-2`，自動轉大寫 |
| 標題 | 置中，y=100 | 一句話的主張，52px、900 字重、`ink`，只能一行 |
| 主體 | x=64 到 1536、y=220 到 720 | 一張插畫，或卡片排成的流程與對照 |
| 結論膠囊 | 底部置中 | 讀者該記住的一句話，30px、700 字重，`ink` 底白字 |
| 網域 | 右下角，結論膠囊下方，右緣對齊 x=1536 | `JUSTMAO.COM`，23px JetBrains Mono、700 字重，`ink-2` |

- 標題與結論膠囊的寬度都不能超過 1472px。標題約是繁中、簡中 22 字，英文 50 字元；結論膠囊約是繁中、簡中 30 字，英文 70 字元。
- 主體的每個元素，以及主體外畫的線條，都要在主體區內。
- 卡片說明與 `warn` 最多兩行。
- 插圖上的字至少 23px。
- 網域文字不能改字，也不能壓到結論膠囊。
- 主體一列最多五張卡片。

除了最後一條，範本都會檢查。

網域文字讓插圖被單獨截去轉貼時，讀者還找得回原文。它寫死在範本裡，三個語系相同，不放 `L` 表，改寫 `L` 表時才不會漏掉。封面與截圖不加：封面出現的地方旁邊本來就有網站名稱，截圖要照實擷取。這條規則比舊插圖晚訂，舊插圖不追溯，重畫時再加上。

### 元件

範本 `.claude/skills/post-images/templates/figure.html` 定義了這些元件，畫新插圖時從裡面挑：

| 元件 | 樣子 | 用途 |
| --- | --- | --- |
| `art` | 插畫，填滿主體區並等比縮放 | 概念圖、情境圖的整個主體 |
| `card` | 白底卡片，頂端顏色條 | 一個步驟、一個選項、一層設定 |
| `code` | JetBrains Mono 800、34px，卡片的顏色 | 卡片最上面的檔名或指令 |
| `tag` | 卡片顏色的底、白色等寬字的小方塊 | hook 名稱、指令、檔名。`mute` 卡片不放 `tag` |
| `label` | 700、30px、`ink` | 一排卡片上方的說明 |
| `warn` | `clay` 虛線框 | 風險、限制、容易漏掉的地方 |
| `arrow` | `mute` 實心三角形 | 步驟之間的順序 |
| 虛線路徑 | `clay` 虛線加箭頭，畫在 `#overlay` | 失敗後退回、重試 |
| `note` | `clay` 粗體字 | 虛線路徑的說明 |
| `caption` | `ink` 膠囊 | 結論 |

## 截圖

終端機、網頁與 App 的截圖都照實擷取，再用 `frame-screenshot.sh` 放進視窗外框：漸層背景上放一個圓角視窗，左上角是紅、黃、綠三顆按鈕和標題。外框不套用上面的米白底與低飽和配色。

```bash
bash .claude/skills/post-images/scripts/frame-screenshot.sh <暫存目錄>/<name>.png assets/img/posts/<slug>/<name>.webp zsh
```

- 輸入是 2x 像素的 PNG 或 WebP。視窗底色取自截圖的左上角，所以截圖四周要留一圈畫面的底色。
- 標題寫畫面裡的程式或網站，例如 `zsh`、`Claude Code`、`Cloudflare Dashboard`。三個語系共用同一個標題，所以寫產品名稱。不寫路徑、使用者名稱或主機名稱。
- 腳本會印出 Markdown 要填的 `w` 與 `h`，也就是輸出尺寸的一半。
- 畫面上有跟著語系變的字時（例如 agent 用該語系回覆），每個語系各擷取一張、各加一次外框，檔名照「三語版本」加上 `.zh-CN`、`.en`。其他截圖三個語系共用同一張。
- 標題與分隔線的顏色跟著視窗底色換：淺色底用黑，深色底用白。
- 截圖本身已經有視窗外框時，先裁掉那一層再加。

## 三語版本

每張有文字的圖都要畫三語版本。`<name>` 是 `cover` 或插圖的檔名：

| 語系 | 檔名 | 引用的文章 |
| --- | --- | --- |
| 繁中 | `<name>.webp` | `_posts/<file>.md` |
| 簡中 | `<name>.zh-CN.webp` | `_posts/zh-CN/<file>.md` |
| 英文 | `<name>.en.webp` | `_posts/en/<file>.md` |

- 範本的 `L` 表每個語系一列，同一份 HTML 依網址的 `#zh-TW`、`#zh-CN`、`#en` 輸出三張。插畫沒有字，三個語系共用。
- 圖上所有的字都寫在 `L` 表。範本渲染前只載入 `L` 表裡出現的字，寫在別處的字可能用到系統字型，寬度也會量錯。插圖的網域文字是唯一的例外，範本會另外載入它的字。
- 簡中與英文文案各從該語系的文章取用詞，不從繁中翻譯。例如簡中文章寫「设置」，圖上就不寫「配置」。
- 英文改寫成英文讀者會說的短句。大標與標題用 sentence case。
- 寬度檢查沒過時，先縮短文案，不要縮小字級到表上的數字以下。

## 製作流程

需要 macOS 的 Google Chrome、ImageMagick（`magick`）、`cwebp`、能連上 Google Fonts 的網路，以及登入過的 Codex CLI（`codex login`）。

`<暫存目錄>` 是 repository 以外的資料夾，agent 用 scratchpad。HTML、提示詞與插畫的 PNG 都不提交，只提交 WebP。

1. 讀文章三個語系的全文：`_posts/<file>.md`、`_posts/zh-CN/<file>.md`、`_posts/en/<file>.md`。草稿在 `_drafts/` 的相同位置。寫下「先讀懂文章」五個問題的答案。

   slug 用 front matter 裡 `media_subpath` 的資料夾名。還沒有 `media_subpath` 時，用檔名去掉日期的部分，例如 `2026-11-29-claude-code-complete-guide.md` 的 slug 是 `claude-code-complete-guide`。

2. 列出要畫的圖：封面一張，插圖依「哪些圖要畫」逐節判斷種類與畫法。使用者指定了要畫哪幾張，就照使用者的。同時依「強調色與底色怎麼選」先決定這張封面的 `ACCENT` 與 `PAPER`（避開最近 2 篇已用過的組合）。

3. 把範本複製到暫存目錄：

   ```bash
   mkdir -p <暫存目錄>/<slug>/out
   cp .claude/skills/post-images/templates/cover.html <暫存目錄>/<slug>/cover.html
   ```

   插圖改複製 `.claude/skills/post-images/templates/figure.html`，檔名用插圖的名稱，例如 `hook-timing.html`。

4. 為封面和每張概念圖、情境圖寫一個提示詞檔，用英文寫三件事：

   - Concept：用什麼隱喻說明文章的哪個觀點。
   - 畫面：有哪些物件，它們的關係與動作。
   - Main colors：封面寫 1 個主色（與 `ACCENT` 相同）和它的淺色，必要時最多加 1 個輔色；文內插圖寫 1 到 3 個色碼，各自用在哪裡。

   風格、底色、無字與禁用元素由腳本附上。例如封面的 `<暫存目錄>/<slug>/cover-prompt.txt`（假設選用 `blue` + `mist`）：

   ```text
   Concept: a coding agent's safety comes from five different features, each guarding its own layer, and none of them catches everything. Show five flat sieve trays stacked vertically with a small gap between them, each tray with a different mesh pattern. A few small round and square pebbles fall from above. Each tray catches some pebbles and lets others drop through to the next tray. Only one tiny pebble reaches the bottom.
   Main colors: slate blue #456C8C and its light tint #BCD2E3 (the trays and frame), with white and #24313B outlines; small accents in clay #A0574F only for the single pebble that slips through.
   ```

   產生插畫。封面範本讀同一資料夾的 `art.png`，最後一個參數傳入和 `PAPER` 相同的預設名稱（或 `#RRGGBB` 色碼，省略時預設為 `warm` `#F5F2EA`）：

   ```bash
   bash .claude/skills/post-images/scripts/generate-art.sh <暫存目錄>/<slug>/cover-prompt.txt <暫存目錄>/<slug>/art.png portrait mist
   ```

   插圖改用 `landscape`（不傳第四個參數，固定用 `warm`），輸出檔名用插圖名稱，例如 `<暫存目錄>/<slug>/hook-timing-art.png`。每張約一到兩分鐘。底色離目標色太遠或去背失敗時，腳本會報錯，改寫提示詞重跑。

5. 用 Read 看每張插畫的原圖 `<name>.raw.png`，例如 `<暫存目錄>/<slug>/art.raw.png`。有下列任一情況就改提示詞重畫：

   - 有字、字母、數字，或像字的筆畫。
   - 有「不要畫的東西」裡的元素。
   - 畫了文章沒提到的元件、流程或結論，或看不出和文章的關係。
   - 封面插畫用了超過 2 個強調色（或沒有以 `ACCENT` 為主色），或用了色票以外的色相。
   - 縮小後認不出主體。

   同一張重畫三次還不行，停下來回報使用者。

6. 改 HTML：

   - 封面改三個地方：`L` 表的三語文案、`ACCENT`、`PAPER`（依「強調色與底色怎麼選」）。
   - 概念圖、情境圖：`#body` 只放 `<img class="art" src="hook-timing-art.png" alt="">`，清空 `drawExtras()`。`L` 表只留 `sans`、`eyebrow`、`title`、`caption`。
   - 比較圖、技術圖改標著「這張範例專用」的四個地方：`<style>` 最後的版面 CSS、`L` 表、`COLORS` 與 `#body` 的 HTML，以及 `drawExtras()`。主體外沒有線條時，把 `drawExtras()` 清空。

7. 輸出三語 WebP 到暫存目錄。封面：

   ```bash
   bash .claude/skills/post-images/scripts/render-image.sh <暫存目錄>/<slug>/cover.html <暫存目錄>/<slug>/out/cover
   ```

   插圖要加上尺寸：

   ```bash
   bash .claude/skills/post-images/scripts/render-image.sh <暫存目錄>/<slug>/hook-timing.html <暫存目錄>/<slug>/out/hook-timing 1600 900
   ```

   範本一打開就蓋著紅色警告，所有檢查通過才移除。下列情況腳本會報錯結束，三個檔案都不寫出：

   - 輸出尺寸不對。
   - 範本的程式出錯，檢查沒跑完。
   - 字型沒從 Google Fonts 載入。
   - 插畫或圖片沒有載入。
   - 封面違反「版面」的檢查：文字超過 x=1100、插畫超出方框、字壓在左下角的圓上、字小於 26px。
   - 插圖違反「版面」的檢查：標題或結論膠囊太寬、元素或線條超出主體區、說明超過兩行、字小於 23px、網域文字被改掉或壓到結論膠囊。

   錯誤訊息會寫出原因和出問題的元素，例如 `TEXT TOO WIDE: title line 1 ends at x=1143, max 1100`。照訊息先縮短文案，不要改範本的版面數字、字級或檢查。

8. 用 Read 打開三個語系的輸出逐張看。腳本看不出文字重疊、內容畫錯或語系放錯。封面再和範例封面並排縮到 350px 寬，確認大標讀得出來、插畫認得出來：

   ```bash
   magick <暫存目錄>/<slug>/out/cover.webp assets/img/posts/claude-code-complete-guide/cover.webp -resize 350x +append +repage <暫存目錄>/<slug>/thumb.png
   ```

9. 複製進 repository：

   ```bash
   mkdir -p assets/img/posts/<slug>
   cp <暫存目錄>/<slug>/out/*.webp assets/img/posts/<slug>/
   ```

10. 在三個語系的 front matter 填 `media_subpath`、`image.path` 與 `alt`，再把每張插圖嵌進它對應的小節。三個語系都要改，`alt` 用各自的語言寫。

11. 跑 `bash tools/test.sh`。

12. 回報畫了哪些圖、各放在哪一節，並用 `open` 打開 zh-TW 的封面與插圖給使用者看。
