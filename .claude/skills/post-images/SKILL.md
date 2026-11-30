---
name: post-images
description: 本站文章封面與文內插圖的視覺風格規則與製作流程。用 HTML 範本畫三語 WebP、放進 assets，並在三個語系填好 front matter 與圖片引用。文章寫完要配圖、要畫或重畫封面（cover、og:image）或插圖（figure、illustration），或要查封面與插圖的配色、字型、版面規則時使用。
---

# 文章封面與插圖

這份 skill 規定文章封面與文內插圖怎麼畫。先讀完規則，再照最後的「製作流程」做。

風格以 Claude Code 完整教學（`_posts/2026-11-29-claude-code-complete-guide.md`）為準。米白底、低飽和配色，和網站的社群預覽圖 `assets/img/social-preview.svg` 同一個調性。PR #173 把那篇的封面從深藍底改成這個風格。動手前用 Read 看一次範例：

- 封面：`assets/img/posts/claude-code-complete-guide/cover.webp`
- 插圖：`assets/img/posts/claude-code-complete-guide/hook-timing.webp`

範例圖比這份規則早做，主圖稍微超出範圍，事實膠囊的色點順序也不同。兩者不同時，以這份 skill 和範本為準。

範本與腳本和這份 skill 放在同一個資料夾，下面的路徑都從 repository 根目錄算起：

- `.claude/skills/post-images/templates/cover.html`：封面範本
- `.claude/skills/post-images/templates/figure.html`：插圖範本
- `.claude/skills/post-images/scripts/render-image.sh`：輸出三語 WebP 的腳本

圖片格式、`image` 欄位與 `alt` 的寫法見 `docs/chirpy-post-authoring.md` 的「圖片與媒體」。圖上文字的簡中與英文用詞見 `docs/translation-guide.md`。

## 哪些圖要畫

| 種類 | 照這份規則 | 說明 |
| --- | --- | --- |
| 封面 `cover.webp` | 是 | 也是 `og:image` 與首頁卡片的縮圖 |
| 概念插圖 | 是 | 流程、比較、層級、清單這類自己畫的圖 |
| 截圖、終端機畫面 | 否 | 照實擷取，不重畫成插圖 |
| Mermaid 圖表 | 否 | 顏色由主題決定 |

先決定要不要畫：

- 要讓讀者看真實的介面或輸出，用截圖。
- 只有節點和箭頭的流程，用 Mermaid。文字寫在 Markdown 裡，跟著譯文走，不必畫三張。
- 需要並排比較、標出錯誤路徑、或強調其中一格時，畫插圖。Mermaid 勉強畫得出來也一樣畫插圖。

封面畫整篇的結論，每張插圖對應一個小節。插圖不重複封面已經畫過的內容。

## 風格的組成

米白底、深灰藍字、五個低飽和的強調色。圖形只用扁平的卡片、膠囊、箭頭與等角方塊，邊緣用細框線，不用陰影。

### 顏色

| Token | 色碼 | 用途 | 可以當字色 |
| --- | --- | --- | --- |
| `paper` | `#F5F2EA` | 整張圖的底色 | 否 |
| `paper-2` | `#EDE6D6` | 封面右上角的裝飾圓 | 否 |
| `card` | `#FFFFFF` | 卡片、膠囊的底 | 否 |
| `line` | `#E2DDD3` | 卡片與膠囊的框線 | 否 |
| `ink` | `#24313B` | 大標、內文、結論膠囊的底 | 是 |
| `ink-2` | `#5E6971` | 副標、說明文字、插圖的 eyebrow | 是 |
| `mute` | `#9AA1A6` | 箭頭、中性卡片的頂條 | 否 |
| `sage` | `#3A7569` | 強調色 | 是 |
| `ochre` | `#876830` | 強調色 | 是 |
| `clay` | `#A0574F` | 強調色 | 是 |
| `plum` | `#655D8E` | 強調色 | 是 |
| `blue` | `#456C8C` | 強調色 | 是 |

每個強調色都有一個淺色，名稱加上 `-tint`：`sage-tint` `#C1D6CA`、`ochre-tint` `#EDDDB5`、`clay-tint` `#E8BFB2`、`plum-tint` `#D0C9E3`、`blue-tint` `#BCD2E3`。

