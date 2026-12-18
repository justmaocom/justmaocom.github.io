---
title: "herdr 系列导读：五篇各讲什么、该从哪篇读起"
description: "herdr 是在终端里同时管理多个 coding agent 的开源工具。本站五篇分别讲终端版、桌面 App、三个工具的比较、plugin 与 agent skill，这篇整理各篇重点，并按你的情况建议从哪篇读起。"
date: 2026-12-18 09:00:00 +0800
categories: [AI, 软件开发]
tags: [coding-agent, workflow, claude-code, codex, herdr]
media_subpath: /assets/img/posts/herdr-series-guide/
image:
  path: cover.zh-CN.webp
  alt: "五篇不必按顺序读：先挑终端版或桌面 App 上手，再按需要看比较、plugin 或 agent skill。"
mermaid: true
faq:
  - question: "herdr 要付费吗？"
    answer: "不用。Herdr TUI 和桌面 App 都可以免费使用，并以 Apache 2.0 许可证开源。"
  - question: "Herdr TUI 和桌面 App 可以一起用吗？"
    answer: "两个可以装在同一台电脑上，但不共用 agent。在其中一个启动的 agent，不会出现在另一个里。"
  - question: "herdr 支持哪些 coding agent？"
    answer: "按官方文档，支持 Claude Code、Codex、Cursor Agent CLI、GitHub Copilot CLI、OpenCode 等。完整列表在官方文档的 Agents 页。"
  - question: "关掉终端，herdr 里的 agent 会停吗？"
    answer: "不会。只要 herdr 的后台服务还在运行，重新输入 herdr 就能回到原来的会话。后台服务或电脑重启后，原来的进程会结束，herdr 会恢复布局，但要提前安装对应的集成才能恢复对话。"
  - question: "一定要装 herdr 的 agent skill 吗？"
    answer: "不一定。在 herdr 里，Claude Code 没装 skill，读完 herdr --help 也能打开窗格。我仍然选择全局安装，因为在 herdr 外没装 skill 的那次测试中，它拆分了我正在使用的会话里的窗格。"
---

搜 herdr 这个管理多个 AI agent 的工具时，你可能会点进本站五篇 herdr 文章中的任意一篇，但它不一定是最该先读的那篇。herdr 有终端版和桌面 App 两个程序，五篇里只有一篇讲桌面 App，另外四篇讲的都是终端版。这篇整理五篇各讲什么，再按你想怎么用 herdr，建议从哪篇读起。

