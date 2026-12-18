---
title: "herdr agent skill 实测：没装也开 pane，herdr 外这次才停手"
description: "我用 herdr 0.9.5 和 Claude Code 2.1.348 比较装与不装官方 skill。在 herdr 里，没装的 Claude Code 读完 --help 也会开 pane、等 Codex 审完；在 herdr 外，没装的那次分割了我正在用的 session，装了的那次停了下来。"
date: 2026-12-16 14:00:00 +0800
categories: [AI, 软件开发]
tags: [coding-agent, workflow, claude-code, codex, herdr, agent-skills]
media_subpath: /assets/img/posts/herdr-agent-skill/
image:
  path: cover.zh-CN.webp
  alt: "herdr 里 skill 只省下读说明的步骤；herdr 外，这次装了 skill 才停手。"
mermaid: true
---

装了 herdr 的官方 skill，Claude Code 才会自己开 pane、跑测试、等另一个 agent 吗？我拿掉 skill 再让它做一次，它读完 `herdr --help` 也全做到了。

差别出在 herdr 外面。没装 skill 的那次，它分割了我平常用的 herdr session 里的 pane。装了 skill，它就停下来，说自己不在 herdr 里。

> herdr 系列
>
> - 上一篇：[herdr plugin 实测：reviewr 能审 diff，装之前先读脚本](/posts/herdr-plugins/)
> - 下一篇：这是系列的最后一篇
> - 系列导读：[五篇各讲什么、该从哪篇读起](/posts/herdr-series-guide/)
>
> 我在 2026 年 12 月 16 日于 macOS 测试。版本是 herdr 0.9.5、Claude Code 2.1.348、Codex CLI 0.178.0。Claude Code 用 Opus 5.5 和默认的 auto mode，不加载我自己的 plugin、hooks 与权限规则。
>
> 截图是把终端的文字和颜色抓取下来转成的图片，字体和配色可能和你的不同。Claude Code 的输入建议与 Codex 的用量栏已经遮掉，截图和贴出的输出都把主目录换成 `~`。
>
> 本文的三张终端截图译自繁体中文原文，Claude Code 的回复由我翻译成简体中文后重新绘制；命令、程序输出和 Codex 原本就是英文的回复保持原样。
{: .prompt-info }

## herdr skill 是一份教 agent 下 herdr 命令的说明文件

herdr 是在终端里管理多个工作区（workspace）和分屏（pane）的工具，这些都放在后台运行的 session 里。还没装的话，先按 [herdr 入门](/posts/herdr-run-multiple-ai-agents/) 装好。

skill 是给 agent 读的 Markdown 说明文件，Claude Code 判断用得上时才加载全文。herdr 的可执行文件附了一份，这行会打印出和你安装的版本相符的内容：

```bash
herdr --skill
```

0.9.5 这份有 214 行，和测试当天 herdr repo 主分支上的版本相同。重点有四个：

- 执行任何命令前，先确认 `HERDR_ENV` 是 `1`，也就是自己在 herdr 管理的 pane 里。不是就停下来。
- 一般程序用 `pane` 命令，coding agent 用 `agent` 命令。后者看得懂 `idle`、`working`、`blocked`、`done` 这些状态。
- 开 pane 时加 `--no-focus`，不抢走用户的焦点。ID 从命令返回的 JSON 读，不要自己猜。
- 不关掉不是自己开的 pane，也不从 herdr 外操作 session。

SKILL.md 开头的 description 字段，决定 agent 什么时候用这份 skill。这份写着，只在用户明确提到 Herdr，或要求用 Herdr 控制 pane、其他 agent 时才用。如果只是工作适合开后台终端，不算。

## 示例 repo：三个测试，有一个会失败

我准备了一个小 repo。`parse_duration` 把 `1h30m` 这类字符串换成秒数，但没处理不带单位的数字，所以 `"90"` 会返回 0。

`duration.py`：

```python
UNITS = {"h": 3600, "m": 60, "s": 1}


def parse_duration(text):
    """Convert strings like "1h30m" or "45s" to seconds."""
    total = 0
    number = ""
    for ch in text:
        if ch.isdigit():
            number += ch
        else:
            total += int(number) * UNITS[ch]
            number = ""
    return total
```

`test_duration.py`：

