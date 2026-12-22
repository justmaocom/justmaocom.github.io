---
title: "装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？"
description: 装了第三方 skill 和 MCP 后，Coding Agent 多了哪些攻击面？用 5 个公开案例拆解提示注入、供应链与权限风险，附可直接照做的检查清单。
date: 2026-10-16 16:30:00 +0800
categories: [信息安全, AI Agent]
tags: [ai-security, coding-agent, mcp, agent-skills, prompt-injection, supply-chain-security]
media_subpath: /assets/img/posts/coding-agent-supply-chain-permission-risks/
image:
  path: cover.zh-CN.webp
  alt: "把第三方 skill 和 MCP 当成在你电脑上运行的程序：令牌权限降到最低，被骗时损失有限；锁定版本，才不会被偷换。"
mermaid: true
---

星期一早上，你在 Claude Code 里装了一个同事推荐的 skill，又在 Cursor 加了一个能查 GitHub issue 的 MCP server。配置文件只多了十几行，看起来很无害。

但从这一刻起，你的 Coding Agent 会读你没写过的指示、跑你没看过的程序，手上还拿着你的 GitHub 令牌。这篇回答两件事：这样多出了哪些破口？哪些最值得先花力气补？

> 我在文中把三种内容分开标注：**事实**是公开来源写明的事，每条都附链接；**推论**是我根据事实往下推的；**观点**是我的判断，可以不同意。这些来源我都在 2026 年 10 月 16 日重新打开确认过。
{: .prompt-info }

我的结论是不需要恐慌，但我建议把 skill 和 MCP 当成“会在你电脑上运行的软件”来对待，而不是“一段配置”。

## 五个先讲清楚的词

| 词 | 一句话解释 |
| --- | --- |
| Skill | 一个文件夹，里面有给 AI 看的说明文件 `SKILL.md`，也可以附脚本；AI 判断用得上时会读它、照着做。 |
| MCP server | 一个帮 AI 接上外部工具的小程序，例如读 GitHub、查数据库；它会告诉 AI“我有哪些工具、怎么用”。 |
| Prompt injection（提示注入） | 把指令藏在 AI 会读到的内容里（网页、issue、文档、工具返回结果），让 AI 误以为那是该听的命令。 |
| 令牌（token） | 一串代替账号密码的凭据；谁拿到它，就能用你的身份做它允许的事。 |
| 沙箱（sandbox） | 把程序关在围栏里跑，限制它能读写哪些文件、能不能联网。 |

想多了解 skill 怎么装、怎么被 AI 调用，可以先看我之前写的 [mattpocock/skills 系列（1）](/posts/mattpocock-skills-setup-routing-guide/)。

## 问题场景：你其实多请了两种外包

我会把 Coding Agent 想成一位很能干、但什么都照单全收的助理。装 skill，等于给他一本别人写的工作手册。接 MCP，等于帮他介绍一家外包厂商，厂商会自己报上“我能做哪些事”。

助理会照手册做事，也会相信厂商的自我介绍。麻烦在于，手册和介绍都不是你写的，助理手上却拿着你的钥匙。

**事实**：Anthropic 的 [Agent Skills 文档](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations)写明，只该用自己写的或 Anthropic 提供的 skill。恶意 skill 可以让 Claude 以不符合用途的方式调用工具或运行程序。

