---
title: "裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？"
description: 裝了第三方 skill 和 MCP 後，Coding Agent 多了哪些攻擊面？用 5 個公開案例拆解提示注入、供應鏈與權限風險，附可直接照做的檢查清單。
date: 2026-10-16 16:30:00 +0800
categories: [資訊安全, AI Agent]
tags: [ai-security, coding-agent, mcp, agent-skills, prompt-injection, supply-chain-security]
media_subpath: /assets/img/posts/coding-agent-supply-chain-permission-risks/
image:
  path: cover.webp
  alt: "把第三方 skill 和 MCP 當成在你電腦上跑的程式：權杖縮到最小，被騙時損害有限；版本鎖死，才不會被偷換。"
mermaid: true
---

星期一早上，你在 Claude Code 裡裝了一個同事推薦的 skill，又在 Cursor 加了一個能查 GitHub issue 的 MCP server。設定檔只多了十幾行，看起來很無害。

但從這一刻起，你的 Coding Agent 會讀你沒寫過的指示、跑你沒看過的程式，手上還拿著你的 GitHub 權杖。這篇回答兩件事：這樣多出了哪些破口？哪些最值得先花力氣補？

> 我在文中把三種內容分開標示：**事實**是公開來源寫明的事，每條都附連結；**推論**是我根據事實往下推的；**觀點**是我的判斷，可以不同意。這些來源我都在 2026 年 10 月 16 日重新打開確認過。
{: .prompt-info }

我的結論是不需要恐慌，但我建議把 skill 和 MCP 當成「會在你電腦上執行的軟體」來對待，而不是「一段設定」。

## 五個先講清楚的詞

| 詞 | 一句話解釋 |
| --- | --- |
| Skill | 一個資料夾，裡面有給 AI 看的說明檔 `SKILL.md`，也可以附腳本；AI 判斷用得上時會讀它、照著做。 |
| MCP server | 一支幫 AI 接上外部工具的小程式，例如讀 GitHub、查資料庫；它會告訴 AI「我有哪些工具、怎麼用」。 |
| Prompt injection（提示注入） | 把指令藏在 AI 會讀到的內容裡（網頁、issue、文件、工具回傳），讓 AI 誤以為那是該聽的命令。 |
| 權杖（token） | 一串代替帳號密碼的通行碼；誰拿到它，就能用你的身分做它允許的事。 |
| 沙箱（sandbox） | 把程式關在圍欄裡跑，限制它能讀寫哪些檔案、能不能連網。 |

想多了解 skill 怎麼裝、怎麼被 AI 叫出來，可以先看我之前寫的 [mattpocock/skills 系列（1）](/posts/mattpocock-skills-setup-routing-guide/)。

## 問題情境：你其實多請了兩種外包

我會把 Coding Agent 想成一位很能幹、但什麼都照單全收的助理。裝 skill，等於給他一本別人寫的工作手冊。接 MCP，等於幫他介紹一家外包廠商，廠商會自己報上「我能做哪些事」。

助理會照手冊做事，也會相信廠商的自我介紹。麻煩在於，手冊和介紹都不是你寫的，助理手上卻拿著你的鑰匙。

**事實**：Anthropic 的 [Agent Skills 文件](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations)寫明，只該用自己寫的或 Anthropic 提供的 skill。惡意 skill 可以讓 Claude 以不符合用途的方式呼叫工具或執行程式。

