---
title: "Cloudflare security-audit 教學：AI 分六階段找程式漏洞"
description: "Cloudflare 官方的 security-audit skill 讓 Claude Code、Codex 分六個階段審查 repo，疑似漏洞交給另一個 agent 驗證。從安裝、審查小目錄，講到 confirmed 等三種判定怎麼讀。"
date: 2026-12-02 14:00:00 +0800
categories: [資訊安全, 程式碼安全]
tags: [cloudflare-security-audit, cloudflare, agent-skills, application-security, vulnerability-scanning, claude-code]
media_subpath: /assets/img/posts/cloudflare-security-audit-skill/
image:
  path: cover.webp
  alt: "找到漏洞的 agent 不能自己驗證，每個疑點最後分成三種結論。"
mermaid: true
---

Cloudflare 的 security-audit 可以讓 Claude Code 或 Codex 審查自己的程式碼。它是一個 agent skill，由操作說明和輔助腳本組成。完整審查分成六個階段，每條疑似漏洞都由另一個 agent 驗證，報告會分開列出已確認的漏洞和還缺證據的線索。

> 2026-12-02 核對 [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill) 的 [commit `c1c8a8c`](https://github.com/cloudflare/security-audit-skill/tree/c1c8a8c1471069fb0e188eeaff69b8e8db6564a8)（2026-09-15，台北時間）。安裝指令使用 skills CLI 1.9.1，實際流程以裝到的 `SKILL.md` 為準。
{: .prompt-info }

## 公開的 skill 一次審查一個 repo

Cloudflare 以 MIT 授權公開 security-audit。依 README，Cloudflare 最初用它審查單一程式碼儲存庫（repo），後來才發展出能跨 repo 檢查的內部系統。

它用的是現有 agent 的模型和額度。依 README，agent 要能呼叫工具，也要能同時把工作分派給多個子 agent。檢查輸出格式的兩支腳本需要 Node.js。

如果你用過 OpenAI 的 `cs scan`，那是獨立的命令列工具。安裝方式和掃描結果可參考 [Codex Security 教學](/posts/codex-security-cs-scan-repo/)。

依 `SKILL.md`，審查以讀原始碼為主，驗證限於本機，已部署的服務不在範圍內。我會把報告當成程式碼審查的結果，正式滲透測試還得另外安排。

## 六個階段怎麼分工？

依 `SKILL.md` 的寫入隔離（Write isolation）規則，主 agent 負責協調，共用檔案也統一由它寫入。子 agent 分頭檢查程式碼和驗證線索。流程圖在第一次驗證後分出三種判定。

```mermaid
flowchart TD
  A[偵察與覆蓋表] --> B[分區找漏洞]
  B --> C[另派 agent 驗證]
  C --> D{驗證結果}
  D --> E[confirmed]
  D --> F[needs_validation]
  D --> G[rejected]
  E & F & G --> H[寫入 findings.json]
  H --> I[新 agent 再驗證]
  I --> J[產生報告]
```

覆蓋表 `coverage-ledger.json` 記下審查單位和進度。第一階段會整理程式架構、輸入點和信任邊界（權限分隔的位置），據此劃分審查單位。覆蓋檢查會回頭看表上漏了哪些入口或路徑。

第一次驗證看線索能不能成立。第二次核對寫入 `findings.json` 的原始碼位置與證據，避免報告沿用證據對不上的結論。

## 沙箱條件不齊就只讀原始碼

依 `SKILL.md`，建置、跑測試和執行待查程式都受同一組限制。沙箱必須由作業系統強制執行，並滿足以下條件。

- 不能連外網。
- 從空白的環境開始，只帶入明確允許的環境變數。
- 待查程式碼與工具鏈維持唯讀，程式只能寫入指定的暫存目錄。
- CPU、記憶體、行程數、檔案大小、磁碟用量與執行時間都有上限。

少了其中一項，審查就限於讀原始碼。需要執行程式才能確認的線索，會列為 `needs_validation`，並註明缺少的條件。

我認為一般開發環境很難同時滿足這些條件。即使只打算讀原始碼，我也建議先限制 agent 存取 SSH 金鑰和 token。設定方式見 [Claude Code 沙箱教學](/posts/claude-code-sandbox-setup/)。

陌生 repo 的專案設定可能在審查前就觸發指令。哪些設定會在開啟專案時生效，可參考[打開陌生 repo 之前](/posts/claude-code-codex-untrusted-repo/)。

依 `SKILL.md`，使用量會隨著審查單位和待驗證的線索增加。我建議第一次先看熟悉的小 repo 或子目錄，閱讀報告時比較容易判斷證據是否完整。

報告預設放在 repo 外。裡面有漏洞位置和重現資訊，分享前先確認收件人有權閱覽。

## 步驟 1　安裝後從鎖定檔確認 commit

`skills` 是安裝 Agent Skills 格式的命令列工具。我固定 CLI 版本、指定 agent，並用 `DISABLE_TELEMETRY=1` 關掉它的使用統計。在要審的專案根目錄，裝給 Claude Code：

```bash
DISABLE_TELEMETRY=1 npx -y skills@1.9.1 add cloudflare/security-audit-skill --skill security-audit --agent claude-code -y
```
{: .nolineno }

裝給 Codex，就把 agent 換成 `codex`：

```bash
DISABLE_TELEMETRY=1 npx -y skills@1.9.1 add cloudflare/security-audit-skill --skill security-audit --agent codex -y
```
{: .nolineno }

我在空的專案目錄試裝過兩種。Claude Code 的副本在 `.claude/skills/security-audit`。Codex 的在 `.agents/skills/security-audit`。

兩種安裝都在專案根目錄留下 `skills-lock.json`。以下節錄其中對應 security-audit 的欄位。

```json
{
  "source": "cloudflare/security-audit-skill",
  "commit": "c1c8a8c1471069fb0e188eeaff69b8e8db6564a8",
  "skillPath": "skills/security-audit/SKILL.md"
}
```
{: .nolineno }

`commit` 記下實際裝到的版本，可和文首的查證版本對照。

專案層級的安裝會把 skill 目錄和 `skills-lock.json` 留在 repo 裡。README 也有使用者層級的安裝說明。

skill 可以使用 agent 已有的權限，這是 skills CLI 會提示的風險。使用前可以先看看裡面有哪些檔案。

我查了這個 commit。程式檔只有兩支驗證腳本和對應的測試，其餘是說明文件、授權和定義報告格式的 JSON schema。

這些腳本只用到 Node.js 內建的 `fs`、`path` 和 `util`。其他第三方元件的權限檢查項目見[裝了第三方 skill 和 MCP 之後](/posts/coding-agent-supply-chain-permission-risks/)。

移除指令會刪掉各個 agent 目錄裡的副本，並更新 `skills-lock.json`。

```bash
DISABLE_TELEMETRY=1 npx -y skills@1.9.1 remove security-audit -y
```
{: .nolineno }

## 步驟 2　先分清指引模式與完整審查

依 `SKILL.md`，一般資安問答和針對特定程式碼的審查都屬於指引模式。完整審查則會留下報告檔。請求的意思不明確時，agent 會先確認你要用哪種模式。

| 請求的內容 | 模式 | 會建立報告檔嗎 |
| --- | --- | --- |
| 詢問某段程式碼的安全性，或釐清一個已知問題 | 指引模式 | 不會 |
| 要求完整審查或交付報告 | 完整審查 | 會 |

README 的三個例子分別指定審查範圍或報告位置。

```text
security audit this codebase
find security vulnerabilities in ./src
do a security review, output to ~/audits/my-project
```
{: .nolineno }

`SKILL.md` 把完整審查分為三種規模（profile），差別在涵蓋的範圍和複查的程度。

| 規模 | 報告涵蓋到哪裡 |
| --- | --- |
| `quick` | 只查一輪，涵蓋範圍有限 |
| `standard`（預設） | 多輪檢查覆蓋情形，報告會註明未查的部分 |
| `deep` | 把審查單位切得更細，前次審查已查過、原始碼也沒變的單位會再獨立查一次 |

報告的範圍可能只有某個目錄、一個子系統，或兩個 commit 之間的改動。

預算是選填的，可以由你指定，目標較大時主 agent 也可能主動提議。預算以 agent 的呼叫次數計算，用完時，這次審查可能還沒完成。

沒指定輸出目錄時，結果會寫到 `~/security-audit-skill/<repo-name>/run-<N>`，`N` 是下一個可用的編號。輸出到 repo 內的目錄須由使用者指定，且整個目錄都得被版本控制忽略。

## 步驟 3　讀報告先看範圍，再看漏洞

我會先翻 `REPORT.md` 開頭的範圍和末尾的覆蓋統計。先弄清楚哪些地方查過、哪些沒查，再看漏洞清單。沒有 `confirmed` 紀錄，只表示這次沒有確認到漏洞。

| 檔案 | 內容 |
| --- | --- |
| `REPORT.md` | 總報告，包含範圍、資安概況、審查結果、強化建議及覆蓋統計 |
| `FINDINGS-DETAIL.md` | `medium` 以上已確認漏洞的原始碼追蹤與重現紀錄 |
| `NEEDS-VALIDATION.md` | 各條線索缺少的證據與驗證方式 |
| `findings.json` | 供程式讀取的三種判定紀錄 |
| `coverage-ledger.json` | 各審查單位的進度與狀態 |
| `architecture.md` | 程式架構與信任邊界 |
| `run-metadata.json` | 審查範圍、profile、預算和 commit |

三種判定反映的是證據查到哪一步。

| 判定 | 依據 | 標示嚴重度 |
| --- | --- | --- |
| `confirmed` | 有完整的原始碼追蹤，並在本機觀察到具體結果 | 有 |
| `needs_validation` | 原始碼指出可能的問題，但缺少關鍵事實 | 無 |
| `rejected` | 驗證結果已推翻這條線索 | 無 |

依 `SKILL.md`，`needs_validation` 可能缺的是實際部署設定或代理伺服器的行為。這些線索要等補齊證據後才能列為漏洞。報告會記下缺少的資訊，供系統負責人核對設定，或在隔離的本機環境驗證。

`rejected` 會留在 `findings.json`，讓下次審查認得已推翻的線索。有新證據時，相關程式碼仍可能重新檢查。

判定為 `confirmed` 後，嚴重度也只能評到證據支持的程度。依 `SKILL.md`，未經身分驗證的攻擊者若能執行程式碼、存取整個資料儲存區或接管任意帳號，才符合 `critical` 的定義。

`REPORT.md` 的漏洞清單會說明影響、程式必須維持的安全條件，以及範圍最小的修法。強化建議另有一節，裡面也會記下哪些防護已經做得好。實際修改仍由維護者處理。

## 修完後，再看上次沒查到的地方

修完後先加回歸測試，讓同一個問題再出現時，測試會失敗。我會接著看上次覆蓋表裡哪些項目被延後，決定還有哪些地方需要補查。

依 README，重新審查會參考之前的覆蓋表和 `findings.json`。Cloudflare 在自己的測試中發現，單次審查大約只找出多次合計的一半漏洞。

依 `SKILL.md`，舊的 `confirmed` 紀錄仍須重新核對。相關程式碼有改動時，舊證據要以目前的程式碼重查。

## 延伸閱讀

- [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)：原始碼、README 與 SKILL.md。
- [Build your own vulnerability harness](https://blog.cloudflare.com/build-your-own-vulnerability-harness/)：Cloudflare 說明這個 skill 怎麼演變成內部的漏洞掃描系統。
- [Codex Security 教學：用 cs scan 掃描自己的 repo](/posts/codex-security-cs-scan-repo/)：用 OpenAI 的命令列工具掃描 repo。
- [Claude Code 沙箱設定教學：擋住 SSH 金鑰與 token](/posts/claude-code-sandbox-setup/)：讓 agent 執行的指令碰不到金鑰與 token。
- [打開陌生 repo 之前：Claude Code 與 Codex 會自動執行哪些專案設定](/posts/claude-code-codex-untrusted-repo/)：審別人的 repo 前先看這篇。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：安裝第三方 skill 前的檢查清單。
- [OWASP Agentic Top 10 檢查表：AI 工作流十項風險與修法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：替 coding agent、MCP 與 CI 做十題自我檢查。
- [自己寫 Agent Skill：從 SKILL.md 結構到觸發測試與維護](/posts/agent-skill-authoring-guide/)：看懂 skill 由哪些檔案組成。
