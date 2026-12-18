---
title: "herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较"
description: "我用 Claude Code 实测 herdr、Claude Squad 与 Agent of Empires：谁标得出在等你允许的 agent、关掉重开后接不接得回对话、删除时会不会连分支一起删。"
date: 2026-12-09 10:00:00 +0800
categories: [AI, 软件开发]
tags: [coding-agent, workflow, git, claude-code, herdr, comparison]
media_subpath: /assets/img/posts/herdr-vs-claude-squad/
image:
  path: cover.zh-CN.webp
  alt: "同时跑多个 AI 时，选管理工具要看三件事：标不标得出谁在等你、重开后接不接得回对话、删除时留不留分支。"
mermaid: true
---

同时跑好几个 coding agent（会自己改文件、跑命令的 AI）时，最容易漏掉的是停下来等你允许的那一个。我让 Claude Code 停在写入文件的确认提示上，herdr 亮起红点，Agent of Empires（AoE）显示 `Waiting`。Claude Squad 还是一个绿点，跟任务完成时没有区别。

我在同一台 Mac 上用 Claude Code 试了这三款工具。对照组是只用 tmux 和 Git worktree 手动管理：tmux 让终端程序在后台继续运行，worktree 是同一个仓库的另一个工作目录。

> herdr 系列
>
> - 上一篇：[herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)
> - 下一篇：[herdr plugin 实测：reviewr 能审 diff，装之前先读脚本](/posts/herdr-plugins/)
> - 系列导读：[五篇各讲什么、该从哪篇读起](/posts/herdr-series-guide/)
>
> 我在 2026 年 12 月 9 日用 Claude Code 2.1.340 在 macOS 上测试。工具都用 Homebrew 安装，版本是 herdr 0.9.5（终端版）、Claude Squad 1.0.20、AoE 1.26.0（GitHub 上已发布 1.27.0）和 tmux 3.8。
>
> 截图都是实际画面，只把项目文件夹的路径换成了 `~/code`。
{: .prompt-info }

## 三款工具差在状态、恢复对话和删除

| | herdr | Claude<br>Squad | AoE |
| --- | --- | --- | --- |
| worktree | 手动建 | 一律建 | 勾选才建 |
| 等你允许 | 红点 | 绿点 | Waiting |
| 重开后 | 要装集成 | 不能恢复 | 能恢复 |
| 看 diff | 无 | 有 | 有 |
| 删除 | 留分支 | 删分支 | 留分支 |

“重开后”指后台进程全部停掉之后，再打开工具能不能恢复原来的对话。“看 diff”指能不能在工具里直接看文件改了哪些地方。

herdr 要先装它的 Claude Code 集成才能恢复，没装就恢复不了。Claude Squad 不能恢复，重开后是一段新对话。

AoE 在我同意它安装 hook 之后能恢复。Hook 是 Claude Code 在特定事件发生时自动执行的命令。

## 三款工具都能用 Homebrew 安装

```bash
brew install herdr
brew install claude-squad
brew install aoe
```

- **herdr** 只有一个可执行文件，由它自己管理终端。
- **Claude Squad** 的 README 建议为 `claude-squad` 建一个名为 `cs` 的软链接。[Codex Security](/posts/codex-security-cs-scan-repo/) 的命令也叫 `cs`，两个都装的话，我建议直接用完整的命令名 `claude-squad`。
- **AoE** 会一并安装 tmux、`libgit2` 和 `openssl@4`。首次启动有六步引导，其中一步会询问是否发送匿名使用数据，默认不发送。根据 README 的说明，`aoe serve` 可以启动 Web 面板，在浏览器里查看 agent 的状态。

和 herdr 不同，Claude Squad 和 AoE 都靠 tmux 让 agent 在后台继续运行。

三款工具都不只支持 Claude Code：Claude Squad 用 `-p` 指定启动哪个程序，`aoe agents` 可以列出 AoE 支持的 agent。