- 淺色只當填色，例如等角方塊的頂面、封面左下角的裝飾圓。淺色上的字一律用 `ink`。
- 「可以當字色」的顏色，在 `paper` 上的對比度都在 4.5 以上（`ink` 11.9、`ink-2` 5.0，強調色 4.6 到 5.4）。`mute` 只有 2.3，不能拿來寫字。
- 強調色當底、上面放白字（例如插圖的 `tag`）時，對比度也在 4.5 以上。`mute` 當底放白字只有 2.6，不能當 `tag` 的底。

圖上只用這張表的顏色。範本的 `:root` 定義了全部 token，畫圖時引用 token，不寫新的色碼。

### 強調色依分類決定

分類強調色只用在封面的三個地方：eyebrow、大標第二行、左下角裝飾圓。顏色依文章 `categories` 的第一層決定：

| 第一層分類 | 強調色 |
| --- | --- |
| `AI` | `sage` |
| `資訊安全` | `clay` |
| `軟體開發` | `blue` |
| `軟體工程` | `ochre` |

遇到表上沒有的第一層分類，先用還沒分配的 `plum`，並在表上補一列。

主圖、插圖與事實膠囊的色點不跟分類走。有幾個並列的項目要分顏色時，依 `sage`、`ochre`、`clay`、`plum`、`blue` 的順序取色，一張圖最多五色。

主圖和插圖裡有「通過」與「失敗」時，固定用 `sage` 表示通過、`clay` 表示失敗、風險或被擋下，不受順序影響。這個意思只在主圖和插圖裡成立。資訊安全文章的大標用 `clay`，不代表失敗。

### 字型

| 用途 | 繁中 | 簡中 | 英文 |
| --- | --- | --- | --- |
| 標題與內文 | Noto Sans TC | Noto Sans SC | Noto Sans |
| 指令、檔名、eyebrow | JetBrains Mono | JetBrains Mono | JetBrains Mono |

- 字重：Noto Sans 只用 500、700、900，JetBrains Mono 只用 700、800。
- 簡中一定要用 Noto Sans SC。同一個字碼在 TC 與 SC 的寫法可能不同，例如「骨」。
- 字型在渲染時從 Google Fonts 下載。斷網時 Chrome 會改用系統字型，字寬不同，範本會偵測並報錯。

## 封面

封面是 2000×1050 的 WebP。

### 版面

左欄放文字，右邊放一張主圖：

- 裝飾只有兩個圓：右上角一個 `paper-2` 的圓，部分超出畫面；左下角一個強調色淺色、透明度 35% 的圓。不加其他裝飾。
- 左欄從 x=120 開始，每一行文字的右緣都不能超過 x=1100。
- 主圖放在 x=1160 到 1900、y=80 到 970 之間，以圖形的外框計算。
- eyebrow、大標與副標不能壓在左下角的圓上，壓到時對比度會低於 4.5。事實膠囊有白底，可以壓到。
- 封面上所有的字至少 26px。

除了第一條，範本都會檢查。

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

事實膠囊最多三個，排成一行，寫讀者在意的事實，例如實測的版本號、文章附了什麼。色點依序是 `sage`、`ochre`、`clay`。英文三個加起來約 48 字元以內放得下，最後以寬度檢查為準。

### 主圖

主圖畫這篇文章的核心機制，用下面的元件組合，不畫情境插畫：

| 元件 | 規格 |
| --- | --- |
| 等角方塊 | 頂面用淺色，兩個側面是淺色混入同色系深色 30% 與 55%，頂面有 3px 白色描邊。方塊上的字用 JetBrains Mono 800、32px、`ink` |
| 標籤膠囊 | 高 60px、白底、3px 框線。框線與字用同一個顏色，字用 Noto Sans 900、30px |
| 引線 | 從主圖連到標籤膠囊的 3px 點狀虛線，顏色和它連到的膠囊相同 |
| 卡片 | 白底、2px `line` 框線、16px 圓角，頂端一條 8px 的顏色條。標題 700、32px、`ink`，說明 500、28px、`ink-2` |
| 終端機視窗 | `ink` 底、16px 圓角、內距 28px。JetBrains Mono 700、28px 白字，行高 1.5，只放一到三行。不畫視窗按鈕 |
| 箭頭 | 一般流程用 `mute`，錯誤或退回的路徑用 `clay` 虛線 |

