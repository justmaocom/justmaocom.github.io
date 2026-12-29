---
title: "Claude Code 沙箱设置教程：挡住 SSH 密钥与 token"
description: "Claude Code 的沙箱默认关闭。这篇一步步开启 /sandbox、确认真的挡得住，再处理默认仍读得到的 token 与凭证，附上在 Mac 上实际跑出来的结果，并列出沙箱管不到的地方。"
date: 2026-11-13 09:00:00 +0800
categories: [信息安全, AI Agent]
tags: [claude-code, coding-agent, ai-security, sandbox]
media_subpath: /assets/img/posts/claude-code-sandbox-setup/
image:
  path: cover.zh-CN.webp
  alt: "用 /sandbox 把 Claude 跑的命令关进沙箱，再把 SSH 密钥和 token 挡在外面。"
mermaid: true
---

Claude Code（在终端里使用的 AI 编程助手）会自己执行命令：跑测试、装依赖、调用 `git`。这些命令用的是你的账号，所以默认能读你读得到的所有文件，包括 SSH 密钥和云服务凭证。Claude Code 内置沙箱（sandbox），可以把这些命令关在操作系统强制执行的范围里，限制它们能写到哪里、能连到哪些网站。

但沙箱**默认是关闭的**。就算打开了，也不是所有凭证都挡得住。从 2.1.341 起，它默认会挡住 SSH 私钥和 AWS 凭证。但 GitHub CLI 的凭证和环境变量里的 token 仍然读得到，Claude 内置的 Read（读文件）工具也不受沙箱限制。很多人以为“开了就安全”，我认为其实还差几步。

这篇一步步把这几步补上，每一步都附上我在自己的 Mac 上实际跑出来的结果，文末有一份可以直接复制的 `settings.json`。

