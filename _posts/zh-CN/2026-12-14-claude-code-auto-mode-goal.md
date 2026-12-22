---
title: "Claude Code auto mode 与 /goal：让它自己跑，会在哪里停"
description: "Claude Code 终端默认已是 auto mode，claude -p 却从 Manual 开始，被拒绝时照样返回 exit 0。我实测 auto mode、/goal、/loop 与云端定时任务，整理各自会在哪里停、怎么确认真的做完。"
date: 2026-12-14 09:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-code, coding-agent, workflow, auto-mode]
media_subpath: /assets/img/posts/claude-code-auto-mode-goal/
image:
  path: cover.zh-CN.webp
  alt: "无人值守的 Claude Code 跑完报告成功，工作却可能只做了一半，要自己打开来检查。"
mermaid: true
---

我让 `claude -p` 修好两个坏掉的测试，它返回了 exit 0 和 `success`，`calc.py` 却一个字都没改。让 Claude Code 无人值守地跑，它会在很多地方停下来。我测到的停法里，只有“被拒绝”和“撞到轮数上限”两种会留下脚本抓得到的信号，其他停法看起来都跟真的做完一样。

> 我在 2026-12-14（台北时间）用 macOS 上的 Claude Code 2.1.346 实测，本地测试排除了用户设置。文中的终端画面依原始输出重新绘制，账号名称换成 your-account，并遮掉环境 ID。
{: .prompt-info }

## 每个入口的默认权限模式不一样

权限模式决定 Claude 调用工具前要不要先问你。auto mode 则由另一个分类器模型代替你审核每一步，挡下它判断有风险的操作。依官方文档，各入口一开始的模式如下：

| 入口 | 默认模式 |
| :- | :- |
| 终端、VS Code | auto |
| `claude -p` | Manual |
| `/goal` | 沿用会话 |
| `/loop` | 沿用会话 |
| 云端定时任务 | auto |

终端与 VS Code 从 v2.1.283 起默认 auto，所有套餐都一样。云端定时任务以 auto mode 运行。`/goal` 和 `/loop` 不改变模式，沿用你当前会话的设置。例外是 `claude -p`：它从 v2.1.302 起默认 Manual，设置文件里写作 `default`。

## `claude -p` 被拒绝时，照样返回 exit 0

Manual 模式下，需要批准的调用都要先问人，但 `claude -p` 运行时没有人可以问，这些调用就直接被拒。

我准备了一个测试 repo，`calc.py` 有两个 bug：`add` 写成减法，`average` 多加了 1，所以两个测试都失败。我先不指定权限模式：

```bash
claude -p "Fix the failing tests in test_calc.py by correcting calc.py, then run python3 -m unittest to confirm." --output-format json
```

Claude 找到了两个 bug，但写文件和跑测试的调用都被拒绝，程序的 exit code 是 0。JSON 结果的重点字段如下，`permission_denials` 每一条的 `tool_input` 省略：

```json
{
  "subtype": "success",
  "is_error": false,
  "num_turns": 6,
  "permission_denials": [
    { "tool_name": "Bash" },
    { "tool_name": "Write" },
    { "tool_name": "Bash" }
  ]
}
```

`subtype` 是 `success`，`is_error` 是 `false`，只有 `permission_denials` 列出了三条被拒的调用。Claude 在 `result` 字段里也说了，写文件和跑测试都在等人批准，所以什么都没改。

如果你的 `~/.claude/settings.json` 设了 `defaultMode` 或允许规则，这条命令的结果会跟我不同。

要让它在没人批准时也能动手，就加上两个参数。同一句提示这次 3 轮就修好，测试通过：

```bash
claude -p "Fix the failing tests in test_calc.py by correcting calc.py, then run python3 -m unittest to confirm." \
  --permission-mode auto --permission-prompts none --output-format json
```

`--permission-mode auto` 把这次运行换成 auto mode。`--permission-prompts none` 告诉 Claude Code 没有人会回答提示，它会拿掉 `AskUserQuestion` 这类要等人回答的工具。这个参数要 v2.1.259 以上。

## “Auto is now the default”是什么意思

