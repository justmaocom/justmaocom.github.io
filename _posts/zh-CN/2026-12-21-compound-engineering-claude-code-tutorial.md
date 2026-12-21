---
title: "Compound Engineering 教程：plugin 安装与“把学到的写回去”那一步"
description: "Compound Engineering 是 Every 开源的 Claude Code plugin。这篇用 v3.41.0 修一个时区 bug，让 ce-compound 把教训写进 docs/solutions/，再开新对话加日期筛选，看下一次规划有没有用上这份笔记。"
date: 2026-12-21 20:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, compound-engineering, claude-code, claude-code-plugins, workflow]
media_subpath: /assets/img/posts/compound-engineering-claude-code-tutorial/
image:
  path: cover.zh-CN.webp
  alt: "Compound Engineering 把每次修 bug 学到的事写进 docs/solutions/，下一次规划先读这些笔记。"
mermaid: true
faq:
  - question: "Compound Engineering 要付费吗？"
    answer: "不用。Compound Engineering 是 MIT 许可的开源 plugin，花费只有 coding agent 本身的用量。"
  - question: "只想用 ce-compound，可以不跑整套流程吗？"
    answer: "可以。修完问题后输入 /ce-compound 加一句说明。它会先判断这次的教训值不值得留下，不值得就什么都不写。"
  - question: "docs/solutions/ 要 commit 吗？"
    answer: "要。下一个对话和队友都从 repo 读这些笔记。ce-compound 只写文件、不 commit，我实测时是 ce-debug 把笔记和修复放进同一个 commit。"
  - question: "装了之后，每个对话都会多用 token 吗？"
    answer: "会。按 claude plugin details 的估算，39 个 skill 的说明固定占约 3,695 token。调用某个 skill 时，才加载它的完整内容。"
  - question: "除了 Claude Code，还能用在哪些工具里？"
    answer: "README 列了 14 个支持的工具，包括 Cursor 和 Codex。在 Codex 里用 $ce-plan 这种写法调用 skill。"
---

上次 AI 修 bug 时走错的路，下次开新对话它还记得吗？我用 Compound Engineering 修了一个只在美国时区出错的日期 bug。修完后，ce-compound 把原因和两个失败的修法写进 `docs/solutions/`。

接着我开新对话加一个日期筛选，规划书引用了这份笔记，按笔记的规则建出截止日。这一轮收尾时，ce-compound 判断新的教训都已经有测试挡住，什么都没写。它只把测试装不下的事写成笔记。

代价是时间。修 bug 加写笔记花了 16 分钟，加一个 `--since` 参数从讨论到 commit 花了 44 分钟。我认为值不值得，要看下一个任务会不会碰到同一块代码。

Compound Engineering 是 Every 开源的 plugin，装进 Claude Code 后有 39 个 skill。名字里的 compound 是复利的意思：每做完一件事，就把学到的写回 repo，让下一件事更好做。