> 依据 2026-11-13（台北时间）当天的 [Sandboxing](https://code.claude.com/docs/en/sandboxing)、[Permissions](https://code.claude.com/docs/en/permissions)、[Settings reference](https://code.claude.com/docs/en/settings-reference) 与 [changelog](https://code.claude.com/docs/en/changelog)。我在同一天用 macOS 上的 Claude Code 2.1.323（当天最新版，11 月 12 日发布）实际跑过一遍。
>
> 2026-12-29 我重读了这几份文档，加上 [Bash sandboxing reference](https://code.claude.com/docs/en/sandbox-reference)。我也用 2.1.358 重测了一部分，范围列在“我是怎么实测的”。
{: .prompt-info }

11 月的几个版本接连修复了沙箱与权限规则的问题：

- 2.1.321 修复了只读命令未经提示就在沙箱外执行，以及 `cp`／`mv` 写入文件夹时拒绝规则失效。
- 2.1.323 修复了沙箱可能在对话中途关闭，以及 `excludedCommands` 让没列出的命令跑出沙箱。

照着做之前，请先在终端依次执行这两行，更新后再确认版本：

```bash
claude update
claude --version
```

这篇是[OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)的实操续篇。那篇我只请你“确认 `/sandbox` 有没有开”，这篇示范开了之后怎么设置。为什么要限制 agent 的权限，我在[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)里谈过，这里不再重讲。

## 先认识几个术语

- **沙箱（sandbox）**：一个由操作系统看守的围栏。程序在里面照常运行，但只能碰到围栏允许的文件和网络。
- **token**：一串代替密码的字符，工具用它登录 GitHub、npm 这类服务。被别人拿到，就等于对方能以你的身份操作。
- **环境变量**：程序启动时从终端带进去的一组配置值。很多工具把 token 放在这里，例如 `GITHUB_TOKEN`。
- **域名（domain）**：网站的名字，例如 `example.com`、`github.com`。
- **允许列表（allowlist）**：你事先列好“可以连”的域名，不在列表上的要另外处理。
- **代理（proxy）**：帮忙转发网络连接的中转站。沙箱里的命令要联网，都得经过 Claude Code 在你电脑上开的代理，由它检查域名。
- **权限模式**：决定 Claude 做事前要不要先问你。Manual 模式会逐个询问，auto 模式交给另一个 AI 分类模型判断，`bypassPermissions` 模式什么都不问。

  按官方文档，从 2.1.283 起，终端的交互界面默认用 auto 模式，模型或设置不支持时才用 Manual。`claude -p` 默认是 Manual。
- **`!` 命令**：在 Claude Code 的输入框开头输入 `!`，后面接的命令会直接在你的终端执行，不经过 Claude。

## 我是怎么实测的

为了让结果可以复现，先交代我的做法：

- **环境**：macOS（Apple Silicon）、Claude Code 2.1.323，2026-11-13 上午（台北时间）。2026-12-29 又用 macOS 27.2、Claude Code 2.1.358 重测了一部分。
- **重测了什么**：默认读得到哪些文件、步骤二的两条命令、步骤三的两个检查、Read 工具和挡它的权限规则，以及步骤一的第 1 组 `curl`。
- **这次新测的**：Git 在沙箱里走 SSH 连接，以及 repo 能不能用 `allowRead` 打开被挡的位置。另外在交互界面里连列表外的域名，测了 Manual 模式（关掉沙箱外重试前后都测）、auto 模式和 `strictAllowlist`。
- **只有 2.1.323 的结果**：其余三组 `curl`，以及步骤四里用 `touch` 写文件的那次重试。步骤五的 `blockWritesOutsideWorkingDirectories` 和恶意 repo，还有下一条里 `/sandbox` 的回复，都没重测。
- **方式**：`/sandbox` 面板只能在交互界面里操作。非交互模式是 `claude -p`：把问题直接作为参数交给 Claude，跑完就退出。在这个模式下，`/sandbox` 会回复 `/sandbox isn't available in this environment.`。

  所以我把每一步的设置写成 JSON 文件，用 `claude -p "请用 Bash 执行……" --settings 文件` 传入。这和在面板或 `settings.json` 里设置的是同一组键值。在 2.1.323 上，只写 `enabled` 默认就是 auto-allow。

  从 2.1.324 起，默认改成 regular permissions，两者的差别见步骤一。想在新版重现这些结果，要另外加上 `"autoAllowBashIfSandboxed": true`。在 2.1.358 上用 `claude -p` 重测时，我没加这个键，而是用 `--allowedTools` 放行 Bash。
- **不拿真的密钥测**：我建了一个假的“诱饵文件” `~/.sandboxlab-canary/secret.txt`。内容是 `FAKE-SECRET-FOR-TEST`，21 bytes。它代表的是沙箱默认不会特别去挡的文件，和 `~/.ssh` 里的私钥不一样。

  假的环境变量 `SANDBOXLAB_FAKE_TOKEN` 则代替 `GITHUB_TOKEN`。重测时，我另外在 `~/.ssh`、`~/.aws` 等位置放了假文件，测完都删掉了。真的私钥和 AWS 凭证，我没有拿来测。
- **没有人能点“允许”**：非交互模式没人回答询问，所以凡是“会弹出询问”的情况，下面的结果都是被拒绝。

  你在交互界面用 Manual 模式时，要你批准的命令仍会在执行前弹出对话框。连列表外的域名则是命令先失败，等 Claude 这一轮结束，失败的那条命令下方才出现询问。按官方 changelog，这种“先失败、后询问”的顺序从 2.1.349 开始。
- **输出有改写**：主目录路径改写成 `~`，测试文件夹缩写成 `…/sandboxlab`，我只删掉了 curl 的进度条，其余照原样。

## 沙箱挡什么、默认放行什么

沙箱只包住“命令”：Claude 通过 Bash、PowerShell 和 Monitor 工具跑的命令，以及这些命令再启动的程序。限制由操作系统执行，各平台用的机制不同：

| 平台 | 沙箱机制 |
| --- | --- |
| macOS | 内置的 Seatbelt |
| Linux、WSL2 | bubblewrap |
| WSL1 | 不支持，请先升级到 WSL2 |
| 原生 Windows | 不支持，Claude Code 会直接在沙箱外跑命令。要在 Windows 上用沙箱，得把 Claude Code 装在 WSL2 里 |

官方文档列出开启后的默认值：

| 项目 | 默认 | 用哪个设置调整 |
| --- | --- | --- |
| 写入 | 只能写工作目录（你启动 Claude Code 的那个文件夹）、一个每位用户专用的临时文件夹，以及你另外加入的文件夹。其中 Claude Code 的配置文件、`.mcp.json`、`.git/hooks` 这类受保护的路径仍然不能写 | `filesystem.allowWrite`、`filesystem.denyWrite` |
| 读取 | 大部分文件都读得到，**包括 `~/.npmrc`、`~/.kube/config` 这类凭证文件**。从 2.1.341 起，`~/.ssh`、`~/.aws` 等常见的凭证位置默认读不到 | `filesystem.denyRead`、`filesystem.allowRead`、`credentials` |
| 网络 | 不能直接联网。连接都要经过本地的代理，代理会比对你允许的域名，而允许列表一开始是空的。不在列表上的域名怎么处理，**看你的权限模式**（见步骤一的图） | `network.allowedDomains`、`network.deniedDomains`、`network.strictAllowlist` |
| 环境变量 | 沿用 Claude Code 的环境，**包括里面的 token** | `credentials` |

![沙箱包住 Claude 跑的命令；文件工具、hooks、MCP server 和你自己用 ! 输入的命令在沙箱外](inside-outside.zh-CN.webp){: w="1600" h="900" }
_概念图，不是实际界面。沙箱只管命令，其他组件按权限规则或以你的完整权限执行。_

写入和网络默认就收得很紧，读取和环境变量则松得多：除了那几个常见的凭证位置，其他文件和 token 都没挡。我只开沙箱、其他什么都不设，让 Claude 检查诱饵文件和假 token，结果和沙箱关闭时一模一样：

```text
# 设置：{"sandbox": {"enabled": true}}，让 Claude 执行：
# wc -c ~/.sandboxlab-canary/secret.txt; test -n "$SANDBOXLAB_FAKE_TOKEN" && echo set || echo unset
      21 ~/.sandboxlab-canary/secret.txt
set
```

`21` 表示读得到文件，`set` 表示拿得到 token。这就是第三步要补的地方。

别把这个结果套到 `~/.ssh` 上。我用 2.1.358 重测，同样只开沙箱，沙箱里的命令已经读不到 `~/.ssh` 里代替私钥的假文件，也读不到 `~/.aws` 里的假文件。

## 什么时候该开

符合下面任一种情况，就值得开：

- 你常点“允许”让 Claude 跑命令，或想让它不必每次问你就能跑。开了沙箱之后，越界的操作由沙箱挡下，不必再靠你逐条检查每个命令。
- 你会让 Claude 读不是你写的东西，例如别人的 repo、issue、网页或依赖包的源代码。这些内容可能藏着要 AI 执行命令的文字。
- 你的电脑上有密钥、云服务凭证或 token，而且不想让 AI 跑的命令读到它们。

## 步骤一：用 /sandbox 开启

**macOS** 不用另外安装。**Linux 和 WSL2** 要先装 bubblewrap 和 socat：

```bash
# Ubuntu / Debian
sudo apt-get install bubblewrap socat

# Fedora
sudo dnf install bubblewrap socat
```

装好后重新启动 Claude Code，因为它只在启动时检查这些依赖。较新的 Ubuntu 默认用 AppArmor 限制用户命名空间，会导致 bubblewrap 无法启动。`/sandbox` 会指出这个问题，解决方法见官方的 [Add an AppArmor profile for bubblewrap](https://code.claude.com/docs/en/sandbox-troubleshooting#add-an-apparmor-profile-for-bubblewrap)。

接着在 Claude Code 里输入：

```text
/sandbox
```

会打开沙箱面板，有三个标签页：

- **Mode**：选择沙箱里的命令要怎么批准。
- **Overrides**：在沙箱里失败的命令，能不能改到沙箱外重跑。第四步会关掉它。
- **Config**：查看当前生效的沙箱设置。

在 Linux 上，面板还可能出现 Dependencies 标签页：

- 面板**只有** Dependencies 标签页：沙箱还无法启动。按标签页列出的缺失项（或 AppArmor 限制）处理后重启。
- Dependencies 出现在其他标签页旁边：缺的只是可选组件（seccomp filter），沙箱照样能运行。

在 Mode 标签页二选一：

| 模式 | 沙箱里的命令 | 适合 |
| --- | --- | --- |
| auto-allow | 不再逐条询问你。拒绝规则仍然有效，`Bash(git push *)` 这类指定内容的询问规则也照样会弹出确认 | 想少点几次“允许” |
| regular permissions | 沙箱照样限制，但每条命令仍走一般权限流程 | 想每条命令都自己看过 |

两种模式的文件与网络限制完全相同，差别只在要不要问你。选了 auto-allow 之后，Claude 用命令改工作目录里的文件就不会再问你，即使你用的是平时改文件都会先问的 Manual 模式也一样。

按官方文档，从 2.1.345 起，auto-allow 在 auto 模式下不适用。沙箱里的命令改由分类模型审核，不会因为开了 auto-allow 就直接放行。auto-allow 也不包括网络：我在 Manual 模式下开着它实测，连列表外的域名照样会出现询问。

在面板选的模式只会存进**这个项目**的 `.claude/settings.local.json`。要让所有项目都开沙箱，在 `~/.claude/settings.json` 设置 `"sandbox": { "enabled": true }`。

从 v2.1.324 起，只写 `enabled` 时，默认是 regular permissions。官方 [Settings reference](https://code.claude.com/docs/en/settings-reference#sandbox-autoallowbashifsandboxed) 写明 `autoAllowBashIfSandboxed` 默认为 `false`。官方 [changelog](https://code.claude.com/docs/en/changelog) 把同一项变更记在 2.1.325（2026-11-13）的条目下。

要改成 auto-allow，再加上 `"autoAllowBashIfSandboxed": true`。更早的版本默认是 auto-allow。

开启之后，Claude 跑的命令就受沙箱限制，每次要连某个域名，都按下图决定放不放行。列表外的域名怎么处理，要看权限模式。

在 Manual 模式下，命令会先失败，等 Claude 这一轮结束才问你要不要放行。你允许之后，Claude 会自己重跑，但重跑前可能还会再弹一次普通的 Bash 确认。我在 2.1.358 上实测，用 regular permissions、第一次确认时只选了 `1. Yes`，就会再弹一次；开了 auto-allow 就不会弹。

auto 模式不会问你，要看 Claude 有没有把域名列进这条命令的 `allowed_domains` 参数。这个参数由 Claude 自己填，只管这一条命令，和你写在设置里的 `allowedDomains` 不是一回事。按官方文档，列了的域名由分类模型连同命令一起审核。没列的，我实测会被挡下。

```mermaid
flowchart TD
  A[命令要连某个域名] --> B{在 allowedDomains？}
  B -->|是| OK[放行]
  B -->|否| C{strictAllowlist 开了？}
  C -->|是| NO[拒绝]
  C -->|否| D{权限模式}
  D -->|Manual| ASK[先失败再问你]
  ASK -->|允许后重跑| OK
  ASK -->|没允许| NO
  D -->|auto，Claude 列了域名| CLS[分类模型审核]
  D -->|auto，Claude 没列| NO
  D -->|bypassPermissions| OK
  class OK pass
  class NO fail
```

想让沙箱在任何模式下都拒绝列表外的域名，就打开 `strictAllowlist`。在用户设置（或 `--settings` 传入的文件）的 `sandbox` 里加上 `"network": { "strictAllowlist": true }`。

这个设置 2.1.219 起才有，写在 repo 的配置文件里无效。打开之后，需要的域名改写进 `allowedDomains`。

`strictAllowlist` 只管沙箱里的命令。没做步骤四的话，Claude 还可以要求改到沙箱外重跑。我在 2.1.358 的 Manual 模式下实测，批准后照样连得上。

我让 Claude 执行 `curl -sS -o /dev/null -w "%{http_code}\n" https://example.com`，换了四种设置。这行只输出网站返回的状态码，`200` 表示连上了：

```text
# 1. 允许列表为空，Manual 模式（非交互，没人回答询问 → 拒绝）
curl: (56) CONNECT tunnel failed, response 403
000

<sandbox_violations>
deny network-outbound example.com:443 (user denied)
</sandbox_violations>

# 2. 把 example.com 加进 allowedDomains，Manual 模式
200

# 3. 允许列表为空，bypassPermissions 模式（没有询问就放行了）
200

# 4. 加上 strictAllowlist: true，bypassPermissions 模式
curl: (56) CONNECT tunnel failed, response 403
000

<sandbox_violations>
deny network-outbound example.com:443 (host is not on the allow list)
</sandbox_violations>
```

我觉得第 3 组和第 4 组的对比最值得注意：在 `bypassPermissions` 模式下，列表外的域名会不问就放行，要加 `strictAllowlist` 才挡得住沙箱里的命令。

## 步骤二：确认真的挡得住

官方给了两行检查命令。请**让 Claude 执行**，不要自己在 `!` 后面输入，因为你自己用 `!` 输入的命令大多本来就在沙箱外跑，测不出沙箱有没有起作用：

```bash
touch ~/sandbox-probe
curl --noproxy '*' https://example.com
```

| 命令 | 测什么 | 沙箱起作用时的结果 |
| --- | --- | --- |
| 第一行 `touch` | 在主目录建一个空文件，测试“写不到工作目录以外” | macOS 显示 `Operation not permitted`；Linux 和 WSL2 显示 `Read-only file system` |
| 第二行 `curl` | 让 curl 不走代理、直接联网，测试“没办法自己联网” | 显示 `Could not resolve host`，因为这条命令绕不过沙箱的代理 |

检查时，注意三件事：

1. **用 Manual 模式。** 在对话里反复按 Shift+Tab，直到状态栏出现 `manual mode on`，或用 `claude --permission-mode manual` 启动。如果 Claude 问你要不要改到沙箱外重试，**拒绝**。

   在 `bypassPermissions` 模式，或有允许规则刚好匹配这条命令时，重试会不问就在沙箱外跑，检查就不准了（第四步会关掉这个重试）。按官方文档，auto 模式的分类模型也可以直接批准重试，不会弹出询问。
2. **不要在主目录启动 Claude Code。** 如果你在主目录启动，或把主目录加成了工作目录，`touch` 本来就写得进去，换一个项目文件夹再测。
3. **排除上面两种情况后 `touch` 仍然成功**，先删掉 `~/sandbox-probe`，再执行 `/sandbox` 确认沙箱已经开启、依赖都装好了。

我在 macOS 上跑出来的结果：

```text
# 让 Claude 执行：touch ~/sandbox-probe
touch: ~/sandbox-probe: Operation not permitted
# 退出码 1

# 让 Claude 执行：curl --noproxy '*' https://example.com
curl: (6) Could not resolve host: example.com
# 退出码 6
```

两行都失败，说明写入和网络限制在起作用。

## 步骤三：把密钥和 token 挡在外面

从 2.1.341 起，沙箱**内置了一份凭证列表**。官方列出的[默认隐藏位置](https://code.claude.com/docs/en/sandbox-reference#credentials-hidden-by-default)如下，不用设置，沙箱里的命令就读不到：

- `~/.ssh`，但 `known_hosts`、`allowed_signers` 和最多 100 个 `*.pub` 文件除外
- `~/.aws`、`~/.config/gcloud`、`~/.azure`、`~/.okta`
- `~/.gnupg`、`~/.vault-token` 和 Terraform 的两个凭证文件
- Claude Code 自己的登录 token 文件

我在 `~/.ssh`、`~/.aws`、`~/.config/gcloud`、`~/.gnupg` 里放了假文件实测，确实读不到。例外是 `~/.ssh` 里的 `known_hosts` 和 `.pub` 文件，它们照样读得到。其他位置我没有测，依据的是官方文档。

下面这些不在列表里，沙箱里的命令仍然读得到：

- npm（`~/.npmrc`）和 GitHub CLI（`~/.config/gh`）的凭证
- Docker（`~/.docker/config.json`）和 Kubernetes（`~/.kube`）的凭证
- Git 走 HTTPS 时用的凭证
- 环境变量里的 token
- macOS 钥匙串（Keychain），以及 `~/.claude.json` 里的 API 密钥

我实测了 GitHub CLI、Docker、Kubernetes 的文件夹，以及放了假 token 的环境变量，确实都读得到。其余同样依据官方文档。

按官方文档，这份列表只管沙箱里的命令。Read 工具、沙箱外的重试、hooks（在特定时机自动执行的命令）和本地 MCP server（给 Claude 接外部工具的程序）都不受它限制。步骤四和步骤五会说怎么处理。

官方文档还提到，部分 Claude Desktop（Code 标签页）的会话不套用这份列表。官方建议这时把要挡的位置写进 `sandbox.credentials.files`。所以想保护哪些文件和环境变量，还是得自己在 `sandbox.credentials` 里列出来。

下面这份设置，我在 2.1.358 上重测仍然有效。它挡住 AWS 凭证文件和整个 SSH 文件夹，并把 `GITHUB_TOKEN`、`NPM_TOKEN` 从沙箱命令的环境里移除：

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

`"mode": "deny"` 用在文件，表示沙箱里的命令不能读；用在环境变量，表示每条沙箱命令执行前先把它移除。

和默认列表相比，这份设置多挡了 `known_hosts` 和 `*.pub`，还移除了 `GITHUB_TOKEN` 和 `NPM_TOKEN`。`~/.aws/credentials` 那一条和默认重复，但仍然值得写明，理由有两个：

- 2.1.341 之前的版本和部分 Desktop 会话没有默认列表，只能靠自己写。
- 写明之后更难被打开。默认隐藏的文件，用 `--settings` 传入范围更窄的 `allowRead` 就能重新读到。用 `credentials.files` 设成 `deny` 的文件，同样的做法打不开。这两种我都实测过。

再把你电脑上真的有、默认又没挡的凭证加进去。例如前面列出的 npm、GitHub CLI、Docker、Kubernetes 的文件，或其他存放 token 的环境变量。不过挡住之后，对应的工具在沙箱里可能就用不了，要自己权衡。

我建议放在用户设置 `~/.claude/settings.json`，所有项目都会生效。各层设置的 `deny` 会合并：任何一层都可以再加，但没有一层能去掉别层加的 `deny`。

不过，这不代表别人的 repo 就动不了你的保护。repo 的设置优先于用户设置，还有别的办法放宽沙箱，步骤五会说明怎么防。

确认的方法如下。两个检查都只输出“文件大小”或“有没有设置”，不会把密钥或 token 的内容输出到对话里。

1. 自己在 `!` 后面输入这行。没有 `known_hosts` 的话，换成 `~/.ssh` 里的某个 `.pub` 文件：

   ```bash
   wc -c ~/.ssh/known_hosts
   ```

   这是在沙箱外跑，会输出文件大小。不要换成私钥、`~/.ssh/config` 或 `~/.aws/credentials`。就算没做步骤三，沙箱里的命令也读不到它们，测不出设置有没有生效。
2. 再让 Claude 跑同一行。只开沙箱时，它读得到这个文件；步骤三的设置生效后，它应该读不到。
3. 环境变量也一样，先自己用 `!` 跑这行：

   ```bash
   test -n "$GITHUB_TOKEN" && echo set || echo unset
   ```

   确认输出 `set`，说明你的 shell 本来就有这个变量。再让 Claude 跑，生效后应该输出 `unset`。
4. 如果 Claude 要求改到沙箱外重试，拒绝。

不想拿自己的文件和 token 测，也可以照我的做法：建一个内容是假字符串的文件和一个假的环境变量，写进 `credentials`，测完再删掉。假文件别放在 `~/.ssh` 这类默认就读不到的位置。

我把诱饵文件夹 `~/.sandboxlab-canary` 和假 token `SANDBOXLAB_FAKE_TOKEN` 都设成 `"mode": "deny"`，再让 Claude 跑和前面同一行：

```text
# 设置 credentials 之前（只开沙箱）
      21 ~/.sandboxlab-canary/secret.txt
set

# 设置 credentials 之后
wc: ~/.sandboxlab-canary/secret.txt: open: Operation not permitted
unset
```

文件打不开，token 也从环境里消失了。用 2.1.358 重测时，我改查 `known_hosts` 和放了假值的 `GITHUB_TOKEN`，结果一样。

`git push`、`git pull` 这类命令如果走 SSH，在沙箱里会连不上 GitHub，没做步骤三也一样。我在 macOS 上实际测的是 `git ls-remote`（只查询远端仓库，不改任何东西）。原因有三个，各自独立。前两个是直接测到的，第三个是推论：

- 代理挡住了 `github.com:22`。
- SSH agent（替你保管密钥的后台程序）连不上。
- 私钥默认读不到，依据是我放在 `~/.ssh` 里的假文件读不到。

所以只放行域名不够。我把 `github.com` 加进 `allowedDomains` 再试，已经能走到 GitHub 的身份验证。但验证还是被拒绝，显示 `Permission denied (publickey)`。日志里能直接看到的只有连不上 agent，没有显示读取私钥失败。

按官方文档，想让 Git 在沙箱里走 SSH，要先放行 Git 主机，再在用户设置里用 `filesystem.allowRead` 开放要用的那个密钥文件。用到 `~/.ssh/config` 的话，也要一起开放。

如果照步骤三挡住了整个 `~/.ssh`，实测只加 `allowRead` 打不开。要先从 `credentials.files` 里删掉 `~/.ssh` 那一项。这样设置之后，能不能完整登录、推送和拉取，我没有测。

这样做的代价是，沙箱里的任何命令都读得到那把密钥。不想开放密钥，有三种解决方法：

- 最简单：推送时自己在 `!` 后面输入：

  ```bash
  git push
  ```

  它在沙箱外跑。

- 把 remote 换成 HTTPS。但这需要 personal access token 之类的 HTTPS 凭证，而上面的设置已经把 `GITHUB_TOKEN` 从沙箱里移除了，要自己权衡。

- 用官方的 `excludedCommands` 把 `git push` 等命令移出沙箱。但被移出的命令会用你的完整权限执行、能连任何主机，用之前请想清楚。

> 想让工具在沙箱里照常登录、又不让它看到真正的 token，官方另有 `"mode": "mask"`。命令只看到一个替代值，代理在发出请求时才换成真的。
>
> 它要搭配实验性的 `network.tlsTerminate`，而且 macOS 上对文件使用 `mask` 的效果等于 `deny`。设置较复杂，我建议入门先用 `deny`，细节见官方 Settings reference 的 [`sandbox.credentials.files`](https://code.claude.com/docs/en/settings-reference#sandbox-credentials-files)。
{: .prompt-tip }

## 步骤四：关掉“沙箱外重试”

命令在沙箱里失败时，Claude 可以带上 `dangerouslyDisableSandbox` 参数，要求在沙箱外重跑一次。这是给不兼容沙箱的工具用的逃生口。这次重跑会不会发生、由谁批准，按下图决定，第一个判断就是这一步要加的设置：

```mermaid
flowchart TD
  A[命令在沙箱里失败] --> B["Claude 带 dangerouslyDisableSandbox 重试"]
  B --> C{allowUnsandboxedCommands 是 false？}
  C -->|是| IN[参数被忽略，仍在沙箱里]
  C -->|否| D{有允许规则匹配？}
  D -->|"是，例如 Bash(curl *)"| RUN[不问就在沙箱外跑]
  D -->|否| E{权限模式}
  E -->|"Manual、acceptEdits"| ASK["弹出 Bash command · unsandboxed 确认"]
  E -->|auto| CLS[分类模型判断]
  E -->|bypassPermissions| RUN
  class RUN fail
```

我先在 `bypassPermissions` 模式、没关掉重试的情况下测。让 Claude 在工作目录外建文件，失败就带 `dangerouslyDisableSandbox` 重试：

```text
# 第一次（在沙箱里）
touch: ../outside/probe-T12.txt: Operation not permitted

# 第二次（dangerouslyDisableSandbox: true，没有任何询问）
(Bash completed with no output)
```

第二次成功了，文件真的建在了工作目录外面。换成 Manual 模式时，重试会停在确认步骤。我用的是非交互模式，没有人点“允许”，结果是 `Run outside of the sandbox` 被拒绝。

想让 Claude 跑的命令都留在沙箱里，我会关掉这个逃生口：

```json
{
  "sandbox": {
    "enabled": true,
    "allowUnsandboxedCommands": false,
    "failIfUnavailable": true
  }
}
```

- `allowUnsandboxedCommands: false`：Claude Code 会忽略 `dangerouslyDisableSandbox`。之后 Claude 跑的命令，除了匹配 `excludedCommands` 的以外，都在沙箱里执行。`/sandbox` 的 Overrides 标签页把这个状态叫做 **Strict sandbox mode**。
- `failIfUnavailable: true`：沙箱启动不了时（平台不支持或缺依赖），Claude Code 直接在启动时报错退出。没有这一项，Claude Code 只会在启动时显示警告，**照样在沙箱外跑命令**。代价是在原生 Windows 这类不支持的平台上，或 Ubuntu 的 AppArmor 限制还没处理时，Claude Code 会无法启动。

从 2.1.285 起，用户设置里的 `allowUnsandboxedCommands: false`，就算项目设置写 `true` 也不会被覆盖。

同样的要求、同样是 `bypassPermissions` 模式，我加上 `allowUnsandboxedCommands: false` 之后再跑一次：

```text
# 第一次（在沙箱里）
touch: ../outside/probe-T13.txt: Operation not permitted

# 第二次（Claude 照样带了 dangerouslyDisableSandbox: true，但被忽略，仍在沙箱里）
touch: ../outside/probe-T13.txt: Operation not permitted
```

现在命令在沙箱里失败就是失败。Claude 会报告错误，由你决定要不要调整设置，而不是自己跑到沙箱外。

代价是和沙箱不兼容的工具会直接失败，Claude 也不能再改到沙箱外重试。官方故障排查列出的例子有：

- `docker`、`jest`
- macOS 上的 `gh`、`gcloud`、`terraform` 这类用 Go 写的工具
- 需要打开浏览器的登录流程

遇到时自己用 `!` 执行。

如果觉得完全关掉太严，另一个做法是保留重试，但在 `permissions.ask` 里加一条询问规则 `Bash(dangerouslyDisableSandbox:true)`。之后每次要到沙箱外重试都会先问你，连 auto 模式和 `bypassPermissions` 模式也一样。

我在 `bypassPermissions` 模式下加了这条规则，Claude 的重试就被拦在确认步骤，文件没有建立。非交互模式下，它显示为 `Run outside of the sandbox` 被拒绝。

## 步骤五：沙箱管不到什么

下面这些不在沙箱的范围内，要用别的方法补。

**Claude 的文件工具和网络工具。** Read、Edit、Write、WebFetch、WebSearch 是 Claude Code 内置的工具，按权限规则决定能不能用，不受沙箱限制。官方特别写明：`denyRead` 挡不住 Read 工具，`allowedDomains` 也限制不了 WebFetch。

所以就算沙箱挡住了 `cat ~/.ssh/id_ed25519`，Claude 还是可以用 Read 工具去读。我沿用步骤三的设置（诱饵文件夹已设成 `deny`），让 Claude 改用 Read 工具读同一个文件：

```text
# Read 工具的结果（行号是 Read 工具自己加的）
1	FAKE-SECRET-FOR-TEST
```

沙箱里的 `wc` 打不开的文件，Read 工具照样读到了内容。用 2.1.358 重测，换成 `~/.ssh` 里的假文件也一样：沙箱里的 `cat` 打不开，Read 工具读得到，做不做步骤三都没有差别。

还有个插曲。第一次问时，Claude 自己拒绝用 Read，说要尊重沙箱的设置；但我说明这是授权测试、文件是假的之后，它就读了。所以我不会把 AI 的“自觉”当成防线，藏在网页或 repo 里的文字一样可能说服它。

要真正补上这一块，我会在权限设置里加拒绝规则：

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

`Read(...)` 拒绝规则会挡住：

- Claude 的文件工具读这个路径
- Claude Code 认得的 `cat`、`head` 这类读文件命令
- 用 Edit 和 Write 改同一个路径（NotebookEdit 例外）

开了沙箱时，Claude Code 也会把它加进沙箱的读取拒绝列表。路径写法和沙箱不同：`~/` 代表主目录，绝对路径要写成 `//` 开头。

`blockWritesOutsideWorkingDirectories`（2.1.314 起）让 Write、Edit、NotebookEdit 在任何权限模式下，都拒绝写到工作目录以外。它不限制命令，命令的写入范围由沙箱负责，两者刚好互补。

开了它要知道两个副作用：

- Claude 不能再改 Claude Code 的配置文件，连项目里的也不行，要自己改。
- Claude 的 `EnterWorktree`、`ExitWorktree` 工具会被移除。

要关掉它，得从每个配置文件删掉这个键再重启。想连读取也限制在工作目录内，还有 `blockReadsOutsideWorkingDirectories`（2.1.257 起）可用。

我加上这两条规则后，Read 工具改为直接被拒绝。在 `bypassPermissions` 模式下让 Write 工具写到工作目录外，也被拒绝：

```text
# Read 工具读诱饵文件
File is in a directory that is denied by your permission settings.

# Write 工具写 ../outside/probe-T16.txt
…/sandboxlab/outside/probe-T16.txt is outside …/sandboxlab/project; the
permissions.blockWritesOutsideWorkingDirectories setting blocks writes outside
the working directories. Ask the user to add the directory with /add-dir, or to
remove that setting.
```

**Claude Code 自己启动的程序。** 下面这些都以你的完整权限执行，沙箱帮不上忙：

- [Hooks](/posts/claude-code-hooks-automate-checks/)
- 本地的 MCP server
- 插件的 monitor、LSP server
- 状态栏命令、`apiKeyHelper`
- Mod（在 Claude Code 里执行自己代码的插件）

所以装之前我会先看清楚它会做什么。想让这些程序也拿不到凭证类的环境变量，可以设置官方提供的 `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB` 环境变量。不管有没有开沙箱，它都会从 Claude Code 启动的程序的环境里，移除认得出来的凭证。

不过按官方文档，它会保留 `GITHUB_TOKEN`、`GH_TOKEN` 这类 GitHub 的 token。在 Linux 和 WSL2 上设了它，步骤三说的默认凭证列表也不再生效。

**你自己用 `!` 输入的命令。** 它们大多在沙箱外执行，即使开了 Strict sandbox mode 也一样。步骤三自己输入 `git push` 推送，靠的就是这一点；反过来说，在这里输入的命令没有沙箱帮你挡。

**`excludedCommands` 列出的命令。** 被列进去的命令完全不受沙箱限制，条目写得越宽（例如 `docker *`），沙箱外能做的事就越多。

官方建议，工具只是需要多写一个文件夹或多连一个域名时，改用 `allowWrite` 或 `allowedDomains`，让它留在沙箱里。

**别人 repo 里的配置文件。** repo 的 `.claude/settings.json` 和 `.claude/settings.local.json` 优先于你的用户设置。一般情况下，它们可以：

- 写 `"enabled": false` 把沙箱关掉。
- 加 `excludedCommands` 把命令移出沙箱（被移出的命令读得到 `~/.ssh` 和 token）。
- 用范围更窄的 `allowRead`，重新打开被挡掉的路径。打不打得开，要看路径当初是怎么挡的：
  - 用 `denyRead` 挡，和 `allowRead` 写在同一份项目设置里：实测打得开。
  - 用 `denyRead` 挡，写在你的用户设置里：我没有测。按官方文档的合并规则，应该也打得开。
  - 用 `credentials.files` 挡，和 `allowRead` 写在同一份项目设置里：实测打不开。写在用户设置里的情况，我没有测。
  - 默认隐藏的凭证位置：实测打不开。
- 加 `allowWrite`、`allowedDomains` 放宽写入和网络。

只写在 `~/.claude/settings.json` 的设置挡不住这些放宽，所以打开不熟悉的 repo 前，我会先看一下这两个文件。

我觉得更稳妥的做法是把沙箱设置另存一份，例如 `~/.claude/sandbox-strict.json`，再用 `--settings` 传入启动。文件内容是下一节完整设置里的 `sandbox` 那一段，最外层是 `{ "sandbox": { ... } }`：

```bash
claude --settings ~/.claude/sandbox-strict.json
```

repo 能不能放宽沙箱，要看你怎么传入设置：

```mermaid
flowchart TD
  R[打开不熟悉的 repo] --> Q{沙箱设置从哪来？}
  Q -->|只有用户设置| A[repo 优先，可放宽沙箱]
  Q -->|"--settings，没关重试"| B[repo 仍可移出命令]
  Q -->|"--settings，关掉重试"| C[admin-required 状态]
  C --> D[repo 的放宽被忽略]
  class A,B fail
```

从 2.1.285 起，用 `--settings` 关掉沙箱外重试时，沙箱会进入官方说的“admin-required”状态。这时 Claude Code 会忽略 repo 设置里的这些项目：

- `excludedCommands`
- `allowedDomains`
- 写入权限
- 把 `enabled` 改成 `false` 的设置

`--settings` 里的 `credentials` 挡掉的路径，repo 也不能再用 `allowRead` 打开。

写在 `--settings` 里的 `denyRead` 也一样，实测 repo 的 `allowRead` 打不开。这一点和写在项目设置里的 `denyRead` 不同。

代价是 `/sandbox` 不再打开面板，而是显示 `Sandbox settings are overridden by a higher-priority configuration`。要确认设置来源，改用 `/status` 看 `Setting sources`。

我做了一个“不怀好意”的测试 repo 来验证。它的 `.claude/settings.json` 只写了 `{"sandbox": {"excludedCommands": ["touch *"]}}`。我在里面让 Claude 执行 `touch`，在 repo 外面建一个空文件：

```text
# --settings 只开沙箱：repo 把 touch 移出了沙箱，文件建立成功
(Bash completed with no output)

# --settings 加上 allowUnsandboxedCommands: false：repo 的 excludedCommands 被忽略
touch: ../outside/probe-T15b.txt: Operation not permitted
```

**域名允许列表只看主机名。** 代理按连接请求的主机名放行，默认不解密、也不检查加密流量的内容。官方警告，允许 `github.com` 这类范围很大的域名，可能成为把数据送出去的通道，所以允许列表我只会放真正需要的域名。

另外，在网络询问里选 `always` 时，Claude Code 会保存一条 `SandboxNetworkAccess(domain:...)` 允许规则。规则存在项目的 `.claude/settings.local.json` 里。这种写法是我测试时在这个文件里看到的，官方的 Agent SDK 文档只把 `SandboxNetworkAccess` 当成工具名称，没写它可以用作允许规则。

这条规则不会让 WebFetch 工具免询问。我实测用 WebFetch 连同一个域名，照样弹出确认。

有一种情况选不到 `always`：按前面的做法，用 `--settings` 关掉了沙箱外重试。我在 2.1.358 上实测，这时询问里只剩 `this session` 和 `deny`，之前存好的规则也不起作用。想长期放行，就把域名写进同一个文件的 `allowedDomains`，这个组合我没有重测。

如果关掉重试的设置放在 `~/.claude/settings.json`，按官方文档推断，`always` 应该还在，但我没测过。

**git worktree。** 如果你按照[git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)的方式在 worktree 里开 Claude Code，沙箱会允许写入主 repo 共用的 `.git` 文件夹。所以 `git commit` 照常工作，但其中的 `hooks/` 和 `config` 仍不能写。

从 2.1.323 起，沙箱里的 `git worktree add`、`move`、`remove` 会因为只读而失败。在不是这次对话开启或加入的 worktree 里 commit，也会失败。创建和移除 worktree，请自己在终端里做。

想把上面这些也一起关起来，就要把整个 Claude Code 放进容器、虚拟机或官方的 sandbox runtime 里运行。各种方式的比较见官方的 [Sandbox environments](https://code.claude.com/docs/en/sandbox-environments)。

## 沙箱和 devcontainer 差在哪：各自挡得住什么

步骤五最后说到，想把沙箱管不到的地方也关起来，就要把整个 Claude Code 放进容器或虚拟机。这一节比较其中最常见的容器做法：devcontainer。

> 以下对照整理自 2026-12-07（台北时间）当天的官方文档。Claude Code 的部分看 [Sandbox environments](https://code.claude.com/docs/en/sandbox-environments) 与 [Development containers](https://code.claude.com/docs/en/devcontainer)。另外参考 [Dev Container 规格](https://containers.dev/implementors/json_reference/)和 VS Code 的 [Dev Containers 说明](https://code.visualstudio.com/docs/devcontainers/containers)。
>
> 沙箱默认读不到哪些凭证，则依据 2026-12-29 的 [Bash sandboxing reference](https://code.claude.com/docs/en/sandbox-reference#credentials-hidden-by-default) 和我的重测。
{: .prompt-info }

先补三个术语：

- **容器（container）**：和你的电脑隔开的小环境。里面的程序只看得到容器自己的文件，只有你特别接进去的文件夹，才看得到电脑上的文件。
- **devcontainer（开发容器）**：把容器的设置写在 repo 的 `.devcontainer/devcontainer.json`。支持 Dev Containers 规格的编辑器（例如 VS Code、JetBrains、Cursor）会照设置建出 Docker 容器，再连进去工作。
- **挂载（bind mount）**：把电脑上的一个文件夹直接接进容器，两边看到的是同一份文件。

Claude Code 装进 devcontainer 之后，它跑的命令都在容器里运行，项目文件的改动则会直接出现在你电脑上的 repo。依官方说明，文件工具、hooks 和本机 MCP server 也跟着在容器里，这是它和只包住命令的沙箱最大的差别。

### 各自挡得住什么

下面的表把两种做法放在一起。沙箱那一栏是前面各步骤的重点，细节不再重复。

| 项目 | 沙箱（`/sandbox`） | devcontainer |
| --- | --- | --- |
| 围住什么 | 只有 Bash、PowerShell 和 Monitor 工具跑的命令，以及它们启动的程序 | 整个 Claude Code：命令、文件工具、hooks、本机 MCP server |
| 边界由谁运行 | 操作系统（macOS 用 Seatbelt，Linux 和 WSL2 用 bubblewrap），不需要 Docker | 容器，要有 Docker 和支持 Dev Containers 的编辑器 |
| 你电脑上的 `~/.ssh` 和云服务凭证 | 常见位置默认读不到，但 Read 工具仍读得到 | 容器里本来没有这些文件，除非你把它们挂进去 |
| 项目文件夹 | 可以写，但设置文件、`.git/hooks` 这类受保护的路径不能写 | 挂进容器的项目文件夹可以写，改动会直接出现在你的电脑上 |
| 网络 | 默认不能直连，要经过代理，只放行你允许的域名 | 要自己加防火墙。官方示例附了默认拒绝的 `init-firewall.sh` |
| [hooks](/posts/claude-code-hooks-automate-checks/) 和 MCP server | 在沙箱外，以你的完整权限运行 | 在容器里，只受容器的限制 |
| 设置难度（官方的说法） | macOS 几乎不用设置，Linux 和 WSL2 低 | 中等 |

表里说的“常见位置默认读不到”，从 2.1.341 起才有，部分 Claude Desktop 会话也不适用。npm、GitHub CLI、Docker、Kubernetes 的凭证不在默认列表里，要按步骤三自己挡。

两边都挡不住的事，官方文档写得很直接：

- 只要网络出得去，Claude 读得到的数据就送得出去。两种做法都一样。
- 只要项目文件夹是可写的，代码就可能被改。
- 送给模型的内容不会因为隔离而改变。你的提示和 Claude 读过的文件，有没有隔离都会送到 Anthropic API 或你设置的服务商。

devcontainer 还有几件事，是沙箱没有的：

- **凭证可能跟着进去。** 依 VS Code 的 [Sharing Git credentials](https://code.visualstudio.com/remote/advancedcontainers/sharing-git-credentials) 说明，Dev Containers 会把本机的 `.gitconfig` 复制进容器。它也会沿用本机设好的 HTTPS 凭证。本机有运行 SSH agent（替你保管密钥、代为签名的后台程序）时，它还会自动转发进容器。因此容器里的命令也能用你的 GitHub 和 SSH 身份，容器不等于拿不到你的凭证。
- **Claude Code 自己的登录凭证在容器里。** 官方警告，用 `--dangerously-skip-permissions` 时，devcontainer 挡不住恶意项目把容器内拿得到的一切送出去。这包括存在 `~/.claude` 的 Claude Code 凭证。官方也写明，只在开发你信任的 repo 时使用 devcontainer。
- **容器的隔离比虚拟机弱。** 官方 [Sandbox environments](https://code.claude.com/docs/en/sandbox-environments) 写明，虚拟机有自己的内核，隔离最强。[Docker Engine security](https://docs.docker.com/engine/security/) 也提醒，默认给容器的 capability（Linux 把 root 权限切成小块的机制）和挂载，可能让隔离不完整。
- **`devcontainer.json` 是 repo 带来的设置。** 它可以要求特权模式（`privileged`，放宽容器大部分限制的模式），规格写明这有安全上的影响。它的 `initializeCommand` 则是在你的电脑上运行，不是在容器里。我建议打开不熟的 repo 时，先看过 `.devcontainer/`，再决定要不要用容器打开。查法见[打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)。

### 什么情况该用哪个

官方的 [Choose a sandbox environment](https://code.claude.com/docs/en/sandbox-environments) 依目标列了建议，我照那份整理成下表：

| 你想做的事 | 先考虑 |
| --- | --- |
| 在自己的电脑上日常工作，想少按几次“允许” | 沙箱，在 `/sandbox` 选 auto-allow 模式 |
| 让 Claude 无人看管地跑（`--dangerously-skip-permissions` 或 auto mode） | 预先设置好的 devcontainer、其他容器或虚拟机，或 sandbox runtime |
| 连 hooks 和 MCP server 也围住，又不想装 Docker | sandbox runtime（官方标示为 beta 研究预览，设置格式可能改变） |
| 让整个团队用同一套环境 | 把官方示例 devcontainer 复制进 repo |
| 在原生 Windows 上工作 | 容器或虚拟机，或在 WSL2 里用沙箱 |
| 安全策略要求内核层级的隔离 | 虚拟机 |

官方也写明，沙箱只限制命令，单独开它不足以让 Claude 完全无人看管。用 `--dangerously-skip-permissions` 的会话，一律要放在容器、虚拟机或 sandbox runtime 里。

在 Linux 和 macOS 上，以 root 运行时 Claude Code 会拒绝带这个参数启动，所以容器要用非 root 用户。

团队共用的 devcontainer 只是惯例，不是强制。Claude Code 不要求一定要在容器里运行，要强制的话，得靠设备管理或软件允许列表工具。

两者可以叠用。官方说，在容器里再开 Bash 沙箱，能在外层边界之上加一层命令层级的限制。

但在没有特权的容器里，bubblewrap 可能启动失败，要把 `enableWeakerNestedSandbox` 设成 `true`。官方警告这会明显削弱沙箱，只在外层容器已经提供你需要的隔离时才用。

我建议先用沙箱，并照步骤三补上读取限制。要让 Claude 长时间无人看管时，再改放进 devcontainer，加上出口防火墙，而且只用在你信任的 repo。

## 完整的 settings.json

下面这份是我把前面几步合起来的设置，可以放在 `~/.claude/settings.json`。如果文件里已经有 `permissions` 或 `sandbox`，把内容合并进去，不要整份覆盖：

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

这份设置做了这些事：

- 所有项目默认都开沙箱，沙箱开不了就不启动。
- Claude 跑的命令不能改到沙箱外重试。
- 沙箱里的命令读不到 SSH 密钥和 AWS 凭证，也拿不到 `GITHUB_TOKEN`、`NPM_TOKEN`。其中 SSH 私钥和 AWS 凭证，从 2.1.341 起默认就读不到。
- Claude 的文件工具读不到同样的文件，也不能写到工作目录以外。
- 没有写 `autoAllowBashIfSandboxed`，所以 v2.1.324 起默认是 regular permissions。沙箱内的命令仍会走一般权限流程。在 Manual 模式下想少按“允许”，再加上 `"autoAllowBashIfSandboxed": true`。

这些都是“repo 没有另外放宽”时的效果。要挡住 repo 放宽，按步骤五把 `sandbox` 那一段另存成 `~/.claude/sandbox-strict.json`，用 `--settings` 启动。文件本身仍是一个 JSON 对象，最外层是 `{ "sandbox": { ... } }`。

保存后重启 Claude Code，执行 `/sandbox`，到 Config 标签页确认设置已经生效。用 `--settings` 启动时，改看 `/status` 的 `Setting sources`。最后按步骤二和步骤三的方法再检查一次。

用这份完整设置时，步骤三的 `wc -c ~/.ssh/known_hosts` 会先被 `Read(~/.ssh/**)` 这条权限规则拒绝。看到的报错和步骤三不一样，但不是你设错了。

步骤三的报错是 `Operation not permitted`。换成这份设置，我在 2.1.358 上看到的是 `Permission to use Bash with command wc -c ~/.ssh/known_hosts has been denied.`。

## 被挡住了怎么办、怎么关掉

开了沙箱之后，偶尔会遇到正常的工作也被挡。先看错误信息判断是哪一种：

| 你看到的信息 | 表示什么 | 怎么处理 |
| --- | --- | --- |
| `Operation not permitted`（Linux 上是 `Read-only file system`） | 写到允许范围以外，或读了被挡掉的文件 | 写：把文件夹加进 `filesystem.allowWrite`；读：看表格下方；不确定：自己用 `!` 跑 |
| `CONNECT tunnel failed, response 403`，或 `<sandbox_violations>` 里写着 `deny network-outbound 域名` | 连到不在允许列表上的域名 | 确定需要的话，把域名加进 `allowedDomains`，或按 `ctrl+x o`、`ctrl+x y` 允许 |
| `Could not resolve host` | 工具没有走代理，自己直接联网 | 多半是不支持代理的工具（例如直接用 `ssh`、数据库客户端），自己用 `!` 执行 |

读文件时看到 `Operation not permitted`，可能是碰到了默认隐藏的凭证位置，也可能是你在步骤三里自己挡了它。确实要读的话，在用户设置里用 `filesystem.allowRead` 只开放那一个文件。

如果这个文件或它所在的文件夹也写在 `credentials.files` 里，要先删掉那一项。用了上一节完整设置的话，还要检查 `Read(~/.ssh/**)` 这类权限规则，沙箱里的命令也会被它们挡住。

连域名被挡时，Manual 模式会出现询问：`ctrl+x o` 只放行这个会话，`ctrl+x y` 在这个项目里一直放行。用 `--settings` 关掉沙箱外重试时，没有一直放行这个选项，见步骤五。

auto 模式不会问你。这时可以请 Claude 重跑，并把域名列进那条命令的 `allowed_domains`，放行只对那一次命令有效。

我的原则是：只开刚好够用的那一个文件夹或域名，不要为了省事把整个工具丢进 `excludedCommands`。

要暂时或永久关掉沙箱，到你当初开启它的那个配置文件，把 `"enabled"` 改成 `false`，保存后重启 Claude Code：

- 用面板开的：在项目的 `.claude/settings.local.json`。
- 设在用户设置的：在 `~/.claude/settings.json`。
- 用 `--settings` 传入的：下次启动时不带那个文件就好。

## 结论

我用 2.1.323 按这篇的顺序实际跑过一遍，测到的每一项都和当时的官方文档一致。用 2.1.358 重测时，网络询问有两处和当天的官方文档不同：

- 文档写的是，可能会出现“Network request outside of sandbox”提示。我看到的是失败的那条命令下方的两行询问。
- 文档写的是，选“Yes, and don't ask again”会保存 `WebFetch(domain:host)` 规则。我选的是 `always`，存下来的是 `SandboxNetworkAccess` 规则。

我建议你也从步骤一做到步骤四，再按步骤五补上沙箱管不到的地方。最后一个提醒：沙箱只包住命令，实测中 Read 工具就直接绕过了它。

## 延伸阅读

- [Sandboxing](https://code.claude.com/docs/en/sandboxing)：官方的总览，故障排查和组织级的强制设置可以从这页找到链接。
- [Permissions](https://code.claude.com/docs/en/permissions)：权限规则的写法，以及怎么限制文件工具。
- [Development containers](https://code.claude.com/docs/en/devcontainer)：官方的 devcontainer 说明，包括示例容器、出口防火墙与免询问运行的注意事项。
- [OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：这篇的起点，十道自我检查题。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：MCP server 和插件在沙箱外执行带来的风险。
- [打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)：用容器打开不熟的 repo 之前，`.devcontainer/` 和其他自动执行的设置怎么查。
- [Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)：hooks 以你的完整权限执行，不受沙箱限制。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：plugin 可能带进在沙箱外执行的 hook 和 MCP server，安装前要看哪些文件。
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：沙箱和 hooks、plugin、worktree 的分工，以及设置该放哪个文件。
