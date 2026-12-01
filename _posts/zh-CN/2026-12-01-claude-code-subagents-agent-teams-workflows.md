---
title: "Claude Code 子代理、Agent Teams、动态工作流怎么选"
description: "Claude Code 有四种在本机让多个 agent 同时干活的方式：子代理、agent view、Agent Teams 与动态工作流。这篇依官方文档比较它们由谁分工、会不会改到同一个文件、用量差多少，再按任务告诉你该选哪一种。"
date: 2026-12-01 16:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-code, coding-agent, workflow, comparison, subagents, agent-teams]
media_subpath: /assets/img/posts/claude-code-subagents-agent-teams-workflows/
image:
  path: cover.zh-CN.webp
  alt: "在 Claude Code 里安排多个 agent 时，先看谁来分工，再从四种方式里挑一种。"
mermaid: true
---

如果只想把搜索结果或测试日志留在主会话之外，派个子代理就够了。手头有几件互不相关的事，可以在 agent view 里分别安排。Agent Teams 适合需要共享任务列表的协作，动态工作流则用脚本分批执行任务或交叉核对结果。

> 我在 macOS 上用 Claude Code 2.1.333 确认了文中的命令和选项。官方文档查阅日期为 2026-12-01（台北时间），可参阅[并行运行总览](https://code.claude.com/docs/en/agents)、[子代理](https://code.claude.com/docs/en/sub-agents)、[agent view](https://code.claude.com/docs/en/agent-view)、[Agent Teams](https://code.claude.com/docs/en/agent-teams)、[动态工作流](https://code.claude.com/docs/en/workflows)和[用量说明](https://code.claude.com/docs/en/costs)。
{: .prompt-info }

## 四种方式怎么分工？

比较这四种方式，除了看谁分配任务、怎么汇报，也要看多个会话会不会改到同一个文件。Git worktree 能给同一个仓库单独建一份工作目录，让不同会话各自在自己的目录里改文件。

| 比较项 | 子代理 | agent view | Agent Teams | 动态工作流 |
| --- | --- | --- | --- | --- |
| 谁来分配任务 | 主会话中的 Claude | 你 | 负责协调的 Claude 会话 | Claude 编写的脚本 |
| 谁收结果 | 主会话收到摘要 | 你查看各个后台会话的报告 | 主会话汇总结果 | 脚本收集中间结果，主会话收到最终结果 |
| Agent 怎么沟通 | 向分配任务的会话汇报，有名字的子代理也能互发消息 | 可以跨会话传递进度 | 队员直接互发消息，并可共享任务列表 | 脚本把上一阶段的结果传给下一阶段 |
| 文件怎么隔离 | 默认共用工作目录，可设 `isolation: worktree` | 新建的后台会话通常在改文件前切换到独立的 worktree | 由你划分范围，一个文件交给一名队员 | 在提示词里明确要求分开改文件 |
| 适用规模 | 每轮几个小任务 | 几件能独立完成的事 | 从 3 到 5 名队员起步 | 可调度几十到几百个 agent |
| 功能状态 | 正式功能 | 研究预览 | 实验功能，默认关闭 | 付费套餐可用，Pro 用户要在 `/config` 里启用 |

官方总览还列了 Projects。它的操作入口在 claude.ai/code 或桌面应用，这里比较的是本机终端里的四种方式。

## 子代理只把摘要带回主会话

子代理是 Claude 在同一个会话中派出的助手。它有自己的上下文，也就是这次运行能读到的信息。按官方说明，如果你只关心测试在哪里失败，完整日志可以留在子代理那边。要查代码，可以用内置的只读子代理 Explore。

在项目的 `.claude/agents/` 目录下新建 Markdown 文件，就能定义一个子代理。可以在文件开头的配置区（front matter）指定模型和工具，也可以让子代理在自己的 worktree 里运行。

```markdown
---
name: migrator
description: 把指定的组件改写成 TypeScript，完成后汇报改了哪些文件
tools: Read, Edit, Write, Bash
model: sonnet
isolation: worktree
---
你负责把交给你的 JavaScript 组件改写成 TypeScript。改完跑类型检查，汇报结果。
```
{: file=".claude/agents/migrator.md" }

如果子代理可能和其他任务改到同一个文件，可以用 `isolation: worktree` 让它单独改文件。按官方说明，这份 worktree 默认基于仓库的默认分支创建，因此当前分支上还没合并的改动可能不会带过去。

- 默认同时运行的子代理达到 20 个后，Claude 再用 Agent 工具创建子代理就会失败。可用 `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` 调整上限。启用了 ultracode 的会话不受这项上限约束。
- 子代理也能再派子代理，默认从主会话往下最多三层。可用 `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` 调整层数。
- `/subtask` 会创建 fork，也就是继承完整会话的子代理。它可以复用主会话的 prompt cache（对重复输入的缓存）。任务需要同样的背景时，这样能少用一些 token。

找子代理的配置文件，可以在会话里用 `/agents` 看路径。要看后台会话的进度，则在终端运行下一节的 `claude agents`。

## 在 agent view 查看自己分配的任务

agent view 把后台会话列在同一个界面里。关掉终端后，会话仍会运行，等需要你回复时再打开即可。电脑休眠时会话会保留，关机后运行就会停止。

在终端启动一个后台会话，再打开 agent view 查看进度。

```bash
claude --bg --name "flaky-test-fix" "找出 test/api 里偶尔失败的测试并修好"
claude agents
```

如果手头的会话还要继续运行，可以用 `/bg` 把它移到后台。它会继续使用原来的工作目录。

按官方说明，在 Git 仓库里，新建的后台会话通常会先切到独立的 worktree，再修改文件。无论是用 agent view 还是 `--bg` 启动，worktree 都放在 `.claude/worktrees/` 下。如果启动时已经在 worktree 里，会话就会继续用它。

后台会话派出的子代理也会沿用同一目录。要让它们各自改文件，可以单独设置隔离。

后台会话在 Claude 自动创建的 worktree 里改了文件，结束时默认会提交改动。如果有远程仓库，Claude 会对自己的任务分支做普通推送，需要时开草稿 PR。合并由你另行处理。

如果提交或推送想自己处理，可以写进任务、`CLAUDE.md` 或记忆。

从 agent view 删除会话，可能会连同 Claude 创建的 worktree 和未提交的改动一起删掉。需要保留的改动先提交。如果 worktree 里还有未推送的提交，Claude Code 会拒绝删除这个会话，这时要先推送。

## Agent Teams 让队员共享任务列表

Agent Teams 由一个主会话（lead）分配任务并汇总结果。每名队员（teammate）都是独立的 Claude Code 会话，有自己的上下文，也能直接给其他队员发消息。有任务工具的队员还可以从共享列表里领取任务。

按官方说明，做代码审查时，可以让队员分别检查不同方面，再交换发现。排查有多种可能原因的故障，也可以让队员各验证一种假设，再检查彼此的证据。开发新功能时，可以按模块分工，也可以让不同队员分别负责前端、后端和测试。

这项功能默认关闭。要启用它，在 `settings.json` 的 `env` 中加入下面的配置。

```json
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS": "1"
  }
}
```

启用后，可以直接让 Claude 组队，例如“组一个三人小队，每个队员查一种可能的原因”。

- 队员共用工作目录。同时改同一个文件可能覆盖彼此的改动，分配任务时要说清楚各自负责哪些文件。
- 启用 Agent Teams 后，Claude 给子代理起名时，就会把它作为队员启动。即使你没有要求组队，也可能建起一个团队。
- 这时子代理配置文件里的 `isolation: worktree` 不会生效，队员会直接改主会话的工作目录。只有 fork，或 Claude 分配任务时直接带上 `isolation`，才会按普通子代理启动。
- 队员只能在交互模式中启动。用 `/resume` 恢复旧会话时，原先在同一进程里运行的队员不会一并恢复。
- 一个会话最多有一个团队。只有主会话能新增队员。

要依次完成、反复改同一个文件，或者相互依赖较多的工作，按官方说明，放在一个会话里做，或让子代理依次处理，会更省事。

## 动态工作流用脚本安排批量任务

Claude 按你交代的任务写一个 JavaScript 脚本，在后台调度子代理。脚本保留中间结果，主会话只收到最终输出。比如，要迁移几百个组件，或让另一批 agent 核对第一批的发现，就可以把这些步骤放在同一个脚本里。

在交互式会话里，可以在提示词中加上 `ultracode`，让 Claude 创建工作流。

```text
ultracode: 检查 src/routes/ 下每个 API 端点，有没有漏掉权限检查
```

启动后，用 `/workflows` 查看当前阶段和已完成的 agent 数量。也可以先试试内置的工作流 `/deep-research`。它会分头搜索、相互核对来源，再交一份附有出处的报告。

工作流文档里没有给 agent 配置 worktree 的选项。如果要并行改文件，官方示例是在提示词里要求每个 agent 都在自己的副本里修改。需要隔离时，要在任务里写明这一点。

- 默认最多同时运行 16 个 agent，实际数量还受可用 CPU 数限制。一次运行最多可派出 1,000 个。
- 工作流只会在遇到权限确认或符合条件的用量限制时自动暂停。要看完一个阶段的结果再决定是否继续，可以把各阶段分开运行。
- 要接着跑已经停止的工作流，可以在同一个会话里让 Claude 用原脚本重启。符合条件的已完成结果可以复用，停止时还在运行的 agent 会重新执行。

## 手头的任务适合用哪种方式？

两件事如果有先后顺序，或者要反复改同一个文件，可以先留在主会话里。任务能各自推进时，再考虑由谁分配，以及各个 agent 需要怎样配合。

```mermaid
flowchart TD
  A{任务能分开做吗？} -->|不能| B[主会话]
  A -->|能| C{你来分配任务？}
  C -->|是| D[agent view]
  C -->|否| E{要共享任务列表？}
  E -->|要| F[Agent Teams]
  E -->|不用| G{要分批或交叉核对？}
  G -->|要| H[动态工作流]
  G -->|不用| I[子代理]
```

| 任务 | 建议 | 原因 |
| --- | --- | --- |
| 找出一个函数的所有调用位置 | 子代理（Explore） | 回报位置就够了，搜索过程可以留在子代理的上下文里 |
| 同时修三个互不相关的 bug | agent view | 每件事都能独立验收，新建的会话默认分开改文件 |
| 排查有三种可能原因的线上故障 | Agent Teams | 队员各验证一种假设，再检查彼此的证据 |
| 迁移几百个文件 | 动态工作流 | 用脚本分批处理，逐批验证 |
| 改动很小，过程中需要你反复确认 | 主会话 | 可以直接来回确认，省去交接 |

## 多开 agent 会消耗多少额度？

每个 agent 发出的请求都会计入你的用量。并行运行通常会更快用掉额度，具体消耗多少 token，要看模型和任务内容。

| 方式 | 按官方说明的用量 | 怎么省 |
| --- | --- | --- |
| 子代理 | 每个子代理各自发送请求 | 简单任务可指定 `model: haiku`，需要复用完整会话时可以用 fork |
| agent view | 十个后台会话同时运行，消耗额度的速度约是单个会话的十倍 | 只把能各自完成的任务分开运行 |
| Agent Teams | 队员都在 plan mode（先规划、暂不改文件）时，整个团队消耗的 token 约是单个普通会话的 7 倍 | 用 Sonnet，从小团队开始，完成后关闭队员 |
| 动态工作流 | 同一件事用工作流执行，可能比在主会话中处理消耗更多 token | 先选一个目录试跑，再到 `/workflows` 看各个 agent 的用量 |

默认情况下，工作流安排超过 25 个 agent，或者预计要用超过 150 万 token，进度栏就会显示 `Large workflow`。看到提示后，可以到 `/workflows` 自行决定是否停止。

开启 `/effort ultracode` 后，Claude 会在这个会话中自行判断哪些任务需要工作流。这时不会显示 `Large workflow` 提示，订阅额度也可能消耗得更快。回到日常任务时，可以用 `/effort ultracode off` 关闭。

## 第一次可以从测试日志入手

我建议先把一份测试日志交给子代理。在 Claude Code 里输入下面这句，主会话只会收到第一个失败的测试和报错位置。

```text
用子代理读 test.log，只汇报第一个失败的测试名称和报错的文件与行号
```

## 延伸阅读

- 了解 Claude Code 的其他配置如何分层。[Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)
- 手动创建 worktree，让各个会话在各自目录里改文件。[git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)
- 在同一个终端管理 Claude Code、Codex 等工具。[herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)
