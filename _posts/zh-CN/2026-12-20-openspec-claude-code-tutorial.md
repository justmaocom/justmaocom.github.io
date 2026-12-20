---
title: "OpenSpec 2.0 教程：从 propose 跑到 archive，看规格怎么累积"
description: "OpenSpec 2.0 把 /opsx: 命令改成了 skill。这篇用 2.4.1 在 Claude Code 里连跑两次改动，看 archive 怎么把这次的规格合进主规格，再和 Superpowers、mattpocock/skills 的规划步骤对照。"
date: 2026-12-20 12:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, openspec, claude-code, workflow, requirements]
media_subpath: /assets/img/posts/openspec-claude-code-tutorial/
image:
  path: cover.zh-CN.webp
  alt: "OpenSpec 的 archive 把每次改动的规格合进同一份主规格，下一次改动从这份规格接着改。"
mermaid: true
faq:
  - question: "OpenSpec 2.0 的 /opsx:propose 去哪了？"
    answer: "2.0 去掉了命令文件，同样的工作改由 skill 完成。在 Claude Code 输入 /openspec-propose，在 Codex 输入 $openspec-propose。1.x 的项目运行 openspec update，会删除旧的命令文件。"
  - question: "已有项目要先把整个系统写成规格吗？"
    answer: "不用。官方建议只为这次要改的行为写规格。我实测的第一次改动只写了新功能的 7 条需求，原有的文件名规则没有补写。"
  - question: "OpenSpec 要付费吗？"
    answer: "不用。OpenSpec 是 MIT 许可的开源工具，花费只有 coding agent 本身的用量。"
  - question: "OpenSpec 会往外发送数据吗？"
    answer: "CLI 默认会发送匿名使用统计，只有命令名称和版本，在 CI 里自动停用。设置环境变量 OPENSPEC_TELEMETRY=0 或 DO_NOT_TRACK=1 就能关闭。"
  - question: "skill 要装在项目里还是全局？"
    answer: "从 2.1 起，openspec init 默认装在全局。想让 skill 的版本跟着 repo 走，队友 clone 下来就能用，就加上 --scope project。"
---

Superpowers 和 mattpocock/skills 都会先写规格再让 AI 实现，那 OpenSpec 多做了什么？我用 OpenSpec 2.4.1 在一个小项目里连跑两次改动，差别出在最后一步 archive。它把这次的规格合进 `openspec/specs/` 里的主规格，下一次改动直接改写其中的条目。

另外两套的规格只描述一次改动，写完就留在那次改动里，不会合成一份。所以要判断 OpenSpec 值不值得多走这一步，得先看你的项目会不会反复修改同一块行为。

OpenSpec 是 Fission AI 开源的规格流程工具。它由一个 `openspec` CLI 和一组 skill 组成。装好之后，coding agent（会自己改文件、运行命令的 AI）会先把每次改动写成四份文档，再按其中的任务清单实现。