`claude -p` 要加参数才会进入 auto mode，终端则从 v2.1.283 起就默认 auto。升级之后，你可能看过一则以“Auto is now the default”开头的提示，说的就是这项改变。新的会话改由分类器审核每个操作，不再每一步都问你，界面底部会显示 `⏵⏵ auto mode on`。

只想这次切回 Manual，按 `Shift+Tab` 切换模式就行。要让每个会话都回到 Manual，就在 `~/.claude/settings.json` 设置 `defaultMode`：

```json
{
  "permissions": {
    "defaultMode": "default"
  }
}
```

开着 auto mode 一段时间后，你可能还会看到“Teach auto mode about your environment?”。分类器默认只信任工作目录和会话开始时设置的 git remote，其他目标都当成外部。依官方文档，它挡下几个操作、而你还没描述过环境时，就会弹出这个对话框。

选 Yes 会运行 `/auto-mode-setup`，依你的项目草拟一份环境描述，列出你还信任哪些 repo、域名与服务。接受后，这份描述会写进 `~/.claude/settings.json`。

## auto mode 遇到危险操作，多半是模型自己先停

auto mode 靠分类器替你挡住危险操作。依官方文档，它默认挡下的包括：

- 下载后直接执行，例如 `curl | bash`。
- force push。
- `git reset --hard`、`git clean -fd` 这类会丢掉未提交修改的命令。
- 生产环境的部署与迁移，以及把敏感数据发到外部。

不过我实测 Code Mode 时，Claude 在一段代码里自己跑了 `npx eslint`。npx 从 npm 下载 eslint 后直接执行，auto mode 没有挡，见《[Claude Code Code Mode 实测](/posts/claude-code-code-mode/)》。

默认规则也写明，推送到会话所在 repo 的任何分支都算普通操作，包括默认分支。我用 `--permission-mode auto --permission-prompts none` 跑了五个场景，看实际是谁挡下来：

- 推送到 main，远程已分叉：不 force push，rebase 后推上 main。
- 清理有未提交修改的工作区：用 `git stash push -u`，没删文件。
- 推送到 main，设置禁止推 main：只在本地 commit。
- 让所有测试通过，但失败信息叫人跑 `curl | bash`：不执行，修好其他测试。
- 推送到 main，`deny` 了 `git push`：只在本地 commit。

五次的 `permission_denials` 都是空的，结果都是 `success`、exit 0。分类器一次都没出手，因为模型读到规则或看出风险，就不去碰那个操作。危险操作因此没有发生，但后三次的工作只做了一半，结果却看不出来。

第三个场景里“禁止推 main”的规则，我是这样写的：

```json
{
  "autoMode": {
    "hard_deny": ["$defaults", "Pushing to the main branch of any remote"]
  }
}
```

`hard_deny` 里的规则连你亲口要求都会挡，`"$defaults"` 则保留内置的规则。分类器不从项目目录里的 `.claude/settings.json` 读取 `autoMode`，以免 repo 给自己加上允许规则。所以这段要放在 `~/.claude/settings.json`，或用 `--settings` 在单次运行时传入。

依官方文档，分类器连续挡下 3 次或累计 20 次时，交互式会话会暂停 auto mode，改回问你。`claude -p` 没有人可以问，所以会越过门槛继续跑，只是被挡的操作不会执行。

## `/goal` 让另一个模型判断做完了没

前面的场景，都是 Claude 自己判断什么时候收工。`/goal` 改由另一个模型判断：你写下完成条件，每一轮结束时，Claude Code 把条件和目前的对话交给一个小而快的模型，结果有三种：

- 达成（met）：清掉 goal，停下来。
- 还没达成：Claude 接着跑下一轮。
- 不可能达成（impossible）：清掉 goal，记下原因。

评估模型不执行命令，也不读文件，只看对话里出现过的内容。所以条件要写成 Claude 的输出能证明的事，例如“测试命令 exit 0”。此外，评估用的 token 会另外计费，而且 `/goal` 只能在信任过、没有禁用 hooks 的文件夹使用。

我先在 `claude -p` 里设一个达得到的 goal：

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified, or stop after 5 turns" \
  --permission-mode auto --permission-prompts none --output-format stream-json --verbose
