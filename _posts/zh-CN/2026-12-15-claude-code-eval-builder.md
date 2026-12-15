---
title: "Claude Code /eval-builder 实测：11 个旧 bug 抓到 10 个"
description: "/eval-builder 用 repo 过去的 PR 测试 /code-review。我在 Hono 查了约 70 条线索，收进 11 个 bug PR，审查抓到 10 个。整理建测试集卡住的地方、噪音怎么标、花了多少，以及 REVIEW.md 为什么还不能调。"
date: 2026-12-15 09:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-code, coding-agent, code-review, eval-builder, testing]
media_subpath: /assets/img/posts/claude-code-eval-builder/
image:
  path: cover.webp
  alt: "拿 Hono 的 11 个旧 bug 考 /code-review，抓到 10 个，建测试集最费工。"
mermaid: true
faq:
  - question: "/eval-builder 怎么计费？"
    answer: "要有 Claude 订阅，不支持 API key。建测试集和运行 eval 都计入套餐用量，用完后如果开启了额外用量，会接着扣。CLI 列的金额是换算成 API 价格的数字。"
  - question: "测试集要多大才能开始调 REVIEW.md？"
    answer: "官方建议至少 20 个引入 bug 的 PR，加上同样数量的健康 PR。我在 Hono 收进 11 个时，CLI 估的 Recall 范围是 62% 到 98%，还分不出规则的效果。"
  - question: "跑一次 eval 要多久、花多少？"
    answer: "我的测试集有 22 个 PR，各审 3 次共 66 次审查，跑了约 23 分钟，CLI 列的花费是 $25.45。单价随 PR 大小变动，这次每次审查约 $0.39。"
  - question: "改了 REVIEW.md，为什么 /code-review 没有照做？"
    answer: "本地 /code-review 从 v2.1.333 起，读的是 origin 默认分支上的 REVIEW.md。规则要合并进默认分支，fetch 之后才会生效。"
  - question: "find 找不到 PR 时怎么办？"
    answer: "PR 若合进已删除的 v5、next 这类分支，find 会找不到。在本地建一个分支指向那次 merge 的第二个 parent，再让 find 改查这个分支。"
---

我用 `/eval-builder` 拿 Hono 的 11 个旧 bug 考 `/code-review`，它抓到 10 个。真正费工夫的是建测试集：约 70 条线索只留下 11 个看 diff 就找得到的 bug，其余多半早在线索指向的 PR 之前就存在。官方建议至少 20 个 bug PR 再开始调 `REVIEW.md`，我还差 9 个。

> 我在 2026-12-15（台北时间）用 macOS 上的 Claude Code 2.1.347 实测，审查与评分都用 Opus 5.5。测试的是 TypeScript Web 框架 honojs/hono（main 在 `aa9467bc`）。金额是 CLI 换算的 API 价格，实际扣的是套餐用量。
{: .prompt-info }

## /eval-builder 衡量的是什么

`/eval-builder` 用 repo 过去的 PR 测试 `/code-review`，看后来被修掉的 bug 当初抓不抓得到。依官方文档，它目前是公开 beta，用来找出审查漏掉的 bug，再帮你写 `REVIEW.md` 规则补上。`REVIEW.md` 是只给审查用的规则文件，`CLAUDE.md` 则是每个任务都会读的项目指示。

测试集里有两种 PR。bug PR 当初引入的 bug 后来被修掉了，每个 bug 写成一条预期发现。健康 PR 的大小、改动区域与时间都和 bug PR 相近，但没有已知的 bug，用来衡量审查会不会乱报。

`/code-review` 按 PR 合并当时的代码来审查，默认每个 PR 用 high effort（让模型多花功夫思考的设置，从 low 到 max 分几档）审三次。接着由评分模型（judge）比对评论和预期发现，这个模型默认和审查用的相同。最后算出两个数字：

- Recall：预期发现抓到几个。三次审查里超过一半把它列为 important（评论的严重度之一，表示值得处理的问题），才算抓到。
- Noise：审查一个健康 PR 平均留几条评论。你标成真 bug 的评论不算在内。

Recall 只认 important，nit（无伤大雅的小问题）不算。依官方文档，Opus 5.5 在 `max` 以下的 effort，本来就不显示 nit 与改动前就有的 bug。

## 使用条件

| 条件 | 要求 |
| :- | :- |
| 套餐 | Claude 订阅，不支持 API key |
| 版本 | Claude Code v2.1.346 以上 |
| 遥测 | 保持开启 |
| repo | 完整 clone，历史里有修复或 revert（撤回之前改动的 commit） |
| 模型 | Opus 5 以外，例如 Opus 5.5 |

