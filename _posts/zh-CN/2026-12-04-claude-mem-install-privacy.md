---
title: "claude-mem 安装教程：隐私设置、关闭遥测与完整卸载"
description: "claude-mem 让 Claude Code 记得上次做到哪，但提示词会原文存进本机，匿名遥测默认开启。实测 17.2.1：先关遥测再安装、数据存在哪、用 private 标签和自动脱敏挡住密钥，以及卸载后还留下什么。"
date: 2026-12-04 10:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-mem, claude-code, claude-code-plugins, coding-agent, agent-memory, privacy, telemetry]
media_subpath: /assets/img/posts/claude-mem-install-privacy/
image:
  path: cover.zh-CN.webp
  alt: "装 claude-mem 前先关遥测，启动 worker 前打开自动脱敏，卸载后记得删掉 ~/.claude-mem。"
mermaid: true
---

[claude-mem](https://github.com/thedotmack/claude-mem) 会把 Claude Code 的操作整理成笔记，下次打开同一个项目时，就能接着之前的进度做。不过，默认设置会把提示词原样写进本机数据库，还会发送匿名遥测数据。我在一个空的用户主目录里做了次安装测试，看看哪些设置要提前改，卸载时又有哪些文件得手动清理。

> 我在 2026 年 12 月 4 日（台北时间）用 Claude Code 2.1.336 和 macOS 27.2 测试了 claude-mem 17.2.1。这个项目三周内从 15.x 更新到了 17.x，换个版本，命令、默认值和输出都可能不同。
{: .prompt-info }

## claude-mem 怎样让新会话接上之前的进度？

claude-mem 是 Alex Newman（@thedotmack）维护的开源插件，采用 Apache-2.0 许可证。它通过 hooks 记录 Claude Code 读文件、改文件和运行命令的过程。

Hook 是 Claude Code 在特定事件发生时自动运行的命令，写法见《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》。

```mermaid
flowchart LR
  A[你发出提示词] --> B[hooks 收到事件]
  B --> C[本机 worker]
  C --> D[观察模型写笔记]
  D --> E[("SQLite 数据库")]
  E --> F[下次开工注入摘要]
```

worker 是运行在本机的后台服务。观察模型（observer）把工具的输入和输出整理成笔记，提示词会另存一份。按官方文档，同一个项目从第二个会话开始才会加载之前的记忆。

我看了 17.2.1 的 `hooks.json`，下面是这个流程用到的事件。

| Hook 事件 | claude-mem 的操作 |
| --- | --- |
| `SessionStart` | 启动 worker，把之前的记忆加到新会话中 |
| `UserPromptSubmit` | 创建会话，保存提示词 |
| `PreToolUse`（Read、Bash、Grep、Glob） | 在工具运行前查找相关记忆 |
| `PostToolUse`、`PostToolUseFailure` | 把工具的输入和输出交给 worker 处理 |
| `Stop`、`SubagentStop`、`SessionEnd` | 在会话停止或结束时生成摘要、收尾 |

`PostToolUse` 的匹配条件是 `*`，任何工具都可以触发这个 hook。调用会不会留下记录，还取决于工具和项目是否在排除列表里。

## 安装前先关闭遥测

claude-mem 默认通过 PostHog 发送匿名使用数据，也就是遥测。交互式安装会询问是否开启遥测。非交互式安装沿用已有设置，没有设置就按默认开启遥测。安装前就能运行关闭命令，我先关闭，再查看状态。详见[遥测文档](https://docs.claude-mem.ai/telemetry)。

```bash
npx claude-mem telemetry disable
npx claude-mem telemetry status
```

```text
Telemetry: DISABLED
Decided by: telemetry.json config file
Install ID: none recorded
Config file: ~/.claude-mem/telemetry.json
Docs: https://docs.claude-mem.ai/telemetry
```
{: .nolineno }

如果想知道一条遥测事件里有哪些数据，可以按官方文档打开调试模式。这个模式只会把原本要发送的遥测数据打印到终端。

```bash
export CLAUDE_MEM_TELEMETRY_DEBUG=1
```

我在调试模式里试了两遍。第一遍按默认设置做非交互式安装，终端打出了一条 `install_completed` 事件。第二遍先关闭遥测再安装，终端里就没有这条事件了。

我看到的 `install_completed` 包含以下数据。

- claude-mem 版本、操作系统和版本、CPU 架构
- 语言区域，我的是 `zh-TW`
- 安装的目标 agent，以及观察模型的提供方（provider）
- Node.js、Bun、uv 和 Claude Code 的版本
- 安装耗时和结果

这条事件里没有文件路径、项目名或提示词。官方文档把这三项和源代码都列为不收集的数据。

按官方文档，程序会按下表的顺序读取配置。上面的关闭命令会把最后一行的 `enabled` 写成 `false`。

| 设置项 | 如何生效 |
| --- | --- |
| `DO_NOT_TRACK=1` | 通用环境变量，优先于其他设置 |
| `CLAUDE_MEM_TELEMETRY` | 只影响 claude-mem。`0` 关闭，`1` 开启 |
| `~/.claude-mem/telemetry.json` | `enabled` 记录你是否同意发送遥测 |

我设置 `DO_NOT_TRACK=1` 后再查状态，`Decided by` 变成了 `DO_NOT_TRACK environment variable`。

遥测开启时，claude-mem 也会上报错误信息和堆栈跟踪（stack trace，出错时的函数调用记录）。按官方文档，程序会在上报前对路径、邮箱地址和密钥做脱敏。上报后无法单独删除某条记录。如果只想关掉错误上报，把 `CLAUDE_MEM_TELEMETRY_ERRORS` 设为 `0`。

## 用 `--provider claude` 安装可以跳过 cmem.ai 登录

在终端中交互安装时，安装程序会先问你要不要留邮箱，直接按回车就能跳过。填写的话，邮箱地址会和 claude-mem 版本、操作系统一起发给它的云服务 cmem.ai。详见[安装文档](https://docs.claude-mem.ai/installation)。

接下来，安装程序会打开浏览器，让你选择将记忆留在本机，或者试用 30 天的 Cloud Sync（付费的跨设备同步）。我用参数指定了安装方式，整个过程都在终端完成。

```bash
npx claude-mem install --ide claude-code --provider claude --no-auto-start
```

- `--ide claude-code` 只安装 Claude Code 的插件。
- `--provider claude` 用你已经登录的 Claude 账号运行观察模型，默认用 Haiku，会占用你的 Claude 套餐额度。选了这个就可以跳过 cmem.ai 登录。
- `--no-auto-start` 让安装程序暂不启动 worker，好先修改配置。

从这次的安装摘要可以看到，Cloud Sync 处于关闭状态，Claude Code 自带的自动记忆（auto memory）也按默认设置保留了。

```text
  Version:     17.2.1
  Agents:      claude-code
  Account:     Not required (local provider)
  Cloud sync:  OFF (local)
  Auto-memory: left enabled (native Claude Code memory preserved)
```
{: .nolineno }

安装文档要求 Node.js 的 20.x 分支至少用 20.19，或者使用 22.12 及以上版本。Claude Code 至少要用 2.1.139。如果缺少 Bun（JavaScript 运行时）或 uv（Python 包管理工具），安装程序会自动补装。这次安装程序补装了 Bun 1.4.5。

`npm install -g claude-mem` 只会装 SDK（供程序调用的库）。官方文档提醒，这种装法不会给 Claude Code 注册 hooks。

也可以在 Claude Code 中用 `/plugin` 从 marketplace（插件目录）安装。安装前要检查哪些文件，见《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》。

## 安装程序改了哪些文件？

装完后，我对比了用户主目录里的文件。除了 Claude Code 的配置和插件，安装程序还创建了自己的数据目录和启动器。

| 位置 | 改动 |
| --- | --- |
| `~/.claude/settings.json` | `enabledPlugins` 里新增了 `claude-mem@thedotmack` |
| `~/.claude/plugins/` | 新增插件文件，marketplace 的 `autoUpdate` 为 `true` |
| `~/.local/bin/claude-mem` | 新增 hooks 使用的启动器（launcher） |
| `~/.zshrc` | 新增两行，把 `~/.local/bin` 加到 `PATH` 里 |
| `~/.claude-mem/` | 存放数据库、配置文件和日志，只有当前用户能访问这个目录 |
| `~/.bun/` | 安装程序补装的 Bun |

```bash
# Added by claude-mem installer for claude-mem
export PATH="$HOME/.local/bin:$PATH"
```
{: file="~/.zshrc" }

想自己管理 `PATH`，可以在运行安装程序前设置环境变量 `CLAUDE_MEM_SKIP_SHELL_RC=1`。按官方配置文档，Claude Code 开启会话时也会检查这个变量。要让 hooks 读到它，可以通过 shell 传入，或者写进 Claude Code 的 `settings.json` 中的 `env`。

这样设置后，`~/.local/bin` 得自己加到 `PATH` 里。

## 第一次启动 worker 前先打开自动脱敏

自动脱敏（auto-redaction）默认关闭。打开后，claude-mem 会在保存前把符合规则的密钥或密码替换成占位符。把下面两项加到现有的 `~/.claude-mem/settings.json` 中。

```json
{
  "CLAUDE_MEM_REDACT_ENABLED": "true",
  "CLAUDE_MEM_REDACT_GENERIC_ENABLED": "true"
}
```
{: file="~/.claude-mem/settings.json" }

`CLAUDE_MEM_REDACT_ENABLED` 会启用 42 条规则，覆盖 AWS、GitHub 和 OpenAI 等有固定格式的密钥。`CLAUDE_MEM_REDACT_GENERIC_ENABLED` 会再加 4 条通用规则。这些规则可以识别 `password=` 或 `Authorization: Bearer` 后面的值。

Azure 和 GCP 服务账号的 JSON 凭据需要另加自定义规则。可以对照[自动脱敏文档](https://docs.claude-mem.ai/usage/auto-redaction)的清单，看看你用的凭据格式在不在里面。

## 启动前也可以排除项目、关闭截图保留

我会先把客户项目和有保密要求的代码仓库加入排除列表。如果整台电脑都用来处理这类资料，我就不装。

下表的默认值来自[配置文档](https://docs.claude-mem.ai/configuration)和 17.2.1 的源代码。这些设置都在 `~/.claude-mem/settings.json` 中。如果 worker 已经在运行，改完要重启。

| 设置项 | 默认值 | 怎么改 |
| --- | --- | --- |
| 排除整个项目 | 不排除 | 在 `CLAUDE_MEM_EXCLUDED_PROJECTS` 中填写路径模式，用逗号分隔 |
| 保留工具返回的截图 | 开启，保存到本机 | 将 `CLAUDE_MEM_MEDIA_CAPTURE_ENABLED` 设为 `"false"` |
| 跳过特定 shell 命令 | 不跳过 | 在 `CLAUDE_MEM_SKIP_BASH_PATTERNS` 中填写正则表达式 |
| 不记录的工具 | `Skill`、`TodoWrite` 等五个 | 修改 `CLAUDE_MEM_SKIP_TOOLS` |
| claude-mem 自带的更新程序 | 开启，每天检查，空闲时安装 | 将 `CLAUDE_MEM_AUTO_UPDATE` 设为 `"false"` |

claude-mem 自带的更新程序只安装作者指定的版本。我在 12 月 4 日上午（台北时间）核对时，npm 上的最新版是 17.2.2，作者指定用于自动更新的版本也是 17.2.2，比我实测的 17.2.1 新一个版本。两个版本号不同，是因为核对时已经有新版。

Claude Code 也能自动更新 marketplace 里的插件。我用 `npx claude-mem doctor` 查过，这个开关当时是开的。如果只想手动更新，除了改表中的配置，还要到 `/plugin` 的 **Marketplaces** 里关掉 claude-mem 所在目录的自动更新。两者的关系见[自动更新文档](https://docs.claude-mem.ai/auto-update)。

用 `--provider claude` 安装时，Cloud Sync 默认关闭。以后如果开启同步，观察笔记和记录下来的提示词会上传到你的 cmem.ai 账号。截图保留开着的话，保留下来的截图也会同步。上传范围见 [Cloud Sync 文档](https://docs.claude-mem.ai/cloud-sync)。

如果记忆里混入了错误信息，后续会话也可能把它当作背景资料来用。这类风险见《[OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)》的 ASI06。

## worker 默认只接受本机连接，API 可以加令牌

插件装好后，新建 Claude Code 会话也会触发 worker 启动。先把上面的配置改好，再打开 Claude Code。也可以用下面的命令手动启动 worker 并查看状态。

```bash
npx claude-mem start
npx claude-mem status
```

```text
Worker is running
  PID: 69733
  Port: 37701
  Version: 17.2.1
```
{: .nolineno }

我用 `lsof` 确认 worker 只监听 `127.0.0.1`，局域网里的其他电脑不能直接连接。按官方文档，默认端口是 `37700 + (uid % 100)`，其中 `uid` 是操作系统分配给你的用户 ID。我这次用的是 37701。

按官方文档，在浏览器里打开 `http://127.0.0.1:37701/viewer` 就能查看记忆和设置。把 37701 换成 `status` 显示的端口号即可。

默认情况下，本机上能连到这个端口的程序都能读 API。我用下面的命令直接读到了已保存的提示词。

```bash
curl -s http://127.0.0.1:37701/api/prompts
```

如果多人共用一台电脑，可以在 `~/.claude-mem/settings.json` 中加一个随机令牌（token），让 API 检查请求有没有带上令牌。如果 worker 已经启动，改完要重启。

```json
{
  "CLAUDE_MEM_LOCAL_API_TOKEN": "换成一串够长的随机字符串"
}
```
{: file="~/.claude-mem/settings.json" }

```bash
npx claude-mem restart
```

加上令牌并重启后，我运行原来的 `curl` 命令，收到了 `401`。hooks 依然可以写入数据。按官方文档，这时要在 viewer 的网址后加上 `?token=<令牌>`。

## `<private>` 标签里的内容在保存前会被去掉

claude-mem 把提示词写进 `~/.claude-mem/claude-mem.db` 的 `user_prompts` 表。我还没开启自动脱敏时，把下面这段提示词交给 `UserPromptSubmit` hook，然后用 SQLite 查了保存结果。

```text
帮我看这个连接错误。
<private>
Host: internal-db.example.com
User: admin_user
</private>
另外这把测试密钥是 sk-proj-FAKEFAKEFAKEFAKEFAKE1234，可以用吗？
```
{: .nolineno }

```bash
sqlite3 ~/.claude-mem/claude-mem.db "SELECT id, prompt_text FROM user_prompts ORDER BY id DESC LIMIT 1;"
```

```text
1|帮我看这个连接错误。

另外这把测试密钥是 sk-proj-FAKEFAKEFAKEFAKEFAKE1234，可以用吗？
```
{: .nolineno }

标签里的主机名和账号没进数据库，标签外的假密钥原样保留。Claude 在当前会话里仍然能看到这些内容。按[隐私标签文档](https://docs.claude-mem.ai/usage/private-tags)，如果工具输入或输出里有这个标签，claude-mem 保存时也会去掉标签包住的部分。

如果密钥是 `curl` 的响应自己打印出来的，提示词里的标签包不到它。这种情况下，可以用自动脱敏来匹配工具返回的文字。

## 实测自动脱敏能过滤哪些内容？

我先只打开 `CLAUDE_MEM_REDACT_ENABLED`，重启 worker 后发出同一把假密钥，再加一个测试用的数据库密码。OpenAI 格式的假密钥被 claude-mem 换成了占位符 `<redacted type='openai_key'/>`，密码还是原样。

```text
2|这把测试密钥是 <redacted type='openai_key'/>，可以用吗？数据库密码 DB_PASSWORD=hunter2hunter2
```
{: .nolineno }

再打开 `CLAUDE_MEM_REDACT_GENERIC_ENABLED`，`DB_PASSWORD` 的值也被替换了。

```text
3|数据库密码 DB_PASSWORD=<redacted type='generic_password'/> 连不上
```
{: .nolineno }

自动脱敏只处理启用之后写入的内容。我又查了第一条提示词，发现当时保存的假密钥仍是明文。

## 卸载后还要手动清理 `~/.claude-mem`

```bash
npx claude-mem uninstall
```

卸载命令会依次检查支持的 agent，没装过的通常会显示 `nothing to uninstall`。测试用的用户主目录虽然是空的，但这台电脑本身装了 Codex CLI。

所以多报了一行错，提示 Codex 的 marketplace `claude-mem-local` 没有配置。我只给 Claude Code 装了 claude-mem，这行错误可以忽略，Claude Code 这边照样卸载了。

```text
◇  Note ────────────────────────────────────────────────╮
│                                                       │
│  Your data directory at ~/.claude-mem was preserved.  │
│  To remove it manually: rm -rf ~/.claude-mem          │
│                                                       │
├───────────────────────────────────────────────────────╯
```
{: .nolineno }

我对比了卸载前后的用户主目录。

| 项目 | 卸载后 |
| --- | --- |
| 插件文件和 `enabledPlugins` 里的条目 | 已删除 |
| `~/.local/bin/claude-mem` 启动器 | 已删除 |
| worker 进程 | 已停止 |
| `~/.claude-mem/` 中的数据库、配置和日志 | 保留 |
| `~/.zshrc` 新增的两行 | 保留，卸载时会提示手动清理 |
| 安装程序补装的 Bun | 保留 |

确认本机保存的记忆、提示词和设置都用不上了，再删掉整个数据目录。

```bash
rm -rf ~/.claude-mem
```

如果曾经开启 Cloud Sync，cmem.ai 账号里的同步数据还要单独处理。

## 延伸阅读

- [遥测收集的数据及关闭方式](https://docs.claude-mem.ai/telemetry)
- [配置项及默认值](https://docs.claude-mem.ai/configuration)
- 《[Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)》
- 《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》
- 《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》
- 《[AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)》
- 《[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)》