> 以 OpenSpec [v2.4.1](https://github.com/Fission-AI/OpenSpec/releases/tag/v2.4.1)（2026-12-12 发布）为准。我在 2026-12-20 用 Claude Code 2.1.353 搭配 Opus 5.5 实测。
{: .prompt-info }

## 2.0 起 `/opsx:` 命令改成了 skill，名称也换了

2.0 以前的 OpenSpec 教程都写 `/opsx:propose`，OpenSpec repo 里旧的 `docs/` 文件夹到现在也还这样写。2026-11-11 发布的 2.0 去掉了这些命令文件，同样的工作改由 skill 完成。根据[升级说明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)，对照如下：

- `/opsx:propose` → `openspec-propose`
- `/opsx:apply` → `openspec-apply-change`
- `/opsx:archive` → `openspec-archive-change`
- `/opsx:explore` → `openspec-explore`
- `/opsx:update` → `openspec-update-change`
- `/opsx:sync` → `openspec-sync-specs`

在 Claude Code 输入 `/openspec-propose` 就能调用 skill，在 Codex 里则写成 `$openspec-propose`。

skill 的位置也变了。2.0 只在 `.agents/skills/` 放一份，Claude Code 这类工具另外拿到指向它的链接。1.x 的项目运行 `openspec update` 就会换成新结构，但它会整个覆盖内置的 skill 文件夹，你改过的内容要先保存好。

默认安装的 core 配置有 6 个流程：explore、propose、apply、update、sync、archive。再加上一个负责分派的 `openspec` skill，一共 7 个。

## 安装时加上 `--scope project`，skill 才会留在 repo 里

OpenSpec 的 npm 包需要 Node.js 22.20 以上。我用 npm 安装：

```bash
npm install -g @fission-ai/openspec@latest
```

接着在项目根目录初始化。从 2.1 起，`openspec init` 默认把 skill 装在全局的 `~/.agents/skills/`，这台电脑上的每个项目都会用到。我想让 skill 的版本跟着 repo 走，队友 clone 下来就能用，所以加上 `--scope project`：

```bash
openspec init --scope project --tools claude
```

![终端实际输出：openspec init 建好结构，把 7 个 skill 写到 .agents/skills/（也在 .claude/skills/），配置文件是 openspec/config.yaml，最后提示已把 skillsScope: project 存进配置，要 commit 给队友](term-init.webp){: w="885" h="596" }
_init 写出 7 个 skill 和配置文件（实际输出）_

这个选择保存在 `openspec/config.yaml`，commit 之后队友运行 `openspec update` 就不会再被问一次。初始化后的结构如下：

```text
post-filename/
├── .agents/skills/       7 个 skill 的本体
├── .claude/skills/       指向上面的链接
└── openspec/
    ├── config.yaml
    ├── specs/            主规格，一开始是空的
    └── changes/
        └── archive/      做完的改动
```

OpenSpec 的 CLI 默认会发送匿名使用统计，根据 [README](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/README.md#other)，内容只有命令名称和版本。不想发送的话，在 shell 里设置这个环境变量：

```bash
export OPENSPEC_TELEMETRY=0
```

## 一次改动走四步，规格最后合进 `openspec/specs/`

我用自己写的小工具 `post-filename` 实测，它把文章标题和日期转成 Jekyll 的文章文件名。例如 `Hello World!` 和 `2026-12-20` 会变成 `2026-12-20-hello-world.md`。它有一个 CLI 和 5 个测试，没有任何依赖包。

这次要加的功能是 `maxLength`，让很长的标题生成比较短的文件名。OpenSpec 把一次改动叫做 change，一个 change 会依次经过下面这几步：

```mermaid
flowchart LR
  P["propose"] --> R{"人工审阅"}
  R -->|要改| P
  R -->|通过| A["apply（新对话）"]
  A --> V["archive"]
  V -->|合并 delta| S["openspec/specs/"]
  V -->|移动| H["changes/archive/"]
  S -.->|下次 propose 先读| P
```

图中的 delta 指这次改动对规格的增、删、改，放在 change 文件夹里。archive 把 delta 合进主规格，主规格因此始终描述代码当前的行为。

文中的终端截图是把录下的屏幕文字排成图片。我去掉了 Claude Code 的标题栏、输入框和状态栏，并让它用英文回复，其余是原始输出。

## propose：先问两个问题，再写出四份文档

在 Claude Code 输入：

```text
/openspec-propose add a maxLength option so long titles give shorter filenames
```

它读了 6 个文件、运行了 2 个命令，然后问我两件事：长度上限只算 slug（文件名中间由标题转成的那段），还是整个文件名；CLI 要不要一起加参数。

![终端实际输出：propose 问 maxLength 要算什么，选项一是只算 slug 并标为推荐，说明完整文件名最多是 maxLength 加 14 个字符；选项二是算整个文件名，15 以下的值会被拒绝](term-propose-question.webp){: w="973" h="497" }
_propose 先问长度上限要算哪一段（实际输出）_

两题我都选了它推荐的答案。2 分 38 秒后，它在 `openspec/changes/add-max-length-option/` 写出四份文档，规格放在其中的 `specs/post-filename/` 下面：

| 文件 | 行数 | 内容 |
| --- | --- | --- |
| `proposal.md` | 30 | 为什么改、改什么 |
| `spec.md` | 104 | 7 条需求 |
| `design.md` | 65 | 5 个技术决定 |
| `tasks.md` | 28 | 8 个任务 |

它的汇报把我做的两个选择，和它自己决定的细节分开列。例如它决定自己写参数解析，不用 Node 内置的 `util.parseArgs`，因为内置的会把 `"-5 Tips"` 这种以减号开头的标题当成参数。

![终端实际输出：汇报先列我选的两项，再列它自己决定的行为：默认不限制、不拆开单词、不合法的值抛出 TypeError、自己写参数解析让 -5 Tips 仍能当标题、slugify 不变，最后说明四个文件各写了什么](term-proposed.webp){: w="971" h="820" }
_它自己决定的行为另外列出来，等我审阅（实际输出）_

`spec.md` 里每条需求用 SHALL 写规则，下面用 WHEN、THEN 写可以验证的场景。这次的 delta 都是新增，所以放在 `## ADDED Requirements` 下面，其中一条是：

```markdown
### Requirement: Shortening keeps whole words
When the slug is longer than the limit, the builder SHALL keep the longest run of whole leading words that fits within the limit. A word SHALL NOT be split, and the shortened slug SHALL NOT end with a dash.

#### Scenario: Partial trailing word is dropped
- **WHEN** a filename is built from the title "Hello World!", the date "2026-12-20" and a maximum slug length of 10
- **THEN** the result is `2026-12-20-hello.md`
```

这个项目原本没有任何规格，`proposal.md` 写明这次只规范新的长度限制，没有顺手补写已有的 slug 和日期规则。这和[官方对已有项目的建议](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs/existing-projects.md)一致：只为要改的行为写规格，不要回头补写整个系统。官方的理由是，补写的规格没有改动推着它更新，很快就会过时。

审阅的顺序按照[快速入门](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/start/quickstart.md#step-4-apply)：先读 `specs/`，判断这些需求做到了能不能算完成；再看 `tasks.md` 是否刚好覆盖规格。要修改的话，直接改文件，或者告诉 AI 哪里不对，它会改写文档。这次我读完没有改。

## apply：开新对话，按 `tasks.md` 一项一项打勾

快速入门建议 apply 时开新对话，让实现从干净的上下文开始。我先运行 `/clear`，再输入：

```text
/openspec-apply-change add-max-length-option
```

它先跑一次已有测试作为基准，再按 `tasks.md` 的顺序写代码，每做完一项就在那项的方框里打勾。2 分 48 秒后 8 个任务全部完成，测试从 5 个变成 21 个，`openspec validate --strict` 也通过了。

![终端实际输出：Implementation complete，8/8 个任务完成，逐项说明 1.1 到 3.1 做了什么，最后 npm test 的 21 个测试全部通过、openspec validate --strict 报告合法](term-applied.webp){: w="972" h="638" }
_apply 逐项汇报 8 个任务（实际输出）_

我用的是 Claude Code 的 acceptEdits 模式，改文件不用确认，但它每次运行 `npm test` 或 `node` 都要我点同意，整个 apply 点了十来次。在确认菜单里选 `Yes, and don’t ask again for: npm test *`，可以少点几次。

汇报最后有一段“Things to know when reviewing”，列出三件需要我注意的事。其中一件是缺口：`--max-length` 给一个几百位的数时，会变成 `Infinity`，最后打印出 stack trace（程序出错时的调用记录）。设计文档把这类错误列为不处理，所以它没有修。

apply 不会 commit。我看过 diff 才自己 commit。

## archive：把 delta 合进主规格，再把 change 收进 archive

所有任务都打勾之后，输入：

```text
/openspec-archive-change add-max-length-option
```

它先确认 4 份文档和 8 个任务都已完成，再问要不要把 delta 同步进主规格。选第二项只会移动文件夹，`openspec/specs/` 保持为空。

![终端实际输出：archive 确认 4 份文档和 8 个任务都已完成，比对 delta 与主规格后，问要怎么归档：立即同步（推荐）、归档但不同步、取消](term-archive-sync.webp){: w="972" h="761" }
_archive 先问要不要同步主规格（实际输出）_

我选了同步。它接着调用另一个 skill `openspec-sync-specs`，Claude Code 因此弹出一次确认，问要不要让它使用这个 skill。同步完，它用 `openspec validate --specs` 检查，再把 change 文件夹移进 archive，花了 49 秒。

主规格的内容就是 delta，只改了文件开头的标题，并把 `## ADDED Requirements` 改成 `## Requirements`。它一共有 7 条需求、19 个场景，`openspec/` 变成这样：

```text
openspec/
├── specs/
│   └── post-filename/spec.md
└── changes/archive/
    └── 2026-12-20-add-max-length-option/
        ├── proposal.md
        ├── design.md
        ├── tasks.md
        └── specs/post-filename/spec.md
```

根据[官方的审阅说明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/guides/review-the-plan.md#review-the-results)，archive 不会检查测试有没有通过，任务打勾也不代表测试真的过了。要以测试结果为准，得在 CI 或发布流程里另外拦。archive 同样不会 commit。

## 第二次改动：MODIFIED 只改写主规格里的一条

主规格有了内容，下一次改动才看得出累积的效果。我拿 apply 汇报的那个缺口提了一个新改动：

```text
/openspec-propose --max-length with a huge number like 1e400 digits crashes with a stack trace. It should fail with the same clean flag error as other bad values.
```

它先复现问题：309 位以上的数会变成 `Infinity`。接着问了两题。第一题是上限要设在 2^53−1，还是只拦会溢出的值。第二题提到它另外找到两个也会打印出 stack trace 的输入，问要不要一起修。

![终端实际输出：propose 汇报另外找到两个会打印出 stack trace 的输入，日期格式错误和没有字母数字的标题，问要不要一起修，推荐只修 --max-length](term-second-question.webp){: w="973" h="428" }
_它找到范围外的问题，推荐先不修（实际输出）_

两题我都选推荐的答案，新的 `proposal.md` 因此把另外两个问题列为不处理。

提案的“Modified Capabilities”写明，要改的是已有需求“CLI rejects an invalid flag value”。它能指出这一条，是因为主规格已经有了。

这次的 delta 放在 `## MODIFIED Requirements` 下面。它把整条需求重写一遍，原来的 3 个场景照抄，再加 3 个新的。apply 花了 54 秒，测试变成 24 个。archive 花了 46 秒，主规格只改了这一条：

```diff
@@ -89,7 +89,7 @@ The command-line tool SHALL accept a `--max-length <n>` flag, also written `--ma
 - **THEN** it prints `2026-12-20-5-tips.md` and exits with status 0
 
 ### Requirement: CLI rejects an invalid flag value
-When `--max-length` has no value, or its value is not a positive whole number, the command-line tool SHALL print an error that names `--max-length` to standard error, print no filename, and exit with a non-zero status.
+When `--max-length` has no value, or its value is not a whole number from 1 to 9007199254740991, the command-line tool SHALL print an error that names `--max-length` to standard error, print no filename, and exit with a non-zero status. It SHALL NOT print a stack trace for any value of the flag.
 
 #### Scenario: Non-numeric value
@@ -102,3 +102,15 @@ When `--max-length` has no value, or its value is not a positive whole number, t
 #### Scenario: Zero
 - **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 0`
 - **THEN** it prints an error naming `--max-length` to standard error, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Huge value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length <n>`, where `<n>` is `1` followed by 400 zeros
+- **THEN** it prints an error naming `--max-length` to standard error and no stack trace, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Just above the largest accepted value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 9007199254740992`
+- **THEN** it prints an error naming `--max-length` to standard error, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Largest accepted value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 9007199254740991`
+- **THEN** it prints `2026-12-20-hello-world.md` and exits with status 0
```

需求数量还是 7 条：

```text
$ openspec list --specs
Specs:
  post-filename     requirements 7
```

两次改动的提案和设计都留在 `changes/archive/`，各自记下当时为什么这样改。代码当前的行为只要读 `openspec/specs/` 这一份。

## 和 Superpowers、mattpocock/skills 比：差在规格写完之后

规划那一步三套很像，都会先读 repo、提问，再写出计划。OpenSpec 的 propose 也和 Superpowers 一样，会把自己决定的细节另外列出来。差别在规格写完之后放在哪里：

| | 规格放哪 | 下次改动 |
| --- | --- | --- |
| OpenSpec | 主规格 | 改同一份 |
| Superpowers | 每次一份 | 再写一份 |
| mattpocock | issue 或文件 | 再写一份 |

表中的 mattpocock 指 mattpocock/skills。Superpowers 把设计写成 `docs/superpowers/specs/` 下以日期开头的文件，一次改动一份。mattpocock/skills 的 `to-spec` 把规格发布到工作跟踪工具，或按配置写成项目文件夹里的 Markdown 文件。

这两套要了解代码当前的行为，得读代码，或者按日期翻好几份文档。OpenSpec 的主规格就是答案，第二次 propose 也直接从它找出要改哪一条。

最有力的反对意见是：测试已经描述了行为，主规格只是多一份要同步的文档。我认为这点对了一半。

这次 apply 按规格里的场景写了 16 个测试，规格多出来的是用白话写的规则，以及 archive 里每次改动的理由。但只要有人绕过 OpenSpec 直接改代码，主规格就会落后，archive 也不会发现。

会反复修改同一块行为的项目，例如 CLI 工具的参数规则，我会用 OpenSpec。只改一次就不再碰的小功能，直接让 AI 做就够了，因为这次第一个改动光是三步就花了 6 分多钟。

想试的话，挑一个之后还会再改的小功能，跑完 archive 再提第二个改动。看 propose 有没有指出要改主规格的哪一条，就知道规格有没有在累积。

## 常见问题

**OpenSpec 2.0 的 /opsx:propose 去哪了？**

2.0 去掉了命令文件，同样的工作改由 skill 完成。在 Claude Code 输入 /openspec-propose，在 Codex 输入 $openspec-propose。1.x 的项目运行 openspec update，会删除旧的命令文件。

**已有项目要先把整个系统写成规格吗？**

不用。官方建议只为这次要改的行为写规格。我实测的第一次改动只写了新功能的 7 条需求，原有的文件名规则没有补写。

**OpenSpec 要付费吗？**

不用。OpenSpec 是 MIT 许可的开源工具，花费只有 coding agent 本身的用量。

**OpenSpec 会往外发送数据吗？**

CLI 默认会发送匿名使用统计，只有命令名称和版本，在 CI 里自动停用。设置环境变量 OPENSPEC_TELEMETRY=0 或 DO_NOT_TRACK=1 就能关闭。

**skill 要装在项目里还是全局？**

从 2.1 起，openspec init 默认装在全局。想让 skill 的版本跟着 repo 走，队友 clone 下来就能用，就加上 --scope project。

## 延伸阅读

- [Superpowers 教程：v7 的安装与完整流程，对照 pstack、mattpocock/skills](/posts/superpowers-claude-code-tutorial/)：规划与实现由 hook 自动接手的另一套。
- [mattpocock/skills 系列（3）：先找出缺口，再决定要写规格还是拆工作单](/posts/mattpocock-skills-specs-work-breakdown/)：`to-spec` 怎么把规格发布到工作跟踪工具。
- [mattpocock/skills 与 pstack 对比：两套 skill 该装哪一套](/posts/mattpocock-skills-vs-pstack/)：另外两套 skill 的对照。
- [Addy Osmani 的 agent-skills 教程：从 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：从 `SPEC.md` 开始的开发流程。
- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：给 coding agent 的项目规则写在哪里。
- [OpenSpec 的 Upgrade to 2.0](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)：1.x 项目怎么升级。