设了 `ANTHROPIC_API_KEY` 的话，要先移除它再启动 Claude Code。`DISABLE_TELEMETRY` 这类关闭遥测的变量也要移除，否则 `/eval-builder` 无法使用。订阅套餐的组织如果启用了 HIPAA，也不能用。

## 从 /eval-builder 开始

在 repo 里启动 Claude Code，第一次打开要先信任这个文件夹，然后输入：

```text
/eval-builder
```

Claude 会先问事故记录放在哪里，可以选 PagerDuty、ServiceNow、文件，或只用 git。Hono 没有对外的事故记录，我选只用 git。

之后每一步都用菜单问你：要不要保存测试集、要不要运行、要不要标注。你选了之后，Claude 才去跑对应的 `claude code-review eval` 命令。下文列的命令都是它在背后运行的，想自己查也可以直接执行。

## 四个步骤

官方文档把流程分成四段：建测试集、运行 eval、扩大测试集、调整 `REVIEW.md`。第一轮最多只找三个 bug PR，配上相近的健康 PR。

```mermaid
flowchart TD
  A["建测试集"] --> B["运行 eval"]
  B --> C{"bug PR 有 20 个?"}
  C -->|还没| D["扩大测试集"]
  D --> B
  C -->|有| E["开始调 REVIEW.md"]
  class E pass
```

官方建议至少 20 个 bug PR，健康 PR 一样多。到了 20 个，eval 会留出大约三分之一做最终检查，你只看得到那部分的总分。

改 `REVIEW.md` 前要先跑两次，看同样的设置下分数会差多少。之后比较时，Claude 会说分数变化是否“more than chance”，并建议要不要保留规则。调规则期间，官方建议关掉自动更新，模型与测试集也不要换。

## 找线索容易，证明 bug 难

建测试集时，`/eval-builder` 背后调用的是 `claude code-review eval find`。不带参数时，它列出 git 历史里的 revert 与修复，以及各自指回的较早改动：

```bash
claude code-review eval find
```

要追查某个修复所修的 bug 是哪个 PR 引入的，或获取该 PR 审查时用的 base（改动前的代码）与 head（改动后的代码），用这两个命令：

```bash
claude code-review eval find --trace <修复的 PR 编号或 commit>
claude code-review eval find --resolve <PR 编号>
```

`find` 指出的 PR 只是线索。我只看 2026-06-01 之后才修掉的 bug，因为更早的修复可能已经在模型的训练数据里，分数会偏高。三轮下来查了约 70 条线索，只收进 11 个 bug PR。

每条线索要过三关：bug 在 PR 的 head 有、base 没有；用户真的会遇到；审查者看 diff 就找得到。像 #5556 确实引入了回归（原本正常的功能出了问题），但它是 149 行的 router 重写，找不到看得出问题的那一行，所以不收。这也表示，这篇的 Recall 衡量的是看得出来的 bug。

```mermaid
flowchart TD
  A["修复或 revert"] --> B["find --trace 找疑似 PR"]
  B --> C{"base 无、head 有?"}
  C -->|否| X["剔除：之前就存在"]
  C -->|是| D{"用户会遇到?"}
  D -->|否| Y["剔除：影响太小"]
  D -->|是| F{"看 diff 找得到?"}
  F -->|否| Z["剔除：审查者看不出来"]
  F -->|是| E["收进测试集"]
  class E pass
  class X,Y,Z fail
```

最常见的是第一关没过：bug 在疑似 PR 之前就存在。例如我一开始用 `git blame`（查看每一行最后是谁改的）列出的线索里，#5732 的修复指向 #5541。一查才发现，那个条件在 #5541 之前就有，#5541 只是在旁边加了一个分支、调整了换行，blame 才指到它。

bug PR 收好之后，每个都要配一个健康 PR，用 `--controls-for` 找。它列出大小与时间相近、之后没被修复或 revert 指到的 PR：

```bash
claude code-review eval find --controls-for <bug PR 的编号>
```

在 Hono 上，候选多半是 chore、测试或安全修复的 merge，要一个个看 diff 再挑。看 diff 时也可能挖到 bug。候选 #3413 在特定设置下每个请求都返回 500，后来由 #5147 修掉，我就把它改列为 bug PR。

## PR 合进其他分支时，find 追不到

