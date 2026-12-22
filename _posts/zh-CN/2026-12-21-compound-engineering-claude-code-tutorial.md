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
    answer: "不用。Compound Engineering 是采用 MIT 许可证的开源插件，你只需要支付使用 coding agent 的费用。"
  - question: "只想用 ce-compound，可以不跑整套流程吗？"
    answer: "可以。解决问题后，输入 /ce-compound，再用一句话说明刚才修复了什么。它会先判断这次的经验值不值得记录，不值得就什么都不写。"
  - question: "需要把 docs/solutions/ 提交到代码仓库吗？"
    answer: "需要。把笔记提交到代码仓库，下次新建对话时 agent 能找到，团队成员也能看到。ce-compound 只写文件，不会提交。我实测时是 ce-debug 把笔记和修复代码一起提交的。"
  - question: "安装后，每次新建对话都会额外消耗 token 吗？"
    answer: "会。按 claude plugin details 的估算，每次新建对话，39 个 skill 的说明就会占用约 3,695 个 token。调用某个 skill 时，才会加载它的完整内容。"
  - question: "除了 Claude Code，还支持哪些工具？"
    answer: "README 列出了 14 个支持的工具，包括 Cursor 和 Codex。在 Codex 里，输入 $ce-plan 就可以调用 ce-plan。"
---

上次修 bug 时，AI 试过哪些办法，换个对话它还记得吗？我用 Compound Engineering 修了个让文章日期提前一天的 bug，`ce-compound` 记下了两种没奏效的方案。我清空对话，让它加个日期筛选功能，结果新的实现计划里有 4 处引用了这份笔记。