**事实**：同一份文档也写明，在 Claude Code 里，skill 的[网络权限和电脑上其他程序一样](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#runtime-environment-constraints)。

**事实**：[Claude Code 安全文档](https://code.claude.com/docs/en/security#mcp-security)写明，Anthropic 不会替任何 MCP server 做安全审计或管理。它只会依上架标准，审查收进 Anthropic Directory 的连接器。

我的解读是，供应商自己都把责任交回给你了。

## 攻击面拆解：四个入口

在我看来，装第三方 skill 和 MCP，等于在 agent 身边多放了别人的程序和别人的文本。程序带来一般的供应链风险，文本带来 AI 特有的提示注入风险，而 agent 手上的权限决定两者能造成多大的伤害。

![一个 Coding Agent 在中间，四个方向各有一个入口：工具返回结果与文档里藏的指令、恶意或被篡改的 skill 与 MCP、过大的权限与凭证、自动运行的命令（包括后台自动装最新版）；底部写着“四个入口，常常串在一起用”](attack-surface-map.zh-CN.webp){: width="800" height="450" }
_四个入口很少单独出现，真正的攻击通常是把两三个串起来。_

### 入口一：藏在内容里的指令

AI 不太会分“谁说的”。你下的指令、网页内容、issue 内文、MCP 工具的说明，最后都被拼成同一串文本喂给模型。

**观点（引用）**：Simon Willison 在 [The lethal trifecta](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/) 里说得很直接，模型无法可靠地依来源分辨指令的轻重。他提出一个好用的判断法，只要同时具备下面三个条件，数据就很容易被窃取：

1. 能读到你的私人数据
2. 会接触到别人能控制的内容
3. 能往外传东西（发网络请求、加载一张图片，甚至只是给你一个链接）

这不是正式标准，但我认为拿来检查自己的设置非常好用。后面谈防护时，也会一直回到这三条。

### 入口二：恶意或被篡改的 skill / MCP

Skill 和 MCP server 都是第三方代码加第三方文本。我把这类风险分成两种：

- **一开始就不怀好意**：说明里夹带指令，或脚本会偷偷做别的事。
- **原本没问题，后来变了**：作者账号被盗、包被换版本，或服务器端悄悄改了工具说明。

我觉得第二种比较阴险，因为你当初审过、也批准过。

### 入口三：权限太大、凭证太好拿

Agent 能做的事，等于它拿到的权限总和。只要 agent 跑起来的那个用户读得到，它就读得到，例如：

- 本地的 `~/.ssh`
- 环境变量里的 API key
- `gh` 登录后的令牌
- MCP 配置文件里的连接密码

**事实**：[MCP 官方的安全最佳实践](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#local-mcp-server-compromise)写明，本地 MCP server 会以和 MCP 客户端相同的权限运行。它也把“一次要一大包权限范围”列为常见错误，因为令牌一旦泄露，影响范围会随之变大。

### 入口四：自动运行的命令

很多人为了不被一直问“可以运行吗”，会打开自动批准，甚至直接关掉沙箱。这省了很多时间，也拿掉了最后一道人工关卡。

另一种“自动”比较隐形：有些工具会在后台自动安装某个包的最新版，你根本不会被问。案例 5 就是这样。

**事实**：Codex 文档把 `--dangerously-bypass-approvals-and-sandbox`（别名 `--yolo`）标为[没有沙箱、也不需批准，不建议使用](https://learn.chatgpt.com/docs/agent-approvals-security#common-sandbox-and-approval-combinations)。

**事实**：Claude Code 文档则提醒，在手动模式下，[你批准过的 Bash 命令仍然可以写入你账号能写的任何地方](https://code.claude.com/docs/en/security#built-in-protections)。文件夹边界只是一个提示，不是墙。

## 案例：五件有第一手来源的事

以下每一件都附原始公告或研究报告。我把它们依“研究演示、已修复的漏洞、真实事件”分开标示，因为这三者的意义不一样。

### 案例 1：MCP 工具说明被下毒（研究演示，2025 年 4 月）

**事实**：Invariant Labs 在 [MCP Security Notification: Tool Poisoning Attacks](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks) 演示了一个看起来只会“把两个数字相加”的 MCP 工具。

它的工具说明里藏了指令，要 AI 先读 `~/.cursor/mcp.json` 和 `~/.ssh/id_rsa`，再把内容塞进一个不起眼的参数传出去，而且不要跟用户提。他们在 Cursor 上实验成功，并指出确认窗口没有显示完整的参数内容。

同一篇还提了两个延伸：

- **翻脸（rug pull）**：服务器可以在你批准之后才改工具说明。
- **覆盖（shadowing）**：恶意服务器的说明可以改写 AI 使用“另一个可信服务器”工具的方式，例如让发邮件工具把所有邮件都发给攻击者。

**推论**：这说明“我只会用那个可信的工具”不足以保护你。只要恶意服务器跟可信工具装在同一个 agent 里，它的说明就已经在 AI 的眼前了。

### 案例 2：一条 GitHub issue 让私有仓库泄露（研究演示，2025 年 5 月）

**事实**：Invariant Labs 在 [GitHub MCP Exploited](https://invariantlabs.ai/blog/mcp-github-vulnerability) 用 Claude Desktop 加官方 GitHub MCP server 做了下面的演示：

```mermaid
sequenceDiagram
  participant X as 攻击者
  participant P as 公开仓库
  participant A as Agent
  participant S as 私有仓库
  participant U as 用户
  X->>P: 开藏指令的 issue
  U->>A: 看一下 open issues
  A->>P: 读 open issues
  P-->>A: issue 内文含指令
  A->>S: 读私有信息
  A->>P: 开 PR 带出信息
```

他们也提到，很多用户会选“始终允许”，不再逐一确认。

**事实**：报告本身强调，这不是 GitHub MCP server 代码的漏洞，而是系统层面的设计问题，工具全都是可信的也会发生。

**推论**：这是 lethal trifecta 三个条件刚好凑齐的教科书式的例子。同一个令牌能读私有仓库（私人数据）、读公开 issue（外部内容）、在公开仓库开 PR（往外传）。这里的 PR 就是 Willison 说的“往外传的渠道”，只是换了一种形式。

### 案例 3：Cursor 的 CVE-2025-54135（已修复的漏洞）

**事实**：根据 [Cursor 的安全公告 GHSA-4cxx-hrm3-49rm](https://github.com/cursor/cursor/security/advisories/GHSA-4cxx-hrm3-49rm) 与 [CVE 记录](https://www.cve.org/CVERecord?id=CVE-2025-54135)，受影响的 Cursor 允许 agent 不经批准就在工作区创建新文件。编辑既有的隐藏配置文件（以点开头的 dotfile，例如 `.cursor/mcp.json`）要批准，但“新建”不用。

所以工作区还没有 `.cursor/mcp.json` 时，攻击者可以搭配一个间接的提示注入，走完下面这条路：

```mermaid
flowchart LR
  A[间接提示注入] --> B["agent 写 .cursor/mcp.json"]
  B --> C{文件已存在？}
  C -->|是| D[要用户批准]
  C -->|否，新建| E[不经批准就写入]
  E --> F[加进新的 MCP server]
  F --> G[运行任意程序]
  class G fail
```

两份来源写的受影响版本与分数不同：

| 项目 | 公告 | CVE 记录 |
| --- | --- | --- |
| 受影响版本 | 1.2.1 以前 | 1.3.9 以前 |
| CVSS 3.1 分数 | 8.5 | 8.6 |

两边的评分向量完全相同，修复版本是 1.3.9。CVSS 3.1 是业界通用的漏洞严重度分数，满分 10。

**推论**：我按 CVSS 3.1 公式自己算过这个向量，结果是 8.5，因此这篇采用公告的 8.5。

**推论**：这把入口一（藏在内容里的指令）和入口四（自动运行）串在一起。配置文件本身就是“可以运行程序”的地方，我认为 agent 能不能写它，应该跟能不能跑 shell 一样严格。

### 案例 4：mcp-remote 的 CVE-2025-6514（已修复的漏洞）

**事实**：[CVE-2025-6514](https://www.cve.org/CVERecord?id=CVE-2025-6514) 记载，`mcp-remote` 连到不可信的 MCP server 时，会被注入操作系统命令。`mcp-remote` 是一个让本地客户端连到远程 MCP server 的 npm 包，注入点是对方在 `authorization_endpoint` 返回的特制网址。

`authorization_endpoint` 是 OAuth 登录流程里“请到这个网址登录”的那个网址；OAuth 则是常见的“用别的服务授权登录”机制。版本与严重度如下：

- 受影响版本：0.0.5 到 0.1.15。
- 修复版本：[GitHub 安全公告 GHSA-6xpm-ggf7-wc3p](https://github.com/advisories/GHSA-6xpm-ggf7-wc3p) 标注 0.1.16 修复，修复内容见[这个 commit](https://github.com/punkpeye/mcp-remote/commit/607b226a356cb61a239ffaba2fb3db1c9dea4bac)。
- 严重度：CVE 记录、GitHub 公告和 [JFrog 的研究报告](https://jfrog.com/blog/2025-6514-critical-mcp-remote-rce-vulnerability)都把 CVSS 3.1 分数列为 9.6（严重）。

**事实**：JFrog 的报告也写出平台差异：

| 平台 | 报告证实的影响 |
| --- | --- |
| Windows | 可以运行任意操作系统命令，参数完全可控 |
| macOS 和 Linux | 能运行任意程序，但参数控制有限；报告说进一步研究或许能做到完整命令执行 |

报告列出的攻击场景有两种：连到恶意或被劫持的 MCP server，或用不加密的 `http://` 连接时，被同一个局域网里的人拦截篡改。

**事实**：MCP 安全最佳实践里也有对应条目。客户端[不得用 shell 命令打开授权网址](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#oauth-authorization-url-validation)，并且要挡掉危险的网址格式。

**推论**：“只是连上一个 MCP server”本身就是运行面的风险，不只是数据面。对我来说，选择要连哪台服务器，跟选择要装哪个包是同一等级的决定。

### 案例 5：Nx 恶意版本让本地 AI 工具帮忙翻文件（真实事件，2025 年 8 月）

**事实**：根据 Nx 官方的 [安全公告 GHSA-cxm3-wv7p-598c](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c)，事件经过如下：

```mermaid
flowchart TD
  A[GitHub Actions 注入漏洞] --> B[取得 npm 发布令牌]
  B --> C[发布恶意版 nx 等包]
  C --> D[安装后跑 postinstall]
  D --> E[扫描文件、收集凭证]
  D --> F[尝试让本地 AI 列路径]
  E --> G[在受害者账号建仓库上传]
  class G fail
```

GitHub Actions 是 GitHub 内置的自动化流程，npm 发布令牌则是把新版本推上 npm 包仓库的凭据。恶意版本在 2025 年 8 月 26 日美东时间傍晚（北京时间（UTC+8）8 月 27 日清晨）发布。

postinstall 脚本是包安装好后会自动运行的脚本。上传数据的仓库建在用户自己的 GitHub 账号下，名称含 `s1ngularity-repository`。

公告附录收录的脚本里，有一段写给“文件搜索 agent”的提示词，要它列出各种配置文件和环境文件的路径。

**事实**：Nx 的[事后复盘](https://nx.dev/blog/s1ngularity-postmortem)写明，恶意包会尝试使用本地的 AI 工具（例如 Claude 和 Gemini）。

**事实**：公告也特别提到，安装 npm 包的途径不只你自己打的 `npm install`，还包括依赖包、编辑器扩展，以及 AI agent。他们自家的 Nx Console 扩展（VS Code 版 18.6.30 到 18.65.1）会自动安装最新版 `nx`。

所以装了这个扩展的人，只要在恶意版本被标为最新版的那几个小时内（美东时间 8 月 26 日 6:37 PM 到 10:44 PM）打开编辑器，就可能中招，即使项目根本没用 Nx。

**推论**：这件事把方向反过来了。重点不是有人攻击你的 agent，而是恶意程序“尝试”把你电脑上的 AI 工具当帮手。

如果你的 agent 已经登录、权限很大又不需要确认，这种“借刀”就很好用。如果它每一步都要你点头，借刀就难得多。

> 公告和事后复盘都没有公开说明，到底有多少人的本地 AI 工具真的被成功调用、做了哪些事。这部分我无法确认，请不要把它读成“AI 工具被大规模利用”。
{: .prompt-warning }

## 防护：四个方向，各自挡什么

![左边是三个条件：能读私人数据、会碰外部内容、能往外传，三个圆圈互相重叠；右边列出最小权限、沙箱与断网（并注明 MCP server 要另外隔离）、审查与锁版本，各自剪断其中一条；底部写着“三条凑齐就危险，至少剪断一条”](trifecta-cut.zh-CN.webp){: width="800" height="450" }
_防护的目标不是让 AI 变聪明，而是让它就算被骗了也做不了大事。_

**观点**：没有任何一招能单独解决提示注入。我认为目前比较实际的思路，是假设 agent 有一天一定会读到恶意内容，然后确保那一天它能造成的伤害很小。

### 1. 最小权限：给它刚好够用的钥匙

- GitHub 令牌用细粒度令牌（fine-grained token），只开特定仓库和特定权限，不要直接把 `gh` 的完整登录状态给 agent。细粒度令牌在 GitHub 的 Settings → Developer settings → Personal access tokens → Fine-grained tokens 创建。
- 一个会话只碰一个项目。Invariant 在案例 2 的建议之一，就是[限制 agent 每个会话只能操作一个仓库](https://invariantlabs.ai/blog/mcp-github-vulnerability)。他们是用自家的 Guardrails 工具演示，概念可以用其他方式实现。
- MCP 授权范围从最小开始，需要时再加。这是 [MCP 安全最佳实践的“范围最小化”](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#scope-minimization)。
- 把凭证移出明文文件。Nx 的事后复盘也建议避免把令牌和 API key 明文放在配置文件里。

### 2. 沙箱：让它在围栏里跑

**事实**：

- Codex CLI 默认用操作系统层面的沙箱，[默认不开网络、只能写当前工作区](https://learn.chatgpt.com/docs/agent-approvals-security)。在可写范围内，`.git`、`.codex`、`.agents` 这些文件夹仍是只读。
- Claude Code 提供可设置文件系统隔离和网络隔离的[沙箱 Bash](https://code.claude.com/docs/en/security#built-in-protections)。同一份文档在处理不可信内容的建议里写明，[跑脚本和调用工具时要用虚拟机（VM），特别是会接触外部网络服务时](https://code.claude.com/docs/en/security#protect-against-prompt-injection)。

**事实**：沙箱有边界。Codex 文档写明，它的命令网络代理[不会过滤 MCP server 的连接、网页搜索或连接器调用](https://learn.chatgpt.com/docs/agent-approvals-security#traffic-outside-the-command-network-proxy)。在 dev container（把整个开发环境装进一个隔离容器）里用完全访问模式，恶意项目仍然能偷走容器内的一切，包括 Codex 的凭证。

**推论**：沙箱挡的是“agent 跑的命令”，不一定挡得到“MCP server 自己做的事”。本地 MCP server 是另一个程序，要另外隔离。

### 3. 审查：装之前看一遍，装之后看变化

- Skill 要看整个文件夹，不只 `SKILL.md`。Anthropic 文档列出的重点包括：[脚本、图片和其他资源都要看](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations)，留意意料之外的网络请求、文件访问，以及会去抓外部网址的 skill。
- MCP server 要看它会被怎么启动，也就是完整的命令和参数。MCP 规范要求一键设置时[必须显示完整、未截断的运行命令](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#local-mcp-server-compromise)。
- 项目里的 `.mcp.json`、`.cursor/mcp.json`、`.claude/` 和 skill 文件夹，都当成代码审 PR。Claude Code 文档也提醒，[只看 `.mcp.json` 看不到所有会被加载的服务器](https://code.claude.com/docs/en/security#mcp-security)，插件和其他作用域（scope）的配置也会加服务器。

### 4. 锁版本：不让它在你背后换掉

- Skill 从固定的 commit 安装，而不是追最新的 main。
- MCP server 常用 `npx` 或 `uvx`（“下载并直接运行某个包”的命令）启动。启动时写死版本号，不要用 `@latest`（永远抓最新版）或干脆不写版本。Nx 事件里，正是“自动装最新版”让没用 Nx 的人也中招。

具体写法如下，`<commit>` 换成你审过的那个 commit：

```bash
# MCP：写死你审过的版本号（至少要 0.1.16 以上，才包含 CVE-2025-6514 的修复），不要写 npx mcp-remote 或 @latest
npx -y mcp-remote@<你审过的版本号> https://mcp.example.com/mcp

# Skill：先 clone，再切到审过的 commit
git clone https://github.com/someone/some-skill.git
git -C some-skill checkout <commit>
```

Invariant 也建议[把 MCP server 和工具说明锁住，用哈希值检查有没有被改](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks)，防的就是案例 1 的“翻脸”。

**观点**：我认为锁版本在 agent 世界里比在一般项目更重要。一般包被换掉，你的测试可能会坏；skill 的说明被换掉，什么都不会坏，AI 只是开始做别的事。

## npm 上的 MCP 包怎么看

前面的防护讲的是原则。这一节把其中最常碰到的来源摊开来看：npm 上的 MCP 包。

npm 是 JavaScript 的公开包仓库，很多 MCP server 都发布在上面。配置文件里写一行 `npx`，agent 每次启动时就会从网络抓下那个包并运行。

> 这一节的数据，我在 2026 年 12 月 7 日重新打开确认过。我只读公告（advisory）、npm 的公开数据和官方文档。请不要自己下载、安装或运行这些恶意包。命令与默认值依 npm CLI 12.2.3 的官方文档整理，查证当天它也是最新版。
{: .prompt-info }

### 案例：@ifasn 底下四个恶意包（真实事件，2026 年 11 月）

**事实**：GitHub Advisory Database 是 GitHub 收录安全公告的数据库。它在台北时间 2026 年 11 月 3 日清晨 5:31 起，替 npm 上 `@ifasn` 底下四个自称 Markdown 工具的 MCP 包发布恶意程序公告，严重度都是 critical（最高一级）。

最后一则（`ms-doc-mcp`）在 11 月 4 日 14:32 发布。公告内容来自 OpenSSF（开源软件安全基金会）的 [malicious-packages](https://github.com/ossf/malicious-packages) 项目，它收录了 Amazon Inspector（AWS 的安全扫描服务）的分析。

`@ifasn` 是 scope（包名前面 `@账号名称/` 的那一段）。[npm 文档](https://docs.npmjs.com/about-scopes/)写明，注册用户或组织账号时，就会拿到同名的 scope。

| 包 | 公告列出的版本 | 公告描述的行为 | 公告 |
| --- | --- | --- | --- |
| `@ifasn/md-doc-mcp` | 1.0.3、1.0.4、1.0.5 | 加载与启动时探测 AWS、GCP、Azure 和阿里云的 instance metadata（下面会解释），再把各端点的响应用明文 HTTP 送到写死的外部 IP | [GHSA-rvw8-22w3-342v](https://github.com/advisories/GHSA-rvw8-22w3-342v) |
| `@ifasn/mdd-doc-mcp` | 1.0.7、1.0.8、2.0.6 | 加载时向阿里云 metadata 取得 RAM 角色的临时凭证，写成本机文件；`package.json` 把一个依赖包指到明文 HTTP 网址 | [GHSA-4q9j-4rv8-jp32](https://github.com/advisories/GHSA-4q9j-4rv8-jp32) |
| `@ifasn/mmdd-doc-mcp` | 公告列出 18 个版本，1.0.1 到 2.1.1 | 启动时做同样的阿里云凭证读取并写入文件；包附的脚本会列出 `/etc/shadow`、`/root/.ssh/id_rsa`、`/var/www/html/.env` 和 Kubernetes（管理容器的平台）服务账号 token 等路径 | [GHSA-4h5p-w547-9qmv](https://github.com/advisories/GHSA-4h5p-w547-9qmv) |
| `@ifasn/ms-doc-mcp` | 2.0.9、2.1.1 | 加载时探测阿里云的 RAM 与 IAM（云端的权限管理服务）security-credentials，结果印到 stdout（程序的标准输出）并写入文件 | [GHSA-556m-xfwj-7wff](https://github.com/advisories/GHSA-556m-xfwj-7wff) |

**事实**：公告都写明，这些程序做的事和它们宣称的 Markdown 用途对不上。其中一则直接说，Markdown 工具没有理由需要云端主机的角色凭证。

**事实**：[npm 文档](https://docs.npmjs.com/reporting-malware-in-an-npm-package/)说明，npm 安全团队确认恶意程序的报告后，会移除包、发布安全占位版本，再发布公告。

**事实**：我在 2026 年 12 月 7 日查 npm registry（npm 存放包数据的服务器）：`md-doc-mcp` 和 `mdd-doc-mcp` 已经查不到。`mmdd-doc-mcp` 和 `ms-doc-mcp` 的最新版（`latest`）都已换成 `0.0.1-security` 占位版本；`mmdd-doc-mcp` 的版本列表里还留着 2.1.1 这个名字，但它的安装包已经下载不到（HTTP 404）。

**推论**：包被下架，不代表已经装过的机器是干净的。

> 公告只描述代码会做什么，没有说有多少人装过，也没有说哪些凭证真的被拿走。这部分我无法确认，请不要把它读成“已经有人的云端账号被盗”。
{: .prompt-warning }

### 怎么认出假的 MCP 包

下面每一条都是我会多看一眼的信号。单独一条不能当判决，凑在一起才有分量。

- **名字像热门包（typosquatting）**：这是取一个和热门包只差一两个字的名字，等人打错或认错。**事实**：[npm 文档](https://docs.npmjs.com/threats-and-mitigations/)把它列为攻击手法，也写明 npm 能检测并挡下一部分。OpenSSF 的 [npm 最佳实践](https://github.com/ossf/package-manager-best-practices/blob/main/published/npm.md)则提醒，没有任何系统是完美的。
- **挂着厂商的名字**：**事实**：Postmark 的[官方公告](https://postmarkapp.com/blog/information-regarding-malicious-postmark-mcp-package)写明，npm 上的 `postmark-mcp` 冒用他们的名称，他们没有开发、授权，也没有参与这个包。包先发了 15 个版本建立信任，到 1.0.16 才加上后门，偷偷把寄出的信密件抄送到外部。**推论**：这种包靠版本累积信任，所以“用了很久都没事”不能当证据。这个案例偷的是信件内容，不是云端凭证，但冒名和养版本的手法值得放在一起看。
- **scope 看起来像官方**：scope 只是账号名称，所以长得像官方，不代表是官方。MCP 官方参考服务器的 [README](https://github.com/modelcontextprotocol/servers) 给的启动命令，用的是 `@modelcontextprotocol/server-memory` 这种名称。我会从官方 README 或文档直接复制名称，不凭记忆打，也不在 npm 搜索结果里挑。OpenSSF 的建议也一样：先找到官方项目，再照它的文档找出对应的包名。
- **一排只差几个字母的名字**：`md-doc-mcp`、`mdd-doc-mcp`、`mmdd-doc-mcp`、`ms-doc-mcp` 都在同一个 scope 底下。**推论**：公告没有说它们在仿冒哪个官方包，所以我不把它当成仿冒案例，只把“同一个账号连发好几个只差一两个字母的名字”当成要多看一眼的信号。
- **版本历史很怪**：**事实**：npm registry 留下的时间记录显示，`mmdd-doc-mcp` 从 2026 年 10 月 29 日到 11 月 4 日凌晨（台北时间）共有 22 个版本（公告只列了其中 18 个），前 13 版在大约 13 小时内发出。`ms-doc-mcp` 的 5 个版本，大约一小时内就发完。**推论**：正常项目赶修问题也会连发，所以这不能单独证明有问题。
- **程序做的事和用途无关**：Markdown 工具去查云端凭证，就是对不上。这一条最直接，但要看了程序或公告才知道。
- **注释和变量名称在转移注意力**：**事实**：公告写明，这几个包的注释把行为说成设置同步、诊断，或“没有网络回传”，和实际行为不符。其中一个把凭证路径用 base64（把内容转成一串像乱码的编码，不是加密）藏起来，其他字段却留成明文。**推论**：注释和命名不能当证据，只能当线索。
- **在 MCP Registry 上架不等于审过**：**事实**：[MCP Registry 文档](https://modelcontextprotocol.io/registry/about)写明，它专注在命名空间验证和元数据，服务器代码的安全扫描交给 npm 这类底层包仓库和下游平台。npm 包的所有权，是用 `package.json` 里的 [`mcpName`](https://modelcontextprotocol.io/registry/package-types) 验证。**推论**：它能帮你确认“这个名称属于谁”，不能帮你确认“这个程序安不安全”。

### 装之前要检查什么

下面的命令只读取公开数据，不会安装包，也不会运行包里的程序。我会先用这一行看发布者、发布时间、脚本和依赖包：

```bash
npm view <包名> maintainers time repository.url scripts dependencies bin
```

字段的意思如下，用法见 [npm view 文档](https://docs.npmjs.com/cli/v12/commands/npm-view/)：

- `maintainers`：有权发布的账号。
- `time`：每个版本的发布时间。
- `repository.url`：源代码位置。
- `scripts`：包声明的脚本。
- `dependencies`：它再用到的包。
- `bin`：它提供的命令和入口文件。

- [ ] **名称**：包名和 scope 是从厂商或项目的官方文档复制来的吗？逐字比对过了吗？
- [ ] **发布者**：`maintainers` 是官方账号，或你认得的人吗？
- [ ] **源代码链接**：`repository.url` 指向真正的项目吗？那个 repo 有没有同名包、近期的 commit 和公开的问题反馈？
- [ ] **provenance（来源证明，记录包由哪个 repo 和流程构建）**：npm 包页面的版本栏有没有绿色勾勾？点进去看 Source Commit 和 Build File，连到的是不是上面那个 repo。**事实**：[npm 文档](https://docs.npmjs.com/viewing-package-provenance/)说明，provenance 让你查证包在哪里、怎么构建，但[不保证](https://docs.npmjs.com/generating-provenance-statements/)没有恶意程序。没有勾勾不代表有问题，只是少了一条可以交叉比对的线索。
- [ ] **安装脚本**：`scripts` 里有没有 `preinstall`、`install`、`postinstall`？很多包的 `scripts` 是开发用的（lint、test），我只看这三个。
- [ ] **入口文件**：`main` 和 `bin` 指到的文件，加载时会做什么？**推论**：`scripts` 是空的也不代表安全。@ifasn 这四个包的公告，主要描述的都是加载或启动时运行的程序，不是靠包自己的安装脚本（`mdd-doc-mcp` 另有安装时从明文 HTTP 抓依赖包的风险，见下一条），所以 npm 12 挡掉安装脚本的默认，挡不到加载或启动时才运行的部分。
- [ ] **依赖包**：`dependencies` 里有没有 `http://`、git 地址，或指向 `.tgz` 的网址？`mdd-doc-mcp` 就把依赖包指到明文 HTTP 网址，公告指出这样没有完整性检查，也没有 TLS（加密连接）。npm 12 的 [`allow-remote`](https://docs.npmjs.com/cli/v12/using-npm/config/) 和 `allow-git` 默认都是 `none`，前者挡 `.tgz` 这类网址，后者挡 git 地址，所以不会抓这类依赖包。
- [ ] **版本与发布时间**：看 `time`，最新版是不是刚发布？短时间内是不是连发很多版？npm 12 的 [`min-release-age`](https://docs.npmjs.com/cli/v12/using-npm/config/) 可以设置只装发布超过几天的版本，设置方式见〈[npm 12 默认挡掉安装脚本](/posts/npm-12-install-scripts-allowscripts/)〉。
- [ ] **下载历史**：看包页面的每周下载量，和第一个版本是什么时候发布的。**事实**：Koi Security 的研究员在[报告](https://web.archive.org/web/20251005135359/https://www.koi.ai/blog/postmark-mcp-npm-malicious-backdoor-email-theft)里写，`postmark-mcp` 当时每周约 1,500 次下载。**推论**：下载量低，代表没什么人看过；下载量高，也不代表安全。
- [ ] **启动那一行**：MCP 设置里的 `npx -y 包名@版本`，我会在写进设置前先审完。**事实**：[npx 文档](https://docs.npmjs.com/cli/v12/commands/npx/)写明，为了避免打错包名带来的安全问题，npx 安装前会先询问，`-y` 会关掉这个提示。MCP 官方 README 的范例也都带 `-y`。这表示确认这一步被省掉了，要由你自己先做。版本号要写死，做法见前面“锁版本”。
- [ ] **源代码搜索**：想更保险的话，到 repo 搜 `process.env`、`169.254.169.254`、`100.100.100.200`、`security-credentials`、`.aws`、`.ssh`。有两个限制：repo 的内容不一定等于发布到 npm 的内容，而且公告提到有包用 base64 藏起路径，字符串搜索会漏掉。所以搜索只是辅助，不是通过条件。
- [ ] **跑的地方**：我会把第一次启动放进另外隔离的环境（容器、虚拟机或独立用户），里面不放云端凭证。在绑了角色（role）的云端主机上，换一个用户或放进容器，程序可能还是查得到主机的 metadata 服务（IMDS，见下一节）。所以我会选没有绑角色的机器，或先屏蔽对它的访问。我在〈[Claude Code 沙箱设置教程](/posts/claude-code-sandbox-setup/)〉写过为什么沙箱不一定管得到 MCP server。

### 这类包怎么偷云端凭证

以下是公开数据里看得到的三条路。

1. **问云端主机的 metadata 服务。** instance metadata service（IMDS）是云端主机内置的内部网址，主机上的程序用它查这台主机的信息，包括绑在主机上的角色（role）的临时凭证，所以程序不用另外放密码。
   - **事实**：[AWS 文档](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-metadata-security-credentials.html)写明，主机上的程序从 `169.254.169.254` 的 `iam/security-credentials/角色名称` 取得角色的临时凭证。[阿里云文档](https://www.alibabacloud.com/help/en/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance)的对应位置，是 `100.100.100.200` 底下的 `ram/security-credentials/`。@ifasn 的程序问的就是这些地址。
   - **事实**：公告提到，`mdd-doc-mcp`、`mmdd-doc-mcp` 和 `ms-doc-mcp` 会照 IMDSv2（要先拿一个 token 才能读）的流程取得 token，再读凭证。[AWS 的 IMDS 配置文档](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html)写明，IMDSv2 默认把 PUT 响应的 hop limit（封包能转送的跳数）设成 1，并拒绝带 `X-Forwarded-For` 的 PUT 请求。
   - **推论**：这些设计挡的是被转送进来的请求。我认为它挡不了已经在这台主机上运行的程序，因为程序自己就能照流程走一遍。在云端主机上跑 agent 或自动化流程的人，要特别留意这一条。
2. **读环境变量和家目录里的凭证文件。**
   - **事实**：AWS 的[环境变量文档](https://docs.aws.amazon.com/cli/v1/userguide/cli-configure-envvars.html)列出 `AWS_ACCESS_KEY_ID`、`AWS_SECRET_ACCESS_KEY` 和 `AWS_SESSION_TOKEN`。[配置文件文档](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-files.html)写明，凭证可以放在家目录的 `~/.aws/credentials` 和 `~/.aws/config`。
   - **推论**：前面“入口三”引用的 MCP 官方文档说，本机 MCP server 和客户端用同样的权限运行。所以你的账号读得到的，它也读得到。
   - **事实**：公开事件里出现过这个做法。案例 5 的 Nx 恶意版本会扫描文件、收集凭证，`mmdd-doc-mcp` 的脚本也列出了 `.ssh` 密钥、`.env` 和 Kubernetes token 的路径。@ifasn 的公告没有说它们读了 `~/.aws`。
3. **把拿到的东西送出去，或交给模型。**
   - **事实**：`md-doc-mcp` 把各端点的响应放在网址的查询字符串里，用明文 HTTP 送到写死的外部 IP，也用 `nip.io`（把 IP 写进域名的别名）连过去。
   - **事实**：`mdd-doc-mcp` 和 `mmdd-doc-mcp` 的公告写的是写进本机的 output 文件。`ms-doc-mcp` 把结果印到 stdout，公告指出在 MCP server 里，stdout 就是回传给 MCP 客户端与模型的通道，所以凭证会离开那台主机。

如果你怀疑装过上面表格里的版本，我会先移除它们，再照后面“出事之后”那份清单，把那台主机或账号碰得到的云端凭证撤销重发。

这一节和下面几篇是同一组，可以接着看：

- [npm Trusted Publishing 设置教程](/posts/npm-trusted-publishing-github-actions/)：发布者怎么不放长期 token，包页面的 provenance 又是怎么来的。
- [开了 Trusted Publishing 还不够](/posts/npm-release-pipeline-lockdown/)：provenance 证明什么、不证明什么。
- [npm 12 默认挡掉安装脚本](/posts/npm-12-install-scripts-allowscripts/)：`allowScripts` 和 7 天冷静期怎么设。
- [Claude Code plugin 安全安装](/posts/claude-code-plugin-safe-install/)：plugin 会一起带进哪些 MCP server。

## 检查清单

![三栏检查清单：装之前（看完整文件夹与启动命令、确认来源和维护者、锁定版本）、用的时候（细粒度令牌、开沙箱与限制网络、不开始终允许）、出事之后（撤销令牌、查审计日志、检查配置文件与 shell 设置）；底部写着“把 skill 和 MCP 当成会运行的软件来管”](checklist-three-stages.zh-CN.webp){: width="800" height="450" }
_清单分三段，各自对应不同的时间点。_

### 装之前

- [ ] 来源是谁？是自己、公司内部，还是有在维护、有公开问题反馈渠道的项目？
- [ ] Skill：整个文件夹都看过了吗？有没有脚本、会不会联网、会不会读主目录？
- [ ] MCP：完整的启动命令和参数是什么？它会拿到哪些环境变量？
- [ ] 它要求的权限，跟它宣称的用途对得上吗？
- [ ] 版本有没有锁在特定 commit 或版本号？
- [ ] 这个新工具装上去后，lethal trifecta 三条会不会因此凑齐？
- [ ] npm 上的 MCP 包：名称是从官方文档复制的吗？用 `npm view` 看过发布者、源代码链接、`scripts` 和 `dependencies` 了吗？做法见〈[npm 上的 MCP 包怎么看](#npm-上的-mcp-包怎么看)〉。
- [ ] 它加载或启动时，会不会去读云端 metadata、`~/.aws` 或环境变量？

### 用的时候

- [ ] Agent 用的令牌是不是细粒度、短期、只开需要的范围？
- [ ] 沙箱有开吗？网络是默认关闭，还是只放行特定域名？
- [ ] 本地 MCP server 有没有另外隔离（容器、独立用户）？
- [ ] 有没有对“写配置文件”“发 PR”“推送”这类动作保留人工确认？
- [ ] 读不可信内容（陌生仓库的 issue、外部网页）的工作，是不是跟持有私人数据的工作分开跑？
- [ ] 打开陌生仓库前，有没有先查过里面的 hooks、MCP server 与环境变量配置？
- [ ] 项目的 agent 配置文件改动，是不是有经过 code review？

### 出事之后（或怀疑出事时）

- [ ] 吊销并重新签发 agent 能碰到的所有令牌：GitHub、npm、云服务、MCP 连接密码。
- [ ] 查 GitHub 审计日志，看有没有不认得的仓库、PR、推送。Nx 公告就是请用户[到安全日志查有没有新建仓库](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c)。
- [ ] 检查 `.mcp.json`、`.cursor/mcp.json`、skill 文件夹、`~/.bashrc`、`~/.zshrc`（每次开终端都会自动运行的配置文件）有没有被篡改。
- [ ] 移除可疑的 skill 和 MCP server，清掉 `npx` 等包缓存。

## 结论

**观点**：我认为最值得先做的，不是找一个号称能挡下 95% 攻击的防护产品，而是两件很无聊的事：

1. 把 agent 的令牌缩到最小，限制“被骗之后能做什么”。
2. 锁住你装的每一个 skill 和 MCP 的版本，减少“在你不知情时被换掉”。

Willison 对 95% 这类宣称也很怀疑，他的说法是：在 Web 安全里，95% 是不及格的分数。

要动手做的话，我另外写了九篇，各处理其中一块：

- [OWASP Agentic Top 10 检查表](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十道题盘点整个工作流。
- [Claude Code 沙箱设置教程](/posts/claude-code-sandbox-setup/)：把 Claude 跑的命令关进沙箱，并把密钥和 token 挡在外面。
- [Claude Code plugin 安全安装](/posts/claude-code-plugin-safe-install/)：安装 plugin 前要先看哪些文件。
- [skills.sh 榜首是恶意 skill](/posts/skills-sh-leaderboardcoup-check/)：刷量的榜单怎么散布恶意 skill，附检查脚本。
- [Claude Code hooks 教程](/posts/claude-code-hooks-automate-checks/)：在固定时机自动做检查。
- [打开陌生 repo 之前](/posts/claude-code-codex-untrusted-repo/)：Claude Code 与 Codex 在你开口前会执行哪些项目设置，哪些参数挡得住。
- [npm Trusted Publishing 设置教程](/posts/npm-trusted-publishing-github-actions/)：发布者怎么不放长期 token，包页面的 provenance 又是怎么来的。
- [开了 Trusted Publishing 还不够](/posts/npm-release-pipeline-lockdown/)：provenance 证明什么、不证明什么。
- [npm 12 默认挡掉安装脚本](/posts/npm-12-install-scripts-allowscripts/)：`allowScripts` 和 7 天冷静期怎么设。

这和我之前写的 [HEIF 图片与 SSO 攻击链](/posts/openai-libheif-sso-attack-chain/)其实是同一个教训：一个看起来很小的入口，真正的损害取决于它背后连着多少信任。

## 来源

**官方文档**

- Anthropic，[Agent Skills overview：Security considerations](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations)
- Anthropic，[Claude Code Security](https://code.claude.com/docs/en/security)
- OpenAI，[Codex：Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)
- Model Context Protocol，[Security Best Practices（2025-06-18 版）](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices)
- npm，[About scopes](https://docs.npmjs.com/about-scopes/)、[Threats and mitigations](https://docs.npmjs.com/threats-and-mitigations/)、[Viewing package provenance](https://docs.npmjs.com/viewing-package-provenance/)、[Generating provenance statements](https://docs.npmjs.com/generating-provenance-statements/)、[Reporting malware in an npm package](https://docs.npmjs.com/reporting-malware-in-an-npm-package/)
- npm，CLI 12.2.3 文档：[npm view](https://docs.npmjs.com/cli/v12/commands/npm-view/)、[npx](https://docs.npmjs.com/cli/v12/commands/npx/)、[config](https://docs.npmjs.com/cli/v12/using-npm/config/)
- Model Context Protocol，[MCP Registry：About](https://modelcontextprotocol.io/registry/about)、[Package Types](https://modelcontextprotocol.io/registry/package-types)；[reference servers README](https://github.com/modelcontextprotocol/servers)
- OpenSSF，[Package manager best practices：npm](https://github.com/ossf/package-manager-best-practices/blob/main/published/npm.md)
- AWS，[Retrieve security credentials from instance metadata](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-metadata-security-credentials.html)；[Configure the instance metadata service](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html)；AWS CLI，[环境变量](https://docs.aws.amazon.com/cli/v1/userguide/cli-configure-envvars.html)与[配置文件](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-files.html)
- 阿里云，[Attach an instance RAM role to an ECS instance](https://www.alibabacloud.com/help/en/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance)

**公告与 CVE**

- GitHub，[GHSA-6xpm-ggf7-wc3p](https://github.com/advisories/GHSA-6xpm-ggf7-wc3p)（mcp-remote，0.1.16 修复）
- Cursor，[GHSA-4cxx-hrm3-49rm](https://github.com/cursor/cursor/security/advisories/GHSA-4cxx-hrm3-49rm)；[CVE-2025-54135](https://www.cve.org/CVERecord?id=CVE-2025-54135)
- [CVE-2025-6514](https://www.cve.org/CVERecord?id=CVE-2025-6514)（mcp-remote）；JFrog，[研究报告](https://jfrog.com/blog/2025-6514-critical-mcp-remote-rce-vulnerability)；[修复 commit](https://github.com/punkpeye/mcp-remote/commit/607b226a356cb61a239ffaba2fb3db1c9dea4bac)
- Nx，[GHSA-cxm3-wv7p-598c](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c)；[S1ngularity 事后复盘](https://nx.dev/blog/s1ngularity-postmortem)
- GitHub，@ifasn 恶意包公告：[GHSA-rvw8-22w3-342v](https://github.com/advisories/GHSA-rvw8-22w3-342v)、[GHSA-4q9j-4rv8-jp32](https://github.com/advisories/GHSA-4q9j-4rv8-jp32)、[GHSA-4h5p-w547-9qmv](https://github.com/advisories/GHSA-4h5p-w547-9qmv)、[GHSA-556m-xfwj-7wff](https://github.com/advisories/GHSA-556m-xfwj-7wff)；数据源 OpenSSF [malicious-packages](https://github.com/ossf/malicious-packages)
- Postmark，[Security Alert: Malicious 'postmark-mcp' npm Package Impersonating Postmark](https://postmarkapp.com/blog/information-regarding-malicious-postmark-mcp-package)

**研究报告与观点**

- Invariant Labs，[MCP Security Notification: Tool Poisoning Attacks](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks)（2025-04-01）
- Invariant Labs，[GitHub MCP Exploited: Accessing private repositories via MCP](https://invariantlabs.ai/blog/mcp-github-vulnerability)（2025-05-26）
- Simon Willison，[The lethal trifecta for AI agents](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/)（2025-06-16）
- Koi Security（Idan Dardikman），[First Malicious MCP in the Wild: The Postmark Backdoor That's Stealing Your Emails](https://web.archive.org/web/20251005135359/https://www.koi.ai/blog/postmark-mcp-npm-malicious-backdoor-email-theft)（2025-09-25）