## Claude Squad 每次都建 worktree，AoE 要自己勾选

我会给每个 agent 单独建一个 worktree，免得两个 agent 同时改同一份文件。三款工具的创建方式和默认路径各不相同：

- **herdr** 需要手动建，可以运行命令，也可以按 `prefix+shift+g`。默认路径是 `~/.herdr/worktrees/<repo>/<分支>`。
- **Claude Squad** 按 `n` 并输入名称，就会在 `~/.claude-squad/worktrees/` 下创建 worktree。新分支默认带系统用户名前缀，比如 `alice/login-page`。要改前缀，可以调整 `~/.claude-squad/config.json` 里的 `branch_prefix`。
- **AoE** 按 `n` 打开的新建会话窗口里，`Worktree` 默认不勾选。勾选后，AoE 才会在仓库旁边的 `<repo>-worktrees/<分支>` 创建工作目录。

![AoE 的新建会话窗口默认不勾选 Worktree](aoe-new-session.webp){: w="819" h="592" }

用 herdr 的话，可以在仓库里运行下面这条命令。

```bash
herdr worktree create --branch login-page
```

## 等你允许时，Claude Squad 看起来像已经做完

我让 Claude Code 创建一个文件，分别记下两个时刻各工具显示的状态：等我允许写入时，以及写完文件以后。

| 工具 | 等你允许 | 写完以后 |
| --- | --- | --- |
| herdr | `blocked` | `done` |
| Claude Squad | 绿点 `Ready` | 绿点 `Ready` |
| AoE | `Waiting` | `Idle` |

- **herdr** 没装集成也能识别这条提示，侧栏会亮红点。
- **Claude Squad** 在两种情况下都亮绿点。切到 `Preview` 看终端内容，才能分清它是在等你还是已经做完了。
- **AoE** 在我同意它安装 Claude Code hook 之后，会在预览区上方的信息栏显示 `Waiting`。窗口太窄时，这一栏不会出现。

![herdr 的侧栏亮起红点，Claude Code 正在等你允许写入](herdr-blocked.webp){: w="999" h="650" }

![Claude Squad 中在等你允许的 login-page 和已经完成的 docs-update 都显示绿点](claude-squad-ready.webp){: w="999" h="670" }

![AoE 的预览区上方显示 Waiting，Claude Code 正在等你允许写入](aoe-waiting.webp){: w="1143" h="670" }

herdr 和 AoE 也各漏掉了一条不同的提示。Claude Code 询问是否切换到 auto mode 时，herdr 显示 `idle`。询问是否启用项目的 MCP server 时，AoE 也显示 `Idle`。

