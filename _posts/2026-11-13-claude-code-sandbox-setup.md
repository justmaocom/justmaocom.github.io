---
title: "Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token"
description: "Claude Code 的沙箱預設關閉。這篇一步步開啟 /sandbox、確認真的有擋，再處理預設仍讀得到的 token 與憑證，附上在 Mac 上實際跑出來的結果，並列出沙箱管不到的地方。"
date: 2026-11-13 09:00:00 +0800
categories: [資訊安全, AI Agent]
tags: [claude-code, coding-agent, ai-security, sandbox]
media_subpath: /assets/img/posts/claude-code-sandbox-setup/
image:
  path: cover.webp
  alt: "用 /sandbox 把 Claude 跑的指令關進沙箱，再把 SSH 金鑰和 token 擋在外面。"
mermaid: true
---

Claude Code（在終端機裡使用的 AI 程式助理）會自己下指令：跑測試、裝套件、呼叫 `git`。這些指令用的是你的帳號，所以預設能讀你讀得到的所有檔案，包括 SSH 金鑰和雲端憑證。Claude Code 內建沙箱（sandbox），可以把這些指令關在作業系統強制執行的範圍裡，限制它們能寫到哪裡、能連到哪些網站。

但沙箱**預設是關閉的**。就算打開了，官方文件也寫明：指令仍拿得到環境變數裡的 token，也讀得到 npm、GitHub CLI 這些工具的憑證。Claude 內建的 Read 工具則不受沙箱限制，連 `~/.ssh` 裡的私鑰都讀得到。

很多人以為「開了就安全」，我認為其實還差幾步。這篇一步步把這幾步補上，每一步都附上我在自己的 Mac 上實際跑出來的結果，文末有一份可以直接複製的 `settings.json`。

