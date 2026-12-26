# 三語翻譯規則

本站每篇文章和有內文的頁面，都有繁中（預設，根目錄）、簡中（`/zh-CN/`）、英文（`/en/`）三個版本。這份文件整理三個語系的撰寫規則。不論是自己寫，還是請 AI 起稿，都照這份規則。

多語系的建置機制（jekyll-polyglot、`_plugins/i18n-hook.rb`、hreflang）見[多語系的建置機制](i18n.md)；文章 front matter 與排版語法見[文章撰寫指南](chirpy-post-authoring.md)。

## 三個語系分開寫

這節只管文章的內文、標題和描述。介面文字、專案頁與側邊欄頁面見[文章以外需要三語的地方](#文章以外需要三語的地方)。

- 三個語系共用同一份大綱、事實和實測數據，各自用該語系讀者習慣的說法寫。不從另一個語系翻譯或轉寫，也不逐句對照。
- 用 AI 寫稿或潤稿時，每個語系各用一個獨立的 agent 或對話，只讀自己語系的稿子，以及共用的大綱與事實清單。
- 寫完再互相核對。事實、數字、限制、引用來源，以及「我覺得」「依官方說明」這類意見與出處標記，三語要一致。
- 檔名、`tags`、H2 數量、程式碼區塊數量、Mermaid 圖的數量與結構，三語也要一致。
- 之後修改文章時，事實有變就三語都改，各自用自己的說法寫。只改某個語系的用詞，不必動其他語系。

## 檔案放在哪裡

每篇文章都要有三個語系版本，檔名相同：

- 繁中原文：`_posts/<file>.md`。
- 簡中：`_posts/zh-CN/<file>.md`。
- 英文：`_posts/en/<file>.md`。

譯文的 front matter 不必寫 `lang`，`_config.yml` 的 `defaults` 會依路徑補上。polyglot 以相同 permalink 把三份配成同一頁；缺譯文時，該語系改用繁中原文頂替。

這份文件、建置文件與檢查腳本裡的「原文」指繁中檔案，「譯文」指簡中與英文檔案。這只是檔案的稱呼，不表示文章要用翻譯的。

## 建置前檢查

在根目錄執行 `ruby tools/check-content.rb`。腳本依 `_config.yml` 的 `languages` 與 `default_lang` 找出各語系的原始檔，一次列出所有錯誤。修改檢查腳本後，可執行 `ruby tools/test-content.rb` 用暫存資料驗證錯誤訊息。

- 文章檔名含日期與副檔名都要相同。同一語系內，即使日期不同，也不能重複使用 slug。
- 每篇文章要有內文、標題、摘要、日期、分類、標籤和封面。`date`、`tags`、`pin` 要一致，省略 `pin` 等同 `false`。標題、摘要和圖片說明由各語系自己寫，分類依下面的對照表。
- 新文章的標題與英文描述不能超過[長度上限](chirpy-post-authoring.md#標題與描述的長度)。
- `media_subpath` 填 `/assets/img/posts/<slug>/`。封面 `image.path` 通常依序是 `cover.webp`、`cover.zh-CN.webp`、`cover.en.webp`，也接受共用封面和舊文的連字號命名。`image.alt` 各自填寫。
- 有內文的分頁要有同名譯文，`order`、`sidebar`、`footer` 要一致。只有 layout 的分頁可共用。每個分頁在各語系都要有 `tabs.<檔名>`。
- 各語系 locale 的共用鍵都要有值。英文量詞分單複數，另有 `df.archives.strftime`。電子報的 `newsletter.altcha.waitAlert` 可以保留空字串。

## 簡中的用詞

簡中用大陸慣用詞，不能只把繁體字換成簡體字，例如：

| 繁中 | 簡中 |
| --- | --- |
| 軟體 | 软件 |
| 程式碼 | 代码 |
| 資安 | 信息安全 |

- 引號「」換成“”。
- 同一個詞要看上下文決定，例如「指令」指 CLI 時才換成「命令」。

## 英文

英文系列導覽的連結文字，要與目標文章的英文標題一致。

## tags：三語完全相同

`tags` 在三個語系必須與原文完全相同，因為各語系共用同名的標籤頁。

## categories：依對照表翻譯

`categories` 依下表轉換。新增分類時，在表上補一列。

| 繁中 | 簡中 | 英文 |
| --- | --- | --- |
| `軟體開發` | `软件开发` | `Software Development` |
| `Web應用` | `Web应用` | `Web Applications` |
| `資訊安全` | `信息安全` | `Security` |
| `攻擊鏈` | `攻击链` | `Attack Chains` |
| `文件維護` | `文档维护` | `Documentation` |
| `軟體工程` | `软件工程` | `Software Engineering` |
| `多語系網站` | `多语言网站` | `Multilingual Sites` |
| `漏洞修補` | `漏洞修补` | `Vulnerability Patching` |
| `供應鏈` | `供应链` | `Supply Chain` |
| `程式碼安全` | `代码安全` | `Code Security` |
| `AI Agent` | `AI Agent` | `AI Agents` |
| `AI` | `AI` | `AI` |
| `skills` | `skills` | `skills` |
| `FDE` | `FDE` | `FDE` |

## 站內連結

站內連結一律寫 `/posts/<slug>/`，不寫語系前綴，建置時會自動補上。

系列文章在引言後加入 `.prompt-info` 導覽。新增一篇時，讓新文章連回上一篇，並替上一篇補上通往新文章的連結。只連結已建立的文章，網址同樣使用 `/posts/<slug>/`。

系列的標題格式、三語導覽範本與導讀結構，見[系列教學規則](series-playbook.md)。

## 文章以外需要三語的地方

- **側邊欄頁面**：有內文的 tab（如 `_tabs/about.md`）要另備 `_tabs/zh-CN/`、`_tabs/en/` 的同名譯文。只有 layout 的 tab 由主題 locale 翻譯標題，不需要譯文。主題 locale 沒有的 tab（如 `projects`）不寫 `title`，改在 `_data/locales/<lang>.yml` 補 `tabs.<檔名>`，否則 `<title>` 會是空的。Chirpy 7.6.0 的主題字串已合併進這些檔案，與本站新增的字串放在一起。
- **專案頁**：`_data/projects.yml` 每新增一筆，三個語系的 `description` 都要填，欄位說明寫在該檔開頭。新增 `status` 的值時，在三個語系 `_data/locales/<lang>.yml` 的 `projects.status` 各補一筆顯示文字。
- **介面文字**：新增自訂 JS 或 CSS `content` 的介面文字時，三個語系都要給。
  - JS 的文字寫在 `_data/locales/<lang>.yml`，樣板以 `jsonify | escape` 放進 `data-` 屬性，JS 讀屬性後用 `textContent` 放進頁面，不要拼進 `innerHTML`。範例是 `_includes/metadata-hook.html` 傳給 `assets/js/i18n.js` 與 `assets/js/consent.js` 的 `data-strings`。
  - CSS `content` 的文字用 SCSS 的 `html:lang(...)` 分三語。
- **SEO 文字樣板**：分頁、分類頁與「專案」頁的 `<title>`、描述樣板放在 `_data/locales/<lang>.yml` 的 `seo`，三個語系都要給。「專案」頁的 `projects_title` 與 `projects_description` 寫成整頁的泛稱，不寫個別專案的名稱，`_data/projects.yml` 新增或移除專案時不用改。
- **站台名稱與描述**：各語系的 `title`、`home_title`、`tagline`、`description` 寫在 `_config.yml` 的 `i18n_site`。
