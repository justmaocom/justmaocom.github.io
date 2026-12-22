---
title: "Superpowers 教程：v7 的安装与完整流程，对照 pstack、mattpocock/skills"
description: "Superpowers 是让 Claude Code 先问清楚、再按计划用 TDD 实现的 skill 套件。这篇用 v7.0.2 在小项目上跑完一次：brainstorming、写计划、子代理实现到收尾分支，并和 pstack、mattpocock/skills 对照。"
date: 2026-12-10 13:30:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, superpowers, claude-code, workflow, tdd]
media_subpath: /assets/img/posts/superpowers-claude-code-tutorial/
image:
  path: cover.zh-CN.webp
  alt: "Superpowers 教程。一个小改动依次经过批准设计、写计划、实现与审查，最后才合并回主线。"
mermaid: true
---

我让装了 Superpowers 的 Claude Code “给这个记账工具加上按月份汇总的功能，先跟我讨论设计再动手”。它先读完 repo，问我为什么要这个功能，交出设计等我点头，再写计划，最后派子代理（另外开一个 AI 去做子任务）实现与审查。

后半句“先跟我讨论”是我特意加的，因为只说前半句时，它有时会先交设计，有时判断需求已经够清楚，17 秒内就直接改完。

加了后半句的这次，代码新增了 23 行，Claude Code 显示的执行时间加起来约 5 分钟。费用是 Claude Code 按 token 用量、以 API 价格算出的估计，约 1.65 美元，不是实际账单。其中 1.33 美元花在子代理模式上：它原本推荐更省的做法，是我自己选了这个模式。

Superpowers 是 Jesse Vincent 写的一套 skill，共 15 个。装了之后，coding agent（会自己改文件、跑命令的 AI）会按固定流程开发：先理清需求、写计划，再用 TDD（先写测试再写代码）实现与审查，最后收尾分支。