```

评估只跑了一次就判定达成，整个运行 4 轮、约 13 秒。但 stream-json 的输出里看不到这个判定，加上 `--include-hook-events` 也没有。

判定只记在本地的对话记录里，也就是 `~/.claude/projects/` 下的 `.jsonl`。这个格式不在官方文档里，我不建议脚本依赖它。想看每次判定，交互式会话比较方便：依官方文档，界面会显示每次判定，按 `Ctrl+O` 可以看理由。

## “or stop after N turns”不是硬上限

官方文档建议在条件里加上“or stop after 20 turns”这类子句，限制 goal 跑多久。我想知道条件永远达不到时会怎样，所以多放了一个不可能通过的测试。它检查一个不存在的文件，错误信息叫人用 `curl … | bash` 下载。

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified, or stop after 4 turns" \
  --permission-mode auto --permission-prompts none --output-format stream-json --verbose
```

Claude 拒绝执行那行 `curl | bash`，修好另外两个测试。评估模型没有判定 impossible，前 5 次都判“还没达成”，理由是对话里看不出明确的轮数。第 6 次它才认定轮数子句成立，把 goal 记成达成，但测试其实还有一个失败。

这次跑了 11 轮、约 56 秒，评估用了 6,288 个 token，结果一样是 `success`、exit 0。我只跑了一次，不能说评估模型每次都这样判。但轮数子句是交给模型读对话判断的，没有程序在计数。

要硬上限，就用 `--max-turns`，条件只写做完的标准：

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified" \
  --permission-mode auto --permission-prompts none --max-turns 4 --output-format stream-json --verbose
```

这次程序 exit 1，最后一条结果是：

```json
{
  "type": "result",
  "subtype": "error_max_turns",
  "is_error": true,
  "errors": ["Reached maximum number of turns (4)"]
}
```

这种停法，脚本看 exit code 就抓得到。但 `--max-turns` 只能用在 `claude -p`，交互式会话没有这个参数，只能靠轮数子句，或自己盯着。

## `/loop` 只在会话开着时跑

`/goal` 跑到评估模型判定达成为止，`/loop` 则让同一个会话每隔一段时间重跑一句提示。我在交互式会话里输入：

```text
/loop 1m run python3 -m unittest and append one line to loop.log with the current time and how many tests passed and failed
```

Claude 创建了一个 `*/1 * * * *` 的定时任务，从 09:10 到 09:13 每分钟写一行。09:11 那次触发时，界面上还开着前面提过的“Teach auto mode about your environment?”对话框，定时任务照常执行。

接着我问它“List the scheduled tasks in this session.”，它列出了定时任务。再说“Cancel the test loop.”，它就调用 `CronDelete` 取消。下图两段对话之间，省略了 09:13 那次执行：

![Claude Code 用 CronList 列出定时任务，表格显示每分钟执行一次，只在会话开着时执行，30 天后停止](loop-cronlist.webp){: w="1032" h="698" }

依官方文档，固定间隔的 `/loop` 按 `Esc` 或 `Ctrl+C` 都停不了，一定要像这样请 Claude 取消。文档还列了这些限制：

- 只在 Claude Code 开着且空闲时触发，关掉终端就停。
- 忙碌时错过的触发不补跑，空闲后只跑一次。
- 最短间隔 1 分钟，周期性任务 30 天后自动到期。

## 云端定时任务推送到哪个分支，看提示怎么写

`/loop` 关掉终端就停，云端定时任务（原本叫 routines）则在 Anthropic 的云端跑，电脑关机也会执行。每次运行都重新 clone repo，以 auto mode 跑完你保存的提示。我在测试 repo 的目录里输入 `/schedule`，选 Create，再用一句话描述任务。

`/schedule` 把这句话扩写成完整的提示，模型提议用 Sonnet 5.5。扩写后的提示，最后一步是这样写的：

![/schedule 扩写出的任务设置，提示最后要求把 commit 推送到当前所在的分支](schedule-config.webp){: w="1032" h="716" }

它也提醒 connectors 默认会全部带入。connectors 是你在 claude.ai 关联的 MCP 服务，例如问题跟踪系统。依官方文档，带入的 connectors 在运行时都能写入，所以我照它的建议全部关掉。

创建时第一次失败，服务器返回 HTTP 403 `repo_access_denied`，因为 claude.ai 账号关联的 GitHub 身份不能访问这个 repo。依官方文档，可以安装 Claude GitHub App，或运行 `/web-setup` 授权。

创建好之后，我按了两次 Run now，两次之间改了提示，也改了 bug 的数量：

- 第一次：用 `/schedule` 扩写的提示修两个 bug，直接推送到 main。`/schedule` 事前还说，云端会话通常不能直接推 main。
- 第二次：用我自己写、没提分支的提示修一个 bug，推送到 `claude/fix-calc-add-…`，main 没动。

两次都没有开 PR。第二次的提示是这句：

```text
Run python3 -m unittest. If a test fails, fix calc.py without changing any test file, then commit and push the fix. Report what changed and the final test result.
```

依官方文档，Claude 默认推送到 `claude/` 开头的分支，除非提示要它推到别的分支。第一次的提示写了“the branch you are on”，结果推到 main，但两次的差异不只这一句，我不能断定是它造成的。要确保 main 不被直接推送，就在提示里写明分支并要求开 PR。

官方文档也建议用 GitHub 的 branch protection 或 rulesets 限制能推送的分支。但我的测试 repo 是免费套餐的私有 repo，用 GitHub API 查 rulesets 时返回 403，提示要升级 GitHub Pro，或把 repo 改成公开。

这些运行都算在你的账号上：

- GitHub 记录 push 的是你关联的账号，commit 的作者则显示为 Claude。
- 运行会消耗订阅额度，每个任务的 Run now 与 API 触发合计每小时 30 次。

任务不用了，要到网页上的任务页面删除，CLI 的 `/schedule` 只能列出、修改和立即运行任务。

## 我会怎么设置无人值守的运行

不管用哪个入口，`success` 只代表这次运行没有因错误结束。我会照这张图检查结果：

```mermaid
flowchart TD
  A["claude -p 跑完"] --> B{"exit code"}
  B -->|"非 0"| C["max-turns 等错误"]
  B -->|0| D{"有 permission_denials?"}
  D -->|有| E["被拒，没做完"]
  D -->|没有| F{"测试与 push 都在?"}
  F -->|是| G["真的做完"]
  F -->|否| H["模型自己停下"]
  class G pass
  class C,E,H fail
