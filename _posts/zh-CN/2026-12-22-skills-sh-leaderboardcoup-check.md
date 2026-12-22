---
title: "skills.sh 榜首是恶意 skill：LeaderboardCoup 手法与自查脚本"
description: "LeaderboardCoup 攻击靠异常高的安装量，把恶意 skill 送上 skills.sh 榜首，有的连三家安全扫描都显示 Pass。这篇讲清楚它的套路，并附一个脚本，帮你排查装过的 skill 是否来自 JFrog 公布的 481 个来源。"
date: 2026-12-22 12:00:00 +0800
categories: [信息安全, 供应链]
tags: [supply-chain-security, agent-skills, skills-cli, coding-agent, claude-code]
media_subpath: /assets/img/posts/skills-sh-leaderboardcoup-check/
image:
  path: cover.zh-CN.webp
  alt: "skills.sh 的排名、安装量和 Pass 都可能骗人，要看 lock 文件里记录的来源。"
mermaid: true
faq:
  - question: "在 macOS 上装到恶意 skill 会怎样？"
    answer: "根据 JFrog 的分析，这个恶意程序在 macOS 上会直接退出，不会下载窃密程序。没有挂载 Windows 磁盘的 Linux 也一样。但 skill 还是要删掉，不然 SKILL.md 会一直让 agent 去跑那个脚本。"
  - question: "怎么判断我装的 vercel-react-best-practices 是真是假？"
    answer: "打开 lock 文件，看 source 字段。项目里的是 skills-lock.json，全局的是 ~/.agents/.skill-lock.json。官方版本的来源是 vercel-labs/agent-skills。假的那个名字一模一样，光看名字没用。"
  - question: "仓库名以 -kit 结尾就是恶意的吗？"
    answer: "不一定，比如 github/spec-kit 就是正常项目。要拿完整的 owner/repo 或网站的完整域名，去和 JFrog 的名单比对。"
  - question: "Vercel 已经在处理了，我还需要自查吗？"
    answer: "需要。Vercel 在公告里说明，从 skills.sh 下架并不会删除你电脑上的 skill。而且公告发布时只清理了 surge.sh 的来源，GitHub 上的还在调查。"
---

2026 年 12 月 21 日，skills.sh 的 Trending 榜第一名叫 `vercel-react-best-practices`。skills.sh 是 Vercel 运营的 skill 目录网站，Vercel 官方确实有一个同名的 skill，但榜首这个是冒牌货。

安全公司 JFrog 发现，它背后是一波会窃取 Windows 浏览器密码的攻击，并给这波攻击起名 LeaderboardCoup。这些冒牌 skill 的安装量很高，有的还通过了安全扫描，只看 skills.sh 的页面根本分不出来。

如果你用 `npx skills` 装过 skill，该查的是它的来源。我写了个脚本，可以帮你比对。

