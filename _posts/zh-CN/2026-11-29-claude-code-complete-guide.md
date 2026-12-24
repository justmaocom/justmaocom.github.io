---
title: "Claude Code 完整教程：hooks、沙箱、plugin、worktree"
description: "已经会用 Claude Code、想放进真实项目的人，常卡在每个功能都会设，却不知道彼此怎么搭。这篇用 2.1.332 实测，说明 AGENTS.md、hooks、沙箱、plugin 与 worktree 各管什么、谁管不到谁，以及设置该放哪个文件。"
date: 2026-11-29 14:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-code, coding-agent, workflow]
media_subpath: /assets/img/posts/claude-code-complete-guide/
image:
  path: cover.zh-CN.webp
  alt: "把 Claude Code 的规则、hooks、沙箱、plugin 与 worktree 分层设置，先弄清楚每一层挡得住什么。"
mermaid: true
pin: true
---

我在同一个仓库另开工作目录（worktree），Claude 读不到原来的 CLAUDE.md，沙箱却照样拦下了写文件的命令。CLAUDE.md 和 `settings.local.json` 都列在 `.gitignore` 里，也都没复制过去。Claude Code 读取的是主工作目录里的沙箱设置，却只在新目录里找 CLAUDE.md。

第一次安装或启动 Claude Code，请先看官方的 [Quickstart](https://code.claude.com/docs/en/quickstart)。

> 依据 2026-11-29（台北时间）当天的官方文档：[Worktrees](https://code.claude.com/docs/en/worktrees)、[Settings](https://code.claude.com/docs/en/settings)、[Sandboxing](https://code.claude.com/docs/en/sandboxing)、[Memory](https://code.claude.com/docs/en/memory)、[Plugin components](https://code.claude.com/docs/en/plugins/components) 与 [CLI reference](https://code.claude.com/docs/en/cli-reference)。实测环境是 macOS 上的 Claude Code 2.1.332，其他教程的测试版本见各篇说明。
{: .prompt-info }

## 五个功能各管什么，管不到哪里

换了工作目录，项目规则和沙箱设置可能来自不同的目录。排查配置问题时，先看哪个功能负责这一步。

这五个功能我分别写过教程。我建议按表格顺序配置，先设置每天都要用的功能，需要时再安装 plugin、创建 worktree。

| 功能 | 负责什么 | 管不到什么 | 详细教程 |
| --- | --- | --- | --- |
| AGENTS.md | 把项目规则写给 Claude 读 | Claude 读了不一定照做 | [AGENTS.md 怎么写](/posts/agents-md-project-rules-for-coding-agents/) |
| hooks | 在指定时机自动格式化代码、跑测试 | 只匹配 Edit、Write 的 hook，遇到 Claude 用 Bash 改文件就不会触发 | [Claude Code hooks 教程](/posts/claude-code-hooks-automate-checks/) |
| 沙箱 | 由操作系统限制 Claude 运行的命令能读写哪里、连到哪里 | Read 等内置工具、hook、MCP server | [Claude Code 沙箱设置教程](/posts/claude-code-sandbox-setup/) |
| plugin | 一次装进 skill、hook、MCP server 等组件 | 带进来的 hook 和 MCP server 不受沙箱限制 | [Claude Code plugin 安全安装](/posts/claude-code-plugin-safe-install/) |
| worktree | 让每个 session（一次对话）有自己的工作目录 | 默认不复制被 Git 忽略的文件 | [git worktree 教程](/posts/git-worktree-parallel-ai-agents/) |

MCP server 是让 Claude 连接外部服务的程序。这里说的“被 Git 忽略的文件”，指列在 `.gitignore` 中、未纳入版本控制的文件。

开启沙箱后，以一次成功的工具调用为例，PreToolUse hook 在工具运行前触发，PostToolUse hook 在运行成功后触发。

```mermaid
flowchart TD
  A[AGENTS.md 规则] --> B[Claude 决定下一步]
  B --> C{"PreToolUse 与权限"}
  C -->|挡下| X[不执行]
  C -->|放行| D{要运行命令？}
  D -->|是| E[在沙箱里执行]
  D -->|否| F[按权限规则执行]
  E --> G[PostToolUse hook]
  F --> G
  class X fail
```

plugin 可以添加新的 hook 和 MCP server。至于 hook 在哪个目录跑测试，还得看它怎么找 worktree 的路径。

## 规则写进 AGENTS.md，每次都要做的事交给 hook

Claude 没按 AGENTS.md 做，先确认它能读到。只要工作目录或上级目录有 CLAUDE.md 或 CLAUDE.local.md，Claude Code 默认就不读 AGENTS.md。

我会在 CLAUDE.md 第一行写 `@AGENTS.md` 把它引进来，详见《[AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)》。

即使读到了，Claude 也可能漏掉“提交前跑测试”这句话。所以命名和代码风格偏好，我写在 AGENTS.md。每次都得做的事，像格式化代码和跑测试，我交给 hook。

![AGENTS.md 的规则 Claude 可能漏掉；hook 在 PreToolUse、PostToolUse、Stop 等固定时机自动执行，测试失败时错误会交回 Claude](hook-timing.zh-CN.webp){: w="800" h="450" }

例如《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》里的 Stop hook（Claude 结束回复时触发的 hook），每次都会跑测试。测试失败时，这条 hook 会把错误交回给 Claude，让它继续修。

## 沙箱只包命令，hook 和 MCP server 在沙箱外

依官方说明，沙箱只管 Bash、PowerShell 和 Monitor 工具运行的命令，以及这些命令再启动的程序。沙箱外的工具和程序分两类，需要分别处理。

| 沙箱外的工具和程序 | 权限限制 | 建议做法 |
| --- | --- | --- |
| Read、Edit、Write、WebFetch 等内置工具 | 权限规则 | 加 `Read(~/.ssh/**)` 这类拒绝规则 |
| hook、本地 MCP server、plugin 的 monitor 和 LSP server | 以你的完整权限运行 | 加进设置前，先读过它要运行的命令 |

monitor 是在后台持续运行的命令，LSP server 是提供代码跳转与错误提示的后台程序。

hook 不能当作安全边界。我的做法是把每一条 hook 都当成自己要在终端运行的命令来看，连 plugin 带来的也一样。

开沙箱、挡密钥和 token 的步骤，以及我实测 Read 工具绕过沙箱的结果，见《[Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)》。

## 安装 plugin 前，先看它会运行哪些命令

plugin 是打包好的扩展。依官方的组件说明，一个 plugin 可以同时带进好几种组件，我把它们分成两类：

- 给 Claude 读的：skill、subagent（Claude 派去处理子任务的助手）
- 自己运行程序的：hook、MCP server、LSP server、monitor

第二类全都在沙箱外。

![plugin 带进两类组件：skill、subagent 给 Claude 读；hook、MCP server、LSP server、monitor 自己运行程序，在沙箱外以你的完整权限运行](plugin-parts.zh-CN.webp){: w="800" h="450" }

我安装 plugin 前一定先打开 `hooks/hooks.json` 和 `.mcp.json`，看看它会运行哪些命令、启动哪些服务。逐项检查的方法见《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》。

claude-mem 就是个例子。它通过 hooks 收集工具调用的数据，默认还会把提示词原样写入本机数据库。安装前可以先看看《[claude-mem 安装教程：隐私设置、关闭遥测与完整卸载](/posts/claude-mem-install-privacy/)》里的隐私设置。

装了几个 plugin、加了几条 hook，Claude 的行为开始变得奇怪时，我会先用安全模式启动：

```bash
claude --safe-mode
```

依官方说明，这个模式不加载 CLAUDE.md、skill、plugin、hook、MCP server 等自定义内容，组织托管的设置则照常有效。

我在同一个文件夹用两种模式各跑了一次。普通模式加载了 `~/.claude/rules/` 里的规则文件和自动记忆，安全模式两者都没加载。

如果问题只在普通模式出现，就从自定义内容查起。回到普通模式，每次停用一个 plugin 或一条 hook，看问题还在不在。

## worktree 读哪一份 CLAUDE.md 和沙箱设置？

最早克隆下来的文件夹就是主工作目录。手动创建 worktree 时，Git 会检出该版本已提交的文件。本站把 CLAUDE.md 列在 `.gitignore` 里，所以我在新目录里找不到它。

```text
$ ls CLAUDE.md
ls: CLAUDE.md: No such file or directory
```

也可以让 Claude Code 创建 worktree。在仓库根目录运行以下命令。

```bash
claude -w login-page
```

依官方说明，它会在 `.claude/worktrees/login-page/` 创建 worktree，并开一条叫 `worktree-login-page` 的新分支。

新分支默认从远程的默认分支分出，通常是 `main`。想从当前所在的版本分出，把设置 `worktree.baseRef` 改成 `"head"`。

要让 Claude Code 复制被 Git 忽略的文件，在仓库根目录创建 `.worktreeinclude`，按 `.gitignore` 的语法列出文件名。例如，下面的配置会复制两个环境变量文件。

```text
.env
.env.local
```

如果 CLAUDE.md 也被 Git 忽略，想一并复制，就在上面的示例中另起一行写上 `CLAUDE.md`。依官方说明，`.worktreeinclude` 只对 Claude Code 自己创建的 worktree 生效，例如通过 `claude -w` 创建的 worktree 和 subagent 的 worktree。

### 用暗号确认 Claude 读到了哪份规则

我建了几个测试仓库，把下表中的四个文件都列进 `.gitignore`，并在主工作目录的 `.claude/settings.local.json` 里开启沙箱。

CLAUDE.md 和 CLAUDE.local.md 各放一句不同的暗号。我开了两种 worktree，用 `claude -p` 在里面问暗号是什么，答得出来就算读得到：

| 主工作目录中被 Git 忽略的文件 | `.claude/worktrees/` 下的 worktree | 在仓库外手动创建的 worktree |
| --- | --- | --- |
| `CLAUDE.md` | 读不到；`.worktreeinclude` 列了它，`claude -w` 才会复制过去 | 读不到 |
| `CLAUDE.local.md` | 文件没有复制，但读得到 | 读不到 |
| `.claude/settings.local.json` | 文件没有复制，沙箱仍然有效 | 文件没有复制，沙箱仍然有效 |
| `.env` | `.worktreeinclude` 列了它，`claude -w` 才会复制过去 | 没有 |

在两种 worktree 里，Claude 都答不出主工作目录那份 CLAUDE.md 里的暗号。

我把 CLAUDE.md 列进 `.worktreeinclude`，再用 `claude -w` 创建 worktree，Claude 就答得出来了。我建议团队共用的 CLAUDE.md 直接提交，让各分支用自己的版本。像本站这样没提交的，就把它列进 `.worktreeinclude`。

CLAUDE.local.md 的结果有点不同。按官方文档，被 Git 忽略的 CLAUDE.local.md 只存在于创建它的那个 worktree。我测到的是，文件虽然没复制，Claude 在 `.claude/worktrees/` 里仍能答出暗号，到了仓库外才答不出来。

为了让 Claude 在每个 worktree 里都能读到我的个人规则，我会按官方建议，在 CLAUDE.md 中导入（import）用户主目录下的文件，例如 `@~/.claude/my-project-instructions.md`。

前提是 worktree 中包含 CLAUDE.md。可以直接提交这个文件，也可以在用 Claude Code 创建 worktree 前，把它列入 `.worktreeinclude`。

### 用写文件测试确认沙箱有没有生效

依官方说明，worktree 里的 session 一律用主工作目录的 `settings.local.json`。所以你在主工作目录用 `/sandbox` 面板开启的沙箱、选过“不再询问”的命令授权，都会跟到每个 worktree。

这两项里，我只测了沙箱。每次都让 Claude 在工作目录外创建一个文件，只有没设置沙箱的对照组创建成功。

```text
# 请 Claude 执行 touch <工作目录外的文件> && echo created
# 主工作目录
touch: ../probe-main.txt: Operation not permitted
# claude -w 开的 worktree
touch: ../../../probe-wt.txt: Operation not permitted
# repo 外手动开的 worktree
touch: ../probe-sib.txt: Operation not permitted
# 对照：没有任何沙箱设置的 repo
created
```

## worktree 隔离只看路径，写文件要靠沙箱

依官方说明，有两种情况 session 会被隔离在 worktree 里：用 `claude -w` 启动且没加 `--tmux`，或 Claude 在对话中途进入 worktree。隔离时，Claude Code 会挡下这几种操作：

- 用 Edit、Write 改主工作目录的文件
- 在主工作目录执行命令
- 用 `git -C`、`GIT_DIR` 这类写法让 git 操作主工作目录
- 看不出 git 会操作哪里的命令

这些检查只看路径和命令文字，不追踪命令实际写了哪些文件。官方举的例子是 `cp` 和 shell 重定向（用 `>` 把输出写进文件），它们直接写进主工作目录不会被挡，要靠权限规则和沙箱。

再看 `touch` 的第二条报错。从 `.claude/worktrees/<名称>/` 往上三层，`../../../probe-wt.txt` 正好落在主工作目录里。worktree 的隔离检查放行了命令，写文件时才由沙箱拦下。

![在 claude -w 的 worktree 执行 touch ../../../probe-wt.txt：worktree 隔离检查只看路径所以放行，沙箱返回 Operation not permitted，主工作目录没有被写入](isolation-vs-sandbox.zh-CN.webp){: w="800" h="450" }

反过来，沙箱也会影响 worktree。沙箱那篇提过，在沙箱里运行 `git worktree add`、`remove` 会失败，所以让 Claude 用 git 命令开 worktree 行不通。我的测试里，主工作目录开了沙箱时，`claude -w` 照样建好了 worktree。

所以开了沙箱，我就用 `claude -w` 启动，或自己在终端建 worktree。依官方说明，沙箱那篇的 `blockWritesOutsideWorkingDirectories` 还会移除 Claude 进出 worktree 的工具。开了它，就只剩这两种方式。

### 对话中途切换 worktree，Stop hook 测的是哪份代码？

依官方说明，Claude 在对话中途进入 worktree 后，hook 里的 `${CLAUDE_PROJECT_DIR}` 仍指向主工作目录。

照这个说法，hooks 那篇的 Stop hook 会先切到 `CLAUDE_PROJECT_DIR`，所以测到的是主工作目录的代码。要测 Claude 刚改的那份，得从 hook 收到的 JSON 读取 `cwd` 字段，切到那个目录再跑测试。

## 每个设置放在哪个文件

我建议把共享规则和个人设置分开放。最后一列根据官方说明和我的实测，列出创建 worktree 后 Claude Code 会用哪一份。

| 文件 | 用途 | 是否提交到仓库 | 在 worktree 中使用哪一份 |
| --- | --- | --- | --- |
| `AGENTS.md` | 跨工具共用的规则 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.md` | 第一行 `@AGENTS.md`，下面写 Claude 专属规则 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.local.md` | 只给自己的补充 | 否 | 不一定读得到，改用 import 用户主目录下的文件 |
| `.claude/settings.json` | 团队共用的 hook 与权限规则 | 是 | 用 worktree 分支上的那份 |
| `.claude/settings.local.json` | 个人的命令授权、`/sandbox` 面板的设置 | 否 | 一律用主工作目录那份 |
| `.worktreeinclude` | 指定要复制到 worktree 的文件（已被 Git 忽略） | 是 | Claude Code 创建 worktree 时使用 |
| `~/.claude/settings.json` | 所有项目的默认值，例如沙箱 | 不在仓库中 | 一样适用 |

同一项沙箱设置写在好几个地方，哪一份生效？依官方说明，配置来源的优先级从高到低如下。

1. 组织托管设置
2. `--settings` 带入的文件
3. `.claude/settings.local.json`
4. `.claude/settings.json`
5. `~/.claude/settings.json`

项目设置排在用户设置前面，所以 仓库中的 `.claude/settings.json` 可以覆盖、放宽你在用户级开启的沙箱。沙箱那篇的对策，是把沙箱设置另存一份，用 `--settings` 带入。

![设置文件优先顺序由高到低：组织托管设置、--settings 带入的文件、.claude/settings.local.json、.claude/settings.json、~/.claude/settings.json；仓库设置可以放宽用户级的沙箱](settings-precedence.zh-CN.webp){: w="800" h="450" }

## 添加 hook 前，先看命令和运行目录

添加 hook 或安装 plugin 前，先读一遍它要在沙箱外用你的权限运行的命令。如果是跑测试的 Stop hook，再看它切到哪个目录。对话中途换了 worktree，测试全通过也可能测的是另一份代码。

## 按你卡住的地方选一篇

每个功能都有单独的配置教程。

- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：Claude 不照项目规则做，或你同时用 Codex。
- [Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)：每次都要提醒它排版、跑测试。
- [Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)：担心它读到 SSH 密钥或 token。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：想装别人写的 plugin。
- [git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)：想让两个 AI 在同一个仓库里独立工作。

如果还没想好用 Codex 还是 Claude Code，可以先看看《[Codex 和 Claude Code 对比实测：修同一个 bug 的耗时和额度](/posts/claude-code-vs-codex-hands-on-comparison/)》里的实测数据。

想同时跑好几个 AI、让它无人值守地跑，或把整个开发流程接上 AI，看这八篇：

- [Claude Code 子代理、Agent Teams、动态工作流怎么选](/posts/claude-code-subagents-agent-teams-workflows/)：想让 Claude Code 自己派好几个 agent 分工。
- [Claude Code auto mode 与 /goal：让它自己跑，会在哪里停](/posts/claude-code-auto-mode-goal/)：想让 Claude Code 自己跑完，再确认它真的做完。
- [herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)：在终端同时跑好几个 AI，想知道哪个在等你。
- [Herdr 桌面 App 入门：用 space 与标签页管理多个 AI](/posts/herdr-app-desktop-manage-ai-agents/)：想用桌面 App 管理多个仓库里的 AI。
- [agent-browser 入门：让 AI 自己打开浏览器检查成果](/posts/agent-browser-ai-test-web-pages/)：想让 AI 改完网页后自己打开浏览器验收。
- [用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)：想在 PR 上加 AI 审查。
- [Claude Code /eval-builder 实测：11 个旧 bug 抓到 10 个](/posts/claude-code-eval-builder/)：想知道 `/code-review` 在自己的仓库里能否发现 bug。
- [AI 写代码更快了，产品为什么还是交付不了？我如何理解 AI 原生开发流程](/posts/ai-native-sdlc-playbook/)：想先看懂整个 AI 开发流程，再决定要设哪些。

## 延伸阅读

- [Codex CLI 完整教程：沙箱、审批、rules、codex exec](/posts/codex-cli-complete-guide/)：同时用 Codex 时，对照两边的沙箱、审批与 hook。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：plugin、skill 与 MCP 带来的供应链风险。
- [OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十项风险逐一检查整套设置。
