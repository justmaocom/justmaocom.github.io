---
title: "Claude Code effort 实测：medium 修好 bug，high 多找到一个"
description: "Claude Code 的 /effort 该调多高？我拿 hono 的真实 bug，让 Opus 5.6 用 low、medium、high、xhigh 各修三次。12 份修法全部通过验收，high 以上的费用是 medium 的 1.9 到 3.4 倍，但每次都多找到一个原有的 bug。附对照表与选法。"
date: 2026-12-22 14:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-code, coding-agent, effort]
media_subpath: /assets/img/posts/claude-code-effort-levels/
image:
  path: cover.zh-CN.webp
  alt: "同一个 bug，四个 effort 等级都修得好；调高之后多花的钱，换来的是多查出一个原有问题。"
mermaid: true
faq:
  - question: "Claude Code 的 effort 默认是哪一级？"
    answer: "取决于模型。根据官方文档，Opus 5.5 及以后、Sonnet 5.5 及以后、Haiku 5.5 和 Fable 5.2 默认是 medium，Opus 4.7 是 xhigh，其他支持 effort 的模型是 high。"
  - question: "用 /effort 改了等级，下次打开还会在吗？"
    answer: "在滑块上按 Enter，或直接输入 /effort high，会保存为这个模型的默认值。只想在当前对话中生效，就在滑块上按 s。max 只对当前对话有效，除非用环境变量 CLAUDE_CODE_EFFORT_LEVEL 设置。"
  - question: "effort 调低会更省钱吗？"
    answer: "不一定。在我这个任务里，low 平均 0.48 美元，medium 平均 0.45 美元，几乎没有差别。调高后才明显变贵，high 是 0.86 美元，xhigh 是 1.54 美元。"
  - question: "ultracode 是比 max 更高的 effort 吗？"
    answer: "不是。根据官方文档，ultracode 是 Claude Code 的另一个开关，开启后，Claude 会为较大的任务安排动态工作流，effort 等级保持原来的设置。"
---

Claude Code 的 effort 该调多高？我拿 Web 框架 hono 的一个真实 bug，让 Claude 用 low、medium、high、xhigh 各修三次。12 次全都修好了，也都通过了同一套测试。

区别在修好之后。high 和 xhigh 会接着往下查，6 次都多找到一个早就存在的排序 bug，low 和 medium 的 6 次都没提到。所以小改动我会留在 medium，改坏了很麻烦的地方才调到 high。

