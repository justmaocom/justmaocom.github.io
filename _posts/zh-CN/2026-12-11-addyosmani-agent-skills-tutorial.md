---
title: "Addy Osmani 的 agent-skills 教程：从 spec 跑到 ship"
description: "agent-skills 是 Addy Osmani 写的开发流程 skill 套件，有 26 个 skill 和 10 个命令。这篇用 0.6.19 在 Claude Code 跑完 spec、build、review 到 ship，也记下命令要加前缀、大白话请求没触发 skill 这两件事。"
date: 2026-12-11 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, addyosmani, claude-code, workflow, code-review]
media_subpath: /assets/img/posts/addyosmani-agent-skills-tutorial/
image:
  path: cover.zh-CN.webp
  alt: "agent-skills 教程。小功能像船过船闸，每道闸门都要有人转动转轮才会打开，一路从规格走到上线。"
mermaid: true
---

我在装了 agent-skills 的 Claude Code 输入 `/spec`，得到的是 `Unknown command`，要输入 `/agent-skills:spec` 才能用。输对之后，它按流程从写规格一路做到上线前检查 ship。

ship 的结论是 GO 或 NO-GO，NO-GO 代表不准上线。这次它判了两次 NO-GO，第二次抓到的正是上一轮修复带进来的性能问题。但改用大白话提需求时，它两次都没有调用任何 skill，所以这套 skill 要靠你自己输入命令。