Hono 的大改动先合进 `v5`、`next` 这类分支，再整批合进 main，之后分支就删了。这时 `find --resolve` 找不到 PR：

```text
No commit on origin/main names pull request 4291. It may have been merged by rebase (give FIRST..LAST), or into another branch (name it with --branch, or give one of its commits if it later merged here).
```

改用 commit 也不行，CLI 会把整个 merge 当成一个 PR。解决办法是在本地建一个分支，指向那次 merge 的第二个 parent，再用 `--branch` 指定：

```bash
git branch eval-v5 <merge commit>^2
claude code-review eval find --branch eval-v5 --resolve <PR 编号>
```

这个分支只在本地，不用 push。后面会讲到的 #5657，就是这样才拿到 base 与 head。

## 第一次运行：先每个 PR 审一次

第一轮保存了 3 个 bug PR 和 3 个健康 PR。测试集大的时候，可以先用 `run --sample 6` 只审 6 个案例，看一次审查要花多少。

我的测试集本来就只有 6 个 PR，所以 `show` 建议改成每个 PR 只审 1 次。做法是在 `.claude/code-review/eval/config.yaml` 改这一行：

```yaml
reps: 1
```

三个都抓到，6 次审查花了 $1.59：

```text
Recall      3 of 3 findings caught
Noise       5.0 comments per review of a healthy PR, 1.3 of them important (4 important not labelled yet: see "show --extras", then "label")
Margin      recall could be 44% to 100% with 3 findings. About 20 bug PRs is a good size to tune on
Cost        $1.59 for 6 reviews on claude-opus-5-5
Reviews     one per PR. For steadier scores, set reps: 3 in config.yaml
```

Margin 那行说，只有 3 个发现时，Recall 可能落在 44% 到 100%，所以这次只确认了流程跑得通。之后把审查次数改回 3，下一次运行开头就会提醒两次的设置不同：

```text
Unlike the run that it will be compared with in: reps. The two can't show what REVIEW.md does.
```

## 扩大到 11 个 bug PR

第二、三轮再加 8 个 bug PR 和 8 个健康 PR，一共 22 个 PR，每个审 3 次：

```text
Run 2026-12-15T04-32-01Z: 22 of 22 cases scored
Recall      10 of 11 findings caught
Noise       4.6 comments per review of a healthy PR, 1.0 of them important (34 important not labelled yet: see "show --extras", then "label")
            Each PR is reviewed 3 times, so the same unlabelled comment can count 3 times. Treat the scores as a baseline to improve on.
Comments    5.3 per review
Margin      recall could be 62% to 98% with 11 findings. About 20 bug PRs is a good size to tune on
Cost        $25.45 for 66 reviews on claude-opus-5-5
REVIEW.md   none in this repo, so the reviews ran without one
```

抓到的包括 serve-static 漏查改写后的路径，以及 CORS 原样回显任意 Origin。我抽查了评分模型对前者的比对：三次审查都把它列为 important，给出的原因也和预期发现相同。

漏掉的是 #5657，它新增 `hono/jsx/signal`，改了 12 个文件、2607 行。它的 bug 是：在组件外创建的 signal，在服务器上是所有请求共享的对象，渲染时写入的值会留给下一个请求。用 `show` 看这个案例：

```bash
claude code-review eval show pr-5657
```

```text
Raised in 0 of 3 reviews, as important in 0. To count as caught, it must be raised as important in 2 of 3.
```

三次审查各提了 6 到 8 条意见，都在讲 signal 的实现细节，没有一条提到共享状态。同类的 #4662 却被抓到了，它让并发的 SSR（服务器端渲染）请求读到彼此的 context。我推测是 PR 太大，审查没有退一步去看服务器上的共享状态。

## 标注噪音：不值得提的照样算噪音

健康 PR 上对不上任何预期发现的 important 评论，eval 叫它 extra。它可能是没人记录的真 bug，也可能只是噪音，由你来标注：

```bash
claude code-review eval show --extras
claude code-review eval label real <id>
claude code-review eval label not_worth_raising <id>
```

这次有 34 条 important 没标，同一条评论可能因为审了 3 次被算 3 次。Claude 把讲同一件事的评论合并，逐条给出看法，第一批我照它的看法标，第二批自己判断。最后 2 件事（4 条评论）标成 real，30 条标成不值得提。

标成 real 的例子：cache 的 `vary` 写成数组、其中一项含逗号时，审查说每个 GET 都会返回 500。不值得提的多半是文档写明的设计、罕见设置或用户误用，还有 v5 刻意的破坏性变更。