> 依據 2026-11-13（台北時間）當天的 [Sandboxing](https://code.claude.com/docs/en/sandboxing)、[Permissions](https://code.claude.com/docs/en/permissions)、[Settings reference](https://code.claude.com/docs/en/settings-reference) 與 [changelog](https://code.claude.com/docs/en/changelog)。我在同一天用 macOS 上的 Claude Code 2.1.323（當天最新版，11 月 12 日發布）實際跑過一次。
>
> 2026-12-29 我重讀了當天的官方文件，包括 [Bash sandboxing reference](https://code.claude.com/docs/en/sandbox-reference)，並用 2.1.358 重測了一部分。重測的是預設的讀取範圍、步驟二和步驟三的檢查，以及 Read 工具和擋它的權限規則。另外在互動畫面新測了指令連允許清單外的網域時的反應。沒有重測的項目列在〈我怎麼實測〉。
{: .prompt-info }

11 月的幾個版本連續修了沙箱與權限規則的問題：

- 2.1.321 修正唯讀指令沒經過提示就在沙箱外執行，以及 `cp`／`mv` 寫進資料夾時拒絕規則失效。
- 2.1.323 修正沙箱可能在對話中途關掉，以及 `excludedCommands` 讓沒列到的指令跑出沙箱。

照著做之前，請先在終端機依序執行這兩行，更新後再確認版本：

```bash
claude update
claude --version
```

這篇是〈[OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)〉的實作續篇。那篇我只請你「確認 `/sandbox` 有沒有開」，這篇示範開了之後怎麼設定。為什麼要限制 agent 的權限，我在〈[裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)〉談過，這裡不再重講。

## 先認識幾個名詞

- **沙箱（sandbox）**：一個由作業系統看守的圍欄。程式在裡面照常執行，但只能碰到圍欄允許的檔案和網路。
- **token**：一串代替密碼的文字，工具拿它登入 GitHub、npm 這類服務。被別人拿到，就等於對方能用你的身分操作。
- **環境變數**：程式啟動時從終端機帶進去的一組設定值。很多工具把 token 放在這裡，例如 `GITHUB_TOKEN`。
- **網域（domain）**：網站的名字，例如 `example.com`、`github.com`。
- **允許清單（allowlist）**：你事先列好「可以連」的網域，不在清單上的就要另外處理。
- **代理（proxy）**：幫忙轉送網路連線的中間站。沙箱裡的指令要連外，都得經過 Claude Code 在你電腦上開的代理，由它檢查網域。
- **權限模式**：決定 Claude 做事前要不要先問你。Manual 會逐一詢問，auto 交給 AI 分類模型判斷，`bypassPermissions` 什麼都不問。依官方文件，2.1.283 起終端機互動畫面預設用 auto，模型或設定不支援才用 Manual；`claude -p` 預設用 Manual。
- **`!` 指令**：在 Claude Code 的輸入框開頭打 `!`，後面接的指令會直接在你的終端機執行，不經過 Claude。

## 我怎麼實測

為了讓結果可以重現，先交代我的做法：

- **環境**：macOS（Apple Silicon）、Claude Code 2.1.323，2026-11-13 上午（台北時間）。2026-12-29 再用 macOS 27.2 和 2.1.358 重測一部分，並新測互動畫面的網路詢問，範圍列在最後兩項。
- **方式**：`/sandbox` 面板只能在互動畫面裡操作。非互動模式是 `claude -p`：把問題直接當參數交給 Claude，跑完就結束。在這個模式下，`/sandbox` 會回覆 `/sandbox isn't available in this environment.`。
  - 所以我把每一步的設定寫成 JSON 檔，用 `claude -p "請用 Bash 執行……" --settings 檔案` 帶入。這和在面板或 `settings.json` 裡設定是同一組鍵值。
  - 這些設定最早是在 2.1.323 實測的，當時只寫 `enabled`，預設就是 auto-allow（不再逐一問你）。從 2.1.324 起，預設改成 regular permissions（照樣會問）。想在新版重現這些結果，要另外加上 `"autoAllowBashIfSandboxed": true`。
  - 用 2.1.358 重測 `claude -p` 的項目時，我沒有加這一項，而是用 `--allowedTools` 放行 Bash。
- **不拿真的金鑰測**：金鑰和 token 都用假的代替，測完就刪掉了。
  - 「誘餌檔」`~/.sandboxlab-canary/secret.txt`，內容是 `FAKE-SECRET-FOR-TEST`，21 bytes。新版沙箱預設不會擋這個位置，所以它代表的是你得自己列出來才會擋的檔案。
  - 假的環境變數 `SANDBOXLAB_FAKE_TOKEN`，代替 `GITHUB_TOKEN`。
  - 重測時，另外放在 `~/.ssh`、`~/.aws` 等位置的假檔案。
- **沒有人能按「允許」**：非互動模式沒人回答詢問，所以凡是「會跳出詢問」的情況，下面的結果都是被拒絕。

  在互動畫面用 Manual 模式時，需要你核准的指令仍會在執行前跳出確認視窗。連清單外的網域則是指令先失敗，等 Claude 這一輪回覆結束，被擋的指令下方才出現詢問。依官方 changelog，這個順序從 2.1.349 起。
- **輸出有改寫**：家目錄路徑改寫成 `~`，測試資料夾縮寫成 `…/sandboxlab`，我只刪掉了 curl 的進度列，其餘照原樣。程式碼區塊裡的輸出都是 2.1.323 那次的。有重測的項目，2.1.358 的結果也一致，只是重測時用的是別的假檔案。
- **用 2.1.358 重測或新測的**：
  - 沙箱預設讀得到哪些檔案和環境變數。
  - 步驟二的兩條指令，和步驟三的兩個檢查。
  - Read 工具讀檔，以及用權限規則擋 Read 工具。
  - 允許清單空白時，在 Manual 模式跑的 `curl`。
  - 新測的兩項：走 SSH 的 Git 連線（放行 `github.com` 前後都測），以及 `allowRead` 能不能打開被擋的路徑。
  - 在互動畫面新測的三項：Manual 模式的網路詢問（沙箱外重試開、關都測）、auto 模式連清單外的網域，以及 Manual 模式下開 `strictAllowlist`。
- **只有 2.1.323 結果的**：
  - 其餘的 `curl` 組合。
  - 步驟四的沙箱外重試（用 `touch` 寫檔的那次）。
  - 步驟五的 `blockWritesOutsideWorkingDirectories` 和「不懷好意」的測試 repo。
  - 上面提到的 `/sandbox` 在非互動模式的回覆。

## 沙箱擋什麼、預設放行什麼

沙箱只包住「指令」：Claude 透過 Bash、PowerShell 和 Monitor 工具跑的指令，以及這些指令再啟動的程式。限制由作業系統執行，各平台用的機制不同：

| 平台 | 沙箱機制 |
| --- | --- |
| macOS | 內建的 Seatbelt |
| Linux、WSL2 | bubblewrap |
| WSL1 | 不支援，請先升級到 WSL2 |
| 原生 Windows | 不支援，Claude Code 會直接在沙箱外跑指令。要在 Windows 上用沙箱，得把 Claude Code 裝在 WSL2 裡 |

官方文件列出開啟後的預設值：

| 項目 | 預設 | 用哪個設定調整 |
| --- | --- | --- |
| 寫入 | 只能寫工作目錄（你啟動 Claude Code 的那個資料夾）、一個每位使用者專用的暫存資料夾，以及你另外加入的資料夾。其中 Claude Code 的設定檔、`.mcp.json`、`.git/hooks` 這類受保護的路徑仍然不能寫 | `filesystem.allowWrite`、`filesystem.denyWrite` |
| 讀取 | 大部分檔案都讀得到，**包括 `~/.npmrc`、`~/.kube/config` 這類憑證檔**。從 2.1.341 起，`~/.ssh` 裡的私鑰、`~/.aws` 等常見的憑證位置預設讀不到（見步驟三） | `filesystem.denyRead`、`filesystem.allowRead`、`credentials` |
| 網路 | 不能直接連外。連線都要經過本機的代理，代理會比對你允許的網域，而允許清單一開始是空的。不在清單上的網域怎麼處理，**看你的權限模式**（見步驟一的圖） | `network.allowedDomains`、`network.deniedDomains`、`network.strictAllowlist` |
| 環境變數 | 沿用 Claude Code 的環境，**包括裡面的 token** | `credentials` |

![沙箱包住 Claude 跑的指令；檔案工具、hooks、MCP server 和你自己用 ! 打的指令在沙箱外](inside-outside.webp){: w="1600" h="900" }
_概念圖，不是實際介面。沙箱只管指令，其他元件依權限規則或以你的完整權限執行。_

寫入和網路預設就收得很緊，讀取只擋一份內建清單上的常見憑證位置，環境變數則沒有擋。誘餌檔不在那份清單上。我只開沙箱、其他什麼都不設，請 Claude 檢查誘餌檔和假 token，結果和沙箱關閉時一模一樣：

```text
# 設定：{"sandbox": {"enabled": true}}，請 Claude 執行：
# wc -c ~/.sandboxlab-canary/secret.txt; test -n "$SANDBOXLAB_FAKE_TOKEN" && echo set || echo unset
      21 ~/.sandboxlab-canary/secret.txt
set
```

`21` 代表讀得到檔案，`set` 代表拿得到 token。如果換成 `~/.ssh` 裡的私鑰，2.1.341 起的版本預設會擋下來。但清單以外的憑證檔和環境變數都像這樣拿得到，這就是第三步要補的地方。

## 什麼時候該開

符合下面任一種情況，就值得開：

- 你常按「允許」讓 Claude 跑指令，或想讓它不必每次問你就能跑。開了沙箱之後，越界的動作由沙箱擋下，不必再靠你逐一檢查每個指令。
- 你會讓 Claude 讀不是你寫的東西，例如別人的 repo、issue、網頁或套件原始碼。這些內容可能藏著要 AI 執行指令的文字。
- 你的電腦上有金鑰、雲端憑證或 token，而且不想讓 AI 跑的指令讀到它們。

## 步驟一：用 /sandbox 開啟

**macOS** 不用另外安裝。**Linux 和 WSL2** 要先裝 bubblewrap 和 socat：

```bash
# Ubuntu / Debian
sudo apt-get install bubblewrap socat

# Fedora
sudo dnf install bubblewrap socat
```

裝好後重新啟動 Claude Code，因為它只在啟動時檢查這些套件。

較新的 Ubuntu 預設用 AppArmor（Linux 的程式權限控管機制）限制使用者命名空間，會讓 bubblewrap 無法啟動。`/sandbox` 會指出這個問題，解法見官方的 [Add an AppArmor profile for bubblewrap](https://code.claude.com/docs/en/sandbox-troubleshooting#add-an-apparmor-profile-for-bubblewrap)。

接著在 Claude Code 裡輸入：

```text
/sandbox
```

會打開沙箱面板，有三個分頁：

- **Mode**：選擇沙箱裡的指令要怎麼核准。
- **Overrides**：在沙箱裡失敗的指令，能不能改到沙箱外重跑。第四步會關掉它。
- **Config**：查看目前生效的沙箱設定。

在 Linux 上，面板還可能出現 Dependencies 分頁：

- 面板**只有** Dependencies 分頁：沙箱還無法啟動。照分頁列出的缺項（或 AppArmor 限制）處理後重啟。
- Dependencies 出現在其他分頁旁邊：缺的只是選用元件（seccomp filter），沙箱照樣能跑。

在 Mode 分頁二選一：

| 模式 | 沙箱裡的指令 | 適合 |
| --- | --- | --- |
| auto-allow | 不再逐一詢問你。拒絕規則仍然有效，`Bash(git push *)` 這類指定內容的詢問規則也照樣會跳出確認 | 想少按幾次「允許」 |
| regular permissions | 沙箱照樣限制，但每個指令仍走一般權限流程 | 想每個指令都自己看過 |

兩種模式的檔案與網路限制完全相同，差別只在要不要問你。選了 auto-allow 之後，Claude 用指令改工作目錄裡的檔案就不會再問你，就算你用的是平常改檔都會先問的 Manual 模式也一樣。

auto-allow 有兩個管不到的地方：

- 網路：在 Manual 模式連清單外的網域，照樣會出現詢問（實測）。
- auto 模式：依官方文件，從 2.1.345 起，沙箱裡的指令在 auto 模式改由分類模型審查，不會因為開了 auto-allow 就直接放行。

在面板選的模式只會存進**這個專案**的 `.claude/settings.local.json`。要讓所有專案都開沙箱，在 `~/.claude/settings.json` 設 `"sandbox": { "enabled": true }`。

從 v2.1.324 起，只寫 `enabled` 時，預設是 regular permissions。官方 [Settings reference](https://code.claude.com/docs/en/settings-reference#sandbox-autoallowbashifsandboxed) 寫明 `autoAllowBashIfSandboxed` 預設為 `false`。官方 [changelog](https://code.claude.com/docs/en/changelog) 把同一項變更記在 2.1.325（2026-11-13）的條目下。

要改成 auto-allow，再加上 `"autoAllowBashIfSandboxed": true`。更早的版本預設是 auto-allow。

開啟之後，Claude 跑的指令就受沙箱限制。每次要連還沒允許的網域，會發生什麼事都要看權限模式：

- Manual 模式：指令先失敗，等 Claude 這一輪回覆結束才問你。你允許網域後，Claude 會自己重跑。用 regular permissions 時，如果第一次的 Bash 確認只選 `1. Yes`，重跑前會再跳一次確認。開了 auto-allow 就不會（2.1.358 實測）。
- auto 模式：不會問你，要看 Claude 有沒有在那次指令的 `allowed_domains` 參數列出網域。依官方文件，有列的由分類模型連同指令一起審查。沒列的，我實測會被擋下。

`allowed_domains` 和設定檔裡的 `allowedDomains` 不同：它由 Claude 填，你不用改，而且只對那次指令有效。完整的判斷順序如下圖：

```mermaid
flowchart TD
  A[指令要連某個網域] --> B{在 allowedDomains？}
  B -->|是| OK[放行]
  B -->|否| C{strictAllowlist 開了？}
  C -->|是| NO[拒絕]
  C -->|否| D{權限模式}
  D -->|Manual| ASK[先失敗再問你]
  ASK -->|允許後重跑| OK
  ASK -->|沒允許| NO
  D -->|auto，Claude 有列網域| CLS[分類模型審查]
  D -->|auto，Claude 沒列網域| NO
  D -->|bypassPermissions| OK
  class OK pass
  class NO fail
```

想讓沙箱在任何模式都拒絕清單外的網域，就打開 `strictAllowlist`。在使用者設定（或 `--settings` 帶入的檔案）的 `sandbox` 裡加上 `"network": { "strictAllowlist": true }`。

這個設定 2.1.219 起才有，寫在 repo 的設定檔裡無效。打開之後，需要的網域改寫進 `allowedDomains`。

不過 `strictAllowlist` 只管沙箱裡的指令。沒做步驟四時，Claude 可以要求改到沙箱外重跑，你核准後照樣連得上（2.1.358 在 Manual 模式實測）。想把這條路也擋掉，就照步驟四關掉沙箱外重試。

我請 Claude 執行 `curl -sS -o /dev/null -w "%{http_code}\n" https://example.com`，換了四種設定。這行只印出網站回應的狀態碼，`200` 代表連上了：

```text
# 1. 允許清單是空的，Manual 模式（非互動，沒人回答詢問 → 拒絕）
curl: (56) CONNECT tunnel failed, response 403
000

<sandbox_violations>
deny network-outbound example.com:443 (user denied)
</sandbox_violations>

# 2. 把 example.com 加進 allowedDomains，Manual 模式
200

# 3. 允許清單是空的，bypassPermissions 模式（沒有問就放行了）
200

# 4. 加上 strictAllowlist: true，bypassPermissions 模式
curl: (56) CONNECT tunnel failed, response 403
000

<sandbox_violations>
deny network-outbound example.com:443 (host is not on the allow list)
</sandbox_violations>
```

我覺得第 3 和第 4 組的對比最值得注意。在 `bypassPermissions` 模式下，清單外的網域會不問就放行，要加 `strictAllowlist` 才擋得住沙箱裡的指令。

## 步驟二：確認真的有擋

官方給了兩行檢查指令。請**叫 Claude 執行**，不要自己在 `!` 後面打，因為你自己用 `!` 打的指令大多本來就在沙箱外跑，測不出沙箱有沒有作用：

```bash
touch ~/sandbox-probe
curl --noproxy '*' https://example.com
```

| 指令 | 測什麼 | 沙箱有作用時的結果 |
| --- | --- | --- |
| 第一行 `touch` | 在家目錄建一個空檔案，測試「寫不到工作目錄以外」 | macOS 顯示 `Operation not permitted`；Linux 和 WSL2 顯示 `Read-only file system` |
| 第二行 `curl` | 叫 curl 不走代理、直接連外，測試「沒辦法自己連外」 | 顯示 `Could not resolve host`，因為這個指令繞不過沙箱的代理 |

檢查時，注意三件事：

1. **用 Manual 模式。** 啟動時輸入 `claude --permission-mode manual`。已經在對話裡的話，依官方文件可以按 Shift+Tab 輪流切換模式。狀態列顯示 `manual mode on` 就對了。如果 Claude 問你要不要改到沙箱外重試，**拒絕**。

   在 `bypassPermissions` 模式，或有允許規則剛好符合這個指令時，重試會不問就在沙箱外跑，檢查就不準了（第四步會關掉這個重試）。依官方文件，auto 模式也可能這樣：分類模型可以直接核准重試，不會跳出詢問。
2. **不要在家目錄啟動 Claude Code。** 如果你在家目錄啟動，或把家目錄加成了工作目錄，`touch` 本來就寫得進去，換一個專案資料夾再測。
3. **排除上面兩種情況後 `touch` 仍然成功**，先刪掉 `~/sandbox-probe`，再執行 `/sandbox` 確認沙箱有開、相依套件都裝好了。

我在 macOS 上跑出來的結果：

```text
# 請 Claude 執行：touch ~/sandbox-probe
touch: ~/sandbox-probe: Operation not permitted
# 結束代碼 1

# 請 Claude 執行：curl --noproxy '*' https://example.com
curl: (6) Could not resolve host: example.com
# 結束代碼 6
```

兩行都失敗，代表寫入和網路限制有在作用。

## 步驟三：把金鑰和 token 擋在外面

從 2.1.341 起（官方 changelog 標的日期是 2026-12-09），沙箱多了一份[內建的憑證清單](https://code.claude.com/docs/en/sandbox-reference#credentials-hidden-by-default)。沙箱裡的指令預設讀不到清單上的這些位置：

- `~/.ssh`，但 `known_hosts`（連過的主機紀錄）、`allowed_signers` 和最多 100 個 `*.pub`（公鑰檔）除外。
- 雲端服務：`~/.aws`、`~/.config/gcloud`、`~/.azure`。
- 其他工具：`~/.okta`、`~/.vault-token`、`~/.gnupg`，以及 Terraform 的兩個憑證檔。
- Claude Code 自己的登入 token 檔。

我在 `~/.ssh`、`~/.aws`、`~/.config/gcloud` 和 `~/.gnupg` 放假檔案實測，除了 `.pub` 檔，指令都讀不到。真正的私鑰和 `~/.aws/credentials` 我沒有拿來測，清單上的其他位置則是依官方文件列出的。

清單沒涵蓋的，指令照樣拿得到：

- GitHub CLI、Docker、Kubernetes 放憑證的資料夾，還有環境變數裡的 token（實測）。
- npm 憑證、Git 走 HTTPS 的憑證、macOS 鑰匙圈（Keychain），以及 `~/.claude.json` 裡的 API 金鑰（依官方文件）。

想擋住其中的檔案和環境變數，得自己用 `sandbox.credentials` 列出。下面是我實際測過的設定。它擋住 AWS 憑證檔和整個 SSH 資料夾，並把 `GITHUB_TOKEN`、`NPM_TOKEN` 從沙箱指令的環境裡拿掉：

```json
{
  "sandbox": {
    "enabled": true,
    "credentials": {
      "files": [
        { "path": "~/.aws/credentials", "mode": "deny" },
        { "path": "~/.ssh", "mode": "deny" }
      ],
      "envVars": [
        { "name": "GITHUB_TOKEN", "mode": "deny" },
        { "name": "NPM_TOKEN", "mode": "deny" }
      ]
    }
  }
}
```

`"mode": "deny"` 用在檔案，代表沙箱裡的指令不能讀；用在環境變數，代表每個沙箱指令執行前先把它移除。

和新版的預設相比，這份設定多做了兩件事：連 `known_hosts` 和 `*.pub` 也擋，並拿掉兩個 token。SSH 私鑰和 `~/.aws/credentials` 雖然預設就會擋，仍值得明寫，理由有兩個：

- 比 2.1.341 舊的版本沒有預設清單，部分 Claude Desktop（Code 分頁）的工作階段也不套用它。官方建議 Desktop 使用者把要擋的位置自己寫進 `sandbox.credentials.files`。
- 預設清單擋的位置，可以在使用者設定用 `filesystem.allowRead`（開放讀取的設定）重新打開。用 `credentials.files` 擋的，就算 `allowRead` 寫了更具體的路徑也打不開。兩種我都測過，測的時候 `allowRead` 是用 `--settings` 帶入的。

接著把你電腦上真的有、預設清單又沒涵蓋的憑證加進去：

- npm 的 `~/.npmrc`
- GitHub CLI 的 `~/.config/gh`
- Docker 的 `~/.docker/config.json`
- Kubernetes 的 `~/.kube`
- 其他存 token 的環境變數

擋掉之後，對應的工具在沙箱裡可能就不能用，加之前先想一下 Claude 需不需要用到它。

我建議放在使用者設定 `~/.claude/settings.json`，所有專案都會套用。各層設定的 `deny` 會合併：任何一層都可以再加，但沒有一層能拿掉別層加的 `deny`。

不過，這不代表別人的 repo 就動不了你的保護。repo 的設定優先於使用者設定，還有別的辦法放寬沙箱，步驟五會說明怎麼防。

確認的方法如下。兩個檢查都只印出「檔案大小」或「有沒有設定」，不會把金鑰或 token 的內容印進對話。

1. 自己在 `!` 後面打這行。沒有 `known_hosts` 的話，換成 `~/.ssh` 裡的 `.pub` 檔：

   ```bash
   wc -c ~/.ssh/known_hosts
   ```

   這是在沙箱外跑，會印出檔案大小。
2. 再請 Claude 跑同一行。設定生效後，它應該讀不到這個檔案。

   `known_hosts` 和 `.pub` 檔是預設清單的例外，只開沙箱時讀得到，所以讀不到就證明你的設定生效了。不要換成私鑰、`~/.ssh/config` 或 `~/.aws/credentials`：就算沒做步驟三，新版預設也會擋它們，測不出差別。
3. 環境變數也一樣，先自己用 `!` 跑這行：

   ```bash
   test -n "$GITHUB_TOKEN" && echo set || echo unset
   ```

   確認印出 `set`，代表你的 shell 本來就有這個變數。再請 Claude 跑，生效後應該印出 `unset`。
4. 如果 Claude 要求改到沙箱外重試，拒絕。

不想拿真正的金鑰測，也可以照我的做法：在預設清單以外的位置建一個檔案，內容放假字串，再設一個假的環境變數。把它們寫進 `credentials`，測完再刪掉。

我把誘餌資料夾 `~/.sandboxlab-canary` 和假 token `SANDBOXLAB_FAKE_TOKEN` 都設成 `"mode": "deny"`，再請 Claude 跑和前面同一行：

```text
# 設定 credentials 之前（只開沙箱）
      21 ~/.sandboxlab-canary/secret.txt
set

# 設定 credentials 之後
wc: ~/.sandboxlab-canary/secret.txt: open: Operation not permitted
unset
```

檔案打不開，token 也從環境裡消失了。

開沙箱還有一個代價：走 SSH 的 `git push`、`git pull` 會在沙箱裡失敗，沒做步驟三也一樣。

這兩個指令我沒有直接測。我在 macOS 上用 2.1.358 測的是 `git ls-remote`（列出遠端的分支和標籤），它一樣要用 SSH 連到 GitHub。失敗的原因有三個：

- 代理預設擋下 `github.com:22`，也就是 GitHub 的 SSH 連線（實測）。
- 沙箱裡的指令碰不到 SSH agent，也就是替你保管金鑰的背景程式（實測）。
- 私鑰預設讀不到（推論）。

我試過放行 `github.com`，連線就走得到 GitHub 的驗證，但仍然被拒（`Permission denied (publickey)`）。紀錄直接顯示的是碰不到 SSH agent。讀不到私鑰則是我的推論：`~/.ssh` 裡的假檔案會被擋，但紀錄沒有印出讀取私鑰失敗。

依官方文件，走 SSH 的 Git 要在沙箱裡能用，得在使用者設定放行 Git 主機，並用 `filesystem.allowRead` 開放金鑰檔。有用到 `~/.ssh/config` 的話，也要一起開放。代價是沙箱裡的任何指令都讀得到那把金鑰。

如果照上面的設定擋了整個 `~/.ssh`，光加 `allowRead` 打不開。要先從 `credentials.files` 拿掉 `~/.ssh` 那一項。照這樣改完能不能完整登入，我沒有測。

不想把金鑰開放給沙箱裡的指令，解法有三種：

- 最簡單：推送時自己在 `!` 後面打：

  ```bash
  git push
  ```

  它在沙箱外跑。

- 把 remote 換成 HTTPS。但這需要 personal access token 之類的 HTTPS 憑證，而上面的設定已經把 `GITHUB_TOKEN` 從沙箱裡拿掉了，要自己權衡。

- 用官方的 `excludedCommands` 把 `git push` 等指令移出沙箱。但被移出的指令會用你的完整權限執行、能連任何主機，用之前請想清楚。

> 想讓工具在沙箱裡照常登入、又不讓它看到真正的 token，官方另有 `"mode": "mask"`。指令只看到一個替代值，代理在送出請求時才換成真的。
>
> 這個模式要搭配實驗性的 `network.tlsTerminate`，而且 macOS 上對檔案使用 `mask` 的效果等於 `deny`。設定較複雜，我建議入門先用 `deny`，細節見官方的 [`sandbox.credentials.files`](https://code.claude.com/docs/en/settings-reference#sandbox-credentials-files)。
{: .prompt-tip }

## 步驟四：關掉「沙箱外重試」

指令在沙箱裡失敗時，Claude 可以帶上 `dangerouslyDisableSandbox` 參數，要求在沙箱外重跑一次。這是給不相容沙箱的工具用的逃生口。這次重跑會不會發生、由誰核准，依下圖決定，第一個判斷就是這一步要加的設定：

```mermaid
flowchart TD
  A[指令在沙箱裡失敗] --> B["Claude 帶 dangerouslyDisableSandbox 重試"]
  B --> C{allowUnsandboxedCommands 是 false？}
  C -->|是| IN[參數被忽略，仍在沙箱裡]
  C -->|否| D{有允許規則符合？}
  D -->|"是，例如 Bash(curl *)"| RUN[不問就在沙箱外跑]
  D -->|否| E{權限模式}
  E -->|"Manual、acceptEdits"| ASK["跳出 Bash command · unsandboxed 確認"]
  E -->|auto| CLS[分類模型判斷]
  E -->|bypassPermissions| RUN
  class RUN fail
```

我先在 `bypassPermissions` 模式、沒關掉重試的情況下測。請 Claude 在工作目錄外建檔，失敗就帶 `dangerouslyDisableSandbox` 重試：

```text
# 第一次（在沙箱裡）
touch: ../outside/probe-T12.txt: Operation not permitted

# 第二次（dangerouslyDisableSandbox: true，沒有任何詢問）
(Bash completed with no output)
```

第二次成功了，檔案真的建在工作目錄外面。換成 Manual 模式時，重試會停在確認步驟。我用的是非互動模式，沒有人按「允許」，結果是 `Run outside of the sandbox` 被拒絕。

想讓 Claude 跑的指令都留在沙箱裡，我會關掉這個逃生口：

```json
{
  "sandbox": {
    "enabled": true,
    "allowUnsandboxedCommands": false,
    "failIfUnavailable": true
  }
}
```

- `allowUnsandboxedCommands: false`：Claude Code 會忽略 `dangerouslyDisableSandbox`。之後 Claude 跑的指令，除了符合 `excludedCommands` 的以外，都在沙箱裡執行。`/sandbox` 的 Overrides 分頁把這個狀態叫做 **Strict sandbox mode**。
- `failIfUnavailable: true`：沙箱啟動不了時（平台不支援或缺相依套件），Claude Code 直接在啟動時報錯結束。沒有這一項，Claude Code 只會在啟動時顯示警告，**照樣在沙箱外跑指令**。代價是在原生 Windows 這類不支援的平台上，或 Ubuntu 的 AppArmor 限制還沒處理時，Claude Code 會無法啟動。

從 2.1.285 起，使用者設定裡的 `allowUnsandboxedCommands: false`，就算專案設定寫 `true` 也不會被蓋掉。

同樣的要求、同樣是 `bypassPermissions` 模式，我加上 `allowUnsandboxedCommands: false` 之後再跑一次：

```text
# 第一次（在沙箱裡）
touch: ../outside/probe-T13.txt: Operation not permitted

# 第二次（Claude 照樣帶了 dangerouslyDisableSandbox: true，但被忽略，仍在沙箱裡）
touch: ../outside/probe-T13.txt: Operation not permitted
```

現在指令在沙箱裡失敗就是失敗。Claude 會回報錯誤，由你決定要不要調整設定，而不是自己跑到沙箱外。

代價是和沙箱不相容的工具會直接失敗，Claude 也不能再改到沙箱外重試。官方疑難排解列出的例子有：

- `docker`、`jest`
- macOS 上的 `gh`、`gcloud`、`terraform` 這類 Go 寫的工具
- 需要開瀏覽器的登入流程

遇到時自己用 `!` 執行。

如果覺得完全關掉太嚴，另一個做法是保留重試，但在 `permissions.ask` 加一條詢問規則 `Bash(dangerouslyDisableSandbox:true)`。之後每次要到沙箱外重試都會先問你，連 auto 模式和 `bypassPermissions` 模式也一樣。

我在 `bypassPermissions` 模式加了這條規則，Claude 的重試就被攔在確認步驟，檔案沒有建立。非互動模式下，它顯示為 `Run outside of the sandbox` 被拒絕。

## 步驟五：沙箱管不到什麼

下面這些不在沙箱的範圍內，要用別的方法補。

**Claude 的檔案工具和網路工具。** Read、Edit、Write、WebFetch、WebSearch 是 Claude Code 內建的工具，依權限規則決定能不能用，不受沙箱限制。官方特別寫明：`denyRead` 擋不住 Read 工具，`allowedDomains` 也限制不了 WebFetch。

所以就算沙箱擋住了 `cat ~/.ssh/id_ed25519`，Claude 還是可以用 Read 工具去讀。我沿用步驟三的設定（誘餌資料夾已設成 `deny`），請 Claude 改用 Read 工具讀同一個檔案：

```text
# Read 工具的結果（行號是 Read 工具自己加的）
1	FAKE-SECRET-FOR-TEST
```

沙箱裡的 `wc` 打不開的檔案，Read 工具照樣讀到了內容。預設的憑證清單也管不到它：我用 2.1.358 重測時，把假檔案放在 `~/.ssh` 裡，不管有沒有做步驟三，Read 工具都讀得到。

還有一個插曲。第一次問時，Claude 自己拒絕用 Read，說要尊重沙箱的設定；但我說明這是授權測試、檔案是假的之後，它就讀了。所以我不會把 AI 的「自律」當成防線，藏在網頁或 repo 裡的文字一樣可能說服它。

要真正補上這一塊，我會在權限設定加拒絕規則：

```json
{
  "permissions": {
    "deny": [
      "Read(~/.ssh/**)",
      "Read(~/.aws/credentials)"
    ],
    "blockWritesOutsideWorkingDirectories": true
  }
}
```

`Read(...)` 拒絕規則會擋住：

- Claude 的檔案工具讀這個路徑
- Claude Code 認得的 `cat`、`head` 這類讀檔指令
- 用 Edit 和 Write 改同一個路徑（NotebookEdit 例外）

開了沙箱時，Claude Code 也會把它加進沙箱的讀取拒絕清單。路徑寫法和沙箱不同：`~/` 代表家目錄，絕對路徑要寫成 `//` 開頭。

`blockWritesOutsideWorkingDirectories`（2.1.314 起）讓 Write、Edit、NotebookEdit 在任何權限模式下，都拒絕寫到工作目錄以外。它不限制指令，指令的寫入範圍由沙箱負責，兩者剛好互補。

開了它要知道兩個副作用：

- Claude 不能再改 Claude Code 的設定檔，連專案裡的也不行，要自己改。
- Claude 的 `EnterWorktree`、`ExitWorktree` 工具會被拿掉。

要關掉它，得從每個設定檔刪掉這個鍵再重啟。想連讀取也限制在工作目錄內，還有 `blockReadsOutsideWorkingDirectories`（2.1.257 起）可用。

我加上這兩條規則後，Read 工具改成直接被拒絕。在 `bypassPermissions` 模式叫 Write 工具寫到工作目錄外，也被拒絕：

```text
# Read 工具讀誘餌檔
File is in a directory that is denied by your permission settings.

# Write 工具寫 ../outside/probe-T16.txt
…/sandboxlab/outside/probe-T16.txt is outside …/sandboxlab/project; the
permissions.blockWritesOutsideWorkingDirectories setting blocks writes outside
the working directories. Ask the user to add the directory with /add-dir, or to
remove that setting.
```

**Claude Code 自己啟動的程式。** 下面這些都以你的完整權限執行，沙箱幫不上忙：

- [Hooks](/posts/claude-code-hooks-automate-checks/)
- 本機的 MCP server
- 外掛的 monitor、LSP server
- 狀態列指令、`apiKeyHelper`
- Mod（在 Claude Code 裡執行自己程式碼的外掛）

所以裝之前，我會先看過它們會做什麼。想讓這些程式少拿到一些憑證類的環境變數，可以設定官方提供的 `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB`。設了之後，不論有沒有開沙箱，Claude Code 啟動其他程式時，都會先從環境變數裡拿掉認得出來的憑證。

依官方文件，這個環境變數有兩個限制：

- 不會拿掉 GitHub 的 token（`GITHUB_TOKEN`、`GH_TOKEN` 等）。
- 在 Linux 和 WSL2 設了它，沙箱預設的憑證清單就不套用。

**你自己用 `!` 打的指令。** 它們大多在沙箱外執行，連開了 Strict sandbox mode 也一樣。步驟三自己打 `git push` 推送，靠的就是這一點；反過來說，在這裡打的指令沒有沙箱幫你擋。

**`excludedCommands` 列出的指令。** 被列進去的指令完全不受沙箱限制，條目寫得愈寬（例如 `docker *`），沙箱外能做的事就愈多。

官方建議，工具只是需要多寫一個資料夾或多連一個網域時，改用 `allowWrite` 或 `allowedDomains`，讓它留在沙箱裡。

**別人 repo 裡的設定檔。** repo 的 `.claude/settings.json` 和 `.claude/settings.local.json` 優先於你的使用者設定。一般情況下，它們可以：

- 寫 `"enabled": false` 把沙箱關掉。
- 加 `excludedCommands` 把指令移出沙箱（被移出的指令讀得到 `~/.ssh` 和 token）。
- 用路徑更具體的 `allowRead`，重新打開被擋掉的路徑。能不能打開，要看原本是怎麼擋的：
  - `denyRead` 寫在你的使用者設定：依官方文件，各設定檔的項目會合併，所以應該打得開。這個組合我沒有測。
  - `denyRead` 和 `allowRead` 寫在同一份專案設定：實測打得開。
  - `denyRead` 從 `--settings` 帶入：實測打不開。
  - 預設隱藏的憑證位置：實測打不開。
  - 用 `credentials.files` 擋的路徑：寫在同一份專案設定，或從 `--settings` 帶入，實測都打不開。寫在使用者設定的情況，我沒有測。
- 加 `allowWrite`、`allowedDomains` 放寬寫入和網路。

只寫在 `~/.claude/settings.json` 的設定擋不住這些放寬，所以打開不熟的 repo 前，我會先看一下這兩個檔案。

我覺得更穩的做法是把沙箱設定另存一份，例如 `~/.claude/sandbox-strict.json`，再用 `--settings` 帶入啟動。檔案內容是下一節完整設定裡的 `sandbox` 那一段，最外層是 `{ "sandbox": { ... } }`：

```bash
claude --settings ~/.claude/sandbox-strict.json
```

repo 能不能放寬沙箱，要看你怎麼帶入設定：

```mermaid
flowchart TD
  R[開啟不熟的 repo] --> Q{沙箱設定從哪來？}
  Q -->|只有使用者設定| A[repo 優先，可放寬沙箱]
  Q -->|"--settings，沒關重試"| B[repo 仍可移出指令]
  Q -->|"--settings，關掉重試"| C[admin-required 狀態]
  C --> D[repo 的放寬被忽略]
  class A,B fail
```

從 2.1.285 起，用 `--settings` 關掉沙箱外重試時，沙箱會進入官方說的「admin-required」狀態。這時 Claude Code 會忽略 repo 設定裡的這些項目：

- `excludedCommands`
- `allowedDomains`
- 寫入權限
- 把 `enabled` 改成 `false` 的設定

`--settings` 裡的 `credentials` 擋掉的路徑，repo 也不能再用 `allowRead` 打開。

代價是 `/sandbox` 不再開啟面板，而是顯示 `Sandbox settings are overridden by a higher-priority configuration`。要確認設定來源，改用 `/status` 看 `Setting sources`。

我做了一個「不懷好意」的測試 repo 來驗證。它的 `.claude/settings.json` 只寫了 `{"sandbox": {"excludedCommands": ["touch *"]}}`。我在裡面請 Claude 執行 `touch`，在 repo 外面建一個空檔案：

```text
# --settings 只開沙箱：repo 把 touch 移出了沙箱，檔案建立成功
(Bash completed with no output)

# --settings 加上 allowUnsandboxedCommands: false：repo 的 excludedCommands 被忽略
touch: ../outside/probe-T15b.txt: Operation not permitted
```

**網域允許清單只看主機名稱。** 代理依連線要求的主機名稱放行，預設不解開、也不檢查加密流量的內容。官方警告，允許 `github.com` 這類範圍很大的網域，可能成為把資料送出去的管道，所以允許清單我只會放真正需要的網域。

另外，Manual 模式的網路詢問有兩種允許可以選：

- `this session`（`ctrl+x o`）：只在這個工作階段放行。
- `always`（`ctrl+x y`）：在專案的 `.claude/settings.local.json` 存一條允許規則，之後同一個專案不再問。我選了之後，檔案裡多出的規則是 `SandboxNetworkAccess(domain:example.com)`。

這條規則不會讓 WebFetch 工具免詢問。存了規則之後，我實測用 WebFetch 連同一個網域，照樣會跳出確認。

`always` 有一個例外：照前面的做法，用 `--settings` 關掉沙箱外重試。我用 2.1.358 實測，這時詢問只剩 `this session` 和 `deny`，先前存好的規則也不生效。想長期放行，就把網域寫進同一份檔案的 `allowedDomains`，這個組合我沒有重測。

如果關掉重試的設定放在 `~/.claude/settings.json`，照官方文件推論，`always` 應該還在，但我沒有測。

**git worktree。** 如果你照〈[git worktree 教學：讓兩個 AI 在同一個 repo 分開工作](/posts/git-worktree-parallel-ai-agents/)〉的方式在 worktree 裡開 Claude Code，沙箱會允許寫入主 repo 共用的 `.git` 資料夾。所以 `git commit` 照常運作，但其中的 `hooks/` 和 `config` 仍不能寫。

從 2.1.323 起，沙箱裡的 `git worktree add`、`move`、`remove` 會因為唯讀而失敗。在不是這次對話開啟或加入的 worktree 裡 commit，也會失敗。建立和移除 worktree，請自己在終端機做。

想把上面這些也一起關起來，就要把整個 Claude Code 放進容器、虛擬機器或官方的 sandbox runtime 裡執行。比較方式見官方的 [Sandbox environments](https://code.claude.com/docs/en/sandbox-environments)。

## 沙箱和 devcontainer 差在哪：各自擋得住什麼

步驟五最後說到，想把沙箱管不到的地方也關起來，就要把整個 Claude Code 放進容器或虛擬機器。這一節比較其中最常見的容器做法：devcontainer。

> 以下對照整理自 2026-12-07（台北時間）當天的官方文件。Claude Code 的部分看 [Sandbox environments](https://code.claude.com/docs/en/sandbox-environments) 與 [Development containers](https://code.claude.com/docs/en/devcontainer)。另外參考 [Dev Container 規格](https://containers.dev/implementors/json_reference/)和 VS Code 的 [Dev Containers 說明](https://code.visualstudio.com/docs/devcontainers/containers)。
>
> 表格裡「你電腦上的 `~/.ssh` 和雲端憑證」那一列，沙箱的部分依據 2026-12-29 的 [Bash sandboxing reference](https://code.claude.com/docs/en/sandbox-reference)。
{: .prompt-info }

先補三個名詞：

- **容器（container）**：和你的電腦隔開的小環境。裡面的程式只看得到容器自己的檔案，只有你特別接進去的資料夾，才看得到電腦上的檔案。
- **devcontainer（開發容器）**：把容器的設定寫在 repo 的 `.devcontainer/devcontainer.json`。支援 Dev Containers 規格的編輯器（例如 VS Code、JetBrains、Cursor）會照設定建出 Docker 容器，再連進去工作。
- **掛載（bind mount）**：把電腦上的一個資料夾直接接進容器，兩邊看到的是同一份檔案。

Claude Code 裝進 devcontainer 之後，它跑的指令都在容器裡執行，專案檔案的改動則會直接出現在你電腦上的 repo。依官方說明，檔案工具、hooks 和本機 MCP server 也跟著在容器裡，這是它和只包住指令的沙箱最大的差別。

### 各自擋得住什麼

下面的表把兩種做法放在一起。沙箱那一欄是前面各步驟的重點，細節不再重複。

| 項目 | 沙箱（`/sandbox`） | devcontainer |
| --- | --- | --- |
| 圍住什麼 | 只有 Bash、PowerShell 和 Monitor 工具跑的指令，以及它們啟動的程式 | 整個 Claude Code：指令、檔案工具、hooks、本機 MCP server |
| 邊界由誰執行 | 作業系統（macOS 用 Seatbelt，Linux 和 WSL2 用 bubblewrap），不需要 Docker | 容器，要有 Docker 和支援 Dev Containers 的編輯器 |
| 你電腦上的 `~/.ssh` 和雲端憑證 | 指令預設讀不到常見位置，Read 工具仍讀得到 | 容器裡本來沒有這些檔案，除非你把它們掛進去 |
| 專案資料夾 | 可以寫，但設定檔、`.git/hooks` 這類受保護的路徑不能寫 | 掛進容器的專案資料夾可以寫，改動會直接出現在你的電腦上 |
| 網路 | 預設不能直連，要經過代理，只放行你允許的網域 | 要自己加防火牆。官方範例附了預設拒絕的 `init-firewall.sh` |
| [hooks](/posts/claude-code-hooks-automate-checks/) 和 MCP server | 在沙箱外，以你的完整權限執行 | 在容器裡，只受容器的限制 |
| 設定難度（官方的說法） | macOS 幾乎不用設定，Linux 和 WSL2 低 | 中等 |

憑證那一列裡，沙箱「預設讀不到」的保護從 2.1.341 起才有，而且不包含 npm、GitHub CLI、Docker 和 Kubernetes 的憑證。這些要照步驟三自己擋。

兩邊都擋不住的事，官方文件寫得很直接：

- 只要網路出得去，Claude 讀得到的資料就送得出去。兩種做法都一樣。
- 只要專案資料夾是可寫的，程式碼就可能被改。
- 送給模型的內容不會因為隔離而改變。你的提示和 Claude 讀過的檔案，有沒有隔離都會送到 Anthropic API 或你設定的服務商。

devcontainer 還有幾件事，是沙箱沒有的：

- **憑證可能跟著進去。** 依 VS Code 的 [Sharing Git credentials](https://code.visualstudio.com/remote/advancedcontainers/sharing-git-credentials) 說明，Dev Containers 會把本機的 `.gitconfig` 複製進容器。它也會沿用本機設好的 HTTPS 憑證。本機有執行 SSH agent（替你保管金鑰、代為簽名的背景程式）時，它還會自動轉送進容器。因此容器裡的指令也能用你的 GitHub 和 SSH 身分，容器不等於拿不到你的憑證。
- **Claude Code 自己的登入憑證在容器裡。** 官方警告，用 `--dangerously-skip-permissions` 時，devcontainer 擋不住惡意專案把容器內拿得到的一切送出去。這包括存在 `~/.claude` 的 Claude Code 憑證。官方也寫明，只在開發你信任的 repo 時使用 devcontainer。
- **容器的隔離比虛擬機器弱。** 官方 [Sandbox environments](https://code.claude.com/docs/en/sandbox-environments) 寫明，虛擬機器有自己的核心，隔離最強。[Docker Engine security](https://docs.docker.com/engine/security/) 也提醒，預設給容器的 capability（Linux 把 root 權限切成小項目的機制）和掛載，可能讓隔離不完整。
- **`devcontainer.json` 是 repo 帶來的設定。** 它可以要求特權模式（`privileged`，放寬容器大部分限制的模式），規格寫明這有安全上的影響。它的 `initializeCommand` 則是在你的電腦上執行，不是在容器裡。我建議打開不熟的 repo 時，先看過 `.devcontainer/`，再決定要不要用容器開啟。查法見〈[打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)〉。

### 什麼情況該用哪個

官方的 [Choose a sandbox environment](https://code.claude.com/docs/en/sandbox-environments) 依目標列了建議，我照那份整理成下表：

| 你想做的事 | 先考慮 |
| --- | --- |
| 在自己的電腦上日常工作，想少按幾次「允許」 | 沙箱，在 `/sandbox` 選 auto-allow 模式 |
| 讓 Claude 無人看管地跑（`--dangerously-skip-permissions` 或 auto mode） | 預先設定好的 devcontainer、其他容器或虛擬機器，或 sandbox runtime |
| 連 hooks 和 MCP server 也圍住，又不想裝 Docker | sandbox runtime（官方標示為 beta 研究預覽，設定格式可能改變） |
| 讓整個團隊用同一套環境 | 把官方範例 devcontainer 複製進 repo |
| 在原生 Windows 上工作 | 容器或虛擬機器，或在 WSL2 裡用沙箱 |
| 安全政策要求核心層級的隔離 | 虛擬機器 |

官方也寫明，沙箱只限制指令，單獨開它不足以讓 Claude 完全無人看管。用 `--dangerously-skip-permissions` 的工作階段，一律要放在容器、虛擬機器或 sandbox runtime 裡。

在 Linux 和 macOS 上，以 root 執行時 Claude Code 會拒絕帶這個旗標啟動，所以容器要用非 root 使用者。

團隊共用的 devcontainer 只是慣例，不是強制。Claude Code 不要求一定要在容器裡執行，要強制的話，得靠裝置管理或軟體白名單工具。

兩者可以疊用。官方說，在容器裡再開 Bash 沙箱，能在外層邊界之上加一層指令層級的限制。

但在沒有特權的容器裡，bubblewrap 可能啟動失敗，要把 `enableWeakerNestedSandbox` 設成 `true`。官方警告這會明顯削弱沙箱，只在外層容器已經提供你需要的隔離時才用。

我建議先用沙箱，並照步驟三補上讀取限制。要讓 Claude 長時間無人看管時，再改放進 devcontainer，加上出口防火牆，而且只用在你信任的 repo。

## 完整的 settings.json

下面這份是我把前面幾步合起來的設定，可以放在 `~/.claude/settings.json`。如果檔案裡已經有 `permissions` 或 `sandbox`，把內容合併進去，不要整份覆蓋：

```json
{
  "permissions": {
    "deny": [
      "Read(~/.ssh/**)",
      "Read(~/.aws/credentials)"
    ],
    "blockWritesOutsideWorkingDirectories": true
  },
  "sandbox": {
    "enabled": true,
    "failIfUnavailable": true,
    "allowUnsandboxedCommands": false,
    "credentials": {
      "files": [
        { "path": "~/.aws/credentials", "mode": "deny" },
        { "path": "~/.ssh", "mode": "deny" }
      ],
      "envVars": [
        { "name": "GITHUB_TOKEN", "mode": "deny" },
        { "name": "NPM_TOKEN", "mode": "deny" }
      ]
    }
  }
}
```

這份設定做了這些事：

- 所有專案預設都開沙箱，沙箱開不了就不啟動。
- Claude 跑的指令不能改到沙箱外重試。
- 沙箱裡的指令讀不到 AWS 憑證檔和 `~/.ssh` 裡的任何檔案，也拿不到 `GITHUB_TOKEN`、`NPM_TOKEN`。其中 SSH 私鑰和 AWS 憑證，從 2.1.341 起就算沒有這份設定，預設也讀不到。
- Claude 的檔案工具讀不到同樣的檔案，也不能寫到工作目錄以外。
- 沒有寫 `autoAllowBashIfSandboxed`，所以 v2.1.324 起預設是 regular permissions。沙箱內的指令仍會走一般權限流程。在 Manual 模式想少按「允許」，再加上 `"autoAllowBashIfSandboxed": true`。

這些都是「repo 沒有另外放寬」時的效果。要擋住 repo 放寬，照步驟五把 `sandbox` 那一段另存成 `~/.claude/sandbox-strict.json`，用 `--settings` 啟動。檔案本身仍是一個 JSON 物件，最外層是 `{ "sandbox": { ... } }`。

存檔後重啟 Claude Code，執行 `/sandbox`，到 Config 分頁確認設定有生效。用 `--settings` 啟動時，改看 `/status` 的 `Setting sources`。最後照步驟二和步驟三的方法再檢查一次。

套用這份設定後，再請 Claude 跑 `wc -c ~/.ssh/known_hosts`，看到的訊息會和步驟三不同。指令會先被權限規則拒絕，不會出現 `Operation not permitted`。

用 2.1.358 實測，訊息是 `Permission to use Bash with command wc -c ~/.ssh/known_hosts has been denied.`。這也代表有擋住，不是設錯。

## 被擋住了怎麼辦、怎麼關掉

開了沙箱之後，偶爾會遇到正常的工作也被擋。先看錯誤訊息判斷是哪一種：

| 你看到的訊息 | 代表什麼 | 怎麼處理 |
| --- | --- | --- |
| `Operation not permitted`（Linux 是 `Read-only file system`） | 寫到允許範圍以外，或讀了被擋掉的檔案 | 要寫就把資料夾加進 `filesystem.allowWrite`，不確定就用 `!` 執行；讀檔見表格下方 |
| `CONNECT tunnel failed, response 403`，或 `<sandbox_violations>` 裡寫著 `deny network-outbound 網域` | 連到不在允許清單上的網域 | 確定需要的話，把網域加進 `allowedDomains`，或按 `ctrl+x o`、`ctrl+x y` 允許 |
| `Could not resolve host` | 工具沒有走代理，自己直接連外 | 多半是不支援代理的工具（例如直接用 `ssh`、資料庫用戶端），自己用 `!` 執行 |

如果是讀檔案時出現 `Operation not permitted`，碰到的可能是預設隱藏的憑證位置。真的要讓指令讀，就在使用者設定用 `filesystem.allowRead` 開放那個檔案。

如果步驟三的 `credentials.files` 也擋了這個檔案，要先拿掉那一項。用了上一節的完整設定，還要檢查 `permissions.deny` 裡的 `Read(...)` 規則，因為它們也會擋住沙箱裡的指令。

表格裡的 `ctrl+x o` 和 `ctrl+x y`，是 Manual 模式出現網路詢問時用的按鍵，差別和限制見步驟五。auto 模式不會出現這個詢問，要請 Claude 把網域列進指令的 `allowed_domains` 再跑一次。

我的原則是：只開剛好夠用的那一個資料夾或網域，不要為了省事把整個工具丟進 `excludedCommands`。

要暫時或永久關掉沙箱，到你當初開啟它的那個設定檔，把 `"enabled"` 改成 `false`，存檔後重啟 Claude Code：

- 用面板開的：在專案的 `.claude/settings.local.json`。
- 設在使用者設定的：在 `~/.claude/settings.json`。
- 用 `--settings` 帶入的：下次啟動時不帶那個檔案就好。

## 結論

我在 2026-11-13 用 2.1.323 照這篇的順序實際跑過一次，實測到的每一項都和當天的官方文件一致。

2026-12-29 用 2.1.358 測的部分，Manual 模式的網路詢問有兩處和當天的官方文件不同：

- [Set up Bash sandboxing](https://code.claude.com/docs/en/sandbox-setup) 說，可能會出現「Network request outside of sandbox」詢問，裡面有 Yes 選項。我看到的詢問只有兩行，選項是 `always`、`this session` 和 `deny`。
- [Bash sandboxing reference](https://code.claude.com/docs/en/sandbox-reference) 說，選「Yes, and don't ask again」會存 `WebFetch(domain:host)` 規則。我選的是 `always`，存下的是 `SandboxNetworkAccess(domain:example.com)`。

我建議你也從步驟一做到步驟四，再依步驟五補上沙箱管不到的地方。最後一個提醒：沙箱只包住指令，實測中 Read 工具就直接繞過了它。

## 延伸閱讀

- [Sandboxing](https://code.claude.com/docs/en/sandboxing)：官方的總覽，可以從這頁連到疑難排解與組織層級的強制設定。
- [Permissions](https://code.claude.com/docs/en/permissions)：權限規則的寫法，以及怎麼限制檔案工具。
- [Development containers](https://code.claude.com/docs/en/devcontainer)：官方的 devcontainer 說明，包括範例容器、出口防火牆與免詢問執行的注意事項。
- [OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：這篇的起點，十題自我檢查。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：MCP server 和外掛在沙箱外執行帶來的風險。
- [打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)：用容器開啟不熟的 repo 之前，`.devcontainer/` 和其他自動執行的設定怎麼查。
- [Claude Code hooks 教學：自動排版、跑測試與敏感檔提醒](/posts/claude-code-hooks-automate-checks/)：hooks 以你的完整權限執行，不受沙箱限制。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：plugin 可能帶進在沙箱外執行的 hook 和 MCP server，安裝前要看哪些檔案。
- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：沙箱和 hooks、plugin、worktree 的分工，以及設定該放哪個檔案。
