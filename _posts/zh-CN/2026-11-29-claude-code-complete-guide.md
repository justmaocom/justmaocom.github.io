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

AGENTS.md、hooks、沙箱、plugin 和 worktree，我都各写过一篇教程。真的放进同一个项目时，问题却常出在功能之间：规则写了 Claude 不一定照做，沙箱管不到 hook，plugin 又会带进新的 hook。这篇把五个功能放在一起，说明各自负责什么、彼此管不到哪里，以及设置该放在哪个文件。

这篇写给已经装好 Claude Code、用过几次的人。安装与第一次启动，请看官方的 [Quickstart](https://code.claude.com/docs/en/quickstart)。

> 依据 2026-11-29（台北时间）当天的官方文档：[Worktrees](https://code.claude.com/docs/en/worktrees)、[Settings](https://code.claude.com/docs/en/settings)、[Sandboxing](https://code.claude.com/docs/en/sandboxing)、[Memory](https://code.claude.com/docs/en/memory)、[Plugin components](https://code.claude.com/docs/en/plugins/components) 与 [CLI reference](https://code.claude.com/docs/en/cli-reference)。实测环境是 macOS 上的 Claude Code 2.1.332，各分篇的查证版本以分篇标示为准。
{: .prompt-info }

## 五个功能各管一层

先用一张表看分工。表格从上到下，从每天都用得到的排到需要时才加的，我建议按这个顺序设置。

| 功能 | 负责什么 | 管不到什么 | 分篇 |
| --- | --- | --- | --- |
| AGENTS.md | 把项目规则写给 Claude 读 | Claude 读了不一定照做 | [AGENTS.md 怎么写](/posts/agents-md-project-rules-for-coding-agents/) |
| hooks | 在固定时机自动运行命令，例如排版、跑测试 | 只匹配工具名称：挂在 Edit、Write 上的 hook，Claude 改用 Bash 改文件就不会触发 | [Claude Code hooks 教程](/posts/claude-code-hooks-automate-checks/) |
| 沙箱 | 由操作系统限制 Claude 运行的命令能读写哪里、连到哪里 | Read 等内置工具、hook、MCP server | [Claude Code 沙箱设置教程](/posts/claude-code-sandbox-setup/) |
| plugin | 一次装进 skill、hook、MCP server 等组件 | 带进来的 hook 和 MCP server 不受沙箱限制 | [Claude Code plugin 安全安装](/posts/claude-code-plugin-safe-install/) |
| worktree | 让每个 session（一次对话）有自己的工作目录 | 被 gitignore 的文件不会跟过去 | [git worktree 教程](/posts/git-worktree-parallel-ai-agents/) |

MCP server 是让 Claude 连到外部服务的程序。被 gitignore 的文件，指列在 `.gitignore`、不进版本控制的文件。

Claude 每次要动手时，前三层依次起作用：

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

PreToolUse 和 PostToolUse 是 hook 的两个触发时机，分别在工具执行前和执行后。plugin 会往这张图里加 hook 和 MCP server，worktree 则决定这一切发生在哪个文件夹。下面几节逐一说明功能之间容易出问题的衔接处。

## 规则写进 AGENTS.md，每次都要做的事交给 hook

AGENTS.md 是给 Claude 参考的规则，hook 是时机一到就执行的命令。所以我的分法是：Claude 偶尔忘记也没关系的，例如命名和写法偏好，写进 AGENTS.md；每次都要发生的，例如排版和跑测试，改写成 hook。

![AGENTS.md 的规则 Claude 可能漏掉；hook 在 PreToolUse、PostToolUse、Stop 等固定时机自动执行，测试失败时错误会交回 Claude](hook-timing.zh-CN.webp){: w="800" h="450" }

例如 AGENTS.md 写了“提交前跑测试”，Claude 还是可能漏掉。改成 Stop hook（Claude 结束回复时触发的 hook）之后，每次 Claude 结束回复，hook 都会跑测试；失败就把错误交回给 Claude，让它继续修。做法见《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》。

接入 AGENTS.md 时有一个陷阱：只要工作目录或上层有 CLAUDE.md 或 CLAUDE.local.md，Claude Code 默认就不读 AGENTS.md。我会在 CLAUDE.md 第一行写 `@AGENTS.md` 把它引进来，细节见《[AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)》。

## 沙箱只包命令，hook 和 MCP server 在沙箱外

依官方说明，沙箱只管 Bash、PowerShell 和 Monitor 工具运行的命令，以及这些命令再启动的程序。沙箱外的东西分两类，各有各的补法：

| 在沙箱外的 | 谁管 | 补法 |
| --- | --- | --- |
| Read、Edit、Write、WebFetch 等内置工具 | 权限规则 | 加 `Read(~/.ssh/**)` 这类拒绝规则 |
| hook、本地 MCP server、plugin 的 monitor 与 LSP server | 没有任何机制限制，以你的完整权限运行 | 加进设置前，先读过它要运行的命令 |

monitor 是在后台持续运行的命令，LSP server 是提供代码跳转与错误提示的后台程序。

hooks 那篇说 hook 不是安全边界，沙箱那篇说沙箱管不到 hook。我的结论是：每一条 hook，不论是自己写的还是 plugin 带来的，都要当成你亲手在终端执行的命令来看。

开沙箱、挡密钥和 token 的步骤，以及我实测 Read 工具绕过沙箱的结果，见《[Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)》。

## plugin 会一次带进 hook 和 MCP server

plugin 是打包好的扩展。依官方的组件说明，一个 plugin 可以同时带进好几种组件，我把它们分成两类：

- 给 Claude 读的：skill、subagent（Claude 派去处理子任务的助手）
- 自己运行程序的：hook、MCP server、LSP server、monitor

第二类全都在沙箱外。

![plugin 带进两类组件：skill、subagent 给 Claude 读；hook、MCP server、LSP server、monitor 自己运行程序，在沙箱外以你的完整权限运行](plugin-parts.zh-CN.webp){: w="800" h="450" }

所以装一个 plugin，等于在上一节表格的第二行多加几段你没读过的程序。我装之前一定先打开 `hooks/hooks.json` 和 `.mcp.json`，逐项检查的方法见《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》。

claude-mem 就是个例子。它通过 hooks 收集工具调用的数据，默认还会把提示词原样写入本机数据库。安装前可以先看看《[claude-mem 安装教程：隐私设置、关闭遥测与完整卸载](/posts/claude-mem-install-privacy/)》里的隐私设置。

装了几个 plugin、加了几条 hook，Claude 的行为开始变得奇怪时，我会先用安全模式启动：

```bash
claude --safe-mode
```

依官方说明，这个模式不加载 CLAUDE.md、skill、plugin、hook、MCP server 等自定义内容，组织托管的设置则照常有效。

我在同一个文件夹用两种模式各跑一次：普通模式加载了 `~/.claude/rules/` 的规则文件和自动记忆，安全模式两者都没有。如果问题在安全模式下消失，就说明出在自定义内容里；接着回到普通模式，逐一停用 plugin、hook 等项目，找出是哪一个。

## worktree 分开了文件，个人设置不一定跟着走

worktree 是同一个 repo 的另一个工作目录，里面只有已提交的文件；原本 clone 下来的那个文件夹叫主工作目录。本站的 repo 把 CLAUDE.md 列在 `.gitignore`，所以我手动开的 worktree 里没有它：

```text
$ ls CLAUDE.md
ls: CLAUDE.md: No such file or directory
```

Claude Code 也可以自己开 worktree。在 repo 根目录执行：

```bash
claude -w login-page
```

依官方说明，它会在 `.claude/worktrees/login-page/` 创建 worktree，并开一条叫 `worktree-login-page` 的新分支。

新分支默认从远程的默认分支分出，通常是 `main`。想从当前所在的版本分出，把设置 `worktree.baseRef` 改成 `"head"`。

被 gitignore 的文件要跟过去，可以在 repo 根目录放一个 `.worktreeinclude`，写法和 `.gitignore` 相同：

```text
.env
.env.local
```

依官方说明，这个文件只对 Claude Code 自己创建的 worktree 有效，例如 `claude -w` 和 subagent 的 worktree。

我建了几个测试用的 repo，在 `.gitignore` 列了 CLAUDE.md、CLAUDE.local.md、`.env` 和 `.claude/settings.local.json`。沙箱则在 `settings.local.json` 里开启。

CLAUDE.md 和 CLAUDE.local.md 各放一句不同的暗号。我开了两种 worktree，用 `claude -p` 在里面问暗号是什么，答得出来就算读得到：

| 主工作目录被 gitignore 的文件 | `.claude/worktrees/` 里的 worktree | repo 外手动开的 worktree |
| --- | --- | --- |
| `CLAUDE.md` | 读不到；`.worktreeinclude` 列了它，`claude -w` 才会复制过去 | 读不到 |
| `CLAUDE.local.md` | 文件没有复制，但读得到 | 读不到 |
| `.claude/settings.local.json` | 文件没有复制，沙箱仍然有效 | 文件没有复制，沙箱仍然有效 |
| `.env` | `.worktreeinclude` 列了它，`claude -w` 才会复制过去 | 没有 |

CLAUDE.md 的结果最需要注意。我测到的是：连 `.claude/worktrees/` 里的 worktree 也读不到主工作目录那份 CLAUDE.md，只读 worktree 自己那一份。

CLAUDE.md 有提交时，两份内容一样，不会有差别。像本站这样把它 gitignore，worktree 里的 session 就读不到项目规则。我测过把 CLAUDE.md 列进 `.worktreeinclude`，`claude -w` 开的 worktree 就读得到；我建议这样做，或干脆提交它。

CLAUDE.local.md 的结果和官方文档不太一样。文档说被 gitignore 的 CLAUDE.local.md 只存在于创建它的那个 worktree。我测到的是 `.claude/worktrees/` 里读得到，repo 外读不到。

要让每个 worktree 都稳定读到个人补充，我会按官方建议改用 import。在 CLAUDE.md 里引用用户主目录下的文件，例如 `@~/.claude/my-project-instructions.md`。前提是 CLAUDE.md 本身进得了 worktree，也就是有提交，或列进了 `.worktreeinclude`。

依官方说明，worktree 里的 session 一律用主工作目录的 `settings.local.json`。所以你在主工作目录用 `/sandbox` 面板开启的沙箱、选过“不再询问”的命令授权，都会跟到每个 worktree。我测了沙箱的部分：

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

上一节的测试就是例子。`claude -w` 开的 worktree 在 `.claude/worktrees/<名称>/`，往上三层的 `../../../probe-wt.txt` 正好落在主工作目录里。隔离检查让这条 `touch` 跑了，挡下它的是沙箱。

![在 claude -w 的 worktree 执行 touch ../../../probe-wt.txt：worktree 隔离检查只看路径所以放行，沙箱返回 Operation not permitted，主工作目录没有被写入](isolation-vs-sandbox.zh-CN.webp){: w="800" h="450" }

反过来，沙箱也会影响 worktree。沙箱那篇提过，在沙箱里运行 `git worktree add`、`remove` 会失败，所以让 Claude 用 git 命令开 worktree 行不通。我的测试里，主工作目录开了沙箱时，`claude -w` 照样建好了 worktree。

所以开了沙箱，我就用 `claude -w` 启动，或自己在终端建 worktree。依官方说明，沙箱那篇的 `blockWritesOutsideWorkingDirectories` 还会移除 Claude 进出 worktree 的工具。开了它，就只剩这两种方式。

hook 也要注意路径。依官方说明，Claude 在对话中途进入 worktree 后，hook 里的 `${CLAUDE_PROJECT_DIR}` 仍指向原本的主工作目录。要获取 worktree 的路径，得读 hook 输入 JSON 的 `cwd` 字段。

按官方的说法，hooks 那篇的 Stop hook 用 `CLAUDE_PROJECT_DIR` 进项目跑测试，在这种情况下测到的会是主工作目录的代码。

## 每个设置放在哪个文件

把前面几节合起来，我建议这样放。已提交的文件，worktree 里用的就是分支上的那一份；没提交的文件，最后一列整理自前两节的实测与官方说明：

| 文件 | 放什么 | 提交进 repo | 在 worktree 里 |
| --- | --- | --- | --- |
| `AGENTS.md` | 跨工具共用的规则 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.md` | 第一行 `@AGENTS.md`，下面写 Claude 专属规则 | 是 | 用 worktree 分支上的那份 |
| `CLAUDE.local.md` | 只给自己的补充 | 否 | 不一定读得到，改用 import 用户主目录下的文件 |
| `.claude/settings.json` | 团队共用的 hook 与权限规则 | 是 | 用 worktree 分支上的那份 |
| `.claude/settings.local.json` | 个人的命令授权、`/sandbox` 面板的设置 | 否 | 一律用主工作目录那份 |
| `.worktreeinclude` | 要复制进 worktree 的 gitignore 文件 | 是 | Claude Code 创建 worktree 时使用 |
| `~/.claude/settings.json` | 所有项目的默认值，例如沙箱 | 不在 repo 里 | 一样适用 |

这些设置文件有优先顺序。依官方说明，由高到低是：

1. 组织托管设置
2. `--settings` 带入的文件
3. `.claude/settings.local.json`
4. `.claude/settings.json`
5. `~/.claude/settings.json`

项目设置排在用户设置前面，所以 repo 里的 `.claude/settings.json` 可以覆盖、放宽你在用户级开启的沙箱。沙箱那篇的对策，是把沙箱设置另存一份，用 `--settings` 带入。

![设置文件优先顺序由高到低：组织托管设置、--settings 带入的文件、.claude/settings.local.json、.claude/settings.json、~/.claude/settings.json；repo 的设置可以放宽用户级的沙箱](settings-precedence.zh-CN.webp){: w="800" h="450" }

## 按你卡住的地方选一篇

五个功能各有一篇分篇，讲完整的设置步骤：

- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：Claude 不照项目规则做，或你同时用 Codex。
- [Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)：每次都要提醒它排版、跑测试。
- [Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)：担心它读到 SSH 密钥或 token。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：想装别人写的 plugin。
- [git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)：想让两个 AI 在同一个 repo 各做各的。

想同时跑好几个 AI、让它无人值守地跑，或把整个开发流程接上 AI，看这八篇：

- [Claude Code 子代理、Agent Teams、动态工作流怎么选](/posts/claude-code-subagents-agent-teams-workflows/)：想让 Claude Code 自己派好几个 agent 分工。
- [Claude Code auto mode 与 /goal：让它自己跑，会在哪里停](/posts/claude-code-auto-mode-goal/)：想让 Claude Code 自己跑完，再确认它真的做完。
- [herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)：在终端同时跑好几个 AI，想知道哪个在等你。
- [Herdr 桌面 App 入门：用 space 与标签页管理多个 AI](/posts/herdr-app-desktop-manage-ai-agents/)：想用桌面 App 管理多个 repo 的 AI。
- [agent-browser 入门：让 AI 自己打开浏览器检查成果](/posts/agent-browser-ai-test-web-pages/)：想让 AI 改完网页后自己打开浏览器验收。
- [用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)：想在 PR 上加 AI 审查。
- [Claude Code /eval-builder 实测：hono 的 11 个旧 bug，/code-review 抓到 10 个](/posts/claude-code-eval-builder/)：想知道 `/code-review` 在自己的 repo 抓不抓得到 bug。
- [AI 写代码更快了，产品为什么还是交付不了？我如何理解 AI 原生开发流程](/posts/ai-native-sdlc-playbook/)：想先看懂整个 AI 开发流程，再决定要设哪些。

## 结论

如果只记一件事：hook、MCP server 和 plugin 带来的程序，都以你的完整权限在沙箱外运行。每加一条 hook、每装一个 plugin，都先读过它要运行的命令。

## 延伸阅读

- [Codex CLI 完整教程：沙箱、审批、rules、codex exec](/posts/codex-cli-complete-guide/)：同时用 Codex 时，对照两边的沙箱、审批与 hook。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：plugin、skill 与 MCP 带来的供应链风险。
- [OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十项风险逐一检查整套设置。
