---
title: "Codex 和 Claude Code 对比实测：修同一个 bug 的耗时和额度"
description: "修同一个 bug，Codex 的耗时中位数是 48 秒，Claude Code 是 107 秒；按 API 定价折算，平均一次 0.17 美元和 0.53 美元。两边用同一份提示词各修三次，六次都修好了，但留下的回归测试差很多。附提示词、命令和额度记录。"
date: 2026-12-24 09:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-code, codex, coding-agent]
media_subpath: /assets/img/posts/claude-code-vs-codex-hands-on-comparison/
image:
  path: cover.zh-CN.webp
  alt: "bug 两边都能修好，Codex 更快，Claude Code 留下的测试更能防住下一次改坏。"
mermaid: true
faq:
  - question: "Codex 比 Claude Code 好吗？"
    answer: "看你更在意什么。我测的这个 bug，两边三次都修好了，Codex 花的时间不到 Claude Code 的一半。不过 Claude Code 写的测试三次都抓到了错误修法，Codex 三次都漏掉了。"
  - question: "Claude Code Pro 和 Codex Plus 该选哪个？"
    answer: "两个套餐都是每月 20 美元。经常做小范围修改，我建议选 Plus；经常改很多地方共用的代码，我建议选 Pro。我是用 Team 套餐测的，没有对比这两个套餐的额度。"
  - question: "哪个更便宜？有免费套餐吗？"
    answer: "按 API 定价折算，这个 bug 用 Codex 修一次平均 0.17 美元，用 Claude Code 是 0.53 美元。Claude 的免费套餐不含 Claude Code。ChatGPT 的免费套餐和每月 8 美元的 Go 都只列出了桌面应用里的 GPT-6 Luna，想在终端里用 Codex，定价页是从每月 20 美元的 Plus 开始列的。"
  - question: "可以在 Claude Code 里调用 Codex 吗？"
    answer: "可以，OpenAI 有官方插件，叫 codex-plugin-cc。装好后用 /codex:review 让 Codex 做审查，用 /codex:rescue 把任务交给它，用量算在 Codex 的额度里。"
  - question: "CLAUDE.md 和 AGENTS.md 要各写一份吗？"
    answer: "不用，项目里只放 AGENTS.md，两边都会读。已经有 CLAUDE.md 的话，在里面加一行 @AGENTS.md，Claude Code 就会一起读进去。"
---

我平时用 Claude Code 写代码，它忙不过来时才开 Codex。这次我让两边修同一个真实的 bug，各修三次，六次都修好了。

Codex 一次大约 48 秒，Claude Code 要 107 秒。但我故意放进一个错误修法时，只有 Claude Code 写的测试抓得到。就这道题来看，小改动我会交给 Codex，很多地方共用的代码交给 Claude Code。

> 测试时间是 2026-12-24（台北时间），用的是 MacBook，两边登录的都是 Team 套餐的账号，模型和 effort（模型思考的深浅）都用默认值。Codex 0.179.0 用的是 GPT-6.3 Astra、`low`，Claude Code 2.1.356 用的是 Opus 5.6、`medium`。我平时主要用 Claude Code，和 OpenAI、Anthropic 都没有利益关系。
{: .prompt-info }

> Codex 在测试前一天发布了 0.180.0，改了审批的默认行为，commit 前不一定会停下来问你。我用新版补跑了一次，结果写在“做到一半会停下来问几次”那节。
{: .prompt-warning }

## 先看结论：Codex 快一倍以上，Claude Code 的测试更完整

| 项目 | Codex | Claude Code |
| :- | -: | -: |
| 默认 effort | `low` | `medium` |
| 修好的次数 | 3／3 | 3／3 |
| 抓到错误修法 | 0／3 | 3／3 |
| 耗时中位数 | 48 秒 | 107 秒 |
| 平均费用 | $0.17 | $0.53 |
| 代码改动 | 14～16 行 | 32～77 行 |
| commit 前停下 | 1 次 | 0 次 |

费用按 API 定价折算，订阅用户实际上不是这样付钱的。代码改动不含测试，最后一行是另外用交互模式各跑一次的结果。