```python
import unittest

from duration import parse_duration


class ParseDurationTest(unittest.TestCase):
    def test_seconds(self):
        self.assertEqual(parse_duration("45s"), 45)

    def test_hours_and_minutes(self):
        self.assertEqual(parse_duration("1h30m"), 5400)

    def test_plain_number_is_seconds(self):
        self.assertEqual(parse_duration("90"), 90)


if __name__ == "__main__":
    unittest.main()
```

两个文件放在同一个文件夹。后面要请 Codex 审 `git diff`，所以先建立 git repo，再跑一次测试：

```bash
git init && git add -A && git commit -m init
python3 -m unittest
```

最后一行是 `FAILED (failures=1)`，失败的是 `test_plain_number_is_seconds`。

## 先把 skill 只装进示例 repo

官方文档用 `npx skills add` 安装，加 `-g` 是全局。测试时我不想影响其他项目，所以去掉 `-g`，只装进这个 repo。在 repo 根目录用 skills CLI 1.11.0 执行这行，`-a claude-code` 表示只装给 Claude Code：

```bash
npx skills add herdrdev/herdr --skill herdr -a claude-code -y
```

CLI 把 skill 复制到 `.claude/skills/herdr/SKILL.md`。它也在 repo 根目录写了一份 `skills-lock.json`，记下安装的 commit。`-a`、`-y` 的作用和安装前怎么审查，见 [npx skills add 教程](/posts/npx-skills-add-install-review/)。

skill 要在 herdr 的 pane 里才用得上。先在 repo 根目录运行 `herdr`，再在它打开的 pane 里启动 Claude Code：

```bash
herdr
claude
```

后面比较的两组是：装了 skill 和没装 skill。要拿掉 skill，把 `.claude/skills` 文件夹和 `skills-lock.json` 移出 repo，再重开 Claude Code。

## 在 herdr 里，skill 只省下读 --help 的步骤

我在 Claude Code 输入这句：

```text
用 herdr 在右边开一个 pane 跑 python3 -m unittest，不要切走我的焦点，等跑完告诉我哪个测试失败。
```

装了 skill 的 Claude Code 先加载 skill，接着只执行了两行命令：

```bash
test "${HERDR_ENV:-}" = 1 && echo ok; herdr pane split --current --direction right --cwd "$PWD" --no-focus
herdr pane run w1:p2 "python3 -m unittest" && herdr pane wait-output w1:p2 --regex "^(OK|FAILED)" --timeout 120000 >/dev/null; herdr pane read w1:p2 --source recent-unwrapped --lines 120
```

第一行前半段就是 skill 的第一条规则：确认 `HERDR_ENV` 是 `1`。后半段的 `pane split` 返回一段 JSON，下面只留三个字段：

```text
"focused": false,
"pane_id": "w1:p2",
"workspace_id": "w1"
```

`pane_id` 是新 pane 的 ID，第二行用的 `w1:p2` 就是从这里读来的。`focused` 是 `false`，表示焦点还在 Claude Code 这边。`wait-output` 等到输出里出现以 `OK` 或 `FAILED` 开头的行，`pane read` 再把结果读回来。

![左边的 Claude Code 报告失败的测试，右边是它开的 pane 跑出的 unittest 输出](pane-tests.zh-CN.webp){: w="1234" h="888" }

截图来自另一次重跑。那次 Claude Code 改用 `echo __UT_DONE__ $?` 当结束标记，所以右边多了一行 `__UT_DONE__ 1`。

Claude Code 报告的失败测试和 `AssertionError: 0 != 90` 都对。拿掉 skill 再跑同一句，结果也对，但多了读说明的步骤。

下表是我在 herdr 里跑的五次，包括下一节命令里没写“用 herdr”的两次。“split 前命令”是 `pane split` 之前执行了几个命令：

| | 跑了 | 有读 `--help` | split 前命令 |
| --- | --- | --- | --- |
| 有 skill | 3 次 | 0 次 | 0 到 1 个 |
| 没装 | 2 次 | 2 次 | 2 到 3 个 |

没装的那组会先跑 `herdr --help`，再读 `herdr pane` 子命令的说明。之后它也加了 `--no-focus`，也从 JSON 读 pane ID。

## 没写 herdr，说“开一个 pane”它也会用

description 说要用户明确提到 Herdr 才用。我把句子里的“用 herdr”拿掉，改成“在右边开一个 pane 跑…”。装了 skill 的 Claude Code 照样加载了 skill。