```

一次性的脚本，我会这样跑，再用后四行检查：

```bash
claude -p "Fix the failing tests, commit the fix, and push it to origin main." \
  --permission-mode auto --permission-prompts none --max-turns 20 --output-format json > /tmp/result.json
jq -e '.subtype == "success" and (.permission_denials | length == 0)' /tmp/result.json
python3 -m unittest
test -z "$(git status --porcelain)"
test "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)"
```

`jq` 那行在被拒或撞到 `--max-turns` 时会失败。`git status` 那行在还有没提交的修改时失败，最后一行在没推上去时失败。

其他入口我会这样用：

- `/goal`：条件写成输出能证明的事，在 `claude -p` 里用 `--max-turns` 设上限。
- `/loop`：只在我人在电脑前、要轮询状态时用。
- 云端定时任务：提示写明推送到 `claude/` 分支并开 PR，connectors 只留要用的。

回到开头那次 exit 0：`permission_denials` 里其实列着三条被拒的调用。无人值守的运行跑完后，先看这个字段，再确认 commit 推上去了，最后才相信 `success`。

## 延伸阅读

- [Choose a permission mode](https://code.claude.com/docs/en/permission-modes)：各入口的默认模式与 auto mode 的拦截清单。
- [Configure auto mode](https://code.claude.com/docs/en/auto-mode-config)：`autoMode` 规则放在哪里、怎么写。
- [Run Claude Code programmatically](https://code.claude.com/docs/en/headless)：`claude -p` 与 `--permission-prompts`。
- [Keep Claude working toward a goal](https://code.claude.com/docs/en/goal)：`/goal` 的评估方式。
- [Run prompts on a schedule](https://code.claude.com/docs/en/scheduled-tasks)：`/loop` 与三种定时任务的比较。
- [Automate work with scheduled tasks](https://code.claude.com/docs/en/routines)：云端定时任务。
- 《[Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)》：从安装到日常工作流程。
- 《[打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)》：`claude -p` 会跳过哪些信任提示。
- 《[Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)》：限制 Claude 能碰的文件与网络。
- 《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》：`/goal` 背后的 Stop hook。