主圖最多五個並列的項目。

### 縮圖

首頁卡片的圖片欄桌機上大約 350px 寬。這個寬度下只有大標必須讀得出來，製作流程第 6 步會檢查。

## 文內插圖

插圖是 1600×900 的 WebP，文章裡以一半大小顯示：

```markdown
![一句話說明這張圖的重點](hook-timing.webp){: w="800" h="450" }
```

檔名用英文 kebab-case 描述內容，例如 `hook-timing`、`settings-precedence`。

### 版面

插圖分成固定的三段：

| 區域 | 位置 | 內容 |
| --- | --- | --- |
| eyebrow | 頂端置中，y=58 | `<主角> · <這張圖的主題>`，24px JetBrains Mono，`ink-2`，自動轉大寫 |
| 標題 | 置中，y=100 | 一句話的主張，52px、900 字重、`ink`，只能一行 |
| 主體 | x=64 到 1536、y=220 到 720 | 卡片、流程、對照 |
| 結論膠囊 | 底部置中 | 讀者該記住的一句話，30px、700 字重，`ink` 底白字 |

- 標題與結論膠囊的寬度都不能超過 1472px。標題約是繁中、簡中 22 字，英文 50 字元；結論膠囊約是繁中、簡中 30 字，英文 70 字元。
- 主體的每個元素，以及主體外畫的線條，都要在主體區內。
- 卡片說明與 `warn` 最多兩行。
- 插圖上的字至少 23px。
- 主體一列最多五張卡片。

除了最後一條，範本都會檢查。

### 元件

範本 `.claude/skills/post-images/templates/figure.html` 定義了這些元件，畫新插圖時從裡面挑：

| 元件 | 樣子 | 用途 |
| --- | --- | --- |
| `card` | 白底卡片，頂端顏色條 | 一個步驟、一個選項、一層設定 |
| `code` | JetBrains Mono 800、34px，卡片的顏色 | 卡片最上面的檔名或指令 |
| `tag` | 卡片顏色的底、白色等寬字的小方塊 | hook 名稱、指令、檔名。`mute` 卡片不放 `tag` |
| `label` | 700、30px、`ink` | 一排卡片上方的說明 |
| `warn` | `clay` 虛線框 | 風險、限制、容易漏掉的地方 |
| `arrow` | `mute` 實心三角形 | 步驟之間的順序 |
| 虛線路徑 | `clay` 虛線加箭頭，畫在 `#overlay` | 失敗後退回、重試 |
| `note` | `clay` 粗體字 | 虛線路徑的說明 |
| `caption` | `ink` 膠囊 | 結論 |

## 三語版本

每張有文字的圖都要畫三語版本。`<name>` 是 `cover` 或插圖的檔名：

| 語系 | 檔名 | 引用的文章 |
| --- | --- | --- |
| 繁中 | `<name>.webp` | `_posts/<file>.md` |
| 簡中 | `<name>.zh-CN.webp` | `_posts/zh-CN/<file>.md` |
| 英文 | `<name>.en.webp` | `_posts/en/<file>.md` |

- 範本的 `L` 表每個語系一列，同一份 HTML 依網址的 `#zh-TW`、`#zh-CN`、`#en` 輸出三張。
- 圖上所有的字都寫在 `L` 表，包括主圖的標籤。範本渲染前只載入 `L` 表裡出現的字，寫在別處的字可能用到系統字型，寬度也會量錯。
- 簡中與英文文案從該篇的譯文取用詞，不另外重翻。例如譯文寫「设置」，圖上就不寫「配置」。
- 英文改寫成英文讀者會說的短句。大標與標題用 sentence case。
- 寬度檢查沒過時，先縮短文案，不要縮小字級到表上的數字以下。

## 不要畫的東西

下面每一項都在舊封面出現過，新圖不再使用：