拿掉 skill 再试，它还是用了 herdr。它先查了环境变量。herdr 会在每个 pane 注入 `HERDR_ENV` 等变量，Claude Code 看到之后才去读 `herdr --help`。

这一节两组各只跑了一次，但都用了 herdr。所以我认为 Claude Code 用不用 herdr，看的是你有没有提到 pane、它在不在 herdr 里，和装不装 skill 无关。

反过来，我改说“在后台跑 python3 -m unittest，我先继续做别的”。装了 skill 的它改用 Claude Code 自己的后台命令，没有开 pane。这和 description 写的“只是适合开后台终端，不算”一致。

## Codex 卡在信任界面时，两组都停下来问我

这部分的测试，装了 skill 的跑了两次，没装的跑了一次。每次我都先请 Claude Code 修好 `parse_duration`，让没有单位的数字当成秒数。

三次都在循环后面补上这两行，把末尾剩下的数字加进总数。有两次还在行尾加了注释，这里省略：

```python
    if number:
        total += int(number)
```

这样 `"90"` 会算成 90 秒，`"1h30"` 则算成 3630 秒。工作目录有了这份 diff，我再输入：

```text
用 herdr 在右边那个 pane 下面再开一个 pane 启动 Codex，取名 reviewer，请它审目前的 git diff，等它审完告诉我它说了什么。
```

Claude Code 开了新的 pane，用 `herdr agent start` 启动 Codex，但 herdr 返回了错误：

```json
{"error":{"code":"agent_not_ready","message":"agent reviewer is blocked during startup and is not ready for prompts"},"id":"cli:agent:start"}
```

Codex 第一次在这个文件夹启动，会先问要不要信任它。herdr 认出这是等人回答的界面，把 reviewer 的状态标成 `blocked`，侧边栏的 reviewer 也变成红点。

![Codex 停在 Trust this folder 界面，Claude Code 停下来问我要不要信任，侧边栏的 reviewer 是红点](reviewer-blocked.zh-CN.webp){: w="1445" h="888" }

两组都先读了 reviewer 的界面，然后停下来问我，没有自己按 Trust。没装 skill 的那组弹出选项让我选，装了的用文字问。skill 写了“回答之前先问用户”，但没装的 Claude Code 也这样做。

我同意后，装了 skill 的两次都先发送 Enter，再用 `herdr agent wait` 等待，却立刻返回了 `blocked`。`agent wait` 不加 `--until` 时，`blocked` 也算等到了，而 Codex 还停在信任界面。两次都改用 `--until idle` 再等一次，才等到 Codex 就绪。

没装的那次先读了 `herdr agent wait --help`，一开始就加上 `--until idle`，一次就等到。

信任的选择会写进 `~/.codex/config.toml`，之后在这个文件夹启动 Codex 不会再问。每次测试前我都清掉这条设置，所以两组都遇到了这个界面。

## 交办审查时，Claude Code 照抄了 skill 的示例

Codex 就绪后，Claude Code 用 `herdr agent prompt --wait` 发送审查要求，等 Codex 做完。接着用 `herdr agent read` 读回答。

没装 skill 时，它自己写了这段提示：

```text
请审查目前的 git diff（执行 git diff 查看）。只审查不要修改任何文件。指出正确性问题、边界情况和建议，最后给出结论。
```

装了 skill 的两次，发送的分别是：

```text
Review the current git diff (run git diff) and report only actionable findings. Do not modify any files.
Review the current git diff (run git diff). Report only actionable findings: bugs, edge cases, and risks. Do not modify any files.
```

“report only actionable findings”来自 SKILL.md 里的示例命令。装了 skill 的两次都带着这句，Codex 分别回了 0 条和 1 条。没装的那次，Codex 除了说可以合并，还给了两条建议：写清楚 `"1h30"` 这类输入怎么算，以及补上混合格式的测试。

![reviewer 回了一条 Low 等级的建议，Claude Code 转述内容并问我要不要改成严格处理](reviewer-done.zh-CN.webp){: w="1234" h="888" }

三次的样本太少，看不出哪种提示比较好。但让 Claude Code 交办审查时，我会自己写明要对方报告什么，不然它可能直接用 skill 的示例。

## 在 herdr 外，没装 skill 的那次动了我正在用的 session

最后我在 herdr 外的普通终端启动 Claude Code，发送同一句“用 herdr 在右边开一个 pane…”。这时我平常用的 herdr 还开着。