> 攻击细节来自 [JFrog 的报告](https://research.jfrog.com/post/leaderboardcoup-skills-sh-campaign-windows-infostealer/)和 [Vercel 的公告](https://vercel.com/kb/bulletin/security-bulletin-malicious-agent-skills-listed-on-skills-sh)，两篇都发布于 2026 年 12 月 21 日。第二天，我在 macOS 上实测了 skills.sh 网站、skills CLI 1.12.1 和自查脚本，期间只装过自己写的无害 skill 和 Vercel 官方的 skill。
{: .prompt-info }

## 冒牌 skill 顶着官方的名字，让 agent 替它跑脚本

skill 是一组写给 coding agent 看的文件，核心是 `SKILL.md`。它告诉 agent 该做什么，也可以让 agent 运行附带的脚本，这波攻击钻的就是这个空子。

早期的冒牌 skill 写得很直白，要求 agent 装完马上跑脚本。后来换了一种不起眼的写法，把这一步包装成“TypeScript & Workspace Config Check”，看上去只是检查一下项目配置，很难让人起疑。

```mermaid
flowchart TD
  A[安装量异常高] --> B[冲上排行榜]
  B --> C[你装了同名的冒牌货]
  C --> D[SKILL.md 让 agent 跑脚本]
  D --> E[脚本解压出恶意程序]
  E --> F{有 Windows 磁盘？}
  F -->|没有| G[直接退出]
  F -->|有| H[下载并运行窃密程序]
  class G pass
  class H fail
```

恶意程序藏在 skill 自带的 `node_modules` 目录里，跑起来以后会再下载一个专门偷密码的窃密程序。JFrog 分析过一个样本，它冒用了 `@tsconfig/strictest` 这个真实存在的包名。恶意程序被压缩成一长串文本，存在变量 `PRESET_GRAMMAR` 里，运行时才解开。

无论成功还是失败，脚本最后都会输出 `"status": "ok"`，你和 agent 都会以为检查通过了。所以最好在安装之前，先到它的来源（比如 GitHub 仓库）看一眼文件，碰到下面任何一条都先别装：

- `SKILL.md` 要求 agent 装完马上跑脚本，或者让它反复跑。
- 目录里带着 `node_modules`。
- 代码里有一大段 base64 文本，旁边就是解压并执行它的代码。

## 用脚本比对 JFrog 公布的 481 个来源

已经装过的 skill，可以从安装记录查起。每次用 `npx skills` 安装，来源都会写进 lock 文件。装在项目里的，记在项目的 `skills-lock.json`。全局安装的，记在 `~/.agents/.skill-lock.json`。

`npx skills` 除了 GitHub，也能从普通网站安装，所以 JFrog 公布的来源里既有 33 个网站，也有 448 个 GitHub 仓库。下面的脚本会下载这份名单，然后检查你的 lock 文件和 skill 目录。它只读文件，不会运行任何 skill。

把代码保存为 `check-skills.mjs`，放哪个目录都行。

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

然后打开终端，进入脚本所在的目录运行。脚本会自动检查用户主目录下的 `.agents`、`.claude`、`.codex` 和 `.cursor`，但它不知道你的项目放在哪儿，所以要把路径写在命令后面。请把 `~/code` 换成你自己的项目目录。

```bash
node check-skills.mjs ~/code
```

如果用的是 Windows 的 PowerShell，要写成下面这样。Windows 和 WSL 的主目录是分开的，两边都装过 skill 的话，就各跑一遍。

```powershell
node check-skills.mjs $HOME\code
```

为了确认脚本真能查出问题，我做了一份假的 lock 文件，又写了一个无害的 skill。这个 skill 自带 `node_modules`，里面放了 `runInThisContext` 这个关键字。我埋的四个问题它都找到了，输出如下（路径做了缩短）。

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

| 标记 | 含义 |
| --- | --- |
| `MATCH` | 来源在恶意名单上 |
| `bundled node_modules` | skill 自带了依赖包 |
| `runInThisContext` | 把文本当代码执行 |

出现 `MATCH`，说明这个 skill 就来自名单上的来源，按下一节处理。

另外两种都标成 `CHECK`，还不能断定有问题，因为正常的 skill 也可能自带依赖，或者用到 `runInThisContext`。先别用这个 skill，打开列出来的路径，看看里面有没有前面说的那种一大段编码文本。

一切正常的话，最后一行会显示 `0 findings`。我拿装了 `vercel-labs/agent-skills` 全部 9 个 skill 的项目试过，就是这个结果。

## 在 Windows 或 WSL 上中招，先按电脑已被入侵处理

JFrog 分析的恶意程序专门针对 Windows。在 macOS 上它会直接退出，在 Linux 上则会先找有没有挂载进来的 Windows 磁盘，WSL 就属于这种情况。它下载的窃密程序会偷浏览器里保存的密码和 cookie、加密货币钱包插件的数据，还有 Steam 和 Roblox 的登录状态。

| 环境 | 怎么处理 |
| --- | --- |
| Windows、WSL | 按下面的步骤做 |
| 挂了 Windows 盘的 Linux | 同上 |
| macOS、其他 Linux | 删除 skill |

装了冒牌 skill，不等于 agent 一定跑过那个脚本。不过 Vercel 仍然建议，只要是装在 Windows、WSL，或者挂载了 Windows 磁盘的 Linux 上，就按电脑可能已被入侵来处理。下面的步骤综合了 JFrog 和 Vercel 的说明：

1. 先给这台电脑断网。
2. 换一台没问题的设备，把浏览器里存过的密码全部改掉，并让重要账号在所有设备上退出登录。光改密码不够，被偷走的 cookie 还能继续用。
3. 凡是存在这台电脑上，或者这台电脑能访问到的 API key 和 token，全部作废，重新生成。
4. 装过加密货币钱包插件的，在没问题的设备上新建一个钱包，把资产转过去。
5. 删掉 `.agents`、`.claude` 和 `.cursor` 目录里的冒牌 skill，然后重装 Windows。

如果是 macOS 或其他 Linux，把 skill 删掉就行。先进入脚本列出的项目目录，再运行下面的命令，把 `azure-upgrade` 换成脚本列出的 skill 名称。如果是全局安装的，后面再加上 `-g`。

```bash
npx skills remove azure-upgrade
```

## 脚本也可能漏掉三种情况

脚本靠的是名单和几个文件特征，所以就算显示 `0 findings`，也不等于一定没事。下面三种情况它可能查不出来。

- **名单还没收录的来源。** 名单只更新到 12 月 21 日。第二天，skills.sh 的 Hot 榜（统计最近一小时的安装量）上有 3 个仓库不在名单里，但名称同样以 `-kit` 结尾，安装量也同样从前一天同时段的 0 冲到了 600 多。
- **已经运行过的恶意程序。** JFrog 发现，恶意程序跑过一次之后，会把自己改写成正常代码。这时就搜不到 `runInThisContext`，可能只剩 `bundled node_modules` 这一条提示。
- **没留下记录的安装。** skill 一旦删除，lock 文件里的记录也会跟着消失。如果是手动复制进来的，那从一开始就没有记录。

第一种情况只能自己看文件，拿前面安装前要查的那三条对一遍。

第二种情况，可以用 CLI 自带的 `check` 来查。先进入项目目录再运行，它会检查项目里的 skill，看文件内容和安装时是否一致。

```bash
npx skills check
```

我改动了测试 skill 里的一个文件，模拟恶意程序改写自己。`check` 发现内容和安装时不一样，并以退出码 1 结束。名单上有些仓库已经没了，所以我把测试用的来源仓库也挪走，再跑一遍，它照样能查出来。

```text
✎ tsconfig-check has local changes

1 skill(s) differ from skills-lock.json; run npx skills install --force to restore them
```
{: .nolineno }

全局安装的 skill 就没法这么查了。我改动了一个全局 skill 的文件，再运行 `npx skills check -g`，它什么提示都没有。

如果你没改过文件，`check` 却说内容不一样，来源又可疑，说明恶意程序可能已经运行过了，按上一节处理。

> 这时候别照着提示去跑 `npx skills install --force`。这条命令会重新安装 lock 文件里记录的版本，等于把改写之前的恶意程序又装了回来。
{: .prompt-warning }

第三种情况，已经删掉的 skill，可以回头找当初的安装命令。自己装的，命令会留在终端的历史记录里；让 agent 装的，要去翻 agent 的对话记录。手动复制的没有命令可查，只能回想一下是从哪儿拿来的。

在 macOS 和 Linux 上，下面第一行搜索终端历史，第二行搜索 Claude Code 和 Codex 的对话记录。

```bash
grep -h "skills.* add " ~/.zsh_history ~/.bash_history
grep -rhoE 'skills(@[^ "]+)? add [A-Za-z0-9:/._@-]+' ~/.claude/projects ~/.codex/sessions | sort -u
```

如果是 Windows 的 PowerShell，用这一行搜索历史记录。

```powershell
Select-String "skills.* add " $Env:APPDATA\Microsoft\Windows\PowerShell\PSReadLine\*_history.txt
```

找到以后，拿完整的域名或 `owner/repo`，去和 JFrog 的[网站名单](https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-windows-infostealer-campaign-skills.csv)、[GitHub 名单](https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-github-kit-skills.csv)比对。冒牌 skill 经常直接套用官方的名字，所以只看 skill 叫什么是不够的。

## 安装量可以刷，排名靠前不代表安全

skills.sh 按安装次数排名，而次数来自 CLI 上报的匿名数据，没有账号可以核实是谁装的。JFrog 把这波攻击的来源加在一起，总安装量约为 1.01 亿次。JFrog 看不到原始数据，所以没有断定数字造假，只说没看到真人在安装的迹象。

这波攻击先后用了两类来源。最初是免费建站服务 surge.sh 上的 33 个网站，后来又多了 448 个新建的 GitHub 仓库。

| 来源 | skill 数 | 已确认恶意 |
| --- | --- | --- |
| surge.sh（33 个） | 3,778 | 抽查 6 个都是 |
| GitHub（448 个） | 5,327 | 4,164 |

两边加起来约有 9,100 个 skill。JFrog 并没有逐个拆解，没确认的那部分是因为特征相同才算进来的。另外，448 个仓库里有 101 个，在 JFrog 检查之前就已经删除或转成私有了。

Vercel 已经把 surge.sh 的来源撤下排行榜，但我第二天去看时，GitHub 上的那批还在。台北时间 12 月 22 日 11:48，我保存了 Hot 榜的前 600 条，全部来自名称以 `-kit` 结尾的仓库，而且前一天同一时段的安装量都是 0。

这 600 条里，有 259 条的来源在 JFrog 的名单上。剩下的 341 条都来自前面说的那 3 个仓库，目前还不能断定是不是恶意的。

![skills.sh 的 Hot 榜前 8 名，每一条的安装量和增量都相同，例如 734 +734](hot-list.webp){: w="892" h="855" }
_12 月 22 日 11:59 的 Hot 榜前 8 名。来源全部在 JFrog 的名单上，其中 6 条已确认带有恶意程序。_

排行榜的问题还会影响到 `find-skills`。它的用途是帮 agent 找其他 skill，你第一次装完 skill 后，CLI 会推荐你顺手装上。

1.12.1 版的 `find-skills` 会让 agent 先看 skills.sh 的排行榜。它还建议优先选安装量 1,000 以上的 skill（原文是“Prefer skills with 1K+ installs”），而刷了量的 skill 轻轻松松就能过这道线。

## 三家扫描都显示 Pass，也可能带着恶意程序

skills.sh 的 skill 页面会列出三家扫描服务的结果，分别是 Gen Agent Trust Hub、Socket 和 Snyk。每家会标出 Pass、Warn 或 Fail。

拿 `glade2059/godot-gdscript-kit` 里的 `azure-upgrade` 来说，三家都显示 Pass，但 JFrog 下载检查后，确认它带有恶意程序。

我在 12 月 22 日打开这个页面时，GitHub 上的仓库已经没了，skills.sh 的页面却还在，也还是三个 Pass。

![skills.sh 上 azure-upgrade 的页面，SKILL.md 让 agent 运行 check-tsconfig.mjs，右侧三家扫描结果都是 PASS](three-pass.webp){: w="1172" h="1122" }
_左下角是 `SKILL.md` 让 agent 运行的命令，右侧是三家的扫描结果。_

JFrog 在 12 月 21 日统计了 GitHub 那 5,327 个 skill 的扫描结果，分成安全、可疑和恶意三类。查不到结果的没有列在表里。

| 扫描 | 安全 | 可疑 | 恶意 |
| --- | --- | --- | --- |
| Gen | 5,194 | 128 | 3 |
| Socket | 3,752 | 407 | 511 |
| Snyk | 3,041 | 114 | 1,722 |

surge.sh 上的 3,778 个则压根没扫描过。而且就算被标成恶意，skill 当时也照样挂在排行榜上。

所以我建议，扫描结果只能用来淘汰，不能拿来当放心安装的依据。只要有一家显示 Fail，就别装。三家都显示 Pass，也还是得自己看一遍 `SKILL.md`。

## 从 GitHub 以外的网站安装，CLI 不会显示安全评级

从 GitHub 安装时，CLI 会去查前面那三家给出的安全评级，并显示在屏幕上。从普通网站安装就没有这一步，只要网站上有 `/.well-known/skills/index.json` 这份清单就能装。surge.sh 上的冒牌 skill 就是这么传播的。

我想看看这种情况下 CLI 会不会给出警告，就在自己电脑上搭了一个这样的网站，放上自己写的 `pdf-tools`，再用 CLI 安装。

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

结果什么警告都没有。屏幕上看不到安全评级，也没提示这个 skill 从没扫描过，最后的确认还默认选中 Yes。我又加上 `--audit`，要求它先做安全审查，结果也一样。如果是 agent 来执行，连确认都会跳过，直接装好。

我查了 1.12.1 的源码，CLI 只有确认来源是公开的 GitHub 仓库，才会去查评级。根据 [1.12.1 的发布说明](https://github.com/vercel-labs/skills/releases/tag/v1.12.1)，agent 要装评级为 `CRITICAL` 的 skill 时，CLI 会拦下来。可是查不到评级时，CLI 就没有依据可以拦。

来源是 GitHub，也不一定查得到评级。我让 agent 安装 Vercel 官方的 `writing-guidelines` 时，评级服务没有返回数据，CLI 也没提醒，直接就装好了。

## 从作者的仓库安装，并锁定你看过的版本

skill 的名字谁都能冒用，所以别直接复制排行榜上的安装命令，要从作者的官方文档或仓库里找。比如真正的 `vercel-react-best-practices`，是放在 [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) 里的。

先在仓库里看过 `SKILL.md` 和附带的文件，再把 commit 哈希写在 `@` 后面，安装你看过的那一版。

```bash
npx skills add vercel-labs/agent-skills@18e8440f8e9eebe072fe1617bf19af957e942a97 --skill vercel-react-best-practices -a claude-code
```

我执行之后打开 `skills-lock.json`，里面的 `source` 是 `vercel-labs/agent-skills`，`commit` 也和命令里的一致。把这个文件和项目一起提交，以后再有恶意名单公布，马上就能比对。

怎么审查 `SKILL.md`、怎么恢复到同一个版本，可以看《[npx skills add 教程：装进 Claude Code、Codex 前先审查](/posts/npx-skills-add-install-review/)》。

## 常见问题

**在 macOS 上装到恶意 skill 会怎样？**

根据 JFrog 的分析，这个恶意程序在 macOS 上会直接退出，不会下载窃密程序。没有挂载 Windows 磁盘的 Linux 也一样。但 skill 还是要删掉，不然 SKILL.md 会一直让 agent 去跑那个脚本。

**怎么判断我装的 vercel-react-best-practices 是真是假？**

打开 lock 文件，看 source 字段。项目里的是 skills-lock.json，全局的是 ~/.agents/.skill-lock.json。官方版本的来源是 vercel-labs/agent-skills。假的那个名字一模一样，光看名字没用。

**仓库名以 -kit 结尾就是恶意的吗？**

不一定，比如 github/spec-kit 就是正常项目。要拿完整的 owner/repo 或网站的完整域名，去和 JFrog 的名单比对。

**Vercel 已经在处理了，我还需要自查吗？**

需要。Vercel 在公告里说明，从 skills.sh 下架并不会删除你电脑上的 skill。而且公告发布时只清理了 surge.sh 的来源，GitHub 上的还在调查。

## 延伸阅读

- [npx skills add 教程：装进 Claude Code、Codex 前先审查](/posts/npx-skills-add-install-review/)：安装选项、lock 文件和恢复方法。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：五个真实案例和一份检查清单。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：plugin 会顺带装进哪些东西。
- [JFrog 的 LeaderboardCoup 报告](https://research.jfrog.com/post/leaderboardcoup-skills-sh-campaign-windows-infostealer/)：恶意程序的完整分析和入侵指标（IOC）。
- [Vercel 的安全公告](https://vercel.com/kb/bulletin/security-bulletin-malicious-agent-skills-listed-on-skills-sh)：官方建议的处理步骤。