- 深色底，例如 `gh-actions-lock-workflow-lockfile`、`npm-trusted-publishing-github-actions` 的封面。
- 漸層、霓虹光暈、發光效果，例如 `github-actions-ai-agent-pr-review`。
- 3D 渲染、擬真人物、吉祥物、照片場景，例如 `agents-md-project-rules-for-coding-agents`、`mattpocock-skills-setup-routing-guide`。
- 星星、閃光、彩色紙屑、波浪線、點陣底紋這類裝飾，例如 pstack 系列的封面。
- 手繪素描線條，例如 `modern-web-guidance-coding-agent`。
- 陰影。卡片只用細框線。
- 產品 logo。寫產品名稱的文字就好。

整張圖也不交給繪圖模型產生。繪圖模型常把中文字畫錯，三個語系的版面對不齊，每次產生的風格也不同。

舊文章的封面不追溯。要重畫時，三個語系一次重畫。

## 製作流程

需要 macOS 的 Google Chrome、ImageMagick（`magick`）、`cwebp`，以及能連上 Google Fonts 的網路。

`<暫存目錄>` 是 repository 以外的資料夾，agent 用 scratchpad。HTML 原始檔不提交，只提交 WebP。

1. 讀文章三個語系的全文：`_posts/<file>.md`、`_posts/zh-CN/<file>.md`、`_posts/en/<file>.md`。草稿在 `_drafts/` 的相同位置。

   slug 用 front matter 裡 `media_subpath` 的資料夾名。還沒有 `media_subpath` 時，用檔名去掉日期的部分，例如 `2026-11-29-claude-code-complete-guide.md` 的 slug 是 `claude-code-complete-guide`。

2. 列出要畫的圖：封面一張，插圖依「哪些圖要畫」逐節判斷。使用者指定了要畫哪幾張，就照使用者的。

3. 把範本複製到暫存目錄：

   ```bash
   mkdir -p <暫存目錄>/<slug>/out
   cp .claude/skills/post-images/templates/cover.html <暫存目錄>/<slug>/cover.html
   ```

   插圖改複製 `.claude/skills/post-images/templates/figure.html`，檔名用插圖的名稱，例如 `hook-timing.html`。

4. 改 HTML：

   - 封面改三個地方：`L` 表的三語文案、`ACCENT`（依分類表），以及 `drawArt()` 裡的主圖。
   - 插圖改標著「這張範例專用」的四個地方：`<style>` 最後的版面 CSS、`L` 表、`COLORS` 與 `#body` 的 HTML，以及 `drawExtras()`。主體外沒有線條時，把 `drawExtras()` 清空。

5. 輸出三語 WebP 到暫存目錄。封面：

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
   - 封面違反「版面」的檢查：文字超過 x=1100、主圖超出範圍、字壓在左下角的圓上、字小於 26px。
   - 插圖違反「版面」的檢查：標題或結論膠囊太寬、元素或線條超出主體區、說明超過兩行、字小於 23px。

   錯誤訊息會寫出原因和出問題的元素，例如 `TEXT TOO WIDE: title line 1 ends at x=1143, max 1100`。照訊息先縮短文案，不要改範本的版面數字、字級或檢查。

6. 用 Read 打開三個語系的輸出逐張看。腳本看不出文字重疊、內容畫錯或語系放錯。封面再和範例封面並排縮到 350px 寬，確認大標讀得出來：

   ```bash
   magick <暫存目錄>/<slug>/out/cover.webp assets/img/posts/claude-code-complete-guide/cover.webp -resize 350x +append +repage <暫存目錄>/<slug>/thumb.png
   ```

7. 複製進 repository：

   ```bash
   mkdir -p assets/img/posts/<slug>
   cp <暫存目錄>/<slug>/out/*.webp assets/img/posts/<slug>/
   ```

8. 在三個語系的 front matter 填 `media_subpath`、`image.path` 與 `alt`，再把每張插圖嵌進它對應的小節。三個語系都要改，`alt` 用各自的語言寫。

9. 跑 `bash tools/test.sh`。

10. 回報畫了哪些圖、各放在哪一節，並用 `open` 打開 zh-TW 的封面與插圖給使用者看。