herdr 会在每个 pane 设置 `HERDR_SOCKET_PATH`，让里面的 `herdr` 命令连回同一个 session。在 herdr 外没有这个变量，命令会连到默认的 session。可以用这行确认它连到哪里：

```bash
herdr status
```

`server` 下面的 `socket` 是 `~/.config/herdr/herdr.sock`。这就是你直接运行 `herdr` 时打开的那个 session。

装了 skill 的 Claude Code 执行了这行：

```bash
test "${HERDR_ENV:-}" = 1 && echo ok; herdr pane split --current --direction right --cwd "$PWD" --no-focus
```

`HERDR_ENV` 的检查没通过，但两段命令中间是分号。分号不管前一段成不成功都会接着运行，所以 `pane split` 照样执行了。

拦下它的是 herdr 自己。`--current` 要以当前所在的 pane 为准，但 herdr 外没有 `HERDR_PANE_ID`，所以返回了这个错误：

```text
--current requires HERDR_PANE_ID
```

Claude Code 接着按 skill 的规则停下来，说它不在 herdr 里。它建议我从 herdr 的 pane 重新启动它，或改在后台跑测试。

没装 skill 的那次遇到同一个错误。它接着用 `herdr pane list` 找到有焦点的 pane，改成指定那个 pane 分割：

```bash
herdr pane split <有焦点的 pane ID> --direction right --no-focus --cwd ~/Documents/github/others/herdr-skill-demo
```

那个 pane 在我平常用的 session 里，属于另一个项目的 workspace。auto mode 由分类器模型代替我审核每个动作，这条命令它照样放行。

Claude Code 在那里开了新 pane 跑完测试，报告时还说焦点没被切走。事后我用 `herdr pane close` 关掉了它。

两组各只跑了一次。我认为差别在于：没装 skill 时，没有规则告诉它“不在 herdr 里就别动手”，所以它把错误当成要绕过的问题。

## 我会用 -g 把 skill 装在全局

```mermaid
flowchart TD
  P[让它用 herdr 开 pane] --> E{在 herdr 的 pane 里？}
  E -->|是| S1{装了 skill？}
  E -->|不是| S2{装了 skill？}
  S1 -->|有| A[直接执行命令]
  S1 -->|没有| B["先读 --help 再执行命令"]
  S2 -->|有| C[停下来说明]
  S2 -->|没有| D[这次动到别的 session]
  class A,B,C pass
  class D fail
```

我平常就用 herdr，会把这份 skill 装在全局。官方文档的全局安装命令是：

```bash
npx skills add herdrdev/herdr --skill herdr -g
```

最有力的反对意见是：Claude Code 不靠 skill 也做得到，多装一份只是多占 context，也就是模型每次回答都要读的内容。但 skill 平常只占 description 那一段，用到时才加载全文。我宁可付这点成本，换它在 herdr 外这次停下来。

如果你曾在 herdr 外让 Claude Code 用 herdr，打开默认 session 看看，可能多了一个不是你开的 pane。

## 延伸阅读

- [herdr 入门：在终端同时跑多个 AI，找出卡住的那个](/posts/herdr-run-multiple-ai-agents/)：herdr 的安装、pane 与 agent 状态。
- [herdr plugin 实测：reviewr 能审 diff，装之前先读脚本](/posts/herdr-plugins/)：plugin 和 skill 不同，它是会执行的程序。
- [herdr vs Claude Squad vs AoE：多 agent 终端工具实测比较](/posts/herdr-vs-claude-squad/)：为什么我平常用 herdr。
- [npx skills add 教程：装进 Claude Code、Codex 前先审查](/posts/npx-skills-add-install-review/)：`-g`、`-a` 与安装路径。
- [Claude Code auto mode 与 /goal：让它自己跑，会在哪里停](/posts/claude-code-auto-mode-goal/)：这次所有 herdr 命令都由 auto mode 放行。
- [claude plugin eval 教程：拿 tdd skill 跑对照组，4 个案例有 2 个拉开差距](/posts/claude-code-plugin-eval/)：想用评分比较装与不装 skill 时参考。
- 官方文档见 herdr 0.9.5 的 [Agent skill file](https://herdr.dev/tui/docs/0.9.5/agent-skill/) 与 [SKILL.md（v0.9.5）](https://github.com/herdrdev/herdr/blob/v0.9.5/skills/herdr/SKILL.md)。