> 测试时间是 2026-12-22（台北时间），环境是 macOS、Claude Code 2.1.354 和 Opus 5.6，代码是 [honojs/hono](https://github.com/honojs/hono) 的 `aa9467b`。费用是 Claude Code 按 API 定价换算的数字，截图根据终端的原始输出重新绘制。
{: .prompt-info }

## Opus 5.6 默认 medium，官方却建议修 bug 用 high

effort 决定模型每一步花多少力气思考。根据[官方文档](https://code.claude.com/docs/en/model-config#adjust-effort-level)，Opus 5.6 有 `low`、`medium`、`high`、`xhigh`、`max` 五级，默认是 `medium`。

在 Claude Code 里输入下面的命令，就会出现一个滑块。

```text
/effort
```

![/effort 的滑块，从左到右是 low、medium、high、xhigh、max，箭头停在 medium](effort-slider.webp){: w="877" h="308" }
_用左右键调整等级，右侧的 Ultracode 是另一个开关_

选好等级后，按 `Enter` 会保存为这个模型的默认值，按 `s` 只对当前对话生效。也可以在启动时直接指定等级。

```bash
claude --effort high
```

同一份文档也写了每一级适合做什么。范围明确的日常开发用 `medium`。需要仔细验证，或者容易漏掉边界情况的工作用 `high`，文档举的例子就是“在现有代码里修 bug”。

照这个说法，用默认的 `medium` 修 bug 就低了一级。差这一级，bug 会修得更差吗？

## 我挑了一个很容易只修好一半的 bug

这个 bug 是 hono 的 [#5778](https://github.com/honojs/hono/issues/5778)，12 月 19 日才有人提交。页面上有一排按钮，后面跟着一个 `<span>`。用 Tab 选中第一个按钮，再按 Enter 新增一个，原来的按钮就会失去焦点，只能从头按 Tab 重新选。

问题出在 hono 从哪里开始比对。更新这排按钮时，本该从第一个按钮开始，它却从后面的 `<span>` 开始。结果每个按钮的位置都对不上，全部被重新插入了一遍，浏览器就让它们失去了焦点。

换一个起点，焦点就能保住，但如果起点换得不对，之后更新时，按钮就可能跑到 `<span>` 后面。我先故意写了两种这样的错误修法，其中一种连 hono 官方附带的 2 个测试都能通过。

所以只跑这 2 个测试不够。我另外准备了一套 Claude 看不到的测试，共 39 个，在三种 JSX 配置下各跑一遍，合计 117 项。

- hono 官方修复时附带的 2 个测试。
- 36 个新增、删除、插入的测试，原来的按钮都不能被移动。
- 1 个随机测试，对 1,500 组列表做随机更新，顺序都要正确。

修复前的版本有 111 项没通过，官方修好的版本全部通过。

```mermaid
flowchart LR
  A[删掉线索的 issue] --> B[四个等级各修三次]
  B --> C[跑 117 项测试]
  C --> D[压力测试]
  D --> E[对比 Claude 的总结]
```

为了不让 Claude 查到答案，我删掉了 issue 里的原因分析和修复链接。它拿到的仓库只有一个 commit，没有关联远程仓库，联网工具也全部关掉。测试分三批，每批同时跑四个等级，让它们遇到的条件一样。

## 12 次都修好了，xhigh 的费用是 medium 的 3.4 倍

表中的耗时是三次的中位数，费用和输出 token 是平均值。

| 等级 | 耗时 | 费用 | 输出 token |
| :- | -: | -: | -: |
| low | 91 秒 | $0.48 | 7,788 |
| medium | 89 秒 | $0.45 | 7,488 |
| high | 228 秒 | $0.86 | 15,979 |
| xhigh | 366 秒 | $1.54 | 32,794 |

12 次修复都通过了 117 项测试，hono 在 `src/jsx/dom` 的原有测试、类型检查和 lint 也都没问题。我又加了一轮压力测试，把 portal（把内容渲染到页面的其他位置）、嵌套组件和同时更新混在一起。每份修复各跑 2,000 次更新，仍然没有出错。

low 并不比 medium 省钱。两者只差 0.03 美元和 2 秒，光是 medium 自己的三次就差了 0.07 美元。我推测是因为修这个 bug 要读的代码就那么多，等级调得再低，该读的还是得读。

耗时用中位数，是因为有一次 xhigh 跑了 786 秒。其中 400 秒卡在它自己写的测试上，一直等到命令超时。它为什么要写这么复杂的测试？

## high 多花的时间，用来对比修改前后的版本

我读完了 12 次的操作记录，发现区别出现在修好 bug 之后。

low 和 medium 会写回归测试（防止同一个 bug 再次出现的测试），再把修复撤销，确认测试真的会失败。做到这里大多就收工了，整个过程只用了 5 到 9 条命令。

high 和 xhigh 的 6 次都会再写一份随机测试，用完就删。测试会不断随机更新页面，检查顺序有没有乱。大多数还会让修改前后的版本跑同一串更新，看有没有原本正确、改完反而出错的情况。

不过，随机测试跑得多，不一定就能找到问题，还要看里面放了什么。low 有一次也跑了 3,000 次随机更新，但没有用到 `memo`，所以什么也没发现。

`memo` 是常见的性能优化手段，props 没变的组件会跳过重新渲染。high 和 xhigh 的 6 次都测了它，其中 5 次混在随机测试里，另一次单独写了一个测试。

一加进 `memo`，修改前后的版本都会出错。先给用 `memo` 包裹的列表项重新排序，再让其中一项自己更新，它就会跑到错误的位置。

我把它精简成下面这个例子，三个列表项就能复现。

```tsx
import { useState } from 'hono/jsx'
import { flushSync, memo, render } from 'hono/jsx/dom'

const update: Record<string, (n: number) => void> = {}
let setItems: (items: string[]) => void

const Row = memo(({ id }: { id: string }) => {
  const [n, setN] = useState(0)
  update[id] = setN
  return <li>{id}{n}</li>
})

const List = () => {
  const [items, set] = useState(['a', 'b', 'c'])
  setItems = set
  return <ul>{items.map((id) => <Row key={id} id={id} />)}</ul>
}

render(<List />, document.getElementById('root')!)
flushSync(() => setItems(['c', 'b', 'a'])) // 显示 c0 b0 a0，正确
flushSync(() => update.b(1)) // 应该是 c0 b1 a0，实际是 b1 a0 c0
```

最后一行只更新了 `b`，它却从中间跑到了最前面。去掉 `memo`，同样的步骤就完全正常。这个 bug 在修复 #5778 之前就有，到 12 月 21 日发布的 5.0.4 也还在。我已经报告给 hono，后续可以看 [#5800](https://github.com/honojs/hono/issues/5800)。

6 次的总结都写明这个问题早就存在，这次没有处理。这正是我想要的做法，因为顺手多修一个 bug，反而会让这次的改动更难审查。

所以在这个任务里，调高 effort 没有让 bug 修得更正确，多花的钱都用在了检查上。官方博客[对比各等级的文章](https://claude.dev/blog/spending-your-effort/)也有类似的观察：调整 effort，就是在调整 Claude 做多少验证、测多少边界情况，以及自己做多少判断。

## medium 加一句话，找到的 bug 比 xhigh 还多

既然多花的钱都用在了检查上，那直接让它检查，不调 effort 行不行？我回到 `medium`，在同一份提示词里加上这句话，又跑了三次。

```text
Before you finish, compare the old and the new code with randomized updates
that mix the features this renderer supports, and report any other bug you
find without fixing it.
```

这句话要求 Claude 在收工前，用随机更新对比修改前后的代码，并把 hono 支持的各种渲染功能混在一起测。发现别的 bug 只需要报告，不要修。

三次同样通过了全部 117 项测试，每次多找到的 bug 则增加到 4 到 7 个。

| 设置 | 平均费用 | 多找到 |
| :- | -: | -: |
| medium | $0.45 | 0 个 |
| high | $0.86 | 1 个 |
| xhigh | $1.54 | 1 个 |
| medium＋这句话 | $1.94 | 4～7 个 |

我给每个 bug 另外写了测试，在修复前的代码和 5.0.4 上都能复现。三次都找到了前面那个 `memo` bug，其他的每次不太一样，例如 `flushSync` 里的代码报错之后，页面就不再更新。

三次也都找到了 context 的 bug。context 让上层组件把值共享给它下面的组件，可是下面的组件更新时一报错，外面的组件也会读到这个值。

但这样并不省钱，平均 1.94 美元，比 xhigh 还贵约四分之一。effort 没有变，是这句话让 Claude 多做了很多事。而且我是先看过 high 怎么测，才写得出这句话。

所以我现在这样看 effort：你没有特别交代时，它决定 Claude 会主动检查到什么程度。至少在这个 bug 上，说得出要检查什么，写进提示词就比调高一级有效。

## 我会把 high 留给改坏了很麻烦的地方

平时的小改动，我会留在 `medium`。low 这次没有省到钱，我找不到理由往下调。

很多地方共用的代码，例如渲染、权限或支付，我会调到 `high`。这次 high 平均多花 0.41 美元，三次都多找到一个早就存在的 bug。

想检查得更彻底，我会先在提示词里写清楚要检查什么，再考虑 `xhigh`。这次 xhigh 的费用是 high 的 1.8 倍，找到的还是同一类问题。

有一个例子跟我的结果相反。前面那篇官方文章也测了 `html-js-filter`，这道题出自 Terminal-Bench（让 AI 在终端里解题的评测）。题目要求写程序拦下所有把 JavaScript 藏进网页的手法，Fable 5.1 用 low 跑五次只过了一次，用 xhigh 五次全过。

也就是说，如果任务本身就要求顾及每一种情况，effort 会直接影响能不能做出来。

我也只测了一个 bug、一个模型，每级三次。官方文档还提醒，每个模型的等级标准不同，所以换了模型，同样是 `medium`，花的力气也不一样。

## 拿一个修过的旧 bug，在自己的项目里比一次

想知道自己的项目适合哪一级，可以挑一个已经修好的 bug，让 Claude 重修一次。正确答案就在你手上，修得对不对，一比就知道。

先在项目根目录执行下面的命令，把修复前的代码导出到新文件夹。`git archive` 不会带上 commit 历史，Claude 就翻不到当初的修法。

```bash
mkdir ../effort-medium
git archive <修复的 commit>~1 | tar -x -C ../effort-medium
cd ../effort-medium
```

把 `<修复的 commit>` 连同尖括号换成当初那次修复的 SHA，后面的 `~1` 表示它的前一个 commit。以这次的 hono 为例，第二行会是这样。

```bash
git archive 2b07503c~1 | tar -x -C ../effort-medium
```

在新文件夹里装好依赖，再把当初的 issue 内容保存为 `prompt.md`，删掉提到原因和修法的段落。

接着执行下面的命令。它会按你的订阅方案或 API 计费，也会让 Claude 直接改文件、跑命令，所以只在这个复制出来的文件夹里执行。

```bash
claude -p "$(cat prompt.md)" --effort medium --safe-mode --permission-mode auto --output-format json > result.json
```

`--safe-mode` 会关掉 `CLAUDE.md`、skill、hook 和 MCP，避免你的设置影响比较。跑完用 `jq` 查看费用、耗时和 Claude 最后的总结。

```bash
jq '{total_cost_usd, duration_ms, result}' result.json
```

再建一个 `effort-high` 文件夹，按同样的步骤跑一次，把 `--effort` 改成 `high`。两边都先跑当初修复时加的测试，确认 bug 真的修好了，再对比两份 `result`。我这 12 次都通过了同一套测试，区别全写在总结的最后一段。

## 常见问题

**Claude Code 的 effort 默认是哪一级？**

取决于模型。根据官方文档，Opus 5.5 及以后、Sonnet 5.5 及以后、Haiku 5.5 和 Fable 5.2 默认是 medium，Opus 4.7 是 xhigh，其他支持 effort 的模型是 high。

**用 /effort 改了等级，下次打开还会在吗？**

在滑块上按 Enter，或直接输入 /effort high，会保存为这个模型的默认值。只想在当前对话中生效，就在滑块上按 s。max 只对当前对话有效，除非用环境变量 CLAUDE_CODE_EFFORT_LEVEL 设置。

**effort 调低会更省钱吗？**

不一定。在我这个任务里，low 平均 0.48 美元，medium 平均 0.45 美元，几乎没有差别。调高后才明显变贵，high 是 0.86 美元，xhigh 是 1.54 美元。

**ultracode 是比 max 更高的 effort 吗？**

不是。根据官方文档，ultracode 是 Claude Code 的另一个开关，开启后，Claude 会为较大的任务安排动态工作流，effort 等级保持原来的设置。

## 延伸阅读

- [Claude Code /eval-builder 实测：11 个旧 bug 抓到 10 个](/posts/claude-code-eval-builder/)：用项目的旧 bug 评测代码审查。
- [Claude Code Code Mode 实测：没有变快，输入 token 少了 40% 到 59%](/posts/claude-code-code-mode/)：另一个会影响 token 用量的设置。
- [Claude Code 子代理、Agent Teams、动态工作流怎么选](/posts/claude-code-subagents-agent-teams-workflows/)：ultracode 会用到的动态工作流。
- [Codex 和 Claude Code 对比实测：修同一个 bug 的耗时和额度](/posts/claude-code-vs-codex-hands-on-comparison/)：同一个 bug 也交给 Codex 修，对比耗时、费用和写出来的测试。
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：其他功能的分篇导读。
- [Claude Code 官方文档：Adjust effort level](https://code.claude.com/docs/en/model-config#adjust-effort-level)：各模型支持的等级与默认值。
- [Using Claude Code: Spending your effort](https://claude.dev/blog/spending-your-effort/)：官方博客比较各等级的成绩与费用。