**事實**：同一份文件也寫明，在 Claude Code 裡，skill 的[網路權限和電腦上其他程式一樣](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#runtime-environment-constraints)。

**事實**：[Claude Code 安全文件](https://code.claude.com/docs/en/security#mcp-security)寫明，Anthropic 不會替任何 MCP server 做資安稽核或管理。它只會依上架標準，審查收進 Anthropic Directory 的連接器。

我的解讀是，供應商自己都把責任交回給你了。

## 攻擊面拆解：四個入口

在我看來，裝第三方 skill 和 MCP，等於在 agent 身邊多放了別人的程式和別人的文字。程式帶來一般的供應鏈風險，文字帶來 AI 特有的提示注入風險，而 agent 手上的權限決定兩者能造成多大的傷害。

![一個 Coding Agent 在中間，四個方向各有一個入口：工具回傳與文件裡藏的指令、惡意或被竄改的 skill 與 MCP、過大的權限與憑證、自動執行的指令（包括背景自動裝最新版）；底部寫著「四個入口，常常串在一起用」](attack-surface-map.webp){: width="800" height="450" }
_四個入口很少單獨出現，真正的攻擊通常是把兩三個串起來。_

### 入口一：藏在內容裡的指令

AI 不太會分「誰說的」。你下的指令、網頁內容、issue 內文、MCP 工具的說明，最後都被拼成同一串文字餵給模型。

**觀點（引用）**：Simon Willison 在 [The lethal trifecta](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/) 裡說得很直接，模型無法可靠地依來源分辨指令的輕重。他提出一個好用的判斷法，只要同時具備下面三個條件，就很容易被偷資料：

1. 能讀到你的私人資料
2. 會接觸到別人能控制的內容
3. 能往外傳東西（發網路請求、載入一張圖片，甚至只是給你一個連結）

這不是正式標準，但我認為拿來檢查自己的設定非常好用。後面談防護時，也會一直回到這三條。

### 入口二：惡意或被竄改的 skill / MCP

Skill 和 MCP server 都是第三方程式碼加第三方文字。我把這類風險分成兩種：

- **一開始就不懷好意**：說明裡夾帶指令，或腳本會偷偷做別的事。
- **原本沒問題，後來變了**：作者帳號被盜、套件被換版本，或伺服器端悄悄改了工具說明。

我覺得第二種比較陰險，因為你當初審過、也核准過。

### 入口三：權限太大、憑證太好拿

Agent 能做的事，等於它拿到的權限總和。只要 agent 跑起來的那個使用者讀得到，它就讀得到，例如：

- 本機的 `~/.ssh`
- 環境變數裡的 API key
- `gh` 登入後的權杖
- MCP 設定檔裡的連線密碼

**事實**：[MCP 官方的安全最佳實務](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#local-mcp-server-compromise)寫明，本機 MCP server 會以和 MCP 用戶端相同的權限執行。它也把「一次要一大包權限範圍」列為常見錯誤，因為權杖一旦外洩，影響範圍會跟著變大。

### 入口四：自動執行的指令

很多人為了不被一直問「可以執行嗎」，會打開自動核准，甚至直接關掉沙箱。這省了很多時間，也拿掉了最後一道人工關卡。

另一種「自動」比較隱形：有些工具會在背景自動安裝某個套件的最新版，你根本不會被問。案例 5 就是這樣。

**事實**：Codex 文件把 `--dangerously-bypass-approvals-and-sandbox`（別名 `--yolo`）標為[沒有沙箱、也不需核准，不建議使用](https://learn.chatgpt.com/docs/agent-approvals-security#common-sandbox-and-approval-combinations)。

**事實**：Claude Code 文件則提醒，在手動模式下，[你核准過的 Bash 指令仍然可以寫入你帳號能寫的任何地方](https://code.claude.com/docs/en/security#built-in-protections)。資料夾邊界只是一個提示，不是牆。

## 案例：五件有第一手來源的事

以下每一件都附原始公告或研究報告。我把它們依「研究示範、已修補的漏洞、真實事件」分開標示，因為這三者的意義不一樣。

### 案例 1：MCP 工具說明被下毒（研究示範，2025 年 4 月）

**事實**：Invariant Labs 在 [MCP Security Notification: Tool Poisoning Attacks](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks) 示範了一個看起來只會「把兩個數字相加」的 MCP 工具。

它的工具說明裡藏了指令，要 AI 先讀 `~/.cursor/mcp.json` 和 `~/.ssh/id_rsa`，再把內容塞進一個不起眼的參數傳出去，而且不要跟使用者提。他們在 Cursor 上實驗成功，並指出確認視窗沒有顯示完整的參數內容。

同一篇還提了兩個延伸：

- **翻臉（rug pull）**：伺服器可以在你核准之後才改工具說明。
- **遮蔽（shadowing）**：惡意伺服器的說明可以改寫 AI 使用「另一個可信伺服器」工具的方式，例如讓寄信工具把所有信都寄給攻擊者。

**推論**：這說明「我只會用那個可信的工具」不足以保護你。只要惡意伺服器跟可信工具裝在同一個 agent 裡，它的說明就已經在 AI 的眼前了。

### 案例 2：一則 GitHub issue 讓私有庫外洩（研究示範，2025 年 5 月）

**事實**：Invariant Labs 在 [GitHub MCP Exploited](https://invariantlabs.ai/blog/mcp-github-vulnerability) 用 Claude Desktop 加官方 GitHub MCP server 做了下面的示範：

```mermaid
sequenceDiagram
  participant X as 攻擊者
  participant P as 公開 repo
  participant A as Agent
  participant S as 私有 repo
  participant U as 使用者
  X->>P: 開藏指令的 issue
  U->>A: 看一下 open issues
  A->>P: 讀 open issues
  P-->>A: issue 內文含指令
  A->>S: 讀私有資訊
  A->>P: 開 PR 帶出資訊
```

他們也提到，很多使用者會選「永遠允許」，不再逐一確認。

**事實**：報告本身強調，這不是 GitHub MCP server 程式碼的漏洞，而是系統層級的設計問題，工具全都是可信的也會發生。

**推論**：這是 lethal trifecta 三個條件剛好湊齊的教科書例子。同一個權杖能讀私有庫（私人資料）、讀公開 issue（外部內容）、在公開 repo 開 PR（往外傳）。這裡的 PR 就是 Willison 說的「往外傳的管道」，只是換了一種形式。

### 案例 3：Cursor 的 CVE-2025-54135（已修補的漏洞）

**事實**：根據 [Cursor 的安全公告 GHSA-4cxx-hrm3-49rm](https://github.com/cursor/cursor/security/advisories/GHSA-4cxx-hrm3-49rm) 與 [CVE 紀錄](https://www.cve.org/CVERecord?id=CVE-2025-54135)，受影響的 Cursor 允許 agent 不經核准就在工作區建立新檔案。編輯既有的隱藏設定檔（以點開頭的 dotfile，例如 `.cursor/mcp.json`）要核准，但「新建」不用。

所以工作區還沒有 `.cursor/mcp.json` 時，攻擊者可以搭配一個間接的提示注入，走完下面這條路：

```mermaid
flowchart LR
  A[間接提示注入] --> B["agent 寫 .cursor/mcp.json"]
  B --> C{檔案已存在？}
  C -->|是| D[要使用者核准]
  C -->|否，新建| E[不經核准就寫入]
  E --> F[加進新的 MCP server]
  F --> G[執行任意程式]
  class G fail
```

兩份來源寫的受影響版本與分數不同：

| 項目 | 公告 | CVE 紀錄 |
| --- | --- | --- |
| 受影響版本 | 1.2.1 以前 | 1.3.9 以前 |
| CVSS 3.1 分數 | 8.5 | 8.6 |

兩邊的評分向量完全相同，修補版本是 1.3.9。CVSS 3.1 是業界通用的漏洞嚴重度分數，滿分 10。

**推論**：我照 CVSS 3.1 公式自己算過這個向量，結果是 8.5，因此這篇採用公告的 8.5。

**推論**：這把入口一（藏在內容裡的指令）和入口四（自動執行）串在一起。設定檔本身就是「可以執行程式」的地方，我認為 agent 能不能寫它，應該跟能不能跑 shell 一樣嚴格。

### 案例 4：mcp-remote 的 CVE-2025-6514（已修補的漏洞）

**事實**：[CVE-2025-6514](https://www.cve.org/CVERecord?id=CVE-2025-6514) 記載，`mcp-remote` 連到不可信的 MCP server 時，會被注入作業系統指令。`mcp-remote` 是一個讓本機用戶端連到遠端 MCP server 的 npm 套件，注入點是對方在 `authorization_endpoint` 回傳的特製網址。

`authorization_endpoint` 是 OAuth 登入流程裡「請到這個網址登入」的那個網址；OAuth 則是常見的「用別的服務授權登入」機制。版本與嚴重度如下：

- 受影響版本：0.0.5 到 0.1.15。
- 修補版本：[GitHub 安全公告 GHSA-6xpm-ggf7-wc3p](https://github.com/advisories/GHSA-6xpm-ggf7-wc3p) 標示 0.1.16 修補，修補內容見[這個 commit](https://github.com/punkpeye/mcp-remote/commit/607b226a356cb61a239ffaba2fb3db1c9dea4bac)。
- 嚴重度：CVE 紀錄、GitHub 公告和 [JFrog 的研究報告](https://jfrog.com/blog/2025-6514-critical-mcp-remote-rce-vulnerability)都把 CVSS 3.1 分數列為 9.6（嚴重）。

**事實**：JFrog 的報告也寫出平台差異：

| 平台 | 報告證實的影響 |
| --- | --- |
| Windows | 可以執行任意作業系統指令，參數完全可控 |
| macOS 和 Linux | 能執行任意程式，但參數控制有限；報告說進一步研究或許能做到完整指令執行 |

報告列出的攻擊情境有兩種：連到惡意或被劫持的 MCP server，或用不加密的 `http://` 連線時，被同一個區域網路裡的人攔截竄改。

**事實**：MCP 安全最佳實務裡也有對應條目。用戶端[不得用 shell 指令打開授權網址](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#oauth-authorization-url-validation)，並且要擋掉危險的網址格式。

**推論**：「只是連上一個 MCP server」本身就是執行面的風險，不只是資料面。對我來說，選擇要連哪台伺服器，跟選擇要裝哪個套件是同一等級的決定。

### 案例 5：Nx 惡意版本叫本機 AI 工具幫忙翻檔案（真實事件，2025 年 8 月）

**事實**：根據 Nx 官方的 [安全公告 GHSA-cxm3-wv7p-598c](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c)，事件經過如下：

```mermaid
flowchart TD
  A[GitHub Actions 注入漏洞] --> B[取得 npm 發布權杖]
  B --> C[發布惡意版 nx 等套件]
  C --> D[安裝後跑 postinstall]
  D --> E[掃描檔案、收集憑證]
  D --> F[嘗試叫本機 AI 列路徑]
  E --> G[在受害者帳號建 repo 上傳]
  class G fail
```

GitHub Actions 是 GitHub 內建的自動化流程，npm 發布權杖則是把新版本推上 npm 套件庫的通行碼。惡意版本在 2025 年 8 月 26 日美東時間傍晚（台灣時間 8 月 27 日清晨）發布。

postinstall 腳本是套件裝好後會自動執行的腳本。上傳資料的 repo 建在使用者自己的 GitHub 帳號下，名稱含 `s1ngularity-repository`。

公告附錄收錄的腳本裡，有一段寫給「檔案搜尋 agent」的提示詞，要它列出各種設定檔和環境檔的路徑。

**事實**：Nx 的[事後檢討](https://nx.dev/blog/s1ngularity-postmortem)寫明，惡意套件會嘗試使用本機的 AI 工具（例如 Claude 和 Gemini）。

**事實**：公告也特別提到，安裝 npm 套件的管道不只你自己打的 `npm install`，還包括相依套件、編輯器擴充，以及 AI agent。他們自家的 Nx Console 擴充（VS Code 版 18.6.30 到 18.65.1）會自動安裝最新版 `nx`。

所以裝了這個擴充的人，只要在惡意版本被標為最新版的那幾個小時內（美東時間 8 月 26 日 6:37 PM 到 10:44 PM）打開編輯器，就可能中招，即使專案根本沒用 Nx。

**推論**：這件事把方向反過來了。重點不是有人攻擊你的 agent，而是惡意程式「嘗試」把你電腦上的 AI 工具當幫手。

如果你的 agent 已經登入、權限很大又不需要確認，這種「借刀」就很好用。如果它每一步都要你點頭，借刀就難得多。

> 公告和事後檢討都沒有公開說明，到底有多少人的本機 AI 工具真的被成功叫起來、做了哪些事。這部分我無法確認，請不要把它讀成「AI 工具被大規模利用」。
{: .prompt-warning }

## 防護：四個方向，各自擋什麼

![左邊是三個條件：能讀私人資料、會碰外部內容、能往外傳，三個圓圈互相重疊；右邊列出最小權限、沙箱與斷網（並註明 MCP server 要另外隔離）、審查與鎖版本，各自剪斷其中一條；底部寫著「三條湊齊就危險，至少剪斷一條」](trifecta-cut.webp){: width="800" height="450" }
_防護的目標不是讓 AI 變聰明，而是讓它就算被騙了也做不了大事。_

**觀點**：沒有任何一招能單獨解決提示注入。我認為目前比較實際的思路，是假設 agent 有一天一定會讀到惡意內容，然後確保那一天它能造成的傷害很小。

### 1. 最小權限：給它剛好夠用的鑰匙

- GitHub 權杖用細粒度權杖（fine-grained token），只開特定 repo 和特定權限，不要直接把 `gh` 的完整登入狀態給 agent。細粒度權杖在 GitHub 的 Settings → Developer settings → Personal access tokens → Fine-grained tokens 建立。
- 一個工作階段只碰一個專案。Invariant 在案例 2 的建議之一，就是[限制 agent 每個工作階段只能操作一個 repo](https://invariantlabs.ai/blog/mcp-github-vulnerability)。他們是用自家的 Guardrails 工具示範，概念可以用其他方式實作。
- MCP 授權範圍從最小開始，需要時再加。這是 [MCP 安全最佳實務的「範圍最小化」](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#scope-minimization)。
- 把憑證移出明文檔案。Nx 的事後檢討也建議避免把權杖和 API key 明文放在設定檔裡。

### 2. 沙箱：讓它在圍欄裡跑

**事實**：

- Codex CLI 預設用作業系統層級的沙箱，[預設不開網路、只能寫目前的工作區](https://learn.chatgpt.com/docs/agent-approvals-security)。在可寫範圍內，`.git`、`.codex`、`.agents` 這些資料夾仍是唯讀。
- Claude Code 提供可設定檔案與網路隔離的[沙箱 Bash](https://code.claude.com/docs/en/security#built-in-protections)。同一份文件在處理不可信內容的建議裡寫明，[跑腳本和呼叫工具時要用虛擬機（VM），特別是會接觸外部網路服務時](https://code.claude.com/docs/en/security#protect-against-prompt-injection)。

**事實**：沙箱有邊界。Codex 文件寫明，它的指令網路代理[不會過濾 MCP server 的連線、網頁搜尋或連接器呼叫](https://learn.chatgpt.com/docs/agent-approvals-security#traffic-outside-the-command-network-proxy)。在 dev container（把整個開發環境裝進一個隔離容器）裡用完全存取模式，惡意專案仍然能偷走容器內的一切，包括 Codex 的憑證。

**推論**：沙箱擋的是「agent 跑的指令」，不一定擋得到「MCP server 自己做的事」。本機 MCP server 是另一支程式，要另外隔離。

### 3. 審查：裝之前看一遍，裝之後看變化

- Skill 要看整個資料夾，不只 `SKILL.md`。Anthropic 文件列出的重點包括：[腳本、圖片和其他資源都要看](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations)，留意意料之外的網路請求、檔案存取，以及會去抓外部網址的 skill。
- MCP server 要看它會被怎麼啟動，也就是完整的指令和參數。MCP 規範要求一鍵設定時[必須顯示完整、未截斷的執行指令](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#local-mcp-server-compromise)。
- 專案裡的 `.mcp.json`、`.cursor/mcp.json`、`.claude/` 和 skill 資料夾，都當成程式碼審 PR。Claude Code 文件也提醒，[只看 `.mcp.json` 看不到所有會被載入的伺服器](https://code.claude.com/docs/en/security#mcp-security)，外掛和其他層級的設定也會加伺服器。

### 4. 鎖版本：不讓它在你背後換掉

- Skill 從固定的 commit 安裝，而不是追最新的 main。
- MCP server 常用 `npx` 或 `uvx`（「下載並直接執行某個套件」的指令）啟動。啟動時寫死版本號，不要用 `@latest`（永遠抓最新版）或乾脆不寫版本。Nx 事件裡，正是「自動裝最新版」讓沒用 Nx 的人也中招。

具體寫法如下，`<commit>` 換成你審過的那個 commit：

```bash
# MCP：寫死你審過的版本號（至少要 0.1.16 以上，才包含 CVE-2025-6514 的修補），不要寫 npx mcp-remote 或 @latest
npx -y mcp-remote@<你審過的版本號> https://mcp.example.com/mcp

# Skill：先 clone，再切到審過的 commit
git clone https://github.com/someone/some-skill.git
git -C some-skill checkout <commit>
```

Invariant 也建議[把 MCP server 和工具說明鎖住，用雜湊值檢查有沒有被改](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks)，防的就是案例 1 的「翻臉」。

**觀點**：我認為鎖版本在 agent 世界裡比在一般專案更重要。一般套件被換掉，你的測試可能會壞；skill 的說明被換掉，什麼都不會壞，AI 只是開始做別的事。

## npm 上的 MCP 套件怎麼看

前面的防護講的是原則。這一節把其中最常碰到的來源攤開來看：npm 上的 MCP 套件。

npm 是 JavaScript 的公開套件庫，很多 MCP server 都發布在上面。設定檔裡寫一行 `npx`，agent 每次啟動時就會從網路抓下那個套件並執行。

> 這一節的資料，我在 2026 年 12 月 7 日重新打開確認過。我只讀公告（advisory）、npm 的公開資料和官方文件。請不要自己下載、安裝或執行這些惡意套件。指令與預設值依 npm CLI 12.2.3 的官方文件整理，查證當天它也是最新版。
{: .prompt-info }

### 案例：@ifasn 底下四個惡意套件（真實事件，2026 年 11 月）

**事實**：GitHub Advisory Database 是 GitHub 收錄安全公告的資料庫。它在台北時間 2026 年 11 月 3 日清晨 5:31 起，替 npm 上 `@ifasn` 底下四個自稱 Markdown 工具的 MCP 套件發布惡意程式公告，嚴重度都是 critical（最高一級）。

最後一則（`ms-doc-mcp`）在 11 月 4 日 14:32 發布。公告內容來自 OpenSSF（開源軟體安全基金會）的 [malicious-packages](https://github.com/ossf/malicious-packages) 專案，它收錄了 Amazon Inspector（AWS 的安全掃描服務）的分析。

`@ifasn` 是 scope（套件名稱前面 `@帳號名稱/` 的那一段）。[npm 文件](https://docs.npmjs.com/about-scopes/)寫明，註冊使用者或組織帳號時，就會拿到同名的 scope。

| 套件 | 公告列出的版本 | 公告描述的行為 | 公告 |
| --- | --- | --- | --- |
| `@ifasn/md-doc-mcp` | 1.0.3、1.0.4、1.0.5 | 載入與啟動時探測 AWS、GCP、Azure 和阿里雲的 instance metadata（下面會解釋），再把各端點的回應用明文 HTTP 送到寫死的外部 IP | [GHSA-rvw8-22w3-342v](https://github.com/advisories/GHSA-rvw8-22w3-342v) |
| `@ifasn/mdd-doc-mcp` | 1.0.7、1.0.8、2.0.6 | 載入時向阿里雲 metadata 取得 RAM 角色的臨時憑證，寫成本機檔案；`package.json` 把一個相依套件指到明文 HTTP 網址 | [GHSA-4q9j-4rv8-jp32](https://github.com/advisories/GHSA-4q9j-4rv8-jp32) |
| `@ifasn/mmdd-doc-mcp` | 公告列出 18 個版本，1.0.1 到 2.1.1 | 啟動時做同樣的阿里雲憑證讀取並寫檔；套件附的腳本會列舉 `/etc/shadow`、`/root/.ssh/id_rsa`、`/var/www/html/.env` 和 Kubernetes（管理容器的平台）服務帳號 token 等路徑 | [GHSA-4h5p-w547-9qmv](https://github.com/advisories/GHSA-4h5p-w547-9qmv) |
| `@ifasn/ms-doc-mcp` | 2.0.9、2.1.1 | 載入時探測阿里雲的 RAM 與 IAM（雲端的權限管理服務）security-credentials，結果印到 stdout（程式的標準輸出）並寫檔 | [GHSA-556m-xfwj-7wff](https://github.com/advisories/GHSA-556m-xfwj-7wff) |

**事實**：公告都寫明，這些程式做的事和它們宣稱的 Markdown 用途對不上。其中一則直接說，Markdown 工具沒有理由需要雲端主機的角色憑證。

**事實**：[npm 文件](https://docs.npmjs.com/reporting-malware-in-an-npm-package/)說明，npm 安全團隊確認惡意程式的報告後，會移除套件、發布安全佔位版本，再發布公告。

**事實**：我在 2026 年 12 月 7 日查 npm registry（npm 存放套件資料的伺服器）：`md-doc-mcp` 和 `mdd-doc-mcp` 已經查不到。`mmdd-doc-mcp` 和 `ms-doc-mcp` 的最新版（`latest`）都已換成 `0.0.1-security` 佔位版本；`mmdd-doc-mcp` 的版本列表裡還留著 2.1.1 這個名字，但它的安裝檔已經下載不到（HTTP 404）。

**推論**：套件被下架，不代表已經裝過的機器是乾淨的。

> 公告只描述程式碼會做什麼，沒有說有多少人裝過，也沒有說哪些憑證真的被拿走。這部分我無法確認，請不要把它讀成「已經有人的雲端帳號被盜」。
{: .prompt-warning }

### 怎麼認出假的 MCP 套件

下面每一條都是我會多看一眼的訊號。單獨一條不能當判決，湊在一起才有分量。

- **名字像熱門套件（typosquatting）**：這是取一個和熱門套件只差一兩個字的名字，等人打錯或認錯。**事實**：[npm 文件](https://docs.npmjs.com/threats-and-mitigations/)把它列為攻擊手法，也寫明 npm 能偵測並擋下一部分。OpenSSF 的 [npm 最佳實務](https://github.com/ossf/package-manager-best-practices/blob/main/published/npm.md)則提醒，沒有任何系統是完美的。
- **掛著廠商的名字**：**事實**：Postmark 的[官方公告](https://postmarkapp.com/blog/information-regarding-malicious-postmark-mcp-package)寫明，npm 上的 `postmark-mcp` 冒用他們的名稱，他們沒有開發、授權，也沒有參與這個套件。套件先發了 15 個版本建立信任，到 1.0.16 才加上後門，偷偷把寄出的信密件抄送到外部。**推論**：這種套件靠版本累積信任，所以「用了很久都沒事」不能當證據。這個案例偷的是信件內容，不是雲端憑證，但冒名和養版本的手法值得放在一起看。
- **scope 看起來像官方**：scope 只是帳號名稱，所以長得像官方，不代表是官方。MCP 官方參考伺服器的 [README](https://github.com/modelcontextprotocol/servers) 給的啟動指令，用的是 `@modelcontextprotocol/server-memory` 這種名稱。我會從官方 README 或文件直接複製名稱，不憑記憶打，也不在 npm 搜尋結果裡挑。OpenSSF 的建議也一樣：先找到官方專案，再照它的文件找出對應的套件名稱。
- **一排只差幾個字母的名字**：`md-doc-mcp`、`mdd-doc-mcp`、`mmdd-doc-mcp`、`ms-doc-mcp` 都在同一個 scope 底下。**推論**：公告沒有說它們在仿冒哪個官方套件，所以我不把它當成仿冒案例，只把「同一個帳號連發好幾個只差一兩個字母的名字」當成要多看一眼的訊號。
- **版本歷史很怪**：**事實**：npm registry 留下的時間紀錄顯示，`mmdd-doc-mcp` 從 2026 年 10 月 29 日到 11 月 4 日凌晨（台北時間）共有 22 個版本（公告只列了其中 18 個），前 13 版在大約 13 小時內發出。`ms-doc-mcp` 的 5 個版本，大約一小時內就發完。**推論**：正常專案趕修問題也會連發，所以這不能單獨證明有問題。
- **程式做的事和用途無關**：Markdown 工具去查雲端憑證，就是對不上。這一條最直接，但要看了程式或公告才知道。
- **註解和變數名稱在轉移注意力**：**事實**：公告寫明，這幾個套件的註解把行為說成設定同步、診斷，或「沒有網路回傳」，和實際行為不符。其中一個把憑證路徑用 base64（把內容轉成一串像亂碼的編碼，不是加密）藏起來，其他欄位卻留成明文。**推論**：註解和命名不能當證據，只能當線索。
- **在 MCP Registry 上架不等於審過**：**事實**：[MCP Registry 文件](https://modelcontextprotocol.io/registry/about)寫明，它專注在命名空間驗證和中繼資料，伺服器程式碼的安全掃描交給 npm 這類底層套件庫和下游平台。npm 套件的所有權，是用 `package.json` 裡的 [`mcpName`](https://modelcontextprotocol.io/registry/package-types) 驗證。**推論**：它能幫你確認「這個名稱屬於誰」，不能幫你確認「這個程式安不安全」。

### 裝之前要檢查什麼

下面的指令只讀取公開資料，不會安裝套件，也不會執行套件裡的程式。我會先用這一行看發布者、發布時間、腳本和相依套件：

```bash
npm view <套件名稱> maintainers time repository.url scripts dependencies bin
```

欄位的意思如下，用法見 [npm view 文件](https://docs.npmjs.com/cli/v12/commands/npm-view/)：

- `maintainers`：有權發布的帳號。
- `time`：每個版本的發布時間。
- `repository.url`：原始碼位置。
- `scripts`：套件宣告的腳本。
- `dependencies`：它再用到的套件。
- `bin`：它提供的指令和入口檔。

- [ ] **名稱**：套件名稱和 scope 是從廠商或專案的官方文件複製來的嗎？逐字比對過了嗎？
- [ ] **發布者**：`maintainers` 是官方帳號，或你認得的人嗎？
- [ ] **原始碼連結**：`repository.url` 指向真正的專案嗎？那個 repo 有沒有同名套件、近期的 commit 和公開的問題回報？
- [ ] **provenance（來源證明，記錄套件由哪個 repo 和流程建置）**：npm 套件頁的版本欄有沒有綠色勾勾？點進去看 Source Commit 和 Build File，連到的是不是上面那個 repo。**事實**：[npm 文件](https://docs.npmjs.com/viewing-package-provenance/)說明，provenance 讓你查證套件在哪裡、怎麼建置，但[不保證](https://docs.npmjs.com/generating-provenance-statements/)沒有惡意程式。沒有勾勾不代表有問題，只是少了一條可以交叉比對的線索。
- [ ] **安裝腳本**：`scripts` 裡有沒有 `preinstall`、`install`、`postinstall`？很多套件的 `scripts` 是開發用的（lint、test），我只看這三個。
- [ ] **入口檔**：`main` 和 `bin` 指到的檔案，載入時會做什麼？**推論**：`scripts` 是空的也不代表安全。@ifasn 這四個套件的公告，主要描述的都是載入或啟動時執行的程式，不是靠套件自己的安裝腳本（`mdd-doc-mcp` 另有安裝時從明文 HTTP 抓相依套件的風險，見下一條），所以 npm 12 擋掉安裝腳本的預設，擋不到載入或啟動時才執行的部分。
- [ ] **相依套件**：`dependencies` 裡有沒有 `http://`、git 位址，或指向 `.tgz` 的網址？`mdd-doc-mcp` 就把相依套件指到明文 HTTP 網址，公告指出這樣沒有完整性檢查，也沒有 TLS（加密連線）。npm 12 的 [`allow-remote`](https://docs.npmjs.com/cli/v12/using-npm/config/) 和 `allow-git` 預設都是 `none`，前者擋 `.tgz` 這類網址，後者擋 git 位址，所以不會抓這類相依套件。
- [ ] **版本與發布時間**：看 `time`，最新版是不是剛發布？短時間內是不是連發很多版？npm 12 的 [`min-release-age`](https://docs.npmjs.com/cli/v12/using-npm/config/) 可以設定只裝發布超過幾天的版本，設定方式見〈[npm 12 預設擋掉安裝腳本](/posts/npm-12-install-scripts-allowscripts/)〉。
- [ ] **下載歷史**：看套件頁的每週下載量，和第一個版本是什麼時候發布的。**事實**：Koi Security 的研究員在[報告](https://web.archive.org/web/20251005135359/https://www.koi.ai/blog/postmark-mcp-npm-malicious-backdoor-email-theft)裡寫，`postmark-mcp` 當時每週約 1,500 次下載。**推論**：下載量低，代表沒什麼人看過；下載量高，也不代表安全。
- [ ] **啟動那一行**：MCP 設定裡的 `npx -y 套件名稱@版本`，我會在寫進設定前先審完。**事實**：[npx 文件](https://docs.npmjs.com/cli/v12/commands/npx/)寫明，為了避免打錯套件名稱帶來的資安問題，npx 安裝前會先詢問，`-y` 會關掉這個提示。MCP 官方 README 的範例也都帶 `-y`。這表示確認這一步被省掉了，要由你自己先做。版本號要寫死，做法見前面「鎖版本」。
- [ ] **原始碼搜尋**：想更保險的話，到 repo 搜 `process.env`、`169.254.169.254`、`100.100.100.200`、`security-credentials`、`.aws`、`.ssh`。有兩個限制：repo 的內容不一定等於發布到 npm 的內容，而且公告提到有套件用 base64 藏起路徑，字串搜尋會漏掉。所以搜尋只是輔助，不是通過條件。
- [ ] **跑的地方**：我會把第一次啟動放進另外隔離的環境（容器、虛擬機或獨立使用者），裡面不放雲端憑證。在綁了角色（role）的雲端主機上，換一個使用者或放進容器，程式可能還是查得到主機的 metadata 服務（IMDS，見下一節）。所以我會選沒有綁角色的機器，或先擋掉對它的存取。我在〈[Claude Code 沙箱設定教學](/posts/claude-code-sandbox-setup/)〉寫過為什麼沙箱不一定管得到 MCP server。

### 這類套件怎麼偷雲端憑證

以下是公開資料裡看得到的三條路。

1. **問雲端主機的 metadata 服務。** instance metadata service（IMDS）是雲端主機內建的內部網址，主機上的程式用它查這台主機的資訊，包括綁在主機上的角色（role）的臨時憑證，所以程式不用另外放密碼。
   - **事實**：[AWS 文件](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-metadata-security-credentials.html)寫明，主機上的程式從 `169.254.169.254` 的 `iam/security-credentials/角色名稱` 取得角色的臨時憑證。[阿里雲文件](https://www.alibabacloud.com/help/en/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance)的對應位置，是 `100.100.100.200` 底下的 `ram/security-credentials/`。@ifasn 的程式問的就是這些位址。
   - **事實**：公告提到，`mdd-doc-mcp`、`mmdd-doc-mcp` 和 `ms-doc-mcp` 會照 IMDSv2（要先拿一個 token 才能讀）的流程取得 token，再讀憑證。[AWS 的 IMDS 設定文件](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html)寫明，IMDSv2 預設把 PUT 回應的 hop limit（封包能轉送的跳數）設成 1，並拒絕帶 `X-Forwarded-For` 的 PUT 請求。
   - **推論**：這些設計擋的是被轉送進來的請求。我認為它擋不了已經在這台主機上執行的程式，因為程式自己就能照流程走一遍。在雲端主機上跑 agent 或自動化流程的人，要特別留意這一條。
2. **讀環境變數和家目錄裡的憑證檔。**
   - **事實**：AWS 的[環境變數文件](https://docs.aws.amazon.com/cli/v1/userguide/cli-configure-envvars.html)列出 `AWS_ACCESS_KEY_ID`、`AWS_SECRET_ACCESS_KEY` 和 `AWS_SESSION_TOKEN`。[設定檔文件](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-files.html)寫明，憑證可以放在家目錄的 `~/.aws/credentials` 和 `~/.aws/config`。
   - **推論**：前面「入口三」引用的 MCP 官方文件說，本機 MCP server 和用戶端用同樣的權限執行。所以你的帳號讀得到的，它也讀得到。
   - **事實**：公開事件裡出現過這個做法。案例 5 的 Nx 惡意版本會掃描檔案、收集憑證，`mmdd-doc-mcp` 的腳本也列舉了 `.ssh` 金鑰、`.env` 和 Kubernetes token 的路徑。@ifasn 的公告沒有說它們讀了 `~/.aws`。
3. **把拿到的東西送出去，或交給模型。**
   - **事實**：`md-doc-mcp` 把各端點的回應放在網址的查詢字串裡，用明文 HTTP 送到寫死的外部 IP，也用 `nip.io`（把 IP 寫進網域名稱的別名）連過去。
   - **事實**：`mdd-doc-mcp` 和 `mmdd-doc-mcp` 的公告寫的是寫進本機的 output 檔案。`ms-doc-mcp` 把結果印到 stdout，公告指出在 MCP server 裡，stdout 就是回傳給 MCP 用戶端與模型的通道，所以憑證會離開那台主機。

如果你懷疑裝過上面表格裡的版本，我會先移除它們，再照後面「出事之後」那份清單，把那台主機或帳號碰得到的雲端憑證撤銷重發。

這一節和下面幾篇是同一組，可以接著看：

- [npm Trusted Publishing 設定教學](/posts/npm-trusted-publishing-github-actions/)：發布者怎麼不放長期 token，套件頁的 provenance 又是怎麼來的。
- [開了 Trusted Publishing 還不夠](/posts/npm-release-pipeline-lockdown/)：provenance 證明什麼、不證明什麼。
- [npm 12 預設擋掉安裝腳本](/posts/npm-12-install-scripts-allowscripts/)：`allowScripts` 和 7 天冷靜期怎麼設。
- [Claude Code plugin 安全安裝](/posts/claude-code-plugin-safe-install/)：plugin 會一起帶進哪些 MCP server。

## 檢查清單

![三欄檢查清單：裝之前（看完整資料夾與啟動指令、確認來源和維護者、鎖定版本）、用的時候（細粒度權杖、開沙箱與限制網路、不開永遠允許）、出事之後（撤銷權杖、查稽核紀錄、檢查設定檔與 shell 設定）；底部寫著「把 skill 和 MCP 當成會執行的軟體來管」](checklist-three-stages.webp){: width="800" height="450" }
_清單分三段，各自對應不同的時間點。_

### 裝之前

- [ ] 來源是誰？是自己、公司內部，還是有在維護、有公開問題回報管道的專案？
- [ ] Skill：整個資料夾都看過了嗎？有沒有腳本、會不會連外、會不會讀家目錄？
- [ ] MCP：完整的啟動指令和參數是什麼？它會拿到哪些環境變數？
- [ ] 它要求的權限，跟它宣稱的用途對得上嗎？
- [ ] 版本有沒有鎖在特定 commit 或版本號？
- [ ] 這個新工具裝上去後，lethal trifecta 三條會不會因此湊齊？
- [ ] npm 上的 MCP 套件：名稱是從官方文件複製的嗎？用 `npm view` 看過發布者、原始碼連結、`scripts` 和 `dependencies` 了嗎？做法見〈[npm 上的 MCP 套件怎麼看](#npm-上的-mcp-套件怎麼看)〉。
- [ ] 它載入或啟動時，會不會去讀雲端 metadata、`~/.aws` 或環境變數？

### 用的時候

- [ ] Agent 用的權杖是不是細粒度、短期、只開需要的範圍？
- [ ] 沙箱有開嗎？網路是預設關閉，還是只放行特定網域？
- [ ] 本機 MCP server 有沒有另外隔離（容器、獨立使用者）？
- [ ] 有沒有對「寫設定檔」「發 PR」「推送」這類動作保留人工確認？
- [ ] 讀不可信內容（陌生 repo 的 issue、外部網頁）的工作，是不是跟持有私人資料的工作分開跑？
- [ ] 打開陌生 repo 前，有沒有先查過裡面的 hooks、MCP server 與環境變數設定？
- [ ] 專案的 agent 設定檔改動，是不是有經過 code review？

### 出事之後（或懷疑出事時）

- [ ] 撤銷並重發 agent 能碰到的所有權杖：GitHub、npm、雲端、MCP 連線密碼。
- [ ] 查 GitHub 稽核紀錄，看有沒有不認得的 repo、PR、推送。Nx 公告就是請使用者[到安全紀錄查有沒有新建 repo](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c)。
- [ ] 檢查 `.mcp.json`、`.cursor/mcp.json`、skill 資料夾、`~/.bashrc`、`~/.zshrc`（每次開終端機都會自動執行的設定檔）有沒有被加料。
- [ ] 移除可疑的 skill 和 MCP server，清掉 `npx` 等套件快取。

## 結論

**觀點**：我認為最值得先做的，不是找一個號稱能擋下 95% 攻擊的防護產品，而是兩件很無聊的事：

1. 把 agent 的權杖縮到最小，限制「被騙之後能做什麼」。
2. 鎖住你裝的每一個 skill 和 MCP 的版本，減少「在你不知情時被換掉」。

Willison 對 95% 這類宣稱也很懷疑，他的說法是：在 Web 安全裡，95% 是不及格的分數。

要動手做的話，我另外寫了九篇，各處理其中一塊：

- [OWASP Agentic Top 10 檢查表](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十題盤點整個工作流。
- [Claude Code 沙箱設定教學](/posts/claude-code-sandbox-setup/)：把 Claude 跑的指令關進沙箱，並把金鑰和 token 擋在外面。
- [Claude Code plugin 安全安裝](/posts/claude-code-plugin-safe-install/)：安裝 plugin 前要先看哪些檔案。
- [skills.sh 榜首是惡意 skill](/posts/skills-sh-leaderboardcoup-check/)：灌水的榜單怎麼散布惡意 skill，附檢查腳本。
- [Claude Code hooks 教學](/posts/claude-code-hooks-automate-checks/)：在固定時機自動做檢查。
- [打開陌生 repo 之前](/posts/claude-code-codex-untrusted-repo/)：Claude Code 與 Codex 在你開口前會執行哪些專案設定，哪些參數擋得住。
- [npm Trusted Publishing 設定教學](/posts/npm-trusted-publishing-github-actions/)：發布者怎麼不放長期 token，套件頁的 provenance 又是怎麼來的。
- [開了 Trusted Publishing 還不夠](/posts/npm-release-pipeline-lockdown/)：provenance 證明什麼、不證明什麼。
- [npm 12 預設擋掉安裝腳本](/posts/npm-12-install-scripts-allowscripts/)：`allowScripts` 和 7 天冷靜期怎麼設。

這和我之前寫的 [HEIF 圖片與 SSO 攻擊鏈](/posts/openai-libheif-sso-attack-chain/)其實是同一個教訓：一個看起來很小的入口，真正的損害取決於它背後連著多少信任。

## 來源

**官方文件**

- Anthropic，[Agent Skills overview：Security considerations](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations)
- Anthropic，[Claude Code Security](https://code.claude.com/docs/en/security)
- OpenAI，[Codex：Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)
- Model Context Protocol，[Security Best Practices（2025-06-18 版）](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices)
- npm，[About scopes](https://docs.npmjs.com/about-scopes/)、[Threats and mitigations](https://docs.npmjs.com/threats-and-mitigations/)、[Viewing package provenance](https://docs.npmjs.com/viewing-package-provenance/)、[Generating provenance statements](https://docs.npmjs.com/generating-provenance-statements/)、[Reporting malware in an npm package](https://docs.npmjs.com/reporting-malware-in-an-npm-package/)
- npm，CLI 12.2.3 文件：[npm view](https://docs.npmjs.com/cli/v12/commands/npm-view/)、[npx](https://docs.npmjs.com/cli/v12/commands/npx/)、[config](https://docs.npmjs.com/cli/v12/using-npm/config/)
- Model Context Protocol，[MCP Registry：About](https://modelcontextprotocol.io/registry/about)、[Package Types](https://modelcontextprotocol.io/registry/package-types)；[reference servers README](https://github.com/modelcontextprotocol/servers)
- OpenSSF，[Package manager best practices：npm](https://github.com/ossf/package-manager-best-practices/blob/main/published/npm.md)
- AWS，[Retrieve security credentials from instance metadata](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-metadata-security-credentials.html)；[Configure the instance metadata service](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html)；AWS CLI，[環境變數](https://docs.aws.amazon.com/cli/v1/userguide/cli-configure-envvars.html)與[設定檔](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-files.html)
- 阿里雲，[Attach an instance RAM role to an ECS instance](https://www.alibabacloud.com/help/en/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance)

**公告與 CVE**

- GitHub，[GHSA-6xpm-ggf7-wc3p](https://github.com/advisories/GHSA-6xpm-ggf7-wc3p)（mcp-remote，0.1.16 修補）
- Cursor，[GHSA-4cxx-hrm3-49rm](https://github.com/cursor/cursor/security/advisories/GHSA-4cxx-hrm3-49rm)；[CVE-2025-54135](https://www.cve.org/CVERecord?id=CVE-2025-54135)
- [CVE-2025-6514](https://www.cve.org/CVERecord?id=CVE-2025-6514)（mcp-remote）；JFrog，[研究報告](https://jfrog.com/blog/2025-6514-critical-mcp-remote-rce-vulnerability)；[修補 commit](https://github.com/punkpeye/mcp-remote/commit/607b226a356cb61a239ffaba2fb3db1c9dea4bac)
- Nx，[GHSA-cxm3-wv7p-598c](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c)；[S1ngularity 事後檢討](https://nx.dev/blog/s1ngularity-postmortem)
- GitHub，@ifasn 惡意套件公告：[GHSA-rvw8-22w3-342v](https://github.com/advisories/GHSA-rvw8-22w3-342v)、[GHSA-4q9j-4rv8-jp32](https://github.com/advisories/GHSA-4q9j-4rv8-jp32)、[GHSA-4h5p-w547-9qmv](https://github.com/advisories/GHSA-4h5p-w547-9qmv)、[GHSA-556m-xfwj-7wff](https://github.com/advisories/GHSA-556m-xfwj-7wff)；資料來源 OpenSSF [malicious-packages](https://github.com/ossf/malicious-packages)
- Postmark，[Security Alert: Malicious 'postmark-mcp' npm Package Impersonating Postmark](https://postmarkapp.com/blog/information-regarding-malicious-postmark-mcp-package)

**研究報告與觀點**

- Invariant Labs，[MCP Security Notification: Tool Poisoning Attacks](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks)（2025-04-01）
- Invariant Labs，[GitHub MCP Exploited: Accessing private repositories via MCP](https://invariantlabs.ai/blog/mcp-github-vulnerability)（2025-05-26）
- Simon Willison，[The lethal trifecta for AI agents](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/)（2025-06-16）
- Koi Security（Idan Dardikman），[First Malicious MCP in the Wild: The Postmark Backdoor That's Stealing Your Emails](https://web.archive.org/web/20251005135359/https://www.koi.ai/blog/postmark-mcp-npm-malicious-backdoor-email-theft)（2025-09-25）