> 以 Compound Engineering [v3.41.0](https://github.com/EveryInc/compound-engineering-plugin/releases/tag/compound-engineering-v3.41.0)（2026-12-15 发布）为准。我在 2026-12-21 用 Claude Code 2.1.353 搭配 Opus 5.5 实测。
{: .prompt-info }

## 修完 bug 留下的笔记，下一次怎么用？

Compound Engineering 是 Every 开源的 Claude Code 插件，名字里的 compound 取自“复利”。[README](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/README.md#the-loop) 的原话是“Run one teaches it. Run two remembers.”

我在同一个项目里试了两轮。第一轮让 `ce-debug` 修 bug，修好后 `ce-compound` 在 `docs/solutions/` 里留下了一份笔记。图中的两条虚线对应第二轮，讨论新功能和制定实现计划时都用到了这份笔记。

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

第二轮加功能时，我用了 4 个 skill。先跟 `ce-brainstorm` 理清需求，再让 `ce-plan` 制定实现计划。`ce-work` 按计划写代码，精简和审查完再提交。

最后，`ce-compound` 会判断这次有哪些经验值得保留。如果需要写笔记，就把它保存到 `docs/solutions/`。

第一轮修 bug、写笔记，一共花了 16 分钟。第二轮只加了一个 `--since` 参数，从讨论到提交代码花了 44 分钟。

花这么多时间值不值？我认为这取决于下次还会不会改到这块代码。

我把录下来的终端输出重新排版，做成了文中的图片。我让 Claude Code 用英文回复，排版时去掉了标题栏、输入框和状态栏，其余文字都按原样保留。

## 安装前，先看哪几个 skill 不用问就能跑命令

安装时，Claude Code 提醒我有 4 个 skill 可以直接修改文件、执行命令，无需事先征得我的同意。这次实测没用到这 4 个 skill。

| Skill | 用途 | 谁能启动 |
| --- | --- | --- |
| `ce-product-pulse` | 生成产品报告 | 只有你自己 |
| `ce-proof` | 将文档发布到 Proof 并分享 | 你或 Claude |
| `ce-resolve-pr-feedback` | 处理 PR 上的审查意见 | 你或 Claude |
| `ce-sweep` | 整理 Slack 和 GitHub Issues 的反馈 | 你或 Claude |

安装界面列出的 `allowed-tools` 权限显示，这 4 个 skill 都能创建或修改任意文件。`ce-resolve-pr-feedback` 能执行任意 `bash` 或 `python3` 命令，另外 3 个能执行任意 shell 命令。

![Claude Code 安装成功后显示 4 个 skill 的权限。只有用户能启动 ce-product-pulse，Claude 可以自行启动 ce-proof、ce-resolve-pr-feedback 和 ce-sweep。启动后，这些 skill 都可以直接执行命令或修改文件。](term-install.webp){: w="969" h="495" }
_安装时，Claude Code 会列出这些 skill 的权限。_

想在自己的项目里试用，可以在项目根目录执行下面两条命令。第一条添加 Every 的插件市场，第二条安装插件。

```bash
claude plugin marketplace add EveryInc/compound-engineering-plugin
claude plugin install compound-engineering@compound-engineering-plugin --scope local
```

`--scope local` 表示只在当前电脑的当前项目中启用插件。省略 `--scope` 时，默认值是 `user`，对你的所有项目都生效。想让团队成员克隆项目后也能用，就改成 `--scope project`。

安装完成后，执行下面的命令，查看完整的 skill 列表和预计消耗的 token 数。

```bash
claude plugin details compound-engineering@compound-engineering-plugin
```

这个插件包含 39 个 skill，没有 hook、MCP 服务器，也没有自定义子代理。按 `claude plugin details` 的估算，每次新建对话，光是这些 skill 的说明就会占用约 3,695 个 token。调用某个 skill 时，才会加载它的完整内容。

## ce-setup 在 CLAUDE.md 加了两条规则

在同一个项目的根目录启动 Claude Code，执行下面的命令完成初始化配置。

```text
/compound-engineering:ce-setup
```

我用自己写的 `post-archive` 做了测试。这个 Node.js 小工具读取指定目录下的 Markdown 文章，按月份分组显示。日期来自每篇文章开头的元数据（front matter），比如 `date: 2026-12-01`。

`ce-setup` 提示我没装 `agent-browser` 和 `ast-grep`。这两个工具是可选的，它没有自动安装，接着对项目做了几处修改。

- 创建 `.compound-engineering/config.yaml` 和示例文件，里面的配置项默认都被注释掉了。
- 把 `.context/compound-engineering/` 加到 `.gitignore`，让 Git 忽略 skill 存放临时文件的目录。
- 在 `CLAUDE.md` 里加了一行，说明 `docs/solutions/` 存放的是以往问题的解决方案。

你可以打开项目根目录下的 `CLAUDE.md`，看看有没有这行说明。接着，`ce-setup` 问我要不要再加一条规则，让 agent 解决问题后，视情况补充测试、更新开发规范或写一份笔记。

![ce-setup 在 CLAUDE.md 中说明 docs/solutions/ 的用途，接着询问解决问题后该如何记录经验。可选项包括先询问、自动记录和不添加这条规则。](term-setup-lessons.webp){: w="973" h="698" }
_ce-setup 推荐选择 Ask first，让 agent 记录之前先征求你的意见。_

我选了 **Ask first**。这样一来，排查问题时如果发现之前的判断有误，agent 就会在收尾时问我要不要运行 `ce-compound`。选 **Run automatically** 就会跳过确认，直接运行。

它还问我要不要加一条规则，要求 agent 用通俗易懂的语言汇报结果。这条我没加。算上我回答问题的时间，整个配置过程大约花了 5 分钟，最后由 `ce-commit` 提交更改。

## 第一轮，为什么 12 月的文章在洛杉矶跑到了 11 月？

接下来是我在 `post-archive` 里做的两轮测试。命令中的 `src/cli.js` 和 `examples/posts` 都是这个项目里的路径。想在自己的项目里试，可以挑一个遇到过的 bug，把复现步骤和预期结果告诉 `ce-debug`。

`post-archive` 没有外部依赖，原来有 4 个测试。我在代码里埋了一个 bug，在台北运行 `npm test`，4 个测试依然全部通过。接着我在项目根目录执行下面的命令，用 `TZ` 把这次运行的时区设为洛杉矶。

```bash
TZ=America/Los_Angeles node src/cli.js examples/posts
```

结果，每篇文章的日期都提前了一天。`2026-12-01` 那篇显示成了 `2026-11-30`，还被归到了 11 月。我把看到的现象直接告诉了 `ce-debug`。

```text
/compound-engineering:ce-debug A user in Los Angeles ran node src/cli.js examples/posts and the post dated 2026-12-01 shows up under 2026-11 as 2026-11-30. Every day is one day early for them. On my machine in Taipei the output is correct and npm test passes.
```

`ce-debug` 用 `TZ` 复现了问题。JavaScript 把 `new Date('2026-12-01')` 解析为 UTC 时间 12 月 1 日零点，程序却调用 `getDate()` 按本地时间读取日期。

同一时刻，台北是 12 月 1 日早上 8 点，洛杉矶是 11 月 30 日下午 4 点。只要本地时间比 UTC 慢，程序就会把文章归到前一天。

它还尝试了另一种修复方案，改用 `getUTCDate()` 这类方法按 UTC 读取日期。洛杉矶的结果对了，可一碰到按本地时间创建的日期，台北的结果又提前了一天。这个 bug 只是从 UTC 的一边搬到了另一边。

`ce-debug` 建议改用 `new Date(y, m - 1, d)`，将时间设为本地时间零点。我选了 **Fix it now**。它先写了一个会在 5 个时区运行的测试，确认原来的代码无法通过，再修改 `src/posts.js`。

## 简化审查抓到修法本身的 bug

改完后，`ce-debug` 自动运行了 `ce-simplify-code`，让 5 个 agent 同时审查这次改动。它们都用 Sonnet 5.5，各自负责检查一项。

- 有没有重复代码
- 代码质量如何
- 执行效率如何
- 测试是否有用
- 注释是否恰当

负责检查重复代码的 agent 建议直接用字符串，写起来更简洁。它还发现，年份在 0 到 99 之间时，`new Date(y, m, d)` 会自动给年份加上 1900。原来能正确解析为公元 50 年的 `0050-01-01`，改完就变成了 1950 年。

```js
// ce-debug 的第一版：0050-01-01 变成 1950 年
new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));

// 简化后的版本：不带时区的日期时间字符串，按本地时间解析
new Date(`${value}T00:00`);
```

第一版修复方案在 5 个时区都通过了测试，因为测试数据里没有公元 100 年以前的日期。改用字符串后，`ce-debug` 又在 5 个时区分别运行了一次 `npm test`。它还重新验证了公元 100 年以前的日期能否正确解析，随后再次执行了最初出错的命令。

`ce-code-review` 判断这次只改了 10 行代码，风险较低，于是只派了一个 agent 做轻量级审查，没发现问题。

根据 `CLAUDE.md` 里的 Ask first 规则，`ce-debug` 在提交前停下来，问我要不要记下这次发现的三个错误假设。

![ce-debug 报告改用 T00:00 后，0000 到 0099 年不会再被当成 1900 到 1999 年。代码审查没有发现其他问题。提交前可以选择 Capture it 或 Skip。](term-compound-offer.webp){: w="973" h="800" }
_选中 Capture it，ce-debug 就会在提交前运行 ce-compound。_

## ce-compound 写进 docs/solutions 的是什么？

我选了 **Capture it**。根据 [`form.md`](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/skills/ce-compound/references/form.md)，`ce-compound` 会依次评估下面 4 种方案，找到能避免同类错误再次发生的方案就停下来。

1. **统一写法**。如果同一件事有两种写法，容易用错，就考虑统一。由于这需要修改产品代码，`ce-compound` 只提建议，不会直接改。
2. **增加检查**。补一个测试或一条 lint 规则。
3. **补充规范**。在现有的 `CODING_STANDARDS.md` 里加一条规则。如果项目里没有这个文件，就跳过这一步。
4. **写笔记**。把光看代码、测试和规范也看不出来的原因记在 `docs/solutions/` 里。

修 bug 时已经加了跨时区测试，代码仓库里也没有 `CODING_STANDARDS.md`。从测试能看出，12 月 1 日的文章就该归到 12 月 1 日。可下次有人想按 UTC 读取日期，怎么知道这个方案已经试过，还会让台北的日期出错？

`ce-compound` 在同一份笔记里写下了试过的两种修复方案，以及它们各自失败的原因。

```text
docs/solutions/logic-errors/
└── date-only-front-matter-dates-shift-a-day-west-of-utc.md
```

笔记开头的 YAML 记录了模块、问题类型、根本原因和标签，方便以后搜索。正文先描述问题和症状，接着解释试过哪些方案、最终怎么解决、为什么有效。最后还列出了预防措施和相关问题。

```markdown
## What Didn't Work

- **Trusting a green `npm test`.** The suite only ever ran in the developer's zone, UTC+8. ...
- **Switching `buildArchive` to UTC getters** ...
  - The bug moves to the other side of UTC instead of going away.
- **Building the date with `new Date(y, m - 1, d)`.**
  - But the multi-argument constructor maps years 0–99 to 1900–1999, so `0050-01-01` became 1950. ...
  - Review caught this before commit, and it was replaced with the string form below.
```

这次 `ce-compound` 用的是完整模式，额外启动了两个子代理。一个在代码仓库里查找有没有记录过类似问题的笔记，另一个对照代码逐条核实笔记的内容。

负责核实的子代理没有发现错误，只补充了一个细节。在本地时间比 UTC 慢的时区，即使把年份换成公元 50 年，原来的程序显示的日期也会提前一天。

`ce-compound` 只写文件，不会提交。最后，`ce-debug` 把修复代码、测试和笔记一起提交了。从我输入命令到它提交代码，第一轮一共花了 15 分 46 秒。

## 第二轮：新对话里，ce-brainstorm 先翻出这份笔记

我用 `/clear` 清空对话，让它加一个 `--since` 参数。比如指定 `2026-12-01`，就只列出 12 月 1 日及之后的文章。12 月 1 日那篇要保留，11 月 30 日的就不列了。

```text
/compound-engineering:ce-brainstorm add a --since YYYY-MM-DD option that only lists posts dated on or after that day
```

`ce-brainstorm` 一上来就读了 `README.md`、测试和 `docs/solutions/logic-errors/` 里的笔记。

它的说明文档并没有要求它去查这个目录。我推测是 `ce-setup` 在 `CLAUDE.md` 里加的那一行，提示它可以来这里找线索。

![ce-brainstorm 判断需求明确、改动小，采用轻量模式。它提到项目里记录过日期相差一天的问题，因此打算在多个时区运行测试，并建议将讨论结果交给 ce-plan。](term-brainstorm.webp){: w="973" h="700" }
_ce-brainstorm 主动提起上次的日期问题，建议这次也做跨时区测试。_

`ce-brainstorm` 认为需求已经足够明确，就没再写需求文档，直接把讨论结果交给了 `ce-plan`。交接时还附上了笔记的路径和两条规则。

- 创建 `Date` 对象时，把时间设为本地时间零点。读取年月日时也要用本地时区。
- 修改日期处理逻辑后，要在多个时区运行测试。

`ce-plan` 写了一份 219 行的实现计划，保存在 `docs/plans/`。其中编号为 KTD3 的技术决策引用了这份笔记，解释了如何确定 `--since` 的起始日期。

```markdown
- KTD3. **Build the cutoff at local midnight using the string form `parseDate` uses (`YYYY-MM-DDT00:00`), and keep posts whose date is on or after the cutoff (`date >= cutoff`).** Posts and cutoff then share one time frame, which is the rule the solutions doc sets. The alternatives each fail:
  1. `new Date('YYYY-MM-DD')` gives UTC midnight and drops the cutoff day east of UTC.
  2. Comparing the day strings `buildArchive` makes breaks for years below 1000 (`50-01-01` sorts after `2026-12-01`) and lets `NaN-NaN-NaN` through.
  3. `toISOString()` reads the date in UTC.
```

假设我在台北，要筛选 12 月 1 日及之后的文章。12 月 1 日那篇的时间是当天零点，但如果用 `new Date('2026-12-01')` 设定起始时间，就得从早上 8 点算起。这样一来，12 月 1 日那篇反而会被过滤掉。

因此，计划沿用了 `parseDate` 的做法，在日期后面加上 `T00:00`。文章日期和筛选的起始日都按本地时间零点计算，12 月 1 日那篇就能保留下来。

第一轮已经在多个时区跑过测试。笔记还建议把这一步加到测试脚本或持续集成（CI）流程里，让整套测试每次都自动在 UTC 以东和以西各跑一次。第二轮的计划把这项工作留到了以后。

这次 `ce-plan` 确实用到了笔记，不过我特意选了同一块代码来测。笔记里讲到如何预防同类问题时，举的例子恰好就是“日期筛选参数”。

即使没有笔记，仔细读过 `parseDate` 和跨时区测试的 agent 也可能做对。笔记还记录了哪些方案试过但没成功。KTD3 排除的第一个选项，正是第一轮出错的写法。

## 为什么“不早于”会留下日期无效的文章？

`ce-plan` 把计划交给 `ce-doc-review`，起初只有一个 agent 负责审查。它发现，原来多传一个参数也能运行的命令，按计划改完就会报错。由于这会改变命令行工具（CLI）的行为，`ce-doc-review` 改用 4 个 agent 一起审查。

其中 3 个分别检查改动范围、一致性和可行性，第 4 个专门挑毛病。挑毛病的那个用时最长，花了 4 分 54 秒。最后计划只改了一句话，把“不早于起始日”明确写成了 `date >= cutoff`。

这两种写法差在哪儿？用 JavaScript 把无效日期和起始日期作比较，无论用 `<` 还是 `>=`，结果都是 `false`。如果先判断“早于”，再用 `!` 取反，结果就变成了 `true`。

| 筛选条件 | 日期无效时的结果 | 文章会保留吗？ |
| --- | --- | --- |
| `!(date < cutoff)` | `true` | 会 |
| `date >= cutoff` | `false` | 不会 |

我选了 **Start ce-work**。`ce-work` 按计划分两部分写代码和测试，再让 5 个 agent 检查哪些代码可以精简，最后做一次轻量级代码审查。

这次审查又发现了一个 bug。传入的目录路径为空字符串时，原来的程序会显示用法，新版却会崩溃，打印出堆栈跟踪（stack trace）。

![ce-work 汇报已在 feat/since-date-filter 分支完成 4 次提交，并列出 --since 的用法和不接受的输入。空字符串导致的崩溃已修复，23 个测试在默认时区、洛杉矶和台北都通过了。最后它询问是否要让 ce-compound 检查这次发现的三个问题。](term-work-done.webp){: w="971" h="1145" }
_ce-work 修复了空字符串导致的崩溃，还补了测试。_

最后，23 个测试在默认时区、洛杉矶和台北都通过了。项目没有配置远程仓库，所以 4 次提交都留在本地的 `feat/since-date-filter` 分支上，没有推送，也没发起 PR。

## 第二轮的 ce-compound 什么都没写

按照 `CLAUDE.md` 里的规则，`ce-work` 收尾时也问我要不要记录这次的经验。除了空字符串导致程序崩溃、无效日期可能通过筛选，它还提到了第三个问题。即使去掉日期格式检查，第一批测试仍然全部通过。

原来，第一批测试选的错误日期，JavaScript 的日期解析器本身就会拒绝。后来补充的测试用例 `+002026-12-01` 就不同了。JavaScript 能解析这个日期，但它不符合 `--since` 要求的 `YYYY-MM-DD` 格式。

加上这个用例后，再去掉格式检查，测试就通不过了。我同意让 `ce-compound` 检查这三个问题。1 分 8 秒后，它回复“Nothing was written”。

![ce-compound 显示 Nothing was written。表格逐项列出三个问题、对应的测试用例，以及验证这些测试是否有效的方法。第一轮的日期笔记仍然准确，无需更新。](term-compound-nothing.webp){: w="1360" h="736" }
_现有测试已经覆盖了这三种情况，ce-compound 没有再写笔记。_

两轮都加了测试，为什么只有第一轮需要写笔记？

```mermaid
flowchart TD
  C["ce-compound"] --> Q{"测试说清楚了吗？"}
  Q -->|第一轮，还没| A["两种修法为何失败"]
  Q -->|第二轮，说清楚了| B["三个错误都有测试"]
  A --> N["写一份笔记"]
  B --> S["不必再写"]
```

`ce-compound` 确认，只要移除其中一项检查，对应的测试就会失败。它还重新读了第一轮的笔记，确认内容依然准确，无需更新。

至于“逐项移除检查逻辑，验证测试能否发现问题”，`ce-compound` 认为这是通用的测试方法，所以也没写进项目笔记。

## 加一个参数，规划和实现花的时间差不多

下面是两轮实测的耗时，包括我回答问题和点击确认的时间。

| 步骤 | 时间 | 子代理 |
| --- | --- | --- |
| `ce-setup` | 约 5 分 | 0 |
| 第一轮 `ce-debug` | 15 分 46 秒 | 7 |
| 第二轮 brainstorm | 约 1.5 分 | 0 |
| 第二轮 plan | 约 20 分 | 6 |
| 第二轮 work | 约 23 分 | 5 |
| 第二轮 compound | 1 分 8 秒 | 0 |

加一个 `--since` 参数只多了 48 行可执行代码，光是制定计划就花了约 20 分钟。两轮一共用了 18 个子代理，其中 14 个用 Sonnet 5.5，1 个用 Haiku 5.5，另外 3 个沿用了主对话的 Opus 5.5。

## 下次再改同一块代码，该翻哪份文档？

我之前还测过 OpenSpec 和 Superpowers。下次再改同一块代码时，三次实测留下的文档各能帮我解决什么问题？

| 工具 | 那次实测留下的文档 | 能查到什么？ |
| --- | --- | --- |
| Compound Engineering | `docs/solutions/` 里的日期笔记 | 为什么改用 UTC 读取日期还是会差一天 |
| [OpenSpec](/posts/openspec-claude-code-tutorial/) | 归档时选择同步的主规格 | `--max-length` 现在接受哪些值 |
| [Superpowers](/posts/superpowers-claude-code-tutorial/) | 按月汇总功能的设计文档和实现计划 | 当初打算怎么计算每个月的总额 |

我认为 OpenSpec 的主规格和 Compound Engineering 的笔记可以同时保留。一份说明系统现在应该怎么运行，另一份记录试过哪些方案、为什么行不通。

直接把经验写进 `CLAUDE.md` 不就行了吗？每次新建对话，agent 都会读取 `CLAUDE.md`。我会把每次都要遵守的规则写在里面。

如果连公元 50 年怎么变成 1950 年都写进去，下次改一个跟日期无关的功能也得读完这段。`ce-setup` 只用一行告诉 agent 去哪里找笔记，具体经过留在 `docs/solutions/` 里。

我会单独用 `ce-compound`。遇到一个出乎意料的 bug，修好后就运行一次，看看有没有必要补测试、更新规范或写笔记。至于从 brainstorm 到 work 的整套流程，我会留给那些涉及多个文件、动手前需要仔细考虑的功能。

想试的话，找一个经常遇到同类问题的项目，修完下一个 bug 后运行 `ce-compound`。如果它写了笔记，下次再改到这块代码时，看看 `ce-plan` 有没有引用这份笔记，排除上次试过但没成功的方案。

## 常见问题

**Compound Engineering 要付费吗？**

不用。Compound Engineering 是采用 MIT 许可证的开源插件，你只需要支付使用 coding agent 的费用。

**只想用 ce-compound，可以不跑整套流程吗？**

可以。解决问题后，输入 /ce-compound，再用一句话说明刚才修复了什么。它会先判断这次的经验值不值得记录，不值得就什么都不写。

**需要把 docs/solutions/ 提交到代码仓库吗？**

需要。把笔记提交到代码仓库，下次新建对话时 agent 能找到，团队成员也能看到。ce-compound 只写文件，不会提交。我实测时是 ce-debug 把笔记和修复代码一起提交的。

**安装后，每次新建对话都会额外消耗 token 吗？**

会。按 claude plugin details 的估算，每次新建对话，39 个 skill 的说明就会占用约 3,695 个 token。调用某个 skill 时，才会加载它的完整内容。

**除了 Claude Code，还支持哪些工具？**

README 列出了 14 个支持的工具，包括 Cursor 和 Codex。在 Codex 里，输入 $ce-plan 就可以调用 ce-plan。

## 延伸阅读

- [OpenSpec 2.0 教程：从 propose 跑到 archive，看规格怎么累积](/posts/openspec-claude-code-tutorial/)，介绍如何把每次变更的规格合并到主规格里。
- [Superpowers 教程：v7 的安装与完整流程，对照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)，介绍如何通过 hook 自动启动规划和实现流程。
- [Addy Osmani 的 agent-skills 教程：从 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)，从 `SPEC.md` 开始介绍开发流程。
- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)，讲解哪些规则值得让 agent 在每次对话时都读一遍。
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)，列出安装插件前要检查的权限和文件。
- [Compound Engineering 的 ce-compound 说明](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/docs/guides/ce-compound.md)，介绍它如何判断哪些经验值得保留。