> 以 Compound Engineering [v3.41.0](https://github.com/EveryInc/compound-engineering-plugin/releases/tag/compound-engineering-v3.41.0)（2026-12-15 发布）为准。我在 2026-12-21 用 Claude Code 2.1.353 搭配 Opus 5.5 实测。
{: .prompt-info }

## 四个步骤之后，多一步写回 repo

按 [README](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/README.md#the-loop) 的说法，Compound Engineering 的核心是四个 skill。修 bug 时则从 `ce-debug` 开始。

```mermaid
flowchart LR
  B["ce-brainstorm"] --> P["ce-plan"]
  P --> W["ce-work"]
  D["ce-debug"] --> C["ce-compound"]
  W --> C
  C --> S["docs/solutions/"]
  S -.->|下次先读| B
  S -.->|下次先读| P
```

`ce-brainstorm` 理清要做什么，`ce-plan` 写出实现计划。`ce-work` 按计划写代码，再简化、审查、commit。`ce-compound` 把代码里看不出来的教训写进 `docs/solutions/`，下一次规划时 agent 会先读这个文件夹。

README 用一句话讲这个循环：“Run one teaches it. Run two remembers.”这篇就按这句话跑两轮，看第二轮记不记得。

文中的终端截图是把录下的屏幕文字排成图片。我去掉了 Claude Code 的标题栏、输入框和状态栏，并让它用英文回复，其余是原始输出。

## 安装前，先看哪几个 skill 不用问就能跑命令

在项目根目录执行下面两行。第一行添加 Every 的 plugin 市场，第二行安装。

```bash
claude plugin marketplace add EveryInc/compound-engineering-plugin
claude plugin install compound-engineering@compound-engineering-plugin --scope local
```

`--scope local` 只在这个项目、这台电脑上启用。省略时默认是 `user`，会应用到你所有的项目。想让队友 clone 项目后也启用，改成 `--scope project`。

装完后 Claude Code 列出 4 个权限较大的 skill。它们的 `allowed-tools` 允许不经询问就跑任何命令或改任何文件。`ce-product-pulse` 只有你自己输入才会启动，另外三个 Claude 可以自己决定启动。

![终端实际输出：安装成功后列出 4 个 skill 的权限，ce-product-pulse 只在你自己运行时启动，ce-proof、ce-resolve-pr-feedback、ce-sweep 可以不经询问就跑命令或改文件，而且 Claude 可以自己决定启动](term-install.webp){: w="969" h="495" }
_安装时列出不用询问就能跑命令的 skill（实际输出）_

这 4 个 skill 的用途如下，我这次实测的流程都没用到它们。

- `ce-product-pulse`：生成产品报告。
- `ce-proof`：把文档发布到 Proof 分享。
- `ce-resolve-pr-feedback`：处理 PR 上的审查意见。
- `ce-sweep`：整理 Slack 和 GitHub Issues 的反馈。

想看完整清单和 token 成本，执行这行。

```bash
claude plugin details compound-engineering@compound-engineering-plugin
```

这个 plugin 只有 skill，没有 hook、MCP 服务器或子代理定义。按它的估算，39 个 skill 的说明每个对话固定占约 3,695 token，调用某个 skill 时再加载那个 skill 的内容。

## ce-setup 在 CLAUDE.md 加了两条规则

我拿自己写的 `post-archive` 来试。这个 Node.js 小工具读一个文件夹里的 Markdown 文章，按 front matter 里的 `date: 2026-12-01` 按月份列出文章。它有 4 个测试，没有任何依赖。

装好之后，在 Claude Code 里先跑一次设置。

```text
/compound-engineering:ce-setup
```

`ce-setup` 检查了可选的工具，报告 `agent-browser` 和 `ast-grep` 没装，但没有替我装。接着它改了这些文件。

- 创建 `.compound-engineering/config.yaml` 和示例文件，选项全部先注释掉。
- 在 `.gitignore` 加上 `.context/compound-engineering/`，这是 skill 的临时文件夹。
- 在 `CLAUDE.md` 加一行，说明 `docs/solutions/` 放的是过去问题的解法。

最后它问我要不要在 `CLAUDE.md` 再加一条规则：修完问题后，把教训记成测试、规范或 `docs/solutions/` 里的笔记。

![终端实际输出：ce-setup 在 CLAUDE.md 加了一行说明 docs/solutions/ 的用途，接着问要不要加入记录教训的规则，选项是先问再记（推荐）、自动记录、不加规则](term-setup-lessons.webp){: w="973" h="698" }
_ce-setup 问要不要让 agent 修完问题后记录教训（实际输出）_

我选了推荐的 **Ask first**。之后 agent 修完一个问题，如果过程中推翻了原来的想法，会在收尾时问一次要不要跑 `ce-compound`。选 **Run automatically** 则不问直接跑。

它还问了要不要加一条“汇报用大白话写”的规则，我没加。整个设置约 5 分钟，含我回答问题的时间，最后由 `ce-commit` 提交。

## 第一轮：只在洛杉矶早一天的日期 bug

我在 `post-archive` 里埋了一个 bug。在台北跑一切正常，`npm test` 也全部通过，换成洛杉矶时区每篇文章就早一天。

```bash
TZ=America/Los_Angeles node src/cli.js examples/posts
```

日期是 `2026-12-01` 的文章，被列在 `2026-11` 下面，显示成 `2026-11-30`。我把现象原封不动交给 `ce-debug`。

```text
/compound-engineering:ce-debug A user in Los Angeles ran node src/cli.js examples/posts and the post dated 2026-12-01 shows up under 2026-11 as 2026-11-30. Every day is one day early for them. On my machine in Taipei the output is correct and npm test passes.
```

`ce-debug` 先用 `TZ` 复现问题，再写出因果链。JavaScript 把 `new Date('2026-12-01')` 当成 UTC 午夜，程序却用本地时间的 `getDate()` 读回来。洛杉矶比 UTC 慢 8 小时，读到的是 11 月 30 日下午 4 点。

它还试了另一个修法：改用 `getUTCDate()` 这类 UTC 读法。洛杉矶对了，但用本地时间创建的日期，换成在台北差一天。bug 只是搬到了 UTC 的另一边。

它提出的修法是用 `new Date(y, m - 1, d)` 建出本地午夜。我选了“Fix it now”。它先写一个在 5 个时区跑的测试，确认旧代码会失败，再改 `src/posts.js`。

## 简化审查抓到修法本身的 bug

改完之后，`ce-debug` 自动跑 `ce-simplify-code`。5 个审查员并行检查这次的修改，分别看重复代码、质量、效率、测试价值和注释，都跑在 Sonnet 5.5 上。

看重复代码的审查员建议改用字符串写法，更短。它顺便指出一个问题：`new Date(y, m, d)` 遇到 0 到 99 年会自动加上 1900。日期 `0050-01-01` 会变成 1950 年，旧代码解析出来的还是公元 50 年。

```js
// ce-debug 的第一版：0050-01-01 变成 1950 年
new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));

// 简化后的版本：不带时区的日期时间字符串，按本地时间解析
new Date(`${value}T00:00`);
```

第一版在 5 个时区的测试都通过了，因为测试里没有 100 年以前的日期。接着 `ce-code-review` 判断改动只有 10 行、没有风险，用单人的轻量模式审查，没有发现问题。

因为 `CLAUDE.md` 里有 Ask first 那条规则，`ce-debug` 在 commit 前停下来问我要不要记录教训。它列出三个被推翻的想法：台北测试全过不代表日期正确、改用 UTC 读法只会搬走 bug、第一版修法改掉了 0 到 99 年。

![终端实际输出：修复后的质量检查，简化改用 T00:00 字符串写法，也修好了第一版把 0000 到 0099 年变成 1900 到 1999 年的问题，审查没有发现问题；接着问要不要跑 ce-compound 记录教训，推荐 Capture it](term-compound-offer.webp){: w="973" h="800" }
_修完 bug 后，ce-debug 问要不要记录教训（实际输出）_

## ce-compound 写进 docs/solutions 的是什么？

我选了 **Capture it**。按 [`form.md`](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/skills/ce-compound/references/form.md) 的规则，`ce-compound` 会按下面的顺序，挑第一个挡得住同样错误的形式。

1. **统一写法**：错误来自同一件事有两种做法。这要改产品代码，所以只报告，不动手。
2. **检查**：加一个测试或 lint 规则。
3. **规范**：在已有的 `CODING_STANDARDS.md` 加一条。文件不存在时不会新建。
4. **笔记**：写进 `docs/solutions/`，记录代码、测试和规范装不下的理由。

对照这四条，跨时区的测试已经在修 bug 时加进去了，repo 也没有 `CODING_STANDARDS.md`。它最后写了一份笔记，记下测试说不出来的事：试过但失败的修法，以及为什么失败。

```text
docs/solutions/logic-errors/
└── date-only-front-matter-dates-shift-a-day-west-of-utc.md
```

笔记开头的 YAML 记录模块、问题类型、根本原因和标签，下次搜索时用得上。正文分成问题、症状、失败的做法、解法、原理、预防和相关问题。

```markdown
## What Didn't Work

- **Trusting a green `npm test`.** The suite only ever ran in the developer's zone, UTC+8. ...
- **Switching `buildArchive` to UTC getters** ...
  - The bug moves to the other side of UTC instead of going away.
- **Building the date with `new Date(y, m - 1, d)`.**
  - But the multi-argument constructor maps years 0–99 to 1900–1999, so `0050-01-01` became 1950. ...
  - Review caught this before commit, and it was replaced with the string form below.
```

这次跑的是完整模式，多了两个子代理。一个找 repo 里有没有重叠的旧笔记，一个逐条核对笔记里的说法和代码是否一致。

核对的子代理没有找到错误，只补了一个细节：公元 50 年在 UTC 以西也会早一天。`ce-compound` 不会 commit，最后由 `ce-debug` 把修复、测试和笔记放进同一个 commit。第一轮从下命令到 commit 花了 15 分 46 秒。

## 第二轮：新对话里，ce-brainstorm 先翻出这份笔记

我用 `/clear` 清掉对话，请它加一个新功能：只列出某天之后的文章。

```text
/compound-engineering:ce-brainstorm add a --since YYYY-MM-DD option that only lists posts dated on or after that day
```

`ce-brainstorm` 一开始就读了 `README.md`、测试，以及 `docs/solutions/logic-errors/` 下的笔记。它的说明文档没有要求它读这个文件夹。我推测是 `ce-setup` 加进 `CLAUDE.md` 的那一行，让它知道日期相关的工作该先看这里。

![终端实际输出：ce-brainstorm 判断需求清楚、改动小，用轻量模式，汇报会写在多个时区运行的测试，因为 repo 里记录过同样差一天的问题；接着推荐交给 ce-plan 写实现计划](term-brainstorm.webp){: w="973" h="700" }
_ce-brainstorm 提到 repo 里记录过同样的问题（实际输出）_

它判断需求清楚，不另外写需求文档，直接把决定交给 `ce-plan`。交接的内容里写明了笔记的路径，以及笔记的两条规则：日期在本地午夜创建、用本地时间读，新的日期代码要在多个时区跑测试。

`ce-plan` 写出 219 行的计划，放在 `docs/plans/`，其中 4 处引用这份笔记。最关键的是截止日怎么建。

```markdown
- KTD3. **Build the cutoff at local midnight using the string form `parseDate` uses (`YYYY-MM-DDT00:00`), and keep posts whose date is on or after the cutoff (`date >= cutoff`).** Posts and cutoff then share one time frame, which is the rule the solutions doc sets. The alternatives each fail:
  1. `new Date('YYYY-MM-DD')` gives UTC midnight and drops the cutoff day east of UTC.
  2. Comparing the day strings `buildArchive` makes breaks for years below 1000 (`50-01-01` sorts after `2026-12-01`) and lets `NaN-NaN-NaN` through.
  3. `toISOString()` reads the date in UTC.
```

计划的“留待之后”也按笔记写了一条：让 `npm test` 在 UTC 以东和以西各跑一次。这是第一轮笔记推荐、但当时没做的事。

这次结果有两个限制。笔记的预防部分本来就拿“日期筛选参数”当例子，而我是故意挑同一块代码来测。下一个任务如果和日期无关，这份笔记只会躺在文件夹里。

另外，代码里已经有 `parseDate` 和跨时区测试，仔细读代码的 agent 也可能做对。笔记多给的是失败过的做法。KTD3 列出的第一个错误选项，就是第一轮的 bug 本身。

## 规划和实现又花了 40 多分钟

计划写完后，`ce-plan` 交给 `ce-doc-review` 审。它先派一个轻量审查员。审查员发现计划会让原本能跑的命令失败，例如多给一个参数，这算改了 CLI 的行为约定，于是升级成 4 人审查。

4 个审查员分别看范围、一致性、可行性，最后一个专门挑毛病。跑得最久的是挑毛病的那个，花了 4 分 54 秒。最后只改了一处用词，把“不早于截止日”改成明确的 `date >= cutoff`。

我选了 **Start ce-work**。`ce-work` 按两个实现单元写代码和测试，再跑同样 5 人的简化审查与轻量 code review。审查抓到一个真问题：文件夹参数传空字符串时，新代码会打印 stack trace。

![终端实际输出：ce-work 汇报 --since 完成并提交到 feat/since-date-filter，说明行为、被拒绝的输入、23 个测试在三个时区都通过、审查发现空字符串参数会崩溃并已修好、4 个 commit，最后问要不要跑 ce-compound 记录三个被推翻的想法](term-work-done.webp){: w="971" h="1145" }
_ce-work 的最终汇报（实际输出）_

最后 23 个测试在默认时区、洛杉矶和台北都通过，4 个 commit 留在 `feat/since-date-filter` 分支。这个 repo 没有设置远程仓库，所以它没有推送或开 PR。

## 第二轮的 ce-compound 什么都没写

`ce-work` 收尾时，同样按 `CLAUDE.md` 的规则问我要不要记录教训。这次它列出三个被推翻的想法。

- 审查抓到空字符串参数会让程序崩溃。
- 计划第一版的比较写法，会留下读不出日期的文章。
- 第一批测试在去掉日期格式检查后，仍然全部通过。

我答应后，`ce-compound` 花了 1 分 8 秒，结论是不写。三个教训都已经有测试挡住，它也确认去掉对应的检查时，测试会失败。

![终端实际输出：ce-compound 报告 Nothing was written，三个教训都已有测试挡住，表格列出每个教训、对应的测试，以及怎么确认测试挡得住；最后说明第一轮的日期笔记仍然正确，不需要更新](term-compound-nothing.webp){: w="1360" h="736" }
_第二轮的 ce-compound 判断测试已经挡住，不写笔记（实际输出）_

这对应前面四种形式的第 2 种。检查已经存在，再写笔记只会重复测试说过的事。它也重读了第一轮的笔记，判断内容仍然正确，不需要更新。

第三个教训背后的习惯是“每个检查单独弄坏一次，看测试会不会失败”。它认为这是一般的测试习惯，不是这个项目特有的事，所以也不写。

两轮实测的时间如下，含我回答问题、点同意的时间。

| 步骤 | 时间 | 子代理 |
| --- | --- | --- |
| `ce-setup` | 约 5 分 | 0 |
| 第一轮 `ce-debug` | 15 分 46 秒 | 7 |
| 第二轮 brainstorm | 约 1.5 分 | 0 |
| 第二轮 plan | 约 20 分 | 6 |
| 第二轮 work | 约 23 分 | 5 |
| 第二轮 compound | 1 分 8 秒 | 0 |

一个只有 48 行可执行代码的参数，规划和实现的时间差不多。18 个子代理有 14 个跑在 Sonnet 5.5，1 个用 Haiku 5.5，另外 3 个沿用主对话的 Opus 5.5。

## 和 Superpowers、OpenSpec 比，下一次会读到什么？

三套工具都会先规划再实现，区别在做完之后留下什么，给下一次用。

| 工具 | 每次留下 | 下一次怎么用 |
| --- | --- | --- |
| Compound Engineering | 计划与教训笔记 | 规划前先读笔记 |
| OpenSpec | 同步进主规格 | 提案时改原需求 |
| Superpowers | 设计文档与计划 | 每次写新的一份 |

OpenSpec 的主规格记的是系统现在该怎么运作。Compound Engineering 的笔记记的是哪里踩过坑、为什么。我认为两者回答的是不同的问题，可以并存。

最有力的反对意见是：写进 `CLAUDE.md` 不就好了？`CLAUDE.md` 每个对话都会读，适合每次都要遵守的规则。

一次 bug 的来龙去脉放进 `CLAUDE.md`，每个对话都得多读一段多半用不到的文字。`ce-setup` 也只在 `CLAUDE.md` 放一行指向 `docs/solutions/`，内容留在笔记里。

我会把 `ce-compound` 单独拿来用。修完一个让我意外的 bug，就跑一次，让它决定要写测试、规范还是笔记。整套从 brainstorm 到 work 的流程，我留给会碰到多个文件、要先想清楚的功能。

想试的话，在一个常踩同类坑的 repo 里，修完下一个 bug 时跑 `ce-compound`。等下次在同一块代码加功能，看 `ce-plan` 有没有引用那份笔记。

## 常见问题

**Compound Engineering 要付费吗？**

不用。Compound Engineering 是 MIT 许可的开源 plugin，花费只有 coding agent 本身的用量。

**只想用 ce-compound，可以不跑整套流程吗？**

可以。修完问题后输入 /ce-compound 加一句说明。它会先判断这次的教训值不值得留下，不值得就什么都不写。

**docs/solutions/ 要 commit 吗？**

要。下一个对话和队友都从 repo 读这些笔记。ce-compound 只写文件、不 commit，我实测时是 ce-debug 把笔记和修复放进同一个 commit。

**装了之后，每个对话都会多用 token 吗？**

会。按 claude plugin details 的估算，39 个 skill 的说明固定占约 3,695 token。调用某个 skill 时，才加载它的完整内容。

**除了 Claude Code，还能用在哪些工具里？**

README 列了 14 个支持的工具，包括 Cursor 和 Codex。在 Codex 里用 $ce-plan 这种写法调用 skill。

## 延伸阅读

- [OpenSpec 2.0 教程：从 propose 跑到 archive，看规格怎么累积](/posts/openspec-claude-code-tutorial/)：把每次的规格合进主规格的另一种做法。
- [Superpowers 教程：v7 的安装与完整流程，对照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)：靠 hook 自动接手的规划与实现流程。
- [Addy Osmani 的 agent-skills 教程：从 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：从 `SPEC.md` 开始的开发流程。
- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：哪些规则该放进每次都读的文件。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：装 plugin 前要看的权限与文件。
- [Compound Engineering 的 ce-compound 说明](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/docs/guides/ce-compound.md)：官方对写回这一步的说明。
