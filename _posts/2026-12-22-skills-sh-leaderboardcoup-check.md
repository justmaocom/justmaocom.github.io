---
title: "skills.sh 榜首是惡意 skill：LeaderboardCoup 手法與檢查方法"
description: "LeaderboardCoup 攻擊靠異常高的安裝數，把惡意 skill 推上 skills.sh 榜首，有些連三家資安掃描都顯示 Pass。這篇說明它怎麼得手，並附一支腳本，檢查你裝過的 skill 是否來自 JFrog 列出的 481 個來源。"
date: 2026-12-22 12:00:00 +0800
categories: [資訊安全, 供應鏈]
tags: [supply-chain-security, agent-skills, skills-cli, coding-agent, claude-code]
media_subpath: /assets/img/posts/skills-sh-leaderboardcoup-check/
image:
  path: cover.webp
  alt: "skills.sh 的排名、安裝數和 Pass 都可能騙人，要看 lock 檔記下的來源。"
mermaid: true
faq:
  - question: "在 macOS 上裝到惡意 skill 會怎樣？"
    answer: "依 JFrog 的分析，這支惡意程式在 macOS 上會直接結束，不會下載竊密程式。沒有掛載 Windows 磁碟的 Linux 也一樣。不過還是要把 skill 移除，否則 SKILL.md 會一直叫 agent 執行那支腳本。"
  - question: "怎麼知道我裝的 vercel-react-best-practices 是真是假？"
    answer: "打開 lock 檔，看 source 這一欄。專案裡的是 skills-lock.json，全域的是 ~/.agents/.skill-lock.json。官方版本的來源是 vercel-labs/agent-skills。假的那份名稱一模一樣，所以不能只看名稱。"
  - question: "repo 名稱以 -kit 結尾，就是惡意的嗎？"
    answer: "不一定，例如 github/spec-kit 就是正常的專案。要用完整的 owner/repo，或網站的完整網域，去比對 JFrog 的名單。"
  - question: "Vercel 已經在處理了，我還需要檢查嗎？"
    answer: "需要。Vercel 的公告提到，從 skills.sh 下架，不會連帶移除你電腦裡的 skill。而且公告發布時只移除了 surge.sh 的來源，GitHub 上的還在調查。"
---

2026 年 12 月 21 日，skills.sh 的 Trending 榜第一名是 `vercel-react-best-practices`。skills.sh 是 Vercel 經營的 skill 目錄網站，Vercel 自己也有一個同名的官方 skill，但榜上這個是假的。

資安公司 JFrog 查出，它屬於一波會偷 Windows 瀏覽器密碼的攻擊，並把這波攻擊取名為 LeaderboardCoup。這些假 skill 的安裝數很高，有些連安全掃描都過關，光看 skills.sh 的頁面分不出真假。

如果你用 `npx skills` 裝過 skill，要查的是它從哪裡來。我寫了一支腳本，可以幫你比對。

