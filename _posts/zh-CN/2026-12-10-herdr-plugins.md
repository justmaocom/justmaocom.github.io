---
title: "herdr plugin 实测：reviewr 能审 diff，装之前先读脚本"
description: "我用 herdr 0.9.5 实测 reviewr plugin：创建 worktree 时它自动打开在 Claude Code 旁边，评论按 s 就发回去。安装预览只把 build 写成一行，这一行却下载 11.8 MB 可执行文件并链接到 ~/.local/bin，卸载后链接还在。"
date: 2026-12-10 14:00:00 +0800
categories: [AI, 软件开发]
tags: [coding-agent, workflow, claude-code, herdr, code-review, supply-chain-security]
media_subpath: /assets/img/posts/herdr-plugins/
image:
  path: cover.zh-CN.webp
  alt: "herdr plugin 的安装预览只把 build 写成一行，装之前要自己读脚本，卸载后还要手动删掉留下的链接。"
mermaid: true
---

herdr 的 plugin 安装预览，把 reviewr（在 agent 旁边看文件改动的 plugin）的 build 写成一行 `bash herdr/install.sh`。我回答 `y` 之后，这一行下载了 11.8 MB 的可执行文件，还链接到 `~/.local/bin`，终端却只打印出两行，没提到下载和链接。卸载后，这个链接还留着。

reviewr 补上了[上一篇比较](/posts/herdr-vs-claude-squad/)提到 herdr 没有的 diff，也就是在工具里直接看文件改了哪些地方。agent 改完文件，你在 diff 上写评论，按 `s` 就发回 agent 的输入框。但装之前，要自己读预览没有展开的 build 脚本。

> herdr 系列
>
> - 上一篇：[herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较](/posts/herdr-vs-claude-squad/)
> - 下一篇：[herdr agent skill 实测：没装也开 pane，herdr 外这次才停手](/posts/herdr-agent-skill/)
> - 系列导读：[五篇各讲什么、该从哪篇读起](/posts/herdr-series-guide/)
>
> 我在 2026 年 12 月 10 日于 macOS 测试。版本是 herdr 0.9.5、reviewr 0.52.2（commit `bb71050`）和 Claude Code 2.1.341。herdr-auto-title 0.26.1 只运行到安装预览这一步，回答了 `n`。
>
> 截图是把终端的文字和颜色抓取下来转成的图片，字体和配色可能和你的不同，Claude Code 顶部信息里去掉了订阅方案名称。贴出的输出把主目录换成 `~`。
{: .prompt-info }

## plugin 以你的身份运行，herdr 不审查也不放进沙箱

herdr 的 plugin 是一个放了 `herdr-plugin.toml` 的目录，通常是一个 GitHub repo。这份 manifest（plugin 的配置文件）声明要运行哪些命令，以及什么时候运行。下表的 server 指 herdr 在后台运行的主程序。

| 区块 | 什么时候运行 |
| --- | --- |
| `build` | 安装时 |
| `startup` | 每次 server 启动 |
| `events` | 事件发生时 |
| `actions` | 你触发时 |
| `panes` | 开窗格时 |
| `link_handlers` | Ctrl 点链接时 |