标完后的 Noise：

```text
Noise       4.5 comments per review of a healthy PR, 0.9 of them important (4 marked real and not counted, 30 marked not worth raising)
```

只有标成 real 的评论会从 Noise 里扣掉，所以 important 只从 1.0 降到 0.9。标成不值得提不会让数字变好看，只是确认这些评论就是噪音。

## Margin 与 Chance：什么时候能调 REVIEW.md

有 11 个发现时，Margin 那行说 Recall 可能落在 62% 到 98%。这时加一条规则，就算多抓到一两个，也分不出是规则有效还是运气。

比较输出里还有一行 Chance，要先跑两次什么都不改的 eval 才会有数字。在那之前，它显示还没测量：

```text
Chance      not measured for these cases. Two runs with nothing changed measure it
```

测试集只要加了案例，这两次就得重跑。而 Hono 在 2026-06 之后的修复已经大致查完，要凑到 20 个，只能放宽到更早的修复，接受分数可能偏高。

## REVIEW.md 要合并进默认分支才生效

等测试集够大、规则也写好了，官方文档的步骤是把规则加进 repo 根目录的 `REVIEW.md`，再重跑 eval。但这份步骤到最后一步才提到：要让 `/code-review` 照着做，得把 `REVIEW.md` 合并进默认分支。

原因是本地 `/code-review` 从 v2.1.333 起，读的是 origin 默认分支上的 `REVIEW.md`，以最后一次 fetch 为准。托管的 Code Review 服务也读 base 或默认分支上的版本，不读 PR 自己改的那份。不过它跑的是自己的审查，eval 的分数只代表 `/code-review` 命令。

## 花了多少

| 运行 | PR | 审查次数 | 花费 |
| :- | -: | -: | -: |
| 第一次 | 6 | 6 | $1.59 |
| 第二次 | 22 | 66 | $25.45 |

第二次同时跑 4 个审查，约 23 分钟跑完。`show` 用第一次的单价 $0.27 估这次约 $17.50，实际单价却是 $0.39。差距来自新加的案例里有大 PR，#5657 就有 2607 行。

CLI 列的金额是换算成 API 价格的数字，订阅套餐扣的是用量：

```text
With a Claude subscription, eval runs count toward your plan's usage, then toward usage credits if you have them on. The dollar amounts are what they would cost at API prices.
```

每次运行默认的花费上限是 $100，超过会问要不要继续，可以用 `--max-cost` 修改。建测试集时查线索也计入套餐用量，但 CLI 只列运行 eval 的花费。

## 常见问题

**/eval-builder 怎么计费？**

要有 Claude 订阅，不支持 API key。建测试集和运行 eval 都计入套餐用量，用完后如果开启了额外用量，会接着扣。CLI 列的金额是换算成 API 价格的数字。

**测试集要多大才能开始调 REVIEW.md？**

官方建议至少 20 个引入 bug 的 PR，加上同样数量的健康 PR。我在 Hono 收进 11 个时，CLI 估的 Recall 范围是 62% 到 98%，还分不出规则的效果。

**跑一次 eval 要多久、花多少？**

我的测试集有 22 个 PR，各审 3 次共 66 次审查，跑了约 23 分钟，CLI 列的花费是 $25.45。单价随 PR 大小变动，这次每次审查约 $0.39。

**改了 REVIEW.md，为什么 /code-review 没有照做？**

本地 /code-review 从 v2.1.333 起，读的是 origin 默认分支上的 REVIEW.md。规则要合并进默认分支，fetch 之后才会生效。

**find 找不到 PR 时怎么办？**

PR 若合进已删除的 v5、next 这类分支，find 会找不到。在本地建一个分支指向那次 merge 的第二个 parent，再让 find 改查这个分支。

## 延伸阅读

- [Test and tune code review with /eval-builder](https://code.claude.com/docs/en/eval-builder)：使用条件、四个步骤与 Recall、Noise 的定义。
- [Review locally with /code-review](https://code.claude.com/docs/en/code-review-local)：本地审查读取哪一份 `REVIEW.md`，以及严重程度的分级。
- [Customize Code Review](https://code.claude.com/docs/en/code-review-customize)：`REVIEW.md` 与 `CLAUDE.md` 的分工。
- [honojs/hono](https://github.com/honojs/hono)：这次测试用的 repo。
- [用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)：CI 上的固定规则、AI 推理与人工批准怎么分工。
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：hooks、沙箱、plugin 与 worktree。
