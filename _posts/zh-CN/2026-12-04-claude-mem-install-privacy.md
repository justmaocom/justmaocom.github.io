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

Claude Code 每开一个新对话就忘了上次做到哪，[claude-mem](https://github.com/thedotmack/claude-mem) 的做法是记下它的工作过程，下次开工先给一份摘要。代价是提示词会原文存进本机数据库，匿名遥测也默认开启。我在一个空的主目录里装了一次，记下该先改的设置，以及卸载后还留下什么。

> 本文用 claude-mem 17.2.1 实测，发布与核对日期都是 2026 年 12 月 4 日（台北时间）。环境是 Claude Code 2.1.336 与 macOS 27.2；这个项目三周内从 15.x 出到 17.x，其他版本的命令、默认值和输出可能不同。
{: .prompt-info }

## claude-mem 用 hooks 记下每一次工具调用

claude-mem 是 Alex Newman（@thedotmack）维护的开源项目，采用 Apache-2.0 许可证。装进 Claude Code 后它是一个 plugin（扩展），靠 hooks 记下 agent 读文件、改文件和执行命令的过程。

hooks 是 Claude Code 在固定时机自动执行的命令，写法见《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》。

```mermaid
flowchart LR
  A[你发出提示词] --> B[hooks 收到事件]
  B --> C[本机 worker]
  C --> D[观察模型写笔记]
  D --> E[("SQLite 数据库")]
  E --> F[下次开工注入摘要]
```

worker 是常驻在本机的后台服务。观察模型（observer）是另外运行的一个模型，负责把工具的输入和输出整理成短笔记。按官方文档的说法，同一个项目要到第二个会话才会开始注入记忆。

我读了 17.2.1 的 `hooks.json`，它注册了这些事件。

| Hook 事件 | claude-mem 做的事 |
| --- | --- |
| `SessionStart` | 启动 worker，把之前的记忆放进新对话 |
| `UserPromptSubmit` | 建立会话，存下你的提示词 |
| `PreToolUse`（Read、Bash、Grep、Glob） | 工具执行前，先查有没有相关记忆 |
| `PostToolUse`、`PostToolUseFailure` | 把工具的输入和输出交给 worker |
| `Stop`、`SubagentStop`、`SessionEnd` | 生成摘要，结束会话 |

`PostToolUse` 的匹配条件是 `*`，所以每一次工具调用都会经过它。

按官方文档的说法，用 `--provider claude` 安装时，观察模型用的是你自己的 Claude 订阅用量。默认模型是 Haiku。Claude Code 本身也有自动记忆（auto memory），安装程序默认会保留它。

## 先关遥测再安装，安装事件就不会发出

按[官方文档](https://docs.claude-mem.ai/telemetry)的说法，claude-mem 的匿名使用分析（telemetry，通过 PostHog 发送）默认开启。交互式安装会让你选一次。非交互的安装不会问，例如让 agent 代跑，遥测就保持开启。

关闭命令不需要先装好 claude-mem，所以我先关再装。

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

想看它会发什么，先设这个环境变量。按官方文档的说法，debug 模式只把内容打印到终端，不会发出。

```bash
export CLAUDE_MEM_TELEMETRY_DEBUG=1
```

两种顺序我都在这个模式下试了。没先关就用非交互模式安装，输出的结尾有一条 `install_completed` 事件。先关再装，就没有这条事件。

那条 `install_completed` 带的主要是这些字段。

- claude-mem 的版本、操作系统与版本、CPU 架构
- 语言区域，我的是 `zh-TW`
- 安装给哪个 agent、观察模型用哪个 provider（模型来源）
- Node.js、Bun、uv 和 Claude Code 的版本
- 安装花了多久、有没有成功

里面没有路径、项目名称或提示词。官方文档另外列了一张不会收集的清单，包括提示词、文件路径、源代码和项目名称。

关闭遥测有四种做法。

| 做法 | 说明 |
| --- | --- |
| `DO_NOT_TRACK=1` | 通用的环境变量，优先于其他设置 |
| `CLAUDE_MEM_TELEMETRY=0` | 只针对 claude-mem 的环境变量 |
| `~/.claude-mem/telemetry.json` | `enabled` 是 `false`，`telemetry disable` 写的就是这个文件 |
| `npx claude-mem telemetry disable` | 前面用的命令 |

官方文档说这四种依次检查，第一个符合的生效。我设了 `DO_NOT_TRACK=1` 再查状态，`Decided by` 就变成 `DO_NOT_TRACK environment variable`。

遥测开着时，错误信息和 stack trace（程序出错时的调用记录）也会发出。按官方文档的说法，发出前会遮掉路径、email 和密钥，但发出后无法单独删除。只想关掉这一项，可以设 `CLAUDE_MEM_TELEMETRY_ERRORS=0`。

## 用 `--provider claude` 安装，不需要登录 cmem.ai

按[官方安装文档](https://docs.claude-mem.ai/installation)的说法，直接运行 `npx claude-mem install` 会先在终端问 email。按 Enter 可以跳过，填了会连同版本和操作系统发到 cmem.ai（claude-mem 的云端服务）。

接着它会打开浏览器设置页，让你选本机记忆，或 Cloud Sync（付费的跨设备同步）的 30 天试用。

我改用参数指定，整个流程留在终端。

```bash
npx claude-mem install --ide claude-code --provider claude --no-auto-start
```

`--ide claude-code` 只设置 Claude Code。`--provider claude` 让观察模型用你已登录的 Claude 订阅，不需要 claude-mem 账号。`--no-auto-start` 先不启动 worker，让我有时间改设置。

以下是安装摘要的其中几行。

```text
  Version:     17.2.1
  Agents:      claude-code
  Account:     Not required (local provider)
  Cloud sync:  OFF (local)
  Auto-memory: left enabled (native Claude Code memory preserved)
```
{: .nolineno }

按官方文档的说法，需要 Node.js 20.19 以上（或 22.12 以上）和 Claude Code 2.1.139 以上。缺少 Bun（JavaScript 运行时）或 uv（Python 包管理工具）时，安装程序会自动补上。我这次它装了 Bun 1.4.5。

`npm install -g claude-mem` 只会装 SDK（给程序调用的库），不会注册 hooks，官方文档特别提醒不要用这种方式。

也可以在 Claude Code 里用 `/plugin` 从 marketplace（plugin 的来源目录）安装。装 plugin 前该看哪些文件，见《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》。

## 安装程序会改 `~/.claude`、`~/.zshrc` 和 `~/.local/bin`

装完后，我逐一看了主目录多了什么。

| 位置 | 内容 |
| --- | --- |
| `~/.claude/settings.json` | `enabledPlugins` 多了 `claude-mem@thedotmack` |
| `~/.claude/plugins/` | plugin 文件，marketplace 登记为 `autoUpdate: true` |
| `~/.local/bin/claude-mem` | 启动器（launcher），每个 hook 都通过它执行 |
| `~/.zshrc` | 多两行，把 `~/.local/bin` 加进 `PATH` |
| `~/.claude-mem/` | 数据库、配置文件与日志文件，权限是只有自己能读写 |
| `~/.bun/` | 安装程序补装的 Bun |

```bash
# Added by claude-mem installer for claude-mem
export PATH="$HOME/.local/bin:$PATH"
```
{: file="~/.zshrc" }

不想让它动 shell 配置文件，可以设环境变量 `CLAUDE_MEM_SKIP_SHELL_RC=1`。按官方配置文档的说法，安装程序和每次开工时的检查都会读它，所以要设在 shell 或 Claude Code `settings.json` 的 `env` 里。

这时要自己把 `~/.local/bin` 放进 `PATH`。

## worker 只监听 `127.0.0.1`，但本机的程序都能读 API

设置改好后启动 worker，再看它的状态。

```bash
npx claude-mem start
npx claude-mem status
```

以下是 `status` 输出的前几行。

```text
Worker is running
  PID: 69733
  Port: 37701
  Version: 17.2.1
```
{: .nolineno }

我用 `lsof` 确认它只监听 `127.0.0.1`，局域网里的其他电脑连不上。按官方文档的说法，默认端口号是 `37700 + (uid % 100)`，uid 是你在这台电脑上的用户编号，所以我的是 37701。

按官方文档的说法，用浏览器打开 `http://127.0.0.1:37701/viewer` 可以看记忆和设置，端口号换成你自己的。

同一台电脑上的任何程序都能调用这个 API，不需要密码。我直接用 curl 就读到了存下来的提示词。

```bash
curl -s http://127.0.0.1:37701/api/prompts
```

在多人共用的主机上，或不想让其他本机程序读到，可以在配置文件里加一个令牌（token），再重启 worker。

```json
{
  "CLAUDE_MEM_LOCAL_API_TOKEN": "换成一串够长的随机字符串"
}
```
{: file="~/.claude-mem/settings.json" }

```bash
npx claude-mem restart
```

我设好并重启后，同一行 curl 返回了 `401`，hooks 送进来的数据仍然照常存入。按官方文档的说法，这时 viewer 的网址要加上 `?token=<令牌>`。

## 提示词会原文存进数据库，`<private>` 包住的不会

每一句提示词都会存进 `~/.claude-mem/claude-mem.db` 的 `user_prompts` 数据表。我把下面这段提示词直接喂给 `UserPromptSubmit` hook，再查数据库。

```text
幫我看這個連線錯誤。
<private>
Host: internal-db.example.com
User: admin_user
</private>
另外這把測試金鑰是 sk-proj-FAKEFAKEFAKEFAKEFAKE1234，可以用嗎？
```
{: .nolineno }

```bash
sqlite3 ~/.claude-mem/claude-mem.db "SELECT id, prompt_text FROM user_prompts ORDER BY id DESC LIMIT 1;"
```

```text
1|幫我看這個連線錯誤。

另外這把測試金鑰是 sk-proj-FAKEFAKEFAKEFAKEFAKE1234，可以用嗎？
```
{: .nolineno }

`<private>` 里的主机和账号没有存进去，标签外的那把假密钥原文照存。按[官方文档](https://docs.claude-mem.ai/usage/private-tags)的说法，工具的输入和输出也会套用同一个标签，而 Claude 在当次对话里仍然看得到标签内的内容。

这个标签要你自己记得加。按官方文档的说法，像 `curl` 响应里打印出来的密钥，这类不是你自己输入的内容，要靠下一节的自动脱敏。

## 自动脱敏默认关闭，开了才会挡常见密钥

自动脱敏（auto-redaction）用规则匹配常见的密钥格式，存进数据库前换成占位符。它默认关闭，要在配置文件里打开。

```json
{
  "CLAUDE_MEM_REDACT_ENABLED": "true",
  "CLAUDE_MEM_REDACT_GENERIC_ENABLED": "true"
}
```
{: file="~/.claude-mem/settings.json" }

我先只开第一个键，重启后发出同一把假密钥，外加一组数据库密码。

```text
2|這把測試金鑰是 <redacted type='openai_key'/>，可以用嗎？資料庫密碼 DB_PASSWORD=hunter2hunter2
```
{: .nolineno }

`sk-` 开头的密钥被换掉了，密码还在。第二个键也打开后，密码才被遮住。

```text
3|資料庫密碼 DB_PASSWORD=<redacted type='generic_password'/> 連不上
```
{: .nolineno }

按[官方文档](https://docs.claude-mem.ai/usage/auto-redaction)的说法，第一个键启用 42 种有固定格式的密钥规则，例如 AWS、GitHub 和 OpenAI。第二个键再加 4 种通用规则，例如 `password=` 和 `Authorization: Bearer`。Azure 与 GCP 服务账号的 JSON 不在内置规则里，要自己加自定义规则。

脱敏只作用于开启之后存入的内容。我之前存的第一条提示词，密钥还是原文。

## 自动更新和截图保留也默认开启

下表的默认值来自[官方配置文档](https://docs.claude-mem.ai/configuration)和 17.2.1 的源代码。这些键都写在 `~/.claude-mem/settings.json`，改完要重启 worker。

| 项目 | 默认 | 怎么改 |
| --- | --- | --- |
| 自动更新 | 开，每天检查，空闲时安装 | `CLAUDE_MEM_AUTO_UPDATE` 设成 `"false"` |
| 保留工具返回的截图 | 开，存在本机 | `CLAUDE_MEM_MEDIA_CAPTURE_ENABLED` 设成 `"false"` |
| 排除整个项目 | 不排除 | `CLAUDE_MEM_EXCLUDED_PROJECTS` 填路径模式，用逗号分隔 |
| 跳过特定命令 | 不跳过 | `CLAUDE_MEM_SKIP_BASH_PATTERNS` 填正则表达式 |
| 不记录的工具 | `Skill`、`TodoWrite` 等五个 | 改 `CLAUDE_MEM_SKIP_TOOLS` |
| Cloud Sync | 用 `--provider claude` 安装时关闭 | 保持关闭 |

自动更新有两条路。claude-mem 自己的更新器每天检查一次，只安装作者指定的版本。我核对时 npm 上最新的是 17.2.1，作者指定的是 17.2.0。

另一条是 Claude Code 的 marketplace 自动更新，我运行 `npx claude-mem doctor` 时它显示为开启。按[官方文档](https://docs.claude-mem.ai/auto-update)的说法，开关在 `/plugin` 的 Marketplaces 里。想自己决定何时更新，两边都要关。

按[官方文档](https://docs.claude-mem.ai/cloud-sync)的警告，开了 Cloud Sync 之后，观察笔记和完整的提示词都会上传到你的 cmem.ai 账号。截图保留开着时，截图也会一起上传。

我会把客户项目和有保密条款的 repo 放进排除清单，或者干脆不在那台电脑上装。记忆本身也可能被写进错的内容，风险见《[OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)》的 ASI06。

## 卸载后数据还在，要自己删 `~/.claude-mem`

卸载只要一行命令。

```bash
npx claude-mem uninstall
```

卸载命令会扫过所有支持的 agent，没装过的会显示 nothing to uninstall。我的电脑有 Codex CLI，但只装了 Claude Code 的集成。输出因此多了一行错误，说 Codex 的 marketplace `claude-mem-local` 没有配置。

输出的结尾是这段提示。

```text
◇  Note ────────────────────────────────────────────────╮
│                                                       │
│  Your data directory at ~/.claude-mem was preserved.  │
│  To remove it manually: rm -rf ~/.claude-mem          │
│                                                       │
├───────────────────────────────────────────────────────╯
```
{: .nolineno }

我对比了卸载前后的主目录。

| 项目 | 卸载后 |
| --- | --- |
| plugin 文件与 `enabledPlugins` 的设置 | 已移除 |
| `~/.local/bin/claude-mem` 启动器 | 已移除 |
| worker 进程 | 已停止 |
| `~/.claude-mem/`（数据库、配置、日志文件） | 留着 |
| `~/.zshrc` 的 `PATH` 那两行 | 留着，输出会提醒你自己删 |
| 安装程序补装的 Bun | 留着 |

数据库里有你所有提示词的原文。确定不再需要这些记忆，再删掉整个数据目录。

```bash
rm -rf ~/.claude-mem
```

## 启动 worker 前先把设置改好

我按下面的顺序做。这样第一条记忆存进去之前，该挡的都已经挡好。

1. 关闭遥测
2. 用 `--no-auto-start` 安装
3. 打开自动脱敏，设好排除清单
4. 启动 worker

## 延伸阅读

- claude-mem 收集哪些遥测数据、怎么退出。[Telemetry](https://docs.claude-mem.ai/telemetry)
- 所有设置键与默认值。[Configuration](https://docs.claude-mem.ai/configuration)
- 《[Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)》
- 《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》
- 《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》
- 《[AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)》
- 《[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)》