> herdr 系列｜导读
>
> - 从头开始：[herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)
>
> 讲终端版的四篇都以 herdr [`0.9.5`](https://github.com/herdrdev/herdr/releases/tag/v0.9.5) 为准。我在 2026-12-18 确认，它仍是 GitHub 上最新的 release。桌面 App 那篇按 herdr-app `v0.1.15` 的官方文档写成。App 之后还有更新，操作以[官方 README](https://github.com/herdrdev/herdr-app) 为准。
{: .prompt-info }

## herdr 是什么

herdr 让你在同一个地方跑好几个 coding agent（会自己改文件、跑命令的 AI），并标出哪一个停下来在等你。它由 GitHub 上的 [herdrdev](https://github.com/herdrdev) 组织开发，以 Apache 2.0 许可证开源，可以免费使用。

根据 README，herdr 管理的是终端，不会封装或替换 agent，所以你可以像平时一样启动 Claude Code、Codex 或 OpenCode。

herdr.dev 上有两个名字很像的程序：

- **Herdr TUI**：也就是终端版，命令是 `herdr`，整个界面都在终端里。源码在 [herdrdev/herdr](https://github.com/herdrdev/herdr)，本站有四篇讲它。
- **Herdr 桌面 App**：程序名称是 herdr-app，有自己的窗口，由后台的 herdr-core 运行 agent。源码在 [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)，本站有一篇讲它。

根据官方 FAQ，两个程序不共用 agent，在一边启动的 agent，另一边看不到。所以我建议选一个作为主力，不然两边各开几个，又得来回切换才知道谁在等你。我平时用 Herdr TUI。

## 适合谁、不适合谁

遇到下面几种情况，我建议用 Herdr TUI：

- 同时跑多个 agent，经常没注意到有个 agent 正在等你批准写入文件。
- 经常通过 SSH 连接远程机器，希望关闭终端或断开 SSH 连接后，agent 还能继续运行。
- 想让 Claude Code 自己打开窗格（pane）跑测试，或把代码审查交给另一个 agent。

下面这些情况，我觉得不一定要用：

- **只跑一两个 agent，切换起来还顺手**：我这时会直接用 tmux 让 agent 在后台运行，再用 git worktree 给每个 agent 开一个工作目录。
- **主要想在工具里查看代码差异（diff）**：Herdr TUI 没有内置的 diff 视图，需要另装第三方插件 reviewr。我建议先读一下它安装时会执行的构建脚本，再决定装不装。

## 五篇分别讲什么

两篇入门教程选一篇就行，看你要用终端版还是桌面 App。如果还在挑终端工具，可以直接看对比测试。

![五篇分成四段：上手、比较、加功能、交给 agent](series-map.zh-CN.webp){: w="800" h="450" }

### herdr 入门：在终端同时跑多个 AI，找出卡住的那个

第一次用终端版，可以跟着教程走一遍：

- 用 brew 或 mise 安装。
- 为每个 worktree 创建一个工作区（workspace），在窗格里启动 agent。
- 从侧栏找出卡住的 agent。
- 离开界面，让 agent 在后台继续运行，之后再接回来。

读的时候留意两件事。通知默认关闭，agent 停下来时不会弹出提醒。

另外，herdr 没见过的提示界面，侧栏可能先显示为 idle（空闲），而不是 blocked（在等你回答）。所以看到 idle 也要先点进去看清楚，再决定要不要批准。

→ [herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)

### Herdr 桌面 App 入门：用 space 与标签页管理多个 AI

想用手机查看 agent，可以从这篇开始。手机 App 通过 SSH 连接 herdr-core，无法连接 Herdr TUI。

我根据官方文档介绍了 App 从大到小的三层：space 通常是一个 repo，标签页是其中一项工作，窗格是标签页里的一个终端。也说明了关闭窗口后，herdr-core 如何让 agent 继续运行。App 默认会发送使用统计数据，文中介绍了三种关闭方式。

→ [Herdr 桌面 App 入门：用 space 与标签页管理多个 AI](/posts/herdr-app-desktop-manage-ai-agents/)

### herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较

我用 Claude Code 对比了三个终端工具，主要看这三点：

- 能否识别正在等待写入权限的 agent？
- 后台进程停止后，能否恢复原来的对话？
- 删除会话时，是否保留分支？

| | herdr | Claude<br>Squad | AoE |
| --- | --- | --- | --- |
| 等你允许 | 红点 | 绿点 | Waiting |
| 恢复对话 | 要装集成 | 不能恢复 | 能恢复 |
| 删除会话 | 留分支 | 删分支 | 留分支 |

我让 Claude Code 停在写入文件的确认提示上，Claude Squad 显示的绿点和任务完成时一样，看不出 agent 在等我。Agent of Empires（AoE）会问你要不要给 Claude Code 安装 hook，也就是特定事件发生时自动执行的命令。我同意之后，AoE 会在预览区上方的信息栏显示 `Waiting`，但窗口太窄时这一栏不会出现。

herdr 的 Claude Code 集成也是一个 hook，会把对话 ID 发给 herdr，所以要提前安装，后台进程重启后才能恢复对话。Claude Squad 删掉的，是它为这个会话新建的分支。

→ [herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较](/posts/herdr-vs-claude-squad/)

### herdr plugin 实测：reviewr 能审 diff，装之前先读脚本

reviewr 是第三方插件，补上了 herdr 没有的 diff 视图。我用 herdr 创建 worktree 时，它自动在 agent 旁边打开。我在 diff 上写了评论，按 `s` 把评论粘贴到 Claude Code 的输入框里，还要再按 `Enter` 才会发送。

安装预览里，构建步骤只有一行 `bash herdr/install.sh`，没有展开脚本内容。但我确认安装后，这一行下载了 11.8 MB 的可执行文件，还在 `~/.local/bin` 里创建了符号链接。卸载后链接仍然存在，所以文末列出了我安装第三方插件前会检查的地方。

→ [herdr plugin 实测：reviewr 能审 diff，装之前先读脚本](/posts/herdr-plugins/)

### herdr agent skill 实测：没装也开 pane，herdr 外这次才停手

herdr 附带一份官方 skill，是教 agent 使用 herdr 命令的说明文件。Claude Code 需要安装它，才能自己打开窗格、跑测试、等 Codex 完成代码审查吗？在 herdr 的窗格里，没装 skill 的 Claude Code 读完 `herdr --help` 也都做到了。

接着我在 herdr 外的普通终端里启动 Claude Code，同样让它打开窗格，装和没装 skill 各测一次。没装的那次，它找到我日常使用、还开着的 herdr 会话，拆分了另一个项目的窗格。装了的那次，它停了下来，说自己不在 herdr 里。

所以我选择全局安装这个 skill，每个项目都能用。

→ [herdr agent skill 实测：没装也开 pane，herdr 外这次才停手](/posts/herdr-agent-skill/)

## 按你的情况选起点

```mermaid
flowchart LR
  A{想怎么用？} -->|桌面或手机| D[桌面 App 入门]
  A -->|还在选工具| C[三款工具对比]
  A -->|终端| B{想做什么？}
  B -->|安装或恢复对话| T[herdr 入门]
  B -->|审查代码改动| P[插件实测]
  B -->|让 agent 打开窗格| S[agent skill 实测]
```

遇到具体问题，可以直接跳到对应章节：

- [侧栏显示 idle，可以直接批准吗？](/posts/herdr-run-multiple-ai-agents/#idle-不代表可以批准)
- [关闭终端或 SSH 断开后，怎么重新连接到原来的会话？](/posts/herdr-run-multiple-ai-agents/#步骤-6离开再接回来)
- [想在重启后恢复 Claude Code 对话，需要提前安装什么？](/posts/herdr-run-multiple-ai-agents/#步骤-4在-pane-里启动-agent)
- [怎么用手机查看 agent？](/posts/herdr-app-desktop-manage-ai-agents/#用手机查看)
- [怎么关闭桌面 App 的使用统计？](/posts/herdr-app-desktop-manage-ai-agents/#遥测默认开启三种关法)
- [卸载 reviewr 后，还会留下哪些文件和链接？](/posts/herdr-plugins/#卸载后链接和安装目录都还在)

还没想好就从 herdr 入门开始。安装后启动两个 agent，让 Claude Code 停在请求写入文件的提示上，看看侧栏是否亮起红点。

## 常见问题

**herdr 要付费吗？**

不用。Herdr TUI 和桌面 App 都可以免费使用，并以 Apache 2.0 许可证开源。

**Herdr TUI 和桌面 App 可以一起用吗？**

两个可以装在同一台电脑上，但不共用 agent。在其中一个启动的 agent，不会出现在另一个里。

**herdr 支持哪些 coding agent？**

按官方文档，支持 Claude Code、Codex、Cursor Agent CLI、GitHub Copilot CLI、OpenCode 等。完整列表在官方文档的 Agents 页。

**关掉终端，herdr 里的 agent 会停吗？**

不会。只要 herdr 的后台服务还在运行，重新输入 `herdr` 就能回到原来的会话。后台服务或电脑重启后，原来的进程会结束，herdr 会恢复布局，但要提前安装对应的集成才能恢复对话。

**一定要装 herdr 的 agent skill 吗？**

不一定。在 herdr 里，Claude Code 没装 skill，读完 `herdr --help` 也能打开窗格。我仍然选择全局安装，因为在 herdr 外没装 skill 的那次测试中，它拆分了我正在使用的会话里的窗格。

## 延伸阅读

- [git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)：让每个 agent 在自己的工作目录里改文件。
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：在 pane 里跑的 Claude Code 怎么设置。
- [Claude Code 子代理、Agent Teams、动态工作流怎么选](/posts/claude-code-subagents-agent-teams-workflows/)：不开多个 pane，让 Claude Code 自己分工的四种方式。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：装 plugin、skill 或 hook 之前要看什么。
- 官方资料：[herdr.dev](https://herdr.dev/)、[herdr 0.9.5 文档](https://herdr.dev/tui/docs/0.9.5/)、[herdrdev/herdr](https://github.com/herdrdev/herdr)、[herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)。