> 以 agent-skills [0.6.19](https://github.com/addyosmani/agent-skills/tree/57d90c8b288b6d87787e6451f24af6e095ef4488)（2026-12-03 发布）为准，Claude Code 的 marketplace 安装的就是这个 commit。我在 2026-12-11 用 Claude Code 2.1.345 搭配 Sonnet 5.5（默认的 medium effort）实测。
{: .prompt-info }

## agent-skills 把开发拆成六个阶段，每个阶段有对应的 skill

agent-skills 是 Addy Osmani 写的一套 skill，让 coding agent（会自己改文件、跑命令的 AI）按资深工程师的流程开发。skill 是写给 AI 看的操作说明，平时只露出描述，用到时才加载全文。README 说内容取材自 Google 的工程文化。

README 把开发分成 Define、Plan、Build、Verify、Review、Ship 六个阶段。26 个 skill 里有 25 个按阶段分组，例如 Define 有 `spec-driven-development`，Review 有 `code-review-and-quality`。第 26 个 `using-agent-skills` 负责指出哪个阶段该用哪个 skill。

skill 之外还有两样东西：

- **10 个命令**：例如 `spec`、`plan`、`build`、`test`、`review`、`ship`，每个命令会加载对应的 skill。命令都设了 `disable-model-invocation: true`，只有你输入了才会跑，AI 不会自己调用。
- **5 个 persona**：子代理（另外开一个 AI 去做子任务）的角色设定，例如 code-reviewer、security-auditor、test-engineer。`ship` 会同时派这三个去审查。

它的 skill 有一个共同写法：26 个里有 25 个附了“Common Rationalizations”表，列出 AI 想跳过步骤时常用的借口，并逐条反驳。例如 [`test-driven-development`](https://github.com/addyosmani/agent-skills/blob/57d90c8b288b6d87787e6451f24af6e095ef4488/skills/test-driven-development/SKILL.md) 的第一条是“等程序能跑再补测试”，旁边的回答是“你不会补的”。

## 安装：Claude Code 用 plugin，装了不会在后台跑任何东西

在 Claude Code 里输入这两行，先添加 marketplace，再安装 plugin：

```text
/plugin marketplace add addyosmani/agent-skills
/plugin install agent-skills@addy-agent-skills
```

我实测时改在终端里安装，并把范围限定在测试用的 repo：

```bash
claude plugin marketplace add addyosmani/agent-skills
claude plugin install agent-skills@addy-agent-skills --scope local
```

plugin 只装在这个 repo，但添加 marketplace 的记录写进了用户级的 `~/.claude/settings.json`。装好后输入 `/skills`，列表里就有 26 个 `agent-skills:` 开头的 skill。

这个 plugin 没有注册任何 hook（在固定时机自动执行的 shell 命令）。repo 的 `hooks/` 目录仍有几个脚本，要自己写进配置才会执行。

根据 [0.6.10 的 release notes](https://github.com/addyosmani/agent-skills/releases/tag/0.6.10)，它原本会在每次对话开始时塞入 `using-agent-skills`，后来去掉了。release notes 写的理由是 Claude Code 已经会根据 skill 的描述自己挑 skill。`using-agent-skills` 是一份教 AI 挑 skill 的说明，再塞进来等于有两套机制在挑，每次对话还多花约 3.5k token。

装之前要看哪些文件、三种安装范围各写进哪里，见《[Claude Code plugin 安全安装](/posts/claude-code-plugin-safe-install/)》。其他工具可以用 README 列的 `npx skills add` 一次装 26 个 skill，做法见《[npx skills add 教程](/posts/npx-skills-add-install-review/)》。Codex、Gemini CLI 等工具，README 另外列了各自的安装方式。

## 命令一律加上 agent-skills: 前缀

README 只提醒 `/review` 和 Claude Code 内置的命令同名，要改成输入 `/agent-skills:review`。我实际输入了 `/spec`，Claude Code 直接返回 `Unknown command`，改成输入完整名称才加载 skill：

![终端实际输出：输入 /spec 时显示 Unknown command，改成输入 /agent-skills:spec 后加载 spec-driven-development 这个 skill](term-unknown.webp){: w="1117" h="286" }
_只输入 /spec 用不了，要输入 /agent-skills:spec（实际输出）_

输入 `/review` 时，自动补全列表的第一项是内置的 `/code-review`，agent-skills 的版本排在后面。另外两个名称也被内置功能占用了，直接输入会跑到别的地方：

| 直接输入 | 对应到 |
| --- | --- |
| `/review` | 内置 `/code-review` |
| `/plan` | 内置 plan mode |
| `/ship` | 内置开 PR 流程 |

所以下面每个命令，我都输入完整名称。

## 一次完整流程：给 readtime 加上中文支持

我准备了一个 Node.js 小工具 readtime，附了两个测试。它读 Markdown 文件，用空格切出英文单词，再除以每分钟 200 个词，打印阅读时间。问题是中文没有空格，一整段中文会被算成 1 个词。

我要它做的事是“中文字要另外算，代码块不要算进阅读时间”。我依次用了 spec、build、review、ship 四个命令，流程如下图，图中省略了 `/agent-skills:` 前缀：

```mermaid
flowchart TD
  A["spec"] --> B{批准 SPEC？}
  B -->|否| A
  B -->|是| C[自动写计划]
  C --> D["build auto"]
  D --> E["review"]
  E --> F["ship"]
  F --> G{有 blocker？}
  G -->|有| N[NO-GO]
  N --> H[修复后再跑 ship]
  H --> F
  G -->|没有| I[GO]
  class I pass
  class N fail
```

各节附的终端截图，是把录下的终端文字重新排版成图片：去掉了 Claude Code 的顶部信息和输入框，省略的段落用 `⋮` 表示，其余都是原始输出。执行 shell 命令前 Claude Code 会先问要不要允许，下面的时间都包含这段等待。

## spec：先写出 SPEC.md，再问三个问题

我输入：

```text
/agent-skills:spec 给 readtime 加上中文支持：中文字要另外算，代码块不要算进阅读时间
```

它先确认项目里没有 `SPEC.md`，读完五个文件，就写出 90 行的 `SPEC.md`。内容有目标、7 条假设、要做与不做的边界、7 条可测试的成功条件，以及这一版先不处理的事项。写完才回头问我三个问题：

![终端实际输出：spec 已存成 SPEC.md，摘要写中文每分钟 300 字、英文每分钟 200 词、代码块整段排除，再请我确认中文速度、行内 code 是否计入、要不要 --wpm 参数](term-spec.webp){: w="1117" h="430" }
_先写好 SPEC.md，再请我确认三点（实际输出）_

命令的说明写的是先问清楚需求，再产出规格。但它这次是先用默认值写完，再把不确定的地方列成问题，每个问题后面都附上它的默认答案。

我回复：

```text
300 字/分可以，行内 code 照常计入，不用 --wpm。批准这份 spec。
```

它把我的决定写回 `SPEC.md`，标上 `Status: approved`。接着它自己调用 `planning-and-task-breakdown`，写出 `tasks/plan.md` 和 `tasks/todo.md`，我并没有输入 `/agent-skills:plan`。它会自己往下接，是因为 `spec-driven-development` 本身就规定了 Specify、Plan、Tasks、Implement 四个步骤，每一步都要你批准才往下走。

计划分成 3 个 phase、4 个 task，每个 task 都先写测试，每个 phase 结束时有一个检查点。

## build auto：把输入命令当成批准，4 个 task 各一个 commit

`/agent-skills:build` 一次做一个 task。加上 `auto`，它就把整份计划做完，中间不停下来：

```text
/agent-skills:build auto
```

根据命令说明，`auto` 只有一个关卡：拿出计划，等你明确回复 approve、go 或 yes。我还没批准计划就直接输入了这行，它却把输入命令这个动作当成批准，并在开头和结尾各说了一次。

接着它先把规格和计划 commit 起来，再依次做 4 个 task。前 3 个 task 都先写测试、确认会失败，才写代码让它通过，第 4 个 task 补上 CLI 测试和 README。每个 task 跑完全部测试就 commit：

![终端实际输出：build auto 说明把执行命令当作批准、先提交规划文件，加载 incremental-implementation 与 test-driven-development，最后列出 4 个 task 的 commit、12 个测试全部通过，并提醒我还没明确批准 plan](term-build.webp){: w="1117" h="808" }
_4 个 task 各一个 commit，结尾提醒我没有明确批准（实际输出）_

这一步约 3 分钟。12 个测试全部通过，拿 readtime 附带的示例文件 `sample.md` 跑，也输出了 `1 min read`。

但它漏了一个 bug。我自己试了 `wordCount('中文，測試。')`，结果是 2 个词：全角标点被当成英文单词，按每分钟 200 词计入。规格的第 5 条成功条件写着中文标点不增加字数，它却只给汉字计数写了测试，没测英文单词那一边。

## review：抓到违反规格的 bug，还用变异测试找出测试漏洞

```text
/agent-skills:review
```

它加载 `code-review-and-quality`，先确认工作目录干净，再拿可疑的输入实际跑一次。结论是 Request changes，第一项就是标点的 bug，附上实际和预期的数字：

![终端实际输出：审查结论为 Request changes，Required 第 1 项是中文标点被当成英文单词计算、违反 spec 成功条件 5，表格列出实际与预期的字数和分钟数，并建议英文单词只计含字母或数字的 token](term-review.webp){: w="1117" h="736" }
_审查抓到违反 spec 第 5 条成功条件的 bug（实际输出）_

它还在临时副本上做了变异测试，也就是故意把程序改坏，看测试会不会失败。它试了三种改法，测试全都没拦下，于是把这三处列成要补的测试。整个审查约 1 分钟。

我回复“第 1、2、3 点都修，按 TDD 来”。第 2 点是判断代码块结尾的条件太宽松，第 3 点就是这三处缺少的测试。它先补上会失败的测试再改代码，测试增加到 19 个，重跑变异测试时试了五种改法（含上次那三种），每一种都会让测试失败。

## ship：并行派三个 persona，第一轮判 NO-GO

```text
/agent-skills:ship
```

根据命令说明，改动在 2 个文件、50 行以内，而且没碰到认证、支付、数据访问或配置时，可以不派 persona。这次改了 6 个文件、约 300 行，所以它在后台同时派出 code-reviewer、security-auditor 和 test-engineer：

![终端实际输出：ship 说明 diff 涉及 6 个文件约 300 行，并行派出三个 persona，三个分别在 41 秒、56 秒、1 分 51 秒完成，结论是 NO-GO，blocker 是通过 symlink 执行 CLI 时没有输出](term-ship.webp){: w="1117" h="772" }
_三个 persona 并行审查，结论是 NO-GO（实际输出）_

报告列出一个 blocker（ship 前必须修的问题）和三条修复建议：

- **blocker**：用 `npm link` 安装后，CLI 通过 symlink 执行，什么都不打印，退出码却是 0。这个 bug 是我写 readtime 时就有的，这次的改动没有碰到。
- **假的代码块**：像 <code>&#96;&#96;&#96;x&#96;&#96;&#96; ok</code> 这样的行会被当成代码块开头，后面整份文档都不算。code-reviewer 和 test-engineer 各自都发现了。
- **英文单词数变了**：review 后为了排除标点，`a - b --- c` 从 5 个词变成 3 个，和规格“纯英文行为不变”不符。它建议保留新算法，改写规格。
- **错误信息**：没给文件名、文件不存在或路径是目录时，会打印一大串堆栈。

security-auditor 有一项误报：它说 `.claude/settings.local.json` 被 commit 了。主对话（派出三个 persona 的那个对话）没有全盘接受，先用 `git ls-files`、`git log` 和 `git check-ignore` 核实。这个文件从没进过版本控制，还被我的全局 gitignore 排除，所以主对话把这项剔掉了。

NO-GO 的报告里也附了回滚（rollback）计划：出问题时要 `git revert` 哪几个 commit、多久能恢复。根据命令规则，没有回滚计划就不能给 GO。

我请它按建议全部修复，测试增加到 26 个。为了拦下假的代码块，它在判断代码块开头的 regex 里多加了一段检查。它接着自己把结论改成 GO，但没有重新派出三个 persona，只重跑了之前的检查，这一点它自己也说明了。

## 没下命令时，两次大白话请求都没有触发 skill

README 说 skill 也会根据你在做的事自动启用，前面提到 0.6.10 去掉开场注入的理由也是这一点。修到这里，我先清空对话，用大白话提了一个新功能：

```text
给 readtime 加一个 --json 参数，输出分钟数、汉字数和英文单词数
```

这次没有出现任何 `Skill(agent-skills:…)`。它读完文件就直接改代码，改完才更新测试，也没有 commit：

![终端实际输出：用大白话请它加上 --json 参数后，它直接读文件并用 Bash 改代码，没有加载任何 agent-skills 的 skill](term-plain.webp){: w="1117" h="340" }
_用大白话提需求时，它没有加载任何 skill（实际输出）_

`test-driven-development` 的描述明明写着“实现任何逻辑时使用，即使请求没提到测试”。接着我说：

```text
merge 前帮我 review 这次 --json 的改动
```

`code-review-and-quality` 的描述也写着“merge 之前使用”，结果同样没触发。这次的审查说可以 merge，附了五点建议，但没有按这个 skill 规定的五个维度分类，也没有拿输入实际跑。

## 修完后再跑一次 ship，才抓到修复带进来的新问题

试完之后，我把 --json 的改动还原，用 `claude --resume` 回到原来的对话，再输入一次 `/agent-skills:ship`。主对话这次派 persona 时特别交代，要查上一轮的修复有没有带进新问题，例如前面改过的那个 regex 的性能。结果又是 NO-GO：

![终端实际输出：第二次 ship 判 NO-GO，blocker 是 fence 开头的 regex 有二次方时间复杂度，表格列出 2.5 万、5 万、10 万个反引号分别耗时 183、731、2,944 毫秒，修复前同样的输入是 0 毫秒](term-ship2.webp){: w="1117" h="592" }
_第二次 ship：上一轮的修复让 regex 变慢（实际输出）_

security-auditor 发现，一行里的反引号一多，处理时间会随反引号数量的平方增长，10 万个反引号就要 2.9 秒。主对话也承认，上一轮的检查只验证行为对不对，没有测时间。

我再请它按建议全部修复。它改成线性的写法并补上性能测试，又一次自己改判 GO，同样没有重新派 persona。第三次输入 `/agent-skills:ship`，三个 persona 都没找到 Medium 以上或 Required 的问题，这次才是 GO：

![终端实际输出：第三次 ship 的三个 persona 分别在 32 秒、1 分 29 秒、3 分 10 秒完成，结论是 GO，三份报告都没有 Critical、High、Medium 或 Required，blocker 为无](term-ship3.webp){: w="1117" h="502" }
_第三次 ship，三个 persona 都看过才给 GO（实际输出）_

这次 GO 仍附了四条修复建议：一项是文件名里少数控制字符没有转义，属于 Low，其余三项都是测试要加强的地方。重跑的两次 ship 各花约 4 分钟。

装好之后，按 spec、build、review、ship 的顺序自己输入命令，plan 不用输入，spec 批准后会自己接上。NO-GO 修完后它会自己改判 GO，这时要再输入一次 `/agent-skills:ship`，让三个 persona 重新看一遍。

## 延伸阅读

- [Superpowers 教程：v7 的安装与完整流程，对照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)：另一套开发流程 skill 的安装与实测。
- [OpenSpec 2.0 教程：从 propose 跑到 archive，看规格怎么累积](/posts/openspec-claude-code-tutorial/)：同样从规格开始，归档时合进主规格。
- [Compound Engineering 教程：plugin 安装与“把学到的写回去”那一步](/posts/compound-engineering-claude-code-tutorial/)：把修 bug 学到的事写成笔记，下次规划先读。
- [mattpocock/skills 与 pstack 对比：两套 skill 该装哪一套](/posts/mattpocock-skills-vs-pstack/)：另外两套 skill 怎么选。
- [npx skills add 教程：装进 Claude Code、Codex 前先审查](/posts/npx-skills-add-install-review/)：在其他 agent 安装的方式。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：安装范围与要先读的文件。
- [agent-skills 的 release notes](https://github.com/addyosmani/agent-skills/releases)：每一版改了什么。