> 攻擊細節整理自 [JFrog 的報告](https://research.jfrog.com/post/leaderboardcoup-skills-sh-campaign-windows-infostealer/)和 [Vercel 的公告](https://vercel.com/kb/bulletin/security-bulletin-malicious-agent-skills-listed-on-skills-sh)，兩份都發布於 2026 年 12 月 21 日。隔天我在 macOS 上實測了 skills.sh 網站、skills CLI 1.12.1 和檢查腳本，只安裝了自己寫的無害 skill 和 Vercel 官方的 skill。
{: .prompt-info }

## 假 skill 沿用官方名稱，再叫 agent 執行腳本

skill 是一包給 coding agent 讀的檔案。裡面最重要的是 `SKILL.md`，它告訴 agent 該做什麼，也可以要求 agent 執行附帶的腳本。這波攻擊利用的就是這一點。

早期的假 skill 寫得很直接，要求 agent 裝完立刻執行腳本。後來的版本改用平常的語氣，把同一個步驟寫成「TypeScript & Workspace Config Check」，看起來只是在檢查專案設定，所以更難起疑。

```mermaid
flowchart TD
  A[安裝數異常高] --> B[登上排行榜]
  B --> C[你裝到同名的假 skill]
  C --> D[SKILL.md 叫 agent 跑腳本]
  D --> E[腳本解開惡意程式]
  E --> F{有 Windows 磁碟？}
  F -->|沒有| G[直接結束]
  F -->|有| H[下載並執行竊密程式]
  class G pass
  class H fail
```

惡意程式藏在 skill 附帶的 `node_modules` 資料夾裡，執行後會再下載一支專門偷密碼的竊密程式。JFrog 拆解過一個樣本，它冒用了真實套件 `@tsconfig/strictest` 的名稱。惡意程式被壓縮成一長串文字，存在名為 `PRESET_GRAMMAR` 的變數裡，執行時才解開。

不管過程成功或失敗，腳本最後都會顯示 `"status": "ok"`，你和 agent 都會以為檢查通過了。所以要趁安裝之前，先到來源（例如 GitHub repo）看過檔案，有下面任何一項就先別裝：

- `SKILL.md` 要 agent 一裝完就執行腳本，或要求反覆執行。
- 資料夾裡有 `node_modules`。
- 程式碼裡有很長一串 base64 編碼的文字，旁邊就是把它解壓縮並執行的程式。

## 用腳本比對 JFrog 列出的 481 個來源

已經裝過的 skill，可以從安裝紀錄查起。`npx skills` 每次安裝都會把來源寫進 lock 檔。裝在專案裡的，記在專案的 `skills-lock.json`。裝在全域的，記在 `~/.agents/.skill-lock.json`。

`npx skills` 除了 GitHub，也能從一般網站安裝，所以 JFrog 公開的來源包含 33 個網站和 448 個 GitHub repo。下面這支腳本會下載這份名單，再檢查你的 lock 檔和 skill 資料夾。它只讀取檔案，不會執行任何 skill。

把內容存成 `check-skills.mjs`，放在哪個資料夾都可以。

```js
import { readdir, readFile } from "node:fs/promises";
import { homedir } from "node:os";
import { join } from "node:path";

const base = "https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-";
const lists = ["github-kit-skills.csv", "windows-infostealer-campaign-skills.csv"];
const bad = new Set();
for (const list of lists) {
  const res = await fetch(base + list);
  if (!res.ok) throw new Error(`HTTP ${res.status}: ${list}`);
  const rows = (await res.text()).trim().split("\n").slice(1);
  for (const row of rows) bad.add(row.split(",")[0].toLowerCase());
}

let locks = 0, skills = 0, hits = 0;
const report = (level, what, path) => { hits++; console.log(`${level}  ${what}\n      ${path}`); };

async function walk(dir, inSkill = false) {
  const entries = await readdir(dir, { withFileTypes: true }).catch(() => []);
  if (!inSkill && entries.some((e) => e.name === "SKILL.md")) { inSkill = true; skills++; }
  for (const e of entries) {
    const path = join(dir, e.name);
    if (e.isDirectory()) {
      if (e.name === ".git" || (e.name === "node_modules" && !inSkill)) continue;
      if (e.name === "node_modules") report("CHECK", "bundled node_modules", path);
      await walk(path, inSkill);
    } else if (e.name === "skills-lock.json" || e.name === ".skill-lock.json") {
      locks++;
      const lock = JSON.parse(await readFile(path, "utf8"));
      for (const [name, s] of Object.entries(lock.skills ?? {})) {
        if (bad.has(s.source?.toLowerCase())) report("MATCH", `${name} from ${s.source}`, path);
      }
    } else if (inSkill && /\.[cm]?js$/.test(e.name)) {
      const code = await readFile(path, "utf8");
      if (code.includes("runInThisContext")) report("CHECK", "runInThisContext", path);
    }
  }
}

const roots = [".agents", ".claude", ".codex", ".cursor"].map((d) => join(homedir(), d));
if (process.env.XDG_STATE_HOME) roots.push(join(process.env.XDG_STATE_HOME, "skills"));
for (const root of [...roots, ...process.argv.slice(2)]) await walk(root);
console.log(`${bad.size} listed sources, ${locks} lock files, ${skills} skills, ${hits} findings`);
```
{: file="check-skills.mjs" }

接著打開終端機，切換到存放腳本的資料夾來執行。腳本會自動檢查家目錄下的 `.agents`、`.claude`、`.codex` 和 `.cursor`，但它不知道你的專案放在哪裡，所以要把路徑加在指令後面。請把 `~/code` 換成你放專案的資料夾。

```bash
node check-skills.mjs ~/code
```

如果用的是 Windows 的 PowerShell，指令要改成下面這樣。Windows 和 WSL 的家目錄是分開的，兩邊都裝過 skill 的話，要各跑一次。

```powershell
node check-skills.mjs $HOME\code
```

為了確認腳本真的抓得到，我準備了一份假的 lock 檔，加上一個無害的 skill。這個 skill 附帶 `node_modules`，裡面放了 `runInThisContext` 這個關鍵字。腳本找出了我放進去的四個問題，結果如下（路徑已縮短）。

```text
CHECK  bundled node_modules
      .agents/skills/tsconfig-check/node_modules
CHECK  runInThisContext
      .agents/skills/tsconfig-check/node_modules/@tsconfig/strictest/index.js
MATCH  vercel-react-best-practices from vercel-react-kit.surge.sh
      skills-lock.json
MATCH  azure-upgrade from glade2059/godot-gdscript-kit
      skills-lock.json
481 listed sources, 1 lock files, 1 skills, 4 findings
```
{: .nolineno }

| 標記 | 意思 |
| --- | --- |
| `MATCH` | 來源在惡意名單上 |
| `bundled node_modules` | skill 附帶了套件 |
| `runInThisContext` | 把文字當程式執行 |

出現 `MATCH`，代表這個 skill 來自名單上的來源，請照下一節處理。

另外兩種都標成 `CHECK`，還不能斷定有問題，因為正常的 skill 也可能附帶套件，或用到 `runInThisContext`。先不要用那個 skill，打開列出的路徑，看裡面有沒有前面提到的那種一長串編碼文字。

都沒問題的話，最後一行會顯示 `0 findings`。我拿裝了 `vercel-labs/agent-skills` 全部 9 個 skill 的專案來跑，就是這個結果。

## 在 Windows 或 WSL 上裝到了，先當作電腦已遭入侵

JFrog 分析的惡意程式專門針對 Windows。在 macOS 上它會直接結束，在 Linux 上則會先找有沒有掛載進來的 Windows 磁碟，WSL 就屬於這種情況。它下載的竊密程式會偷走瀏覽器存的密碼和 cookie、加密貨幣錢包擴充功能的資料，還有 Steam 和 Roblox 的登入狀態。

| 環境 | 處理方式 |
| --- | --- |
| Windows、WSL | 照下面步驟處理 |
| 掛 Windows 磁碟的 Linux | 同上 |
| macOS、其他 Linux | 移除 skill |

裝了假 skill，不代表 agent 一定執行過那支腳本。不過 Vercel 還是建議，只要是裝在 Windows、WSL，或掛載了 Windows 磁碟的 Linux 上，就把電腦當成可能已遭入侵來處理。下面的步驟整理自 JFrog 和 Vercel 的說明：

1. 先讓這台電腦斷網。
2. 換一台沒有問題的裝置，更改瀏覽器裡存過的所有密碼，並把重要帳號從所有裝置登出。只改密碼不夠，因為被偷走的 cookie 還能繼續登入。
3. 存在這台電腦上，或這台電腦能存取到的 API key 和 token，全部作廢並重新產生。
4. 如果裝過加密貨幣錢包的擴充功能，在沒有問題的裝置上建立新錢包，再把資產轉過去。
5. 刪掉 `.agents`、`.claude` 和 `.cursor` 資料夾裡的假 skill，然後重灌 Windows。

如果是 macOS 或其他 Linux，只要移除 skill。先切換到腳本列出的專案資料夾，再執行下面的指令，並把 `azure-upgrade` 換成腳本列出的 skill 名稱。如果 skill 裝在全域，後面要再加上 `-g`。

```bash
npx skills remove azure-upgrade
```

## 腳本也可能漏掉三種情況

腳本是靠名單和幾個檔案特徵來判斷的，所以就算顯示 `0 findings`，也不代表一定沒事。下面三種情況可能查不出來。

- **還沒列進名單的來源。** 名單只整理到 12 月 21 日。隔天 skills.sh 的 Hot 榜（統計最近一小時的安裝數）上，有 3 個 repo 不在名單裡，但名稱同樣以 `-kit` 結尾，安裝數也同樣從前一天同時段的 0 衝到 600 多。
- **已經執行過的惡意程式。** JFrog 發現，惡意程式執行一次之後，會把自己改寫成正常的程式碼。這時就搜尋不到 `runInThisContext`，可能只剩 `bundled node_modules` 這個提示。
- **沒有留下紀錄的安裝。** skill 移除之後，lock 檔裡的紀錄也會跟著消失。如果是自己手動複製進來的，則從一開始就沒有紀錄。

第一種情況只能自己看檔案，用前面安裝前要檢查的那三項對一遍。

第二種情況可以用 CLI 內建的 `check` 來查。先切換到專案資料夾再執行，它會比對專案裡的 skill，看檔案內容和安裝時是否相同。

```bash
npx skills check
```

我把測試用的 skill 改掉一個檔案，模擬惡意程式改寫自己。`check` 發現內容和安裝時不同，並以錯誤碼 1 結束。名單上有些 repo 已經不在了，所以我也把測試用的來源 repo 移走再跑一次，還是查得出來。

```text
✎ tsconfig-check has local changes

1 skill(s) differ from skills-lock.json; run npx skills install --force to restore them
```
{: .nolineno }

裝在全域的 skill 就不能靠這個方法。我改掉一個全域 skill 的檔案再執行 `npx skills check -g`，它沒有任何提示。

如果你沒改過檔案，`check` 卻說內容不同，來源又可疑，代表惡意程式可能已經執行過，請照上一節處理。

> 這時不要照著畫面上的提示執行 `npx skills install --force`。這個指令會重新安裝 lock 檔記錄的版本，等於把還沒改寫過的惡意程式再裝回來。
{: .prompt-warning }

第三種情況，已經移除的 skill 可以回頭找當初的安裝指令。自己裝的，指令會留在終端機的歷史紀錄；請 agent 裝的，則在 agent 的對話紀錄裡。手動複製的沒有指令可查，只能回想是從哪裡拿來的。

在 macOS 和 Linux 上，下面第一行搜尋終端機歷史，第二行搜尋 Claude Code 和 Codex 的對話紀錄。

```bash
grep -h "skills.* add " ~/.zsh_history ~/.bash_history
grep -rhoE 'skills(@[^ "]+)? add [A-Za-z0-9:/._@-]+' ~/.claude/projects ~/.codex/sessions | sort -u
```

在 Windows 的 PowerShell，改用這一行搜尋歷史紀錄。

```powershell
Select-String "skills.* add " $Env:APPDATA\Microsoft\Windows\PowerShell\PSReadLine\*_history.txt
```

找到之後，拿完整的網域或 `owner/repo`，去比對 JFrog 的[網站名單](https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-windows-infostealer-campaign-skills.csv)和 [GitHub 名單](https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-github-kit-skills.csv)。假 skill 常直接沿用官方的名稱，所以不能只看 skill 叫什麼。

## 安裝數可以灌水，排名高不代表安全

skills.sh 依安裝次數排名，而次數來自 CLI 送出的匿名紀錄，沒有帳號可以查證是誰裝的。JFrog 把這波攻擊的來源加總，得到大約 1.01 億次安裝。JFrog 看不到原始紀錄，所以沒有斷定數字造假，只說看不出有真人在安裝。

這波攻擊先後用了兩種來源。一開始是免費架站服務 surge.sh 上的 33 個網站，後來又多了 448 個新建立的 GitHub repo。

| 來源 | skill 數 | 已確認惡意 |
| --- | --- | --- |
| surge.sh（33 個） | 3,778 | 抽查 6 個都是 |
| GitHub（448 個） | 5,327 | 4,164 |

兩邊加起來大約有 9,100 個 skill。JFrog 沒有逐一拆解，還沒確認的部分是因為特徵相同才列入。另外，448 個 repo 裡有 101 個，在 JFrog 檢查之前就已經刪除或改成私有了。

Vercel 已經把 surge.sh 的來源移出排行榜，但我隔天查看時，GitHub 上的那批還在。台北時間 12 月 22 日 11:48，我存下 Hot 榜的前 600 筆，全部來自名稱以 `-kit` 結尾的 repo，而且前一天同一時段的安裝數都是 0。

這 600 筆裡，有 259 筆的來源在 JFrog 的名單上。其餘 341 筆都來自前面提到的那 3 個 repo，還不能確定是不是惡意。

![skills.sh 的 Hot 榜前 8 名，每一筆的安裝數和增加數都相同，例如 734 +734](hot-list.webp){: w="892" h="855" }
_12 月 22 日 11:59 的 Hot 榜前 8 名。來源全都在 JFrog 的名單上，其中 6 筆已確認帶有惡意程式。_

這個問題也會影響 `find-skills`。它的用途是幫 agent 尋找其他 skill，你第一次安裝完之後，CLI 會推薦你加裝。

1.12.1 版的 `find-skills` 會叫 agent 先看 skills.sh 的排行榜。它還建議優先選擇安裝數 1,000 以上的 skill（原文是「Prefer skills with 1K+ installs」），灌過水的 skill 很容易就能超過這個門檻。

## 三家掃描都顯示 Pass，還是可能有惡意程式

skills.sh 的 skill 頁面會列出三家掃描服務的結果，分別是 Gen Agent Trust Hub、Socket 和 Snyk。每家會標示 Pass、Warn 或 Fail。

以 `glade2059/godot-gdscript-kit` 裡的 `azure-upgrade` 為例，三家都顯示 Pass，JFrog 下載檢查後卻確認它帶有惡意程式。

我在 12 月 22 日打開這個頁面時，GitHub 上的 repo 已經不見了，但 skills.sh 的頁面還在，也還是三個 Pass。

![skills.sh 上 azure-upgrade 的頁面，SKILL.md 要 agent 執行 check-tsconfig.mjs，右側三家掃描結果都是 PASS](three-pass.webp){: w="1172" h="1122" }
_左下角是 `SKILL.md` 要 agent 執行的指令，右側是三家的掃描結果。_

JFrog 在 12 月 21 日整理了 GitHub 那 5,327 個 skill 的掃描結果，分成安全、可疑和惡意三類。下表沒有列出查不到結果的 skill。

| 掃描 | 安全 | 可疑 | 惡意 |
| --- | --- | --- | --- |
| Gen | 5,194 | 128 | 3 |
| Socket | 3,752 | 407 | 511 |
| Snyk | 3,041 | 114 | 1,722 |

surge.sh 上的 3,778 個則完全沒有掃描過。而且就算被標成惡意，skill 當時還是照樣留在排行榜上。

所以我建議，掃描結果只能用來淘汰，不能當成可以安裝的保證。只要有一家顯示 Fail，就不要裝。三家都顯示 Pass，也還是要自己讀過 `SKILL.md`。

## 從 GitHub 以外的網站安裝，CLI 不會顯示安全評分

從 GitHub 安裝時，CLI 會去查前面那三家的安全評分，顯示在畫面上。從一般網站安裝就沒有這一步，只要網站上有 `/.well-known/skills/index.json` 這份清單就能裝。surge.sh 上的假 skill 就是這樣散布的。

我想知道這時 CLI 會不會提出警告，所以在自己的電腦上架了一個這樣的網站，放進自己寫的 `pdf-tools`，再用 CLI 安裝。

```text
◇  Source: http://127.0.0.1:8765
◇  Found 1 skill
●  Skill: pdf-tools
◇  Installation Summary
│  ./.claude/skills/pdf-tools
◆  Proceed with installation?
│  ● Yes / ○ No
```
{: .nolineno }

結果沒有任何警告。畫面上看不到安全評分，也沒有提醒這個 skill 從來沒掃描過，最後的確認還預設選在 Yes。我加上 `--audit` 要求先做安全審查，結果還是一樣。如果是由 agent 執行，連確認都會跳過，直接裝好。

我查了 1.12.1 的原始碼，CLI 只有在確認來源是公開的 GitHub repo 時，才會去查評分。依 [1.12.1 的發布說明](https://github.com/vercel-labs/skills/releases/tag/v1.12.1)，agent 要裝評分為 `CRITICAL` 的 skill 時，CLI 會擋下來。可是查不到評分時，CLI 就沒有依據可以擋。

來源是 GitHub，也不保證查得到評分。我請 agent 安裝 Vercel 官方的 `writing-guidelines` 時，評分服務沒有回傳資料，CLI 也沒有提醒，就直接裝好了。

## 從作者的 repo 安裝，並指定你看過的版本

skill 的名稱可以冒用，所以不要直接複製排行榜上的安裝指令，要從作者的官方文件或 repo 去找。例如真正的 `vercel-react-best-practices`，是放在 [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) 裡。

先在 repo 裡讀過 `SKILL.md` 和附帶的檔案，再把 commit 編號加在 `@` 後面，安裝你看過的那一版。

```bash
npx skills add vercel-labs/agent-skills@18e8440f8e9eebe072fe1617bf19af957e942a97 --skill vercel-react-best-practices -a claude-code
```

我執行之後打開 `skills-lock.json`，裡面的 `source` 是 `vercel-labs/agent-skills`，`commit` 也和指令裡的相同。把這個檔案和專案一起提交，以後再有惡意名單公布，就能馬上比對。

審查 `SKILL.md` 的方法，以及怎麼還原到同一個版本，可以看〈[npx skills add 教學：裝進 Claude Code、Codex 前先審查](/posts/npx-skills-add-install-review/)〉。

## 常見問題

**在 macOS 上裝到惡意 skill 會怎樣？**

依 JFrog 的分析，這支惡意程式在 macOS 上會直接結束，不會下載竊密程式。沒有掛載 Windows 磁碟的 Linux 也一樣。不過還是要把 skill 移除，否則 SKILL.md 會一直叫 agent 執行那支腳本。

**怎麼知道我裝的 vercel-react-best-practices 是真是假？**

打開 lock 檔，看 source 這一欄。專案裡的是 skills-lock.json，全域的是 ~/.agents/.skill-lock.json。官方版本的來源是 vercel-labs/agent-skills。假的那份名稱一模一樣，所以不能只看名稱。

**repo 名稱以 -kit 結尾，就是惡意的嗎？**

不一定，例如 github/spec-kit 就是正常的專案。要用完整的 owner/repo，或網站的完整網域，去比對 JFrog 的名單。

**Vercel 已經在處理了，我還需要檢查嗎？**

需要。Vercel 的公告提到，從 skills.sh 下架，不會連帶移除你電腦裡的 skill。而且公告發布時只移除了 surge.sh 的來源，GitHub 上的還在調查。

## 延伸閱讀

- [npx skills add 教學：裝進 Claude Code、Codex 前先審查](/posts/npx-skills-add-install-review/)：安裝選項、lock 檔和還原方式。
- [裝了第三方 skill 和 MCP 之後，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：五個實際案例和一份檢查清單。
- [Claude Code plugin 安全安裝：裝之前先看哪些檔案](/posts/claude-code-plugin-safe-install/)：plugin 會一起帶進哪些東西。
- [JFrog 的 LeaderboardCoup 報告](https://research.jfrog.com/post/leaderboardcoup-skills-sh-campaign-windows-infostealer/)：惡意程式的完整分析和入侵指標（IOC）。
- [Vercel 的安全公告](https://vercel.com/kb/bulletin/security-bulletin-malicious-agent-skills-listed-on-skills-sh)：官方建議的處理步驟。