> 以 Superpowers [v7.0.2](https://github.com/obra/superpowers/tree/22f0b463e7a5e579904dd6211a520321035526f7)（2026-11-03 发布）为准，Claude Code 官方 marketplace 目前就固定在这个 commit。我在 2026-12-10 用 Claude Code 2.1.341 搭配 Sonnet 5.5 实测。
{: .prompt-info }

## Superpowers 没有入口命令，靠 hook 让 skill 自动触发

同类的 skill 套件里，pstack 要你先调用 `/poteto-mode`，mattpocock/skills 要你先调用 `/ask-matt`。Superpowers 没有这样的入口，装好之后，每次对话一开始它就接手。

它靠的是一个 SessionStart hook（在固定时机自动执行的 shell 命令）。根据 [`hooks.json`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/hooks/hooks.json)，这个 hook 在三个时机执行：Claude Code 启动、`/clear`，以及压缩对话之后。每次执行，它都把 `using-superpowers` 这个 skill 的全文塞进对话。

这个 skill 的规则很强硬。[`using-superpowers`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/using-superpowers/SKILL.md) 写着，只要某个 skill 有一点可能用得上，AI 就必须先调用它，连问你问题、读文件都要排在后面。原文写成“有 1% 的可能”，是在强调门槛很低，AI 不会真的去算概率。

所以你说“做一个功能”，它先调用 `brainstorming`；说“修这个 bug”，它先调用 `systematic-debugging`。

这样一来，装在 user 范围（这台电脑上的所有 repo 都生效）时，你在每个 repo 开的每个对话都会按这套流程走。不过规则里留了一个例外：你写在 `CLAUDE.md`、`AGENTS.md` 的指示，或直接跟它说的话，优先于 skill。

## 安装：第一次先装在单个 repo

Claude Code 官方 marketplace 已收录 Superpowers。在 Claude Code 里输入：

```text
/plugin install superpowers@claude-plugins-official
```

这条命令会打开详细信息面板，让你选安装范围。因为上一节说的 hook 会接手每个对话，我建议第一次选 local，只在当前这个 repo 生效。如果在终端里安装，命令是：

```bash
claude plugin install superpowers@claude-plugins-official --scope local
```

安装范围共有三种（user、project、local），各写进哪个配置文件，见《[Claude Code plugin 安全安装](/posts/claude-code-plugin-safe-install/)》。Superpowers 的 hook 会在沙箱外以你的权限执行，那篇也讲了装之前要读哪些文件。

想确认有没有装好，就开一个新对话，让它做一个小功能。如果它调用的第一个工具是 `superpowers:brainstorming`，就说明装好了。

除了 Claude Code，Codex、Cursor、Gemini CLI、GitHub Copilot CLI 等工具也能装。[README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#installation) 列了 16 种，每一种都要分别安装。

装好后还有一件事和对外发送的数据有关。brainstorming 有一个可选的视觉辅助，会打开浏览器标签页显示草图。

根据 [README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#visual-companion-telemetry)，那个页面的 logo 从作者公司的网站加载，网址里带着你用的 Superpowers 版本。如果不想发送这项数据，就设置这个环境变量：

```bash
export SUPERPOWERS_DISABLE_TELEMETRY=1
```

Claude Code 的 `DISABLE_TELEMETRY` 与 `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` 也有同样效果。

## 一次完整流程：从设计到收尾

README 把主要流程写成七步，每一步由一个 skill 负责。主干是下面这条线，每个 skill 做完会自己调用下一个：

```mermaid
flowchart TD
  A[brainstorming] --> B{你批准设计？}
  B -->|是| C[writing-plans]
  B -->|否| A
  C --> D{选执行方式}
  D -->|每个 task 审查| E[子代理实现]
  D -->|最后才审查| F[当前对话实现]
  E --> G[finishing]
  F --> G
```

另外三步在主干中途触发，图里省略了：

- `using-git-worktrees`：开始实现前，问你要不要开一个 Git worktree（同一个 repo 的另一个工作目录），让改动不影响当前的分支。
- `test-driven-development`：实现每个 task 时，先写测试并看它失败，再写代码让它通过。
- `requesting-code-review`：整个分支做完后，再审查一次。

流程中的产物都写成文件，放在固定位置：

| 产物 | 位置 |
| --- | --- |
| 设计文档 | `docs/superpowers/specs/` |
| 实现计划 | `docs/superpowers/plans/` |
| 执行记录 | `.superpowers/sdd/` |

前两份会 commit 进 repo；执行记录则被 git 忽略，整个分支审查通过后就删掉。

我用来实测的是一个 Node.js 小工具：它读取记账 CSV、打印总金额，附带两个测试。

各节附的终端截图，是把录下的终端文字重新排成图片。除了下面几处，内容都是原始输出：

- 去掉 Claude Code 启动时的头部信息和底部的输入框。
- 把一处计划文件的完整路径缩短成 repo 里的相对路径。
- 用 `⋮` 表示省略的段落，黄底是我加的标注。

## brainstorming：先读项目，再交出设计

brainstorming 在 v7.0.0 被整个重写，v7.0.1 与 v7.0.2 又各调整了一次提问方式。搜索结果靠前的中文教程大多写于 2026 年上半年，比 v7 早，所以这里按 v7.0.2 的 [`SKILL.md`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/brainstorming/SKILL.md) 说明它的做法：

- 先读你的项目和你指定的文件，项目里已有答案的事就不问。
- 需求已经讲清楚的小事直接做，做完再说明做了什么。
- 你没说为什么要这个功能，就先问为什么。
- 只问答案会影响做法的问题，其余的写成提案让你改。
- 列出两三种做法并推荐一种，再按工作大小写短版或完整版的设计文档。
- 你批准设计文档之前，不写任何代码。

因为有第二条，同一句话可能得到两种结果。我只说“给这个记账工具加上按月份汇总的功能”时，有一次它先交出设计等我批准。另一次它却判断需求已经够清楚，17 秒内直接改完，没有写设计文档，也没有 commit：

![终端实际输出：只说要加上按月份汇总时，brainstorming 读完项目后只用一句话说明要新增 totalByMonth，接着写测试、看它失败、补上实现，17 秒后报告 4 个测试全部通过，输出改成先打印每月小计再打印总计](term-direct.webp){: w="1123" h="1180" }
_只说要加功能时，它 17 秒就直接改完（实际输出）_

连输出格式也是它自己定的：每月小计打印在原本的总计前面。想让它先讨论，就要像开头那样在请求里讲明。

加上“先跟我讨论”的这次，它先跑 `git ls-files`，读完五个文件，9 秒后回了一条消息。消息开头复述我的需求，接着列出它在代码里发现的情况。例如日期是 `YYYY-MM-DD`，月份取前 7 个字符就行；`sample.csv` 刚好跨 11 月和 12 月，可以拿来验证。最后它按第三条规则，问我为什么要这个功能：

![终端实际输出：brainstorming 复述需求，列出代码现状与三个要先想清楚的问题，最后问为什么想要这个功能](term-why.webp){: w="1123" h="1013" }
_它先复述需求、列出代码现状，最后问为什么要这个功能（实际输出）_

我回复：

> 我是月底对账时要看每个月花多少。原本只打印总计的行为请保留，加上 `--by-month` 才按月份打印。不用按类别拆，数据验证这次先不管。

它列出两种做法，推荐 A：加一个 `byMonth` 函数。B 是通用的 `groupBy`，它说既然我已经讲了不用按类别拆，为还用不到的功能多做一层抽象并不划算。它替我定下的细节另外列成一段，我有意见再改：

![终端实际输出：做法 A 加 byMonth 函数并标为推荐，做法 B 通用 groupBy 不推荐，另列一段“不用你决定、我先定下的细节”，最后问要不要走 A](term-approaches.webp){: w="1123" h="1069" }
_两种做法、它的推荐，以及它替我定下的细节（实际输出）_

我选了 A，也说月份底下不用打印总计。它把结论写成 34 行的设计文档，分成目的、目标、非目标、做法、行为与测试，请我确认。我回复“可以，按这份设计做”之后，它才调用 `writing-plans`。

因为写的是短版设计文档，它没有跑“builder check”。这一步只有完整版设计文档才有：另开一个子代理扮演负责实现的人，读设计文档，列出还需要问的问题。

## writing-plans：计划写决策，不写完整代码

README 里“计划的每个 task 是 2 到 5 分钟的工作量，并附上完整代码”这段说明，没跟上新版。v6.4.2 改了 [`writing-plans`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/writing-plans/SKILL.md) 之后，计划只记负责实现的人自己决定不了的事：改哪个文件、函数签名、测试的断言、规格里的数值。

根据 [RELEASE-NOTES](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/RELEASE-NOTES.md#v642-2026-09-25)，改版的原因是有些模型写计划写到一半，就动手实现整个项目。改用新写法后，作者复现同一个案例，写计划的时间降到原来的四分之一。

这次我拿到的计划有 78 行，只有一个 task：新增 `byMonth`、让 CLI 识别 `--by-month`、补测试和 README。测试写成了具体的断言，实现部分却只有一句话：

```markdown
- [ ] **Step 3: Implement `byMonth(rows)` in `expenses.mjs`**

  先以 `slice(0, 7)` 分组汇总，再按月份排序后建立新对象返回。
```

计划开头有一节 Review Focus，列出规格里隐含的五种输入，例如月份没有排序、同一个月有多笔、`--by-month` 放在文件名前面。根据 skill 的规则，每一种都要补成测试，放进负责那段代码的 task。

最后它请我选执行方式，推荐 Native（在当前对话里实现），理由是只有一个 task、改动约 30 行，为每个 task 派一个子代理不划算。

![终端实际输出：writing-plans 写出 78 行的计划，说明只有一个任务，列出 Subagent-driven 与 Native 两种执行方式，并建议 Native](term-plan.webp){: w="1123" h="901" }
_计划只有一个 task，它建议用 Native 执行（实际输出）_

## 执行：子代理模式每个 task 都有人审

两种执行方式的区别，在于每个 task 做完有没有人审：

| | 子代理模式 | Native |
| --- | --- | --- |
| 实现 | 每 task 新开 | 当前对话 |
| 审查 | 每 task ＋最后 | 只在最后 |
| 用量 | 较多 | 较少 |

子代理模式对应 `subagent-driven-development`，Native 对应 `executing-plans`。两种都把进度记在 `.superpowers/sdd/` 的记录文件里，所以对话被压缩后，AI 能从这份记录接着做。

两种都不会在 task 之间停下来问你。根据 [`subagent-driven-development`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/subagent-driven-development/SKILL.md)，只有四种情况会停：

- 无法恢复或会删数据的操作。
- 和信息安全有关的操作。
- 影响 worktree 以外的操作，例如合并、推送到共享分支、发布。
- 计划错到每条路都只能靠猜。

其他冲突和模糊之处都由它自己决定，并在记录文件里写一行 `Ruling:`，说明决定了什么、为什么，以及错了要付出什么代价。

我想看每个 task 的审查，所以没照它的推荐，选了子代理模式。它先调用 `using-git-worktrees`，用菜单问我要不要开 worktree：

![终端实际输出：using-git-worktrees 弹出菜单，问要在独立的 git worktree 实现还是直接在 main 上做，并说明建立 worktree 前要先把设计与计划 commit 到 main](term-worktree.webp){: w="1123" h="846" }
_开 worktree 之前，它先用菜单问我（实际输出）_

我选了它建议的 Worktree。它先把设计文档和计划 commit 到 main，再用 Claude Code 内置的 worktree 功能开出 `worktree-by-month` 分支。进去后先跑一遍原本的测试，2 个都通过，接着派出 5 个子代理：

| 子代理 | 模型 | 时间 |
| --- | --- | --- |
| Task 1 实现 | Sonnet | 25 秒 |
| Task 1 审查 | Sonnet | 9 秒 |
| 整个分支审查 | Opus | 49 秒 |
| 修 3 个小问题 | Sonnet | 19 秒 |
| 复审修正 | Sonnet | 8 秒 |

![终端实际输出：依次派出实现、任务审查、标示 Opus 5.5 的整个分支审查、修正与复审五个子代理，各自报告完成与花费的秒数](term-subagents.webp){: w="1123" h="1208" }
_五个子代理依次做完，只有整个分支的审查用 Opus（实际输出）_

整个分支的审查用 Opus，是因为 skill 规定最后的审查要用最强的模型。这次审查的结论是可以合并：没有 Critical 或 Important 问题，只有 6 个 Minor。

这 6 个要不要修，它没有问我，而是自己决定修 3 个、留下 3 个。它在记录文件里写了四行 `Ruling:`，修的 3 个合写一行，留下的 3 个各写一行。其中一行是这样的：

```text
Ruling: defer Minor 3 (missing filename → raw stack trace) — pre-existing behavior, outside the spec's scope — costs an ugly error for a bare `--by-month` with no file.
```

留下的 3 个，它都说是改动前就有的问题。我对照原本的代码，“没给文件名就报出一大串错误”和“通过 symlink 路径执行时什么都不打印”确实原本就有。至于小数金额的浮点误差，它说问题出在原本的 `total()`，但这次新加的 `byMonth` 用的是同样的加法，所以也会有同样的误差。

整个分支审查通过后，skill 要求它删掉这次的执行记录。Claude Code 把这条 `rm -rf` 当成危险操作，先停下来问我，我同意了。

执行这一步，Claude Code 显示用了 4 分 20 秒，其中约 50 秒在等我回答 worktree 菜单和删除确认。用量换算约 1.33 美元，其中 Opus 的审查约占 0.34 美元。

## 收尾：finishing 让你选合并、开 PR 或先留着

所有 task 做完后，`finishing-a-development-branch` 先跑一遍完整测试，8 个都通过后才报告结果、列出选项。刚才那四行 `Ruling:` 在这里被改写成白话，标题是“我自己做的决定，以及改错的代价”：

![终端实际输出：报告分支上的两个 commit，列出“我自己做的决定，以及改错的代价”四点，再问要在本地合并、推送并创建 PR，还是先保留分支](term-finish.webp){: w="1123" h="957" }
_四行 Ruling 改写成白话，再问怎么处理分支（实际输出）_

README 写的是四个选项，比这里多一个“丢弃”。但 v7.0.2 的 [`SKILL.md`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/finishing-a-development-branch/SKILL.md) 只列三个，你得明确说要丢弃，它才会删掉这些改动。

我回了“1”，选择在本地合并，它就离开 worktree，回到原本的目录。分支可以直接快进（fast-forward），合并后它在 main 上重跑测试，8 个都通过，再删掉 worktree 和分支，没有推送到任何远程仓库。这一步花了 11 秒。

最终的改动是 `expenses.mjs` 新增 23 行、删掉 3 行，测试新增 47 行、删掉 1 行，README 新增 11 行。设计文档和计划也 commit 进了 repo，以后回头还查得到当初为什么这样做。我自己也在终端跑了一次：

![终端实际输出：--by-month 打印出 2026-11 180 与 2026-12 200，不加参数仍打印总计 380，npm test 的 8 个测试全部通过，git log 从新到旧是修正、功能、设计与计划、init 四个 commit](term-results.webp){: w="1123" h="1097" }
_我自己在终端跑的结果（实际输出）_

## 出问题时，调用 diagnosing-superpowers 读对话记录

如果 skill 该触发却没触发、AI 不按计划走，或用量比预期多，可以直接跟它说：

```text
figure out what went wrong with superpowers in this session
```

这会调用 `diagnosing-superpowers`。根据 [README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#when-something-goes-wrong)，它会读这次对话的记录，逐行指出发生了什么。你同意的话，它还会把记录去掉敏感信息后打包，附在 bug 报告里。

## 和 pstack、mattpocock/skills 比：区别在谁决定要不要走流程

三套都把开发拆成固定步骤，区别在流程从哪里开始、由谁往下推：

| | 入口 | 下一步 | 模型 |
| --- | --- | --- | --- |
| Superpowers | 自动 | 自动接 | 按难度 |
| pstack | 命令 | playbook | 按角色 |
| mattpocock | 命令 | 你调用 | 不指定 |

表上的 mattpocock 指 mattpocock/skills。pstack 和 mattpocock/skills 的数据取自《[mattpocock/skills 与 pstack 对比](/posts/mattpocock-skills-vs-pstack/)》。当时的版本是 pstack `0.15.48` 与 mattpocock/skills `1.3.2`。

- **入口**：Superpowers 不用记命令，但要不要走完整流程由它判断。根据 brainstorming 的 `SKILL.md`，你说不用讨论、直接做，它就照做；要它先讨论，就在请求里讲明。
- **下一步**：Superpowers 的每个 skill 做完会调用下一个。停下来问你的地方是理清需求、批准设计、选执行方式和收尾，这次还问了要不要开 worktree。pstack 也会自己往下做，但会先挑一份 playbook（针对某类任务写好的固定步骤）。mattpocock/skills 则每一步都由你调用。
- **模型**：Superpowers 的子代理模式按任务难度挑模型，简单的 task 用便宜的模型，最后的整体审查用最强的。pstack 在配置文件里按角色指定，mattpocock/skills 则不管模型。
- **产物**：Superpowers 把设计与计划写成 repo 里的文件，和 mattpocock/skills 一样能拿来交接。不过它没有 mattpocock/skills 那样的词汇表与决策记录。
- **规模**：Superpowers 有 15 个 skill，pstack 有 59 个加 22 份 playbook，mattpocock/skills 有 27 个。

三套可以装在同一个 Claude Code 里。但 Superpowers 装在 user 范围时，hook 会在每个 repo 的每个对话开头先调用 skill，平常用另外两套的 repo 也一样。要不要让它自动触发，可以先用 local 范围装在一个 repo，跑一个像这篇一样的小功能，看时间和用量划不划算，再决定要不要装到 user 范围。

## 延伸阅读

- [mattpocock/skills 与 pstack 对比：两套 skill 该装哪一套](/posts/mattpocock-skills-vs-pstack/)：另外两套 skill 的对照。
- [Addy Osmani 的 agent-skills 教程：从 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：另一套开发流程 skill，没有 hook，要自己输入命令。
- [OpenSpec 2.0 教程：从 propose 跑到 archive，看规格怎么累积](/posts/openspec-claude-code-tutorial/)：归档时把这次的规格合进主规格，文中也和 Superpowers 对照。
- [Compound Engineering 教程：plugin 安装与“把学到的写回去”那一步](/posts/compound-engineering-claude-code-tutorial/)：修完 bug 把教训写进 `docs/solutions/`，下次规划先读。
- [pstack 系列导读：这套 skill 是什么、四篇该怎么读](/posts/pstack-series-guide/)：四篇按工作流程排。
- [mattpocock/skills 系列导读：这套 skill 是什么、六篇该怎么读](/posts/mattpocock-skills-series-guide/)：六篇按开发顺序排。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：hook 会在沙箱外执行。
- [Superpowers 的 RELEASE-NOTES](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/RELEASE-NOTES.md)：每一版改了什么。
