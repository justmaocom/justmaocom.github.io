---
name: post-images
description: 依本站的視覺風格指南，替文章產生三語封面與文內插圖。用 HTML 範本畫圖、輸出 WebP、放進 assets，並在三個語系填好 front matter 與圖片引用。文章寫完要配圖、要畫或重畫封面（cover、og:image）或插圖（figure、illustration）時使用。
---

# 文章封面與插圖

規則、範本與製作流程都在 `docs/visual-style-guide.md`。先完整讀一次，再照它的「製作流程」做。這份 skill 只補 agent 才需要的步驟。

下列檔案任何一個不存在，就停下來告訴使用者，不要自己決定風格：

- `docs/visual-style-guide.md`
- `docs/visual-style/cover.html`
- `docs/visual-style/figure.html`
- `tools/render-image.sh`

## 動手前

- 讀文章三個語系的全文：`_posts/<file>.md`、`_posts/zh-CN/<file>.md`、`_posts/en/<file>.md`。草稿在 `_drafts/` 的相同位置。
- slug 用 front matter 裡 `media_subpath` 的資料夾名。還沒有 `media_subpath` 時，用檔名去掉日期的部分，例如 `2026-11-29-claude-code-complete-guide.md` 的 slug 是 `claude-code-complete-guide`。
- 列出要畫的圖：封面一張，插圖依指南的「哪些圖照這份規則畫」逐節判斷。使用者指定了要畫哪幾張，就照使用者的。
- 圖上的簡中與英文文案，從該篇的譯文取用詞，不另外重翻。

## 畫圖時

- `<暫存目錄>` 用 scratchpad。
- 每次渲染完，用 Read 打開三個語系的輸出逐張看。腳本只檢查字型、範圍、行數與字級，看不出文字重疊、內容畫錯或語系放錯。
- 腳本報錯時，照錯誤訊息先縮短文案。不要改範本的版面數字、字級或檢查。

## 完成時

- 照製作流程第 6 步填三個語系的 front matter，再把每張插圖嵌進它對應的小節。三個語系都要改，`alt` 用各自的語言寫。
- 跑 `bash tools/test.sh`。
- 回報畫了哪些圖、各放在哪一節，並用 `open` 打開 zh-TW 的封面與插圖給使用者看。
