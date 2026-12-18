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
    answer: "不会。agent 在后台的 server 里继续跑，再输入 herdr 就能接回。但 server 或电脑重启时，原来的程序都会结束，herdr 会恢复布局，装了集成才接得回原来的对话。"
  - question: "一定要装 herdr 的 agent skill 吗？"
    answer: "不一定。在 herdr 里，没装的 Claude Code 读完 herdr --help 也会操作 pane。我还是把它装在全局，因为在 herdr 外测试的那次，没装的 Claude Code 动了我正在用的 session。"
---

你可能是搜索 herdr 时点进其中一篇，读完才发现本站还有四篇，其中一篇讲的还是另一个程序。这五篇是我陆续写的，没有编号，每篇回答用 herdr 时遇到的一个问题。这篇导读整理各篇的重点，并按你的情况建议从哪篇读起。

> herdr 系列｜导读
>
> - 从头开始：[herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)
>
> 讲终端版的四篇都以 herdr [`0.9.5`](https://github.com/herdrdev/herdr/releases/tag/v0.9.5) 为准。我在 2026-12-18 确认，它仍是 GitHub 上最新的 release。桌面 App 那篇按 herdr-app `v0.1.15` 的官方文档写成。App 之后还有更新，操作以[官方 README](https://github.com/herdrdev/herdr-app) 为准。
{: .prompt-info }

## herdr 是什么

herdr 让你在同一个地方跑好几个 coding agent（会自己改文件、跑命令的 AI），并标出哪一个停下来在等你。它由 GitHub 上的 [herdrdev](https://github.com/herdrdev) 组织开发，以 Apache 2.0 许可证开源，可以免费使用。

按 README 的说法，herdr 不包装也不取代 agent，它管的是 agent 所在的终端。所以 Claude Code、Codex、OpenCode 这些你原来用的 agent，都能直接放进去。

herdr.dev 上有两个名字很像的程序：

- **Herdr TUI**：命令是 `herdr`，整个界面都在终端里。源码在 [herdrdev/herdr](https://github.com/herdrdev/herdr)，本站有四篇讲它。
- **Herdr 桌面 App**：程序名称是 herdr-app，有自己的窗口，由后台的 herdr-core 运行 agent。源码在 [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)，本站有一篇讲它。

按官方 FAQ，在其中一个启动的 agent，不会出现在另一个里。所以我建议挑一个当主力，我自己平时用的是 TUI。

## 适合谁、不适合谁

综合五篇的实测与看法，下面这几种情况，我会建议用 herdr：

- 同时跑两个以上的 agent，常漏看停下来等你允许的那一个。在比较文里，Claude Code 停在权限提示时，herdr 亮红点，Claude Squad 却亮绿点。
- 常离开座位或用 SSH 连远程机器，想关掉画面后让 agent 继续跑。
- 想让 Claude Code 自己开 pane 跑测试，或把审查交给另一个 agent。

下面这些情况，我觉得不一定要用：

- **只跑一两个 agent，切换起来还顺手**：我这时会直接用 tmux 搭配 git worktree。
- **最需要在工具里看 diff**：herdr 本身没有 diff，要靠第三方 plugin reviewr 补上。而装 reviewr 之前，得先读它的 build 脚本。

## 五篇按使用顺序排：先上手，再比较与扩展

两篇入门选一篇读就好，看你想在终端里用，还是用桌面窗口。后面三篇都用终端版实测。

![五篇分成四段：上手、比较、加功能、交给 agent](series-map.zh-CN.webp){: w="800" h="450" }
_两篇入门选一篇，后面三篇都建立在终端版上。_

### herdr 入门：在终端同时跑多个 AI，找出卡住的那个

第一次用终端版，从这篇开始。它带你走完一轮：

- 用 brew 或 mise 安装。
- 每个 worktree 开一个 workspace，在 pane 里启动 agent。
- 从侧栏找出卡住的 agent。
- 离开，再接回来。

读的时候留意两件事。通知默认是关的，agent 停下来时不会弹出提醒。herdr 没见过的提示画面也可能先显示成 idle，所以看到 idle 不代表可以直接点允许。

→ [herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)

### Herdr 桌面 App 入门：用 space 与标签页管理多个 AI

想用桌面窗口管理 agent，或想用手机查看，读这篇。它说明 space、标签页、pane 三层怎么分，以及关掉窗口后，agent 仍会在 herdr-core 里继续跑。

这篇按官方文档整理。有一点要先知道：App 的使用遥测默认开启，文中列了三种关法。

→ [Herdr 桌面 App 入门：用 space 与标签页管理多个 AI](/posts/herdr-app-desktop-manage-ai-agents/)

### herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较

还在挑工具，或想知道 herdr 少了什么，读这篇。我用 Claude Code 实测了三个工具，比的是这三件事：

- 标不标得出在等你允许的 agent。
- 后台进程停掉后，接不接得回原来的对话。
- 删除 session 时，留不留分支。

结果 Claude Squad 在 agent 等你允许时亮绿点，看起来像已经做完。删除 session 时，它还会删掉自己新建的分支。herdr 标得出谁在等你，但没有内置 diff，接回对话也要先装集成。

→ [herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较](/posts/herdr-vs-claude-squad/)

### herdr plugin 实测：reviewr 能审 diff，装之前先读脚本

想在 herdr 里审 agent 改了什么，读这篇。reviewr 会在你创建 worktree 时，自动打开在 agent 旁边。你在 diff 上写评论，按 `s` 就发回 Claude Code。

但安装预览只把 build 写成一行，这一行实际下载了 11.8 MB 的可执行文件，并链接到 `~/.local/bin`。卸载后，这个链接还留着。文末列了我装第三方 plugin 前会先看的几处。

→ [herdr plugin 实测：reviewr 能审 diff，装之前先读脚本](/posts/herdr-plugins/)

### herdr agent skill 实测：没装也开 pane，herdr 外这次才停手

想让 Claude Code 自己开 pane、跑测试、等另一个 agent 做完，读这篇。我比较了装与不装官方 skill。在 herdr 里，没装的 Claude Code 读完 `herdr --help` 也做得到。

差别出在 herdr 外。没装 skill 的那次，它分割了我平时用的 session 里的 pane。装了的那次停了下来，说自己不在 herdr 里。我因此把这份 skill 装在全局。

→ [herdr agent skill 实测：没装也开 pane，herdr 外这次才停手](/posts/herdr-agent-skill/)

## 按你的情况选起点

五篇不必按顺序读完。还没用过 herdr，先决定要在终端里还是桌面窗口用；已经在用，就看你想给它加什么。

```mermaid
flowchart LR
  A{用过 herdr 吗？} -->|还没| B{想怎么用？}
  B -->|在终端里| T[herdr 入门]
  B -->|用桌面窗口| D[桌面 App 入门]
  B -->|还在挑工具| C[三工具比较]
  A -->|用过| E{想加什么？}
  E -->|审 agent 的 diff| P[plugin 实测]
  E -->|让 agent 开 pane| S[agent skill 实测]
```

卡在某个细节的话，可以直接看这几节：

- 侧栏显示 idle，不确定能不能点允许：[herdr 入门](/posts/herdr-run-multiple-ai-agents/)的“idle 不代表可以批准”。
- 关掉终端或 SSH 断线后，想让 agent 继续跑：[herdr 入门](/posts/herdr-run-multiple-ai-agents/)的“步骤 6：离开，再接回来”。
- 重启后想接回原来的 Claude Code 对话：[herdr 入门](/posts/herdr-run-multiple-ai-agents/)的“步骤 4”，先装集成。
- 不想让桌面 App 发送使用统计：[桌面 App 入门](/posts/herdr-app-desktop-manage-ai-agents/)的“遥测默认开启，三种关法”。
- 已经装过 reviewr：[plugin 实测](/posts/herdr-plugins/)的“卸载后，链接和安装目录都还在”。

还拿不定主意，就从 herdr 入门开始。装好之后开两个 agent，让其中一个停在权限提示上，看侧栏是不是亮红点。

## 常见问题

**herdr 要付费吗？**

不用。Herdr TUI 和桌面 App 都可以免费使用，并以 Apache 2.0 许可证开源。

**Herdr TUI 和桌面 App 可以一起用吗？**

两个可以装在同一台电脑上，但不共用 agent。在其中一个启动的 agent，不会出现在另一个里。

**herdr 支持哪些 coding agent？**

按官方文档，支持 Claude Code、Codex、Cursor Agent CLI、GitHub Copilot CLI、OpenCode 等。完整列表在官方文档的 Agents 页。

**关掉终端，herdr 里的 agent 会停吗？**

不会。agent 在后台的 server 里继续跑，再输入 `herdr` 就能接回。但 server 或电脑重启时，原来的程序都会结束，herdr 会恢复布局，装了集成才接得回原来的对话。

**一定要装 herdr 的 agent skill 吗？**

不一定。在 herdr 里，没装的 Claude Code 读完 `herdr --help` 也会操作 pane。我还是把它装在全局，因为在 herdr 外测试的那次，没装的 Claude Code 动了我正在用的 session。

## 延伸阅读

- [git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)：让每个 agent 在自己的工作目录里改文件。
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：在 pane 里跑的 Claude Code 怎么设置。
- [Claude Code 子代理、Agent Teams、动态工作流怎么选](/posts/claude-code-subagents-agent-teams-workflows/)：不开多个 pane，让 Claude Code 自己分工的四种方式。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：装 plugin、skill 或 hook 之前要看什么。
- 官方资料：[herdr.dev](https://herdr.dev/)、[herdr 0.9.5 文档](https://herdr.dev/tui/docs/0.9.5/)、[herdrdev/herdr](https://github.com/herdrdev/herdr)、[herdrdev/herdr-app](https://github.com/herdrdev/herdr-app)。