[herdr 的 Agents 文档](https://herdr.dev/tui/docs/0.9.5/agents/)里提到，工具碰到识别不了的提示时可能会显示 `idle`。所以不管用哪款工具，看到 idle 都先切进去看看 Claude Code 在等什么。

## 信任提示：三款工具都留给你回答

Claude Code 第一次在测试仓库启动时，会询问是否信任当前目录，默认选中 `No, exit`。在我的测试中，三款工具都等我自己回答。

- **herdr** 在侧栏亮红点，状态是 `blocked`。
- **Claude Squad** 还是绿点 `Ready`，和做完时看不出区别。这次测的是带有 `.mcp.json`（项目的 MCP server 配置）的仓库。
- **AoE** 用的是同一个仓库。它先弹出自己的 `Repository Trust` 窗口，列出 `.mcp.json` 中的服务器。无论我选 `Trust & Use` 还是 `Skip`，Claude Code 的信任提示都照样出现，AoE 显示 `Waiting`。

信任目录之后会加载哪些项目配置，可以参考[打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)。

## herdr 和 AoE 会在 Claude Code 设置里加 hook

herdr 用 hook 记录对话 ID，AoE 用 hook 上报状态。在我的测试中，两款工具安装 hook 时都会修改 `~/.claude/settings.json`，Claude Squad 没有改这个文件。

herdr 的 Claude Code 集成需要手动安装。

```bash
herdr integration install claude
```

安装时，herdr 会把 `herdr-agent-state.sh` 放进 `~/.claude/hooks/`，再注册一个 `SessionStart` hook。在 herdr 的窗格（pane）里启动 Claude Code 后，脚本会把对话 ID 发给 herdr，供它下次恢复对话。

AoE 首次创建 agent 会话时会弹出 `Agent Hooks` 确认窗口，列出要修改的文件和 hook 事件。窗口里也有说明，这些 hook 只在 AoE 启动的会话中生效。

我点击 `Accept` 后，AoE 为八种事件添加了 hook，其中包括 `PreToolUse`、`Notification` 和 `Stop`。它把上报的状态写到 `/tmp/aoe-hooks-<uid>/` 下。

hook 里的命令会由 Claude Code 自动运行，要注意的地方和第三方插件一样，所以我建议装之前先看一下工具要改哪些设置。可以参考[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)。

## 后台进程停掉后：AoE 恢复对话，Claude Squad 另开新对话

只退出界面的话，三款工具里的 agent 都会继续运行。为模拟重启，我先让 Claude Code 记住一个暗号，再停掉各工具用到的后台进程或 tmux 会话。重新打开工具后，我再问 Claude Code 之前的暗号是什么。

| 工具 | 能否说出暗号 |
| --- | --- |
| herdr，未安装集成 | 否 |
| herdr，已安装集成 | 是 |
| Claude Squad | 否 |
| AoE，已安装 hook | 是 |

- **herdr** 在我运行 `herdr server stop` 再重新打开之后，工作区（workspace）和窗格的布局都恢复了。装过集成时，herdr 会在窗格中运行 `claude --resume <session ID>`，回到之前的对话；没装集成时，窗格里就没有 Claude Code。整台电脑重启后会保留哪些信息，可参考 herdr 的 [Session state 文档](https://herdr.dev/tui/docs/0.9.5/session-state/)。
- **Claude Squad** 的 tmux 会话被停掉后，再打开工具会显示 `Paused`。根据[源码注释](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/session/instance.go#L249-L251)，这是因为 tmux 会话没了，worktree 和分支还在。按 `r` 会重建 tmux 会话，但 Claude Code 会另开一段对话。
- **AoE** 这边，我停了后台服务和 tmux，也清掉了 `/tmp/aoe-hooks-<uid>/`。重新打开 AoE 后，它重建了会话，Claude Code 接着之前的对话往下聊。

## Claude Squad 和 AoE 都能直接看 diff

- **Claude Squad** 的 `Diff` 标签页显示 worktree 里的改动，会话列表还会显示增减的行数。按 `c` 会把改动提交到分支、暂停会话，再移除 worktree。分支名会被复制到剪贴板，覆盖你原来复制的内容。
- **AoE** 按 `D` 可以打开 diff，左边列出有改动的文件，右边显示与基准分支的差异。
- **herdr** 没有内置 diff 或提交功能。我会在当前工作区另开一个窗格，用 Git 看改动。第三方 plugin reviewr 补上了 diff，装之前要注意的地方见 [herdr plugin 实测](/posts/herdr-plugins/)。

## 删除 Claude Squad 会话也会删掉它新建的分支

| 工具 | worktree | 分支 |
| --- | --- | --- |
| herdr | 删除 | 保留 |
| Claude Squad | 删除 | 删除 |
| AoE | 移入回收站 | 保留 |

- **herdr** 的 `herdr worktree remove` 遇到还有未提交改动的 worktree 会拒绝，加 `--force` 才会强制移除。
- **Claude Squad** 按 `D` 后只会问 `Kill session '<名称>'?`。按 `y` 确认后，它会强制移除 worktree，并删掉为这次会话建的分支。[清理 worktree 的源码](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/session/git/worktree_ops.go#L115-L139)用的是 `git worktree remove -f` 和 `git branch -D`，只有会话开始前就存在的分支会保留。
- **AoE** 按 `d` 会将会话移入回收站，并把 worktree 移到 `<repo>-worktrees/.aoe-trash/` 下锁定。分支和未提交的文件都会保留，在回收站里按 `z` 就能恢复。永久删除时，默认只勾选 `Delete worktree`。

![Claude Squad 按 D 后的确认窗口只询问是否终止 login-page](claude-squad-kill.webp){: w="567" h="299" }

![AoE 的永久删除窗口默认勾选 Delete worktree，未勾选 Delete branch](aoe-delete.webp){: w="594" h="377" }

我试过先按 `c` 提交改动，再按 `D` 删除会话。操作结束后，已经没有分支指向那条提交。

分支只是指向某条提交的名字，删掉分支只是少了一个能找到提交的名字，提交本身还在。所以只要 Git 还没清理掉那条提交，就有机会找回来。

在仓库里运行 `git fsck --lost-found`，输出中的 `dangling commit` 就是没有分支指向的提交。确认要救哪一条后，把 `git branch rescue <commit>` 里的 `<commit>` 换成它的 SHA，就会多出一个叫 `rescue` 的分支指向它。

```bash
git fsck --lost-found
git branch rescue <commit>
```

如果还没提交就按 `D`，worktree 里的改动不在任何提交里，这个办法也找不回来。所以更省事的是提前预防：我建议先提交，再给要保留的提交另建一个分支。我用下面的命令建了 `keep` 分支再按 `D`，Claude Squad 的分支删掉后，`keep` 仍然指向同一条提交。

```bash
git branch keep <Claude Squad 的分支>
```

## 只用 tmux：能恢复对话，但看不出谁在等你

不装任何工具也能做到一半。在仓库里创建 worktree，再用 tmux 启动 Claude Code。想看 agent 在做什么时，连接到对应的 tmux 会话就行。

```bash
git worktree add -b login-page ../demo-app-login-page
tmux new-session -d -s login-page -c ../demo-app-login-page claude
tmux attach -t login-page
```

如果 tmux 会话已经结束，回到原来的 worktree 执行下面的命令，就能打开这个目录下最近的一次对话。我再问暗号时，Claude Code 还能答出来。参数说明见 Claude Code 的 [CLI 文档](https://code.claude.com/docs/en/cli-reference)。

```bash
claude --continue
```

缺的是状态。要找出哪个 agent 在等你，还得挨个切换会话查看。

## 我会怎么选

```mermaid
flowchart TD
  A{手动管理够用吗？} -->|够用| T["tmux + worktree"]
  A -->|不够用| B{最需要哪个功能？}
  B -->|看谁在等回复| H[herdr]
  B -->|恢复对话| R{能安装 hook 吗？}
  R -->|能| H
  R -->|不能| T
  B -->|恢复已删除的会话| E[AoE]
  B -->|内置 diff| C{能安装 hook 吗？}
  C -->|能| E
  C -->|不能| S[Claude Squad]
```

我平时用 herdr，因为它不用装 hook 就能标出谁在等我回复。如果只跑一两个 agent，来回切换还算方便，我会直接用 tmux。用 Claude Squad 的话，按 `D` 之前我会先给要保留的提交建个分支。

## 延伸阅读

- [herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)
- [Herdr 桌面 App 入门：用 space 与标签页管理多个 AI](/posts/herdr-app-desktop-manage-ai-agents/)
- [git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)
- [Claude Code 子代理、Agent Teams、动态工作流怎么选](/posts/claude-code-subagents-agent-teams-workflows/)
- 官方资料见 [herdr 0.9.5 文档](https://herdr.dev/tui/docs/0.9.5/)、[Claude Squad README（v1.0.20）](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/README.md)和 [AoE README（v1.26.0）](https://github.com/agent-of-empires/agent-of-empires/blob/v1.26.0/README.md)。