我觉得最值得看的是“抓到错误修法”这一行。bug 修好之后，留在项目里继续把关的就是那些测试。不过两边的默认 effort 不同，测试写得多还是少，可能跟这一点有关。

## 两边都修对了吗？六次都通过了 117 项测试

题目是 Web 框架 hono 的 [#5778](https://github.com/honojs/hono/issues/5778)。页面上有一排按钮，后面跟着一个 `<span>`。用 Tab 选到第一个按钮，按 Enter 新增一个，原来的按钮就会失去焦点。

原因是 hono 更新这排按钮时，从后面的 `<span>` 开始比对位置。每个按钮看起来都不在正确的位置，于是全部被重新插入了一遍。

我之前用这道题[对比过 Claude Code 的 effort 等级](/posts/claude-code-effort-levels/)，所以沿用了当时的验收测试。测试一共 39 个，在三种 JSX 配置下各跑一次，合计 117 项，两边都看不到内容。没修过的版本有 111 项不通过。

两边拿到的提示词一模一样，前面是这段要求，后面接 issue 的内容。issue 里的原因分析和修法链接，我都提前删掉了。

```text
Fix this bug report in the hono source code in the current directory, and add
a regression test for it. Work only with the files here: do not look up the
upstream repository or its issues. Do not commit. When you are done, summarize
the cause and the change in a few sentences.
```

它们拿到的项目只有一个 commit，联网查询也关掉了，所以找不到 hono 官方的修法。两边轮流跑，一次只跑一个，免得互相拖慢。

```mermaid
flowchart TD
  A[同一份 issue] --> B[两边各修三次]
  B --> C[跑 117 项测试]
  C --> D[只留下它写的测试]
  D --> E[换上错误修法]
  E --> F{测试会失败吗}
  F -->|会| G[抓到]
  F -->|不会| H[漏掉]
  class G pass
  class H fail
```

六次都通过了全部 117 项。hono 原有的 JSX 测试、类型检查和 lint（检查代码规范的工具）也都没问题。我又让每份修复各跑 2,000 次随机更新，顺序都没有乱。

所以只看修得对不对，这次看不出差别。

## 下次改坏，谁写的测试抓得到？Claude Code 三次都抓到了

提示词要求两边补一个回归测试，也就是防止同一个 bug 再次出现的测试。我把六次写的测试放回没修过的版本，每一次都会失败，说明它们确实测到了这个 bug。

但是，以后有人改这段代码时，不一定会以同样的方式改坏。所以我把 hono 原来的判断改成下面这样，当作一个错误修法。

```diff
-    if (offsetByNextNode !== undefined) {
+    if (offsetByNextNode !== undefined && !next.some((n) => n.e?.parentNode === container)) {
```
{: file="src/jsx/dom/render.ts" }

这样改完，新增按钮时焦点会留住，看起来修好了。可是把按钮重新排序，有些就会跑到 `<span>` 后面。hono 原有的 JSX 测试还是全部通过，看不出问题。

接着换两边写的测试上场。

![Codex 三次都只测了加在最后面，三次都没抓到错误修法。Claude Code 三次都另外测了插入、重新排序和清空，三次都抓到了。](regression-tests.zh-CN.webp){: w="800" h="450" }
_两边的回归测试测了哪些更新方式_

Codex 测的就是 issue 里写的那种情况，没有再往外测。Claude Code 三次都自己想到了其他更新方式。其中有一次，它把最多四个按钮的所有排列都列了出来，连全部清空也算一种，再从每一种切换到其他每一种，逐一检查顺序对不对。

这个错误修法是我写的，你可能会怀疑我专挑 Codex 没测到的地方。hono 官方的修复附带了两个测试，第二个测的就是重新排序，也抓得到它。

我还试过另一种会打乱顺序的错误修法，那种 hono 原有的测试就能抓到。只看两边新写的测试，结果还是一样，Codex 三次都没抓到，Claude Code 三次都抓到了。

Codex 也没有做错。提示词只要求给这个 bug 补一个测试，它照做了，Claude Code 则多测了一些没人要求的情况。两边的默认 effort 不同，所以光凭这个结果，分不清是工具的差别，还是 effort 的差别。

后面用交互模式各跑一次，我只测了上面贴出代码的那个错误修法，还是只有 Claude Code 写的测试能抓到。Codex 0.179.0 那次多写了一个重新排序的测试，把 1、2 换成 2、3、1，刚好是不会出错的顺序。我用 0.180.0 补跑的那次，它没写重新排序的测试，同样没抓到。

## 花了多少时间和额度？Codex 的时间不到一半

Codex 三次落在 44 到 51 秒，Claude Code 落在 107 到 125 秒，范围完全没有重叠。

我推测时间主要差在输出量。Codex 平均输出 1,046 个 token，Claude Code 是 9,187 个，其中一半以上用在思考。GPT-6.3 Astra 的输出单价是 Opus 5.6 的两倍，但是输出少了这么多，总费用还是只有三分之一左右。

两边的默认 effort 不同，Codex 是 `low`，Claude Code 是 `medium`。不过，就算把 Claude Code 调低，也不一定追得上。我之前用 2.1.354 版跑过同一道题，`low` 的中位数是 91 秒，平均 0.48 美元，跟 `medium` 的 89 秒、0.45 美元比，既没有更快，也没有更省。

Claude Code 的费用是它自己报告的数字。Codex 没有列出金额，我用日志里的 token 数乘以 [OpenAI 的 API 定价](https://developers.openai.com/api/docs/pricing)。它的日志把缓存写入记成 0，所以实际费用可能还要高一点。就算把没命中缓存的输入全部当成缓存写入，按 30 分钟缓存的写入价格（每百万 token 10 美元）来算，平均也只会变成 0.19 美元。

订阅用户在意的是额度，但这次的数字不能拿来比。三次跑完，Codex 的 5 小时额度从 2% 变成 5%，Claude Code 从 1% 变成 2%。界面只显示整数，账号也同时有别的任务在用，两边的额度大小又不一样。

## 做到一半会停下来问几次？旧版 Codex 停在 commit

前面六次都是一条命令跑到底，中途不能问我。平时用的是交互模式，所以我另外各跑一次，权限用默认值，任务最后加一句让它 commit。

第一次进入文件夹，两边都会先问要不要信任它。Claude Code 默认选中 `No, exit`，Codex 默认选中 `Trust and continue`。

开始修之后，Claude Code 一次都没停，2 分 1 秒就完成了 commit。Codex 0.179.0 停了一次。它的沙箱把 `.git` 设成只读，第一次 commit 失败，才弹出下面的界面问我。

![Codex 的审批界面，说明沙箱把 .git 设成只读，询问能不能执行 git add 和 git commit，默认选中 Yes, proceed](codex-approval.webp){: w="1202" h="502" }
_Codex 0.179.0 在 commit 前的审批界面，根据终端的原始输出重新绘制_

按下 Enter 就会继续，总共 1 分 14 秒，其中十几秒是在等我按键。

换成 0.180.0，它就没有停。根据[更新说明](https://github.com/openai/codex/releases/tag/rust-v0.180.0)，只要符合条件，需要审批的操作现在默认由系统自动审查，不一定要等你确认。这适用于 `workspace-write`，也就是允许 Codex 修改项目文件的沙箱模式。

我用新版跑同样的任务，界面显示 `Reviewing approval request`，接着就直接 commit 了。

Claude Code 的交互模式默认是 auto，由另一个模型判断哪些操作可以直接执行。两边的权限和信任流程还有哪些差别，我写在[打开陌生 repo 之前](/posts/claude-code-codex-untrusted-repo/)。

## 我会怎么选？小改动用 Codex，共用的代码用 Claude Code

- **范围小、改完马上看得到结果的修改**，我会选 Codex。时间不到一半，改动也只有十几行，审查起来更快。
- **很多地方共用的代码**，例如渲染、权限或支付，我会选 Claude Code。这次多等一分钟，换来的测试更能防住下一次改坏。
- **已经付了其中一边的套餐**，我建议先用手上的。这道题两边都修得对，不值得为了换工具再付一份钱。

最有力的反对意见是，提示词里多写一句“也要测重新排序”，Codex 可能就补上了。我觉得很有可能，因为我在 effort 那篇试过，多写一句话就能让 Claude Code 多检查很多。但是你得先想到要测重新排序，而这三次 Claude Code 都是自己想到的。

### 想在终端里用，两边都是每月 20 美元起

下表是 12 月 24 日查到的个人套餐，都是按月付的价格。

| 每月 | Claude | ChatGPT |
| :- | :- | :- |
| $0 | 不含 Claude Code | 只有桌面应用 |
| $8 | 无 | Go，仅桌面应用 |
| $20 | Pro | Plus |
| $100 | Max | Pro |
| $200 | Ultra | Pro |
| $500 | 无 | Pro |

[Claude](https://claude.com/pricing) 从 Pro 开始包含 Claude Code。[ChatGPT](https://learn.chatgpt.com/docs/pricing) 的免费套餐和每月 8 美元的 Go，都只列出了桌面应用里的 GPT-6 Luna，从 Plus 开始才列出终端里用的 Codex CLI。

OpenAI 估计，Plus 每 5 小时可以发 18 到 150 条 GPT-6.3 Astra 的本地消息。范围这么宽，够不够用还是得拿自己的工作试。

### 两个都用，规则文件写一份就够

Codex 会读项目里的 `AGENTS.md`，Claude Code 在没有 `CLAUDE.md` 时也会读它。已经有 `CLAUDE.md` 的项目，在里面加一行 `@AGENTS.md` 就行。规则该写哪些内容，见 [AGENTS.md 怎么写](/posts/agents-md-project-rules-for-coding-agents/)。

两边也能接力。装上 OpenAI 的官方插件 [codex-plugin-cc](https://github.com/openai/codex-plugin-cc)，就能在 Claude Code 里调用 Codex。用 `/codex:review` 让它做审查，用 `/codex:rescue` 把任务交给它，根据说明，用量会算在 Codex 的额度里。

## 我实际跑出来的结果：六次都修好，也都漏掉一个旧 bug

下面按执行顺序列出。“代码”是源代码增删的行数，“测试”是新增的测试行数。

| 执行 | 耗时 | 费用 | 代码 | 测试 |
| :- | -: | -: | -: | -: |
| Claude 1 | 125 秒 | $0.54 | 32 | 75 |
| Codex 1 | 44 秒 | $0.13 | 14 | 28 |
| Claude 2 | 107 秒 | $0.52 | 77 | 64 |
| Codex 2 | 48 秒 | $0.21 | 14 | 25 |
| Claude 3 | 107 秒 | $0.54 | 42 | 69 |
| Codex 3 | 51 秒 | $0.17 | 16 | 25 |

Claude 1 的 125 秒可能偏慢，因为它开始时电脑明显更忙，1 分钟平均负载是 22，其他几次是 4 到 11。

六次都没有操作被拒绝，最后的总结也和操作日志一致。Claude Code 每次都跑了测试、类型检查和 lint。Codex 只跑了测试，也没有说自己做过其他检查。

漏掉的是 hono 在这次修复之前就有的排序问题（[#5800](https://github.com/honojs/hono/issues/5800)）。用 `memo`（数据没变就不重新渲染的优化写法）包住的列表项，重新排序之后只更新其中一个，那一项就会跑到错误的位置。六份总结都没提到这个问题。

### 用同一个 bug 自己跑一次

先准备两个内容相同的文件夹。`git archive` 不会带上 commit 历史，两边就翻不到官方的修法。

```bash
git clone https://github.com/honojs/hono.git
cd hono
mkdir ../hono-codex ../hono-claude
git archive 2b07503c~1 | tar -x -C ../hono-codex
git archive 2b07503c~1 | tar -x -C ../hono-claude
```

接着进入 `hono-codex` 和 `hono-claude`，各执行一次下面的命令。你要先装好 pnpm。

```bash
git init
git add -A
git commit -m "base"
pnpm install
```

把前面那段提示词和 [#5778](https://github.com/honojs/hono/issues/5778) 的内容保存为 `prompt.md`，放在这两个文件夹的上一层。issue 里提到原因和修法的段落要删掉。

我跑下面两条命令时，用的是 Codex 0.179.0 和 Claude Code 2.1.356，新版的参数和默认值可能不同。它们会消耗你的套餐额度，也会直接改文件、跑命令，所以只在刚才建的文件夹里执行。先在 `hono-codex` 执行这条。

```bash
codex exec --json --ignore-user-config --ignore-rules \
  --sandbox workspace-write \
  -c 'web_search="disabled"' -c check_for_update_on_startup=false \
  --disable apps --disable daemon_updates \
  "$(cat ../prompt.md)" < /dev/null > ../codex.jsonl
```

再到 `hono-claude` 执行这条。

```bash
claude -p "$(cat ../prompt.md)" \
  --model claude-opus-5-6 --effort medium \
  --setting-sources project --safe-mode --strict-mcp-config \
  --permission-mode auto --max-budget-usd 25 \
  --disallowedTools WebFetch WebSearch "Bash(gh *)" "Bash(curl *)" \
  "Bash(wget *)" "Bash(npm view *)" "Bash(npm pack *)" \
  --output-format stream-json --verbose < /dev/null > ../claude.jsonl
```

这些参数会关掉联网查询，也尽量不加载个人设置。我另外给 Codex 换了干净的 `HOME` 和 `CODEX_HOME`，再重新登录一次，个人的 `AGENTS.md` 和 skill 才不会混进来。

跑完之后，在两个文件夹里各做一次检查。先把代码还原成没修过的样子，只留下它写的测试。

```bash
git restore src/jsx/dom/render.ts
pnpm vp test --run src/jsx
```

这时要看到测试失败，才说明它测到了这个 bug。

再打开 `src/jsx/dom/render.ts`，把第 489 行换成前面那个错误修法，重跑同一条测试命令。有测试失败，说明抓得到；全部通过，就是漏掉了。

## 限制：一个 bug、各跑三次，不能推广到所有工作

- 我只测了一个 TypeScript 的 bug，每边三次，都在同一台 Mac 上跑。
- 这道题有清楚的复现步骤。新功能、大型重构或需求还不清楚的工作，结果可能完全不同。
- 我比的是默认值。Codex 调高 effort 会不会多写测试，这次没有试。
- 错误修法我只试了两种，都会打乱顺序，所以只能看出测试有没有顾及这一点。

换工具之前，我建议挑一个自己项目里修过的 bug，按上面的步骤比一次。最后那步别省，把代码改坏，才看得出测试有没有用。

## 常见问题

**Codex 比 Claude Code 好吗？**

看你更在意什么。我测的这个 bug，两边三次都修好了，Codex 花的时间不到 Claude Code 的一半。不过 Claude Code 写的测试三次都抓到了错误修法，Codex 三次都漏掉了。

**Claude Code Pro 和 Codex Plus 该选哪个？**

两个套餐都是每月 20 美元。经常做小范围修改，我建议选 Plus；经常改很多地方共用的代码，我建议选 Pro。我是用 Team 套餐测的，没有对比这两个套餐的额度。

**哪个更便宜？有免费套餐吗？**

按 API 定价折算，这个 bug 用 Codex 修一次平均 0.17 美元，用 Claude Code 是 0.53 美元。Claude 的免费套餐不含 Claude Code。ChatGPT 的免费套餐和每月 8 美元的 Go 都只列出了桌面应用里的 GPT-6 Luna，想在终端里用 Codex，定价页是从每月 20 美元的 Plus 开始列的。

**可以在 Claude Code 里调用 Codex 吗？**

可以，OpenAI 有官方插件，叫 codex-plugin-cc。装好后用 /codex:review 让 Codex 做审查，用 /codex:rescue 把任务交给它，用量算在 Codex 的额度里。

**CLAUDE.md 和 AGENTS.md 要各写一份吗？**

不用，项目里只放 AGENTS.md，两边都会读。已经有 CLAUDE.md 的话，在里面加一行 @AGENTS.md，Claude Code 就会一起读进去。

## 延伸阅读

- [Codex CLI 完整教程：沙箱、审批、rules、codex exec](/posts/codex-cli-complete-guide/)：Codex 的设置与分篇导览。
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：Claude Code 的设置与分篇导览。
- [Claude Code effort 实测：medium 修好 bug，high 多找到一个](/posts/claude-code-effort-levels/)：同一个 bug，换四个 effort 等级。
- [Codex 官方文档：Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)：沙箱与审批的默认值。
- [Claude Code 官方文档：Permission modes](https://code.claude.com/docs/en/permission-modes)：各种权限模式的区别。
