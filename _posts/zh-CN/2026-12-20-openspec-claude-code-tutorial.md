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

给生成文件名的工具加一个长度限制，需要写几条需求？我用 OpenSpec 2.4.1 在 Claude Code 里试了一次，写了 7 条。接着我又改了同一个参数的取值范围。测试从 21 个增加到 24 个，需求还是 7 条。

第二次提案时，Claude Code 找到了上次写的那条规则，里面已经规定了参数值无效时该怎么报错。这次只要更新这条规则，再补上几个例子就行了。

第一次归档（archive）时，我选择了同步。OpenSpec 把这次写的需求合并到 `openspec/specs/` 下的主规格里，供下次提案时查阅。

Superpowers 和 mattpocock/skills 也会先写规格再让 AI 写代码，但每次改动各写一份。要不要多花时间维护主规格，我会看以后还会不会反复改同一条规则。

OpenSpec 是 Fission AI 开源的工具，包含命令行工具（CLI）`openspec` 和一组 skill。这些 skill 会引导 coding agent（会自己改文件、运行命令的 AI）先写提案、规格、设计和任务清单，再按清单写代码。

> 以 OpenSpec [v2.4.1](https://github.com/Fission-AI/OpenSpec/releases/tag/v2.4.1)（2026-12-12 发布）为准。我在 2026-12-20 用 Claude Code 2.1.353 搭配 Opus 5.5 实测。
{: .prompt-info }

## 旧教程里的 `/opsx:propose` 现在怎么用？

在 Claude Code 里输入 `/openspec-propose`，在 Codex 里输入 `$openspec-propose`。旧教程和 OpenSpec 仓库的 `docs/` 目录里还能看到 `/opsx:propose`，但 2026-11-11 发布的 2.0 已经移除了旧命令文件。

原来的命令都改由 skill 完成。根据[升级说明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)，可以用下面的列表查到对应的 skill 名称。

- `/opsx:propose` → `openspec-propose`
- `/opsx:apply` → `openspec-apply-change`
- `/opsx:archive` → `openspec-archive-change`
- `/opsx:explore` → `openspec-explore`
- `/opsx:update` → `openspec-update-change`
- `/opsx:sync` → `openspec-sync-specs`

默认的 core 配置包含上面 6 个流程，另有一个负责分派任务的 `openspec`，总共 7 个 skill。

从 2.0 开始，每个 skill 在 `.agents/skills/` 下只存一份，Claude Code 等工具通过链接访问同一份文件。

如果项目还在用 1.x，**先备份你改过的内置 skill**，再运行 `openspec update`。升级时会删除旧命令文件，切换到新目录结构，并覆盖整个内置 skill 目录。

## 安装 CLI，再选择把 skill 装在哪里

OpenSpec 的 npm 包要求 Node.js 22.20 或更高版本。先在终端里安装 CLI。

```bash
npm install -g @fission-ai/openspec@latest
```

接下来切换到项目根目录。从 2.1 开始，`openspec init` 默认把 skill 装在全局目录 `~/.agents/skills/`，本机的各个项目都能用。

我希望团队成员克隆仓库后就能用上同一版本的 skill，所以初始化时加了 `--scope project`。

```bash
openspec init --scope project --tools claude
```

![终端实际输出：openspec init 建好结构，把 7 个 skill 写到 .agents/skills/（也在 .claude/skills/），配置文件是 openspec/config.yaml，最后提示已把 skillsScope: project 存进配置，要 commit 给队友](term-init.webp){: w="885" h="596" }
_init 写出 7 个 skill 和配置文件（实际输出）_

初始化后，打开 `openspec/config.yaml` 就能看到 `skillsScope: project`。把这个配置文件一起提交到仓库，其他人运行 `openspec update` 时就不用重新选择安装位置了。下面是初始化后的目录结构。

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

根据 [README](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/README.md#other)，OpenSpec CLI 默认会发送匿名使用统计，只包含命令名称和版本。要关闭统计，可以在 shell 里设置这个环境变量。

```bash
export OPENSPEC_TELEMETRY=0
```

## 第一次改动，给文件名加上长度限制

我用自己写的 `post-filename` 做了个实验。这个小工具能根据文章标题和日期生成 Jekyll 文件名。比如，输入 `Hello World!` 和 `2026-12-20`，就会得到 `2026-12-20-hello-world.md`。它有一个命令行接口和 5 个测试，没有第三方依赖。

标题太长，文件名也跟着变长。我想加个 `maxLength` 选项，让用户能限制长度。在 OpenSpec 里，这样的一次改动叫作 change。我先让 Claude Code 写提案（propose），自己审核后再让它写代码（apply），最后归档（archive）。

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

图里的 delta 指这次要新增、修改或删除的规格内容，保存在这次改动的目录里。归档时选择同步，OpenSpec 就会把这些变化合并到主规格。下次再提需求，Claude Code 可以先查主规格，看看原来的规则是怎么写的。

文中的终端截图是把录下的屏幕文字排成图片。我去掉了 Claude Code 的标题栏、输入框和状态栏，并让它用英文回复，其余是原始输出。

## propose 先问清楚，长度限制算哪一段？

我在 Claude Code 里输入了这条要求。

```text
/openspec-propose add a maxLength option so long titles give shorter filenames
```

Claude Code 读了 6 个文件，运行了 2 条命令，然后让我确认两个细节。

1. **限制整个文件名，还是只限制 slug？** 我选了只限制 slug（文件名中间由标题转成的那段），这里就是 `hello-world`。日期前缀和 `.md` 另占 14 个字符。
2. **命令行也要支持这个选项吗？** 我选了支持。这样，调用函数时可以传入 `maxLength`，在命令行里可以用 `--max-length`。

![终端实际输出：propose 问 maxLength 要算什么，选项一是只算 slug 并标为推荐，说明完整文件名最多是 maxLength 加 14 个字符；选项二是算整个文件名，15 以下的值会被拒绝](term-propose-question.webp){: w="973" h="497" }
_propose 先问长度上限要算哪一段（实际输出）_

这两项都是 Claude Code 推荐的选项。提案用了 2 分 38 秒。

四份文档都在 `openspec/changes/add-max-length-option/` 下。其中 `spec.md` 在子目录 `specs/post-filename/` 里。

| 文件 | 行数 | 内容 |
| --- | --- | --- |
| `proposal.md` | 30 | 为什么改、改什么 |
| `spec.md` | 104 | 7 条需求 |
| `design.md` | 65 | 5 项技术决策 |
| `tasks.md` | 28 | 8 个任务 |

报告里，我确认的两项和 Claude Code 自己做的决定分开列出。比如，`"-5 Tips"` 原本是个有效的标题，但它以减号开头，Node 内置的 `util.parseArgs` 会把它当成命令行选项。为了兼容这类标题，Claude Code 决定自己写解析参数的逻辑。

![终端实际输出：汇报先列我选的两项，再列它自己决定的行为：默认不限制、尽量保留完整单词，只有第一个单词就超出上限时才会截断、函数收到无效值时抛出 TypeError、自己写参数解析让 -5 Tips 仍能当标题、slugify 不变，最后说明四个文件各写了什么](term-proposed.webp){: w="971" h="820" }
_写代码之前，我还能逐项检查 Claude Code 自己做的决定（实际输出）_

打开 `spec.md`，就能在 `## ADDED Requirements` 下看到这次新增的 7 条需求。每条需求先用 `SHALL` 写明程序必须遵守的规则，再用 `WHEN` 描述输入条件，用 `THEN` 写出预期结果。

比如，`hello-world` 连同中间的短横线一共 11 个字符。把上限设为 10 时，`world` 放不下。按照下面这条规则，程序会舍弃整个单词，最后生成 `2026-12-20-hello.md`。

```markdown
### Requirement: Shortening keeps whole words
When the slug is longer than the limit, the builder SHALL keep the longest run of whole leading words that fits within the limit. A word SHALL NOT be split, and the shortened slug SHALL NOT end with a dash.

#### Scenario: Partial trailing word is dropped
- **WHEN** a filename is built from the title "Hello World!", the date "2026-12-20" and a maximum slug length of 10
- **THEN** the result is `2026-12-20-hello.md`
```

项目之前没有规格。`proposal.md` 明确把范围限定在新增的长度限制上，原来生成 slug 和处理日期的规则都没补写。按照[官方对已有项目的建议](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs/existing-projects.md)，改到哪部分就写哪部分。官方给出的理由是，如果后续没有相关改动，提前补写的规格很容易过时。

### 写代码前，先审核规格和任务清单

我按[快速入门](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/start/quickstart.md#step-4-apply)里的顺序检查了两件事。

1. 先读这次改动目录下的 `specs/`。如果每个场景都得到了预期结果，这个功能就能验收吗？比如上限是 10 时，只保留 `hello` 是否符合预期？
2. 再对照 `tasks.md`。每条需求都安排了任务吗？有没有超出范围的工作？

如果发现问题，可以直接改文档，也可以告诉 AI 哪里需要调整，让它重写。这次我看完没改。

## apply 在新对话里按清单写代码

快速入门建议另开对话，让 Claude Code 从审核过的文档开始实现功能。我先运行 `/clear` 清空之前的对话，再把这次改动的目录名传给 `/openspec-apply-change`。

```text
/openspec-apply-change add-max-length-option
```

Claude Code 先运行原有的 5 个测试作为基准，再按 `tasks.md` 的顺序写代码，每完成一项就打勾。2 分 48 秒后，8 个任务全部完成。`npm test` 跑了 21 个测试，全部通过，`openspec validate --strict` 也通过了。

![终端实际输出：Implementation complete，8/8 个任务完成，逐项说明 1.1 到 3.1 做了什么，最后 npm test 的 21 个测试全部通过、openspec validate --strict 报告合法](term-applied.webp){: w="972" h="638" }
_apply 逐项汇报 8 个任务（实际输出）_

我用的是 Claude Code 的 acceptEdits 模式，改文件不用确认，但它每次运行 `npm test` 或 `node` 都要我点同意，整个 apply 点了十来次。在确认菜单里选 `Yes, and don’t ask again for: npm test *`，可以少点几次。

虽然测试都通过了，报告末尾的“Things to know when reviewing”还是列出了三件需要注意的事。其中一个问题正好可以留到下一轮处理。

如果给 `--max-length` 传入一个几百位的大整数，数值可能溢出，变成 `Infinity`。这时命令行会打印 stack trace（程序出错时的调用记录）。设计文档明确把这类错误排除在本次改动之外，所以 Claude Code 没有修复。

apply 不会自动提交代码。我看过 diff 后才手动提交。

## archive 归档时，记得选择同步主规格

任务全部完成后，我在 Claude Code 里运行了归档命令。

```text
/openspec-archive-change add-max-length-option
```

Claude Code 检查了 4 份文档和 8 个任务的完成情况，然后让我选归档方式。这里有两个选项容易混淆。

- 选 **Sync now**（立即同步），会先把这次新增的 7 条需求写进主规格，再归档。
- 选 **Archive without syncing**（归档但不同步），只会移动目录。这个项目之前没有主规格，所以选了这一项，`openspec/specs/` 仍然是空的。

![终端实际输出：archive 确认 4 份文档和 8 个任务都已完成，比对 delta 与主规格后，问要怎么归档：立即同步（推荐）、归档但不同步、取消](term-archive-sync.webp){: w="972" h="761" }
_archive 先问要不要同步主规格（实际输出）_

我选了第一项。Claude Code 又弹出一次确认框，询问是否允许调用 `openspec-sync-specs`。同步完成后，它用 `openspec validate --specs` 检查主规格，再把这次改动的目录移到 `changes/archive/` 下。整个归档过程用了 49 秒。

现在目录里有两份 `spec.md`。`specs/` 下的是主规格，共 7 条需求、19 个场景。`changes/archive/` 下的文件保留了这次的 delta。

第一次同步后，两份文件只有两处区别，分别是文件开头的标题和需求部分的标题。主规格把 `## ADDED Requirements` 改成了 `## Requirements`。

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

根据[官方的审阅说明](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/guides/review-the-plan.md#review-the-results)，archive 不会检查测试结果。即使所有任务都打了勾，也不能据此判断测试是否通过。如果要求测试全部通过才能发布，需要在 CI 或发布流程里单独检查。archive 也不会自动提交。

## 第二次改动，为什么需求还是 7 条？

第一次实现时，给 `--max-length` 传一个过大的数会打印一长串调用记录。我希望它跟处理其他无效值一样，只提示哪个选项有问题。于是我又提了一次需求。

```text
/openspec-propose --max-length with a huge number like 1e400 digits crashes with a stack trace. It should fail with the same clean flag error as other bad values.
```

Claude Code 复现了这个问题。整数达到 309 位时，就有可能溢出，变成 `Infinity`。它问我要把上限设为 JavaScript 的最大安全整数 2⁵³ − 1，还是只拒绝会溢出的值。

它还发现，日期写成 `2026-1-1` 或者标题全是标点（比如 `!!!`）时，也会打印调用记录。第二个问题是要不要一起修。

![终端实际输出：propose 汇报另外找到两个会打印出 stack trace 的输入，日期格式错误和没有字母数字的标题，问要不要一起修，推荐只修 --max-length](term-second-question.webp){: w="973" h="428" }
_Claude Code 建议这次只修复 `--max-length` 的问题（实际输出）_

我接受了这两项建议。`--max-length` 只接受 1 到 9007199254740991 之间的整数，包含两端。新的 `proposal.md` 也记录了另外两个问题，注明这次不处理。

提案在“Modified Capabilities”一栏点出了要改的需求。主规格里已经有一条“CLI rejects an invalid flag value”，写的就是命令行该如何拒绝无效的参数值。

原来的规则只要求参数值是正整数。现在还得写清楚上限，并规定任何情况下都不能因为这个参数打印调用记录。Claude Code 在 `## MODIFIED Requirements` 下写出了修改后的完整需求，保留原来的 3 个场景，再加上 3 个新场景。

新增的场景分别测试上限值、比上限大 1 的值，以及 1 后面跟 400 个零的数。apply 用了 54 秒，测试增加到 24 个。归档用了 46 秒，下面的 diff 显示主规格只改了这一条。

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

新增的 3 个场景都属于同一条已有需求，所以 `openspec list --specs` 显示的需求总数仍然是 7。

```text
$ openspec list --specs
Specs:
  post-filename     requirements 7
```

现在想查 `--max-length` 的取值范围，只要打开 `openspec/specs/post-filename/spec.md`。想知道第一次为什么没处理溢出，就去 `openspec/changes/archive/` 翻当时的提案和设计。两次改动的记录都在。

## 和 Superpowers、mattpocock/skills 相比，维护主规格值得吗？

这三套工具都会先读代码仓库、提问，再写计划。和 Superpowers 一样，OpenSpec 的 propose 还会单独列出 AI 自己做的决定。等到下次再改同一个功能，规格的存放方式就会影响你去哪里查原来的规则。

| 工具 | 规格保存在哪里 | 下次改同一条规则时 |
| --- | --- | --- |
| OpenSpec | 同步到主规格 | 更新已有需求 |
| Superpowers | 按日期命名的设计文档 | 新建设计文档 |
| mattpocock/skills | 工单或 Markdown 文件 | 另写一份规格 |

Superpowers 把每次改动的设计文档放在 `docs/superpowers/specs/` 下。mattpocock/skills 的 `to-spec` 根据配置，把规格发布到工单系统，或者写成项目目录里的 Markdown 文件。

用这两套工具，要弄清楚某个参数现在怎么用，得查看代码，或者按日期翻几份文档。这次用 OpenSpec，第二次提案时 Claude Code 就从主规格里找到了要改的规则。

既然测试已经说明程序应该怎么运行，维护主规格是不是多了一份工作？我认为这个担心有一半道理。

第一次 apply 就根据规格里的场景写了 16 个测试。有了主规格，我可以直接读到用自然语言写的规则，还能从归档的文档里查到每次修改的原因。但如果有人绕过 OpenSpec 直接改代码，主规格就可能过时，archive 也发现不了。

如果项目里的规则经常变，比如命令行参数的取值范围，我会用 OpenSpec。只改一次的小功能，直接让 AI 写就够了。这次光是第一轮的 propose、apply 和 archive，加起来就用了 6 分多钟。

想自己试试，可以挑一个以后还会改的小功能，第一次归档时选同步。第二次提案时，看看 Claude Code 能不能指出主规格里具体要改哪条需求。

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
- [Compound Engineering 教程：plugin 安装与“把学到的写回去”那一步](/posts/compound-engineering-claude-code-tutorial/)：把修 bug 学到的事写成笔记，可以和主规格并存。
- [mattpocock/skills 系列（3）：先找出缺口，再决定要写规格还是拆工作单](/posts/mattpocock-skills-specs-work-breakdown/)：`to-spec` 怎么把规格发布到工作跟踪工具。
- [mattpocock/skills 与 pstack 对比：两套 skill 该装哪一套](/posts/mattpocock-skills-vs-pstack/)：另外两套 skill 的对照。
- [Addy Osmani 的 agent-skills 教程：从 spec 跑到 ship](/posts/addyosmani-agent-skills-tutorial/)：从 `SPEC.md` 开始的开发流程。
- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：给 coding agent 的项目规则写在哪里。
- [OpenSpec 的 Upgrade to 2.0](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md)：1.x 项目怎么升级。