根据[官方文档](https://herdr.dev/tui/docs/0.9.5/plugins/)，这些命令以你的用户身份运行，继承你的环境变量，也能调用完整的 herdr CLI。herdr 会检查 manifest 的格式，但不审查 plugin 的代码，也不放进沙箱（限制程序能碰哪些文件的隔离环境）。装一次就对你所有的 herdr session 生效。

## plugin 市场是自动索引，上架不代表有人看过

[herdr.dev/plugins](https://herdr.dev/plugins/) 会列出加了 `herdr-plugin` 这个 GitHub topic 的公开 repo，条件是默认分支有读得懂的 manifest。根据 [Marketplace 文档](https://herdr.dev/tui/docs/0.9.5/marketplace/)，列表每 30 分钟自动更新，没有人审查，fork 和已归档的 repo 不会列出。

卡片上的 star 数、语言和最后更新时间都来自 GitHub，看不出 plugin 会运行哪些命令。要知道这一点，得看安装预览。

## 安装预览列出每一条命令，但不展开脚本

`herdr plugin install` 只接受 GitHub 的 `owner/repo` 写法。我用 `--ref` 把版本锁定在一个 commit 上：

```bash
herdr plugin install persiyanov/herdr-reviewr --ref bb71050caa5d3a0b1a414527783eb7a772447f9f
```

在交互式终端里，herdr 会先拉取 repo、读 manifest，列出预览后才问你要不要装。

![reviewr 的安装预览列出 3 个 action、2 个事件、1 个窗格和 build 命令](install-preview.webp){: w="962" h="552" }

预览上半部分是各区块的数量，下半部分逐条列出命令。`startup commands: 0` 表示 reviewr 不会在 server 启动时自己运行。

我先回答 `n`，看拒绝后会留下什么。`herdr plugin list` 仍是 `No plugins installed.`，`~/.local/bin` 也没有多出东西。herdr 只在 `~/.config/herdr/plugins/.locks/` 留下一个空的 lock 文件。

预览的问题在 build 那一行。它只写 `bash herdr/install.sh`，脚本会做什么要自己去 repo 读。

## reviewr 的 build 下载 11.8 MB 可执行文件，链接到 ~/.local/bin

我读了这个 commit 的 [install.sh](https://github.com/persiyanov/herdr-reviewr/blob/bb71050caa5d3a0b1a414527783eb7a772447f9f/herdr/install.sh)。它从 manifest 读出版本号，到同名的 GitHub Release 下载编译好的可执行文件和 `.sha256`（核对文件用的哈希值，也叫 checksum）。比对过哈希值后，它把可执行文件放进 plugin 的 `bin/`，再在两个地方创建 `herdr-reviewr` 链接：

- `~/.local/state/herdr/plugins/persiyanov.reviewr/bin/`
- `~/.local/bin/`，只在这个目录已经存在时

README 的 Layouts 一节提到这两个路径，让你在 herdr 的布局设置里直接用 `herdr-reviewr` 打开窗格。

回答 `y` 后，终端只打印出这两行：

```text
Installed persiyanov.reviewr from persiyanov/herdr-reviewr.
Config: ~/.config/herdr/plugins/config/persiyanov.reviewr
```

我另外下载了 v0.52.2 的 macOS arm64 压缩包，里面的可执行文件和装好的那份 SHA-256 相同。要自己比对，可以这样做：

```bash
gh release download v0.52.2 -R persiyanov/herdr-reviewr -p 'herdr-reviewr-aarch64-apple-darwin.tar.gz'
tar -xzf herdr-reviewr-aarch64-apple-darwin.tar.gz
shasum -a 256 herdr-reviewr ~/.local/state/herdr/plugins/persiyanov.reviewr/bin/herdr-reviewr
```

`v0.52.2` 这个 tag 指向的，正是我锁定的 `bb71050`。不过可执行文件是预先编译好、下载来的，安装时没有在你的电脑上从源代码编译。

所以我认为，你读过脚本之后，信任的仍是 release 上的那个文件。`--ref` 锁定的是 manifest 和脚本，可执行文件则是下载当时 release 上的那一份。

checksum 只能证明下载过程没有损坏，不能证明 release 本身没被换过。可执行文件和 checksum 放在同一个 release，有人换掉可执行文件时，也可以把 checksum 一起换掉。

装好之后，`herdr plugin list` 会在来源后面标出 `@bb71050…`。根据官方文档，`herdr plugin update` 会重新拉取安装时记下的 ref，所以锁定在 commit 上时，manifest 和脚本不会被换成新版。reviewr 的 README 则建议用先卸载再安装的方式更新。

## 创建 worktree 时，reviewr 自动打开在 agent 旁边

接着，我在测试 repo 里创建了一个 worktree（同一个 repo 的另一个工作目录）：

```bash
herdr worktree create --branch try-reviewr
```

herdr 打开新的 workspace，reviewr 自己出现在右边，触发它的是 manifest 里的 `worktree.created` 事件。因为还没有改动，界面显示 `no diff`。

![创建 worktree 后，reviewr 自动打开在新 workspace 的右侧](auto-open.webp){: w="1370" h="372" }

根据 README，reviewr 的配置文件是 `~/.config/herdr/plugins/config/persiyanov.reviewr/config.toml`。在里面写上 `auto_open = false`，就不会自动打开。要自己开关，可以从 CLI 触发 action：

```bash
herdr plugin action invoke toggle --plugin persiyanov.reviewr
```

reviewr 开着时，这行会把它关掉。把 `toggle` 换成 `open` 再运行，它又打开了。

## 在 diff 上写评论，按 s 发进 Claude Code

我请左边的 Claude Code 在 `calc.py` 加一个 `sub(a, b)`。改完后，reviewr 的 `Changes` 标签页列出新增的 4 行，接着按下面的步骤写评论：

1. 按 `Tab` 切到 diff。
2. 按 `v`，再按 `j` 选中要评论的行。
3. 按 `c` 输入评论，按 `Enter` 保存。
4. 按 `s` 发送。

![reviewr 在 calc.py 第 5 到 6 行保存了一条还没发送的评论](comment.webp){: w="1370" h="527" }

按 `s` 之后，评论粘贴进 Claude Code 的输入框，显示成 `[Pasted text #1 +5 lines]`，不会自己发送。我按 `Enter` 发送，Claude Code 收到的内容是：

```text
Worktree: ~/.herdr/worktrees/plugin-demo/try-reviewr

calc.py:5-6
+def sub(a, b):
+    return a - b
Add a docstring and a test for sub.
```

Claude Code 补上 docstring，也新增了 `test_calc.py`。这时按 `t` 切到 `last turn`，reviewr 只列出这一轮的改动，第一轮加的 `sub` 不算在内。

![last turn 范围只列出这一轮新增的 docstring 和 test_calc.py](last-turn.webp){: w="615" h="331" }

## log 记下事件和 action，不记 build

plugin 运行过哪些命令，可以用这行查：

```bash
herdr plugin log list --plugin persiyanov.reviewr
```

刚装好时这份 log 是空的，所以 build 做了什么，在这里也查不到。测完后它有三条：事件触发的 `auto-open`，以及我触发的 `toggle` 和 `open`。每条都记了命令、exit code、开始和结束时间，以及 stdout 与 stderr。

## 卸载后，链接和安装目录都还在

```bash
herdr plugin uninstall persiyanov.reviewr
```

终端输出 `Uninstalled persiyanov.reviewr.`，`herdr plugin list` 也回到 `No plugins installed.`。但下面这些都还在：

- `~/.local/bin/herdr-reviewr` 链接，仍指向安装目录里的可执行文件。
- `~/.local/state/herdr/plugins/persiyanov.reviewr/` 里的链接。
- `~/.config/herdr/plugins/github-installations/` 下面的安装目录。
- `~/.config/herdr/plugins/config/persiyanov.reviewr/` 配置目录。

根据官方文档，卸载会保留安装目录，让还在跑的 plugin 做完。等所有用过它的 herdr server 都结束，下一次安装、更新或 server 启动时才会清掉。我平常在用的 herdr server 还锁着这个目录，所以测完时它还在。

配置和 state 目录则是有意保留的，重装时会沿用。

两个链接是 reviewr 的脚本创建的，herdr 卸载时不会处理。所以安装目录清掉之后，`~/.local/bin/herdr-reviewr` 会指向不存在的文件。要完全移除，自己删掉这三处：

```bash
rm ~/.local/bin/herdr-reviewr
rm -r ~/.local/state/herdr/plugins/persiyanov.reviewr
rm -r ~/.config/herdr/plugins/config/persiyanov.reviewr
```

## 有 startup 的 plugin，每次 server 启动都会运行

reviewr 只在事件发生或你触发时运行。herdr-auto-title 不一样，它的预览多了两行 startup，一行给 macOS 和 Linux，一行给 Windows。

![herdr-auto-title 的安装预览列出 2 条 startup 命令](auto-title-preview.webp){: w="962" h="482" }

根据官方文档，startup 命令在每次 server 启动、session 恢复之后运行，文档把它定位成跑完就结束的初始化命令。auto-title 的 [manifest 注释](https://github.com/kryptamine/herdr-auto-title/blob/32bd1b8c571b97e73287eb3c341823cfc6a826df/herdr-plugin.toml)则写明，它启动的程序会自己持续运行。

它的 build 和 reviewr 也不同。根据它的 [install.sh](https://github.com/kryptamine/herdr-auto-title/blob/32bd1b8c571b97e73287eb3c341823cfc6a826df/scripts/install.sh)，只有 checkout 正好是 release 那个 commit 时，才下载编译好的可执行文件。所以用 `--ref` 锁定在其他 commit 上时，它会用 Go 1.27 以上，从那个 commit 的源代码编译。

预览第一行的 id `herdr.auto-title` 是 manifest 自己填的，开头不必是 repo 所有者的名字。这个 plugin 其实放在 `kryptamine/herdr-auto-title`，写在 `source` 那一行，id 却以 `herdr` 开头。所以要看 plugin 从哪里来，看 `source`，不要看 id。

## 我装第三方 herdr plugin 前会看这几处

```mermaid
flowchart TD
  P[预览时先回答 n] --> S{有 startup 或事件？}
  S -->|有| R[读它自动跑什么]
  S -->|没有| B[读 build 脚本]
  R --> B
  B --> Q{看得懂它做什么？}
  Q -->|看得懂| I["用 --ref 锁定 commit 安装"]
  Q -->|看不懂| N[不装]
  class I pass
  class N fail
```

startup 和事件不用你按任何键就会运行，build 在预览里却只有一行，所以这两处最值得多花几分钟。如果你已经装过 reviewr，可以先看看 `~/.local/bin` 里有没有 `herdr-reviewr`，卸载时连它一起删。

## 延伸阅读

- [herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)
- [herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较](/posts/herdr-vs-claude-squad/)
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)
- [git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)
- 官方文档见 herdr 0.9.5 的 [Plugins](https://herdr.dev/tui/docs/0.9.5/plugins/) 与 [Marketplace](https://herdr.dev/tui/docs/0.9.5/marketplace/)，以及 [reviewr README（commit bb71050）](https://github.com/persiyanov/herdr-reviewr/blob/bb71050caa5d3a0b1a414527783eb7a772447f9f/README.md)。
