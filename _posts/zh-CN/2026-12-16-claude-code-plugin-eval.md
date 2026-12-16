---
title: "claude plugin eval 教程：拿 tdd skill 跑对照组，4 个案例有 2 个拉开差距"
description: "claude plugin eval 把每个案例跑两组，一组装 plugin，一组不装。我拿 mattpocock/skills 的 tdd skill 测 4 个案例，只有 2 个拉开差距，都落在 skill 多加的步骤。整理案例与评分器怎么写、Δ 是 0 时怎么查，以及花了多少。"
date: 2026-12-16 09:00:00 +0800
categories: [AI, skills]
tags: [claude-code, claude-code-plugins, agent-skills, coding-agent, testing, tdd]
media_subpath: /assets/img/posts/claude-code-plugin-eval/
image:
  path: cover.zh-CN.webp
  alt: "tdd skill 只在先问要测哪里、一次写一个测试这两步拉开差距，其余的模型本来就会做。"
mermaid: true
faq:
  - question: "claude plugin eval 跑一次要花多少？"
    answer: "我的 4 个案例各跑 6 次，共 24 次，用 Sonnet 5.5 跑了约 7 分钟，CLI 估算 1.87 美元。金额是换算成 API 价格的数字，用订阅登录时扣的是套餐用量。"
  - question: "Δ 是 0，代表 skill 没有用吗？"
    answer: "不一定。先看 skill 有没有被调用，再看评分器有没有检查 skill 多加的步骤，最后读对话记录，找被拒绝的工具调用或匹配错的评分器。都排除了，才是模型不靠 skill 也会这么做。"
  - question: "为什么 tool_used: Skill 的评分器不计分？"
    answer: "没装 plugin 的那组永远不会通过，算进去会把 Δ 放大，所以两组比较时只当作有没有触发的指标。要检查不该触发的情况，在评分器加上 arm: both，并把 min 和 max 都设成 0。"
  - question: "案例要写文件或跑测试，该怎么授权？"
    answer: "运行时用 --allow-tools 授权 Write、Edit 与 Bash。授权过窄时，模型用到范围外的命令会被拒绝，那次运行可能就停下来，分数跟着掉。依官方文档，授权的 Bash 在操作系统层级的沙箱里运行。"
  - question: "评分器要选哪一种？"
    answer: "先用免费的 regex、tool_used、tool_order、file_exists。只有要判断回复内容时才用 llm，它每次运行要调用评分模型 3 次。每个案例放一个看结果、一个看过程的评分器。"
---

第一次用 `claude plugin eval` 跑 `no-questions` 时，两组都拿了满分。可我翻了对话记录才发现，没装 mattpocock/skills 的 `tdd` skill 时，Claude 一口气写完了 13 个测试，才开始写实现代码。

后来我把开发过程也纳入评分，4 个案例里有 2 个拉开了差距。差别在于 Claude 会不会先问清楚测什么，以及会不会交替写测试和实现代码。

> 2026-12-16（台北时间），我在 macOS 上用 Claude Code 2.1.348 测了 mattpocock/skills v1.3.2（`d1478fc`）。Sonnet 5.5 负责运行案例，Haiku 5.5 负责评分，费用由 CLI 按 API 价格估算。
{: .prompt-info }

## 怎么算两组的平均分差 Δ

每个测试案例占一个目录。`prompt.md` 里写用户的请求，`graders/` 下的每个文件定义一项检查。每项检查叫一个评分器（grader），结果只有通过和失败两种。

指定本地插件路径后，`claude plugin eval` 默认把每个案例跑 6 次。每次得分取决于参与计分的检查有多少通过了。比如 4 项过了 3 项，这次就得 0.75 分。

```mermaid
flowchart LR
  A["案例"] --> B["装 plugin 跑 3 次"]
  A --> C["不装跑 3 次"]
  B --> D["评分器"]
  C --> E["同一组评分器"]
  D --> F["WITH 平均"]
  E --> G["W/OUT 平均"]
  F --> H["Δ = WITH − W/OUT"]
  G --> H
```

根据官方文档，对比两组时，报告默认只用 `tool_used: Skill` 标记 skill 是否触发。没装插件的那组不可能通过这项检查，把它算进去会夸大分差。

## 在插件的 evals/ 目录下创建案例

我测的是别人的插件，先把仓库克隆到本地，再切换到指定版本。

```bash
git clone https://github.com/mattpocock/skills.git mattpocock-skills
cd mattpocock-skills
git checkout -b plugin-eval-demo v1.3.2
```

官方推荐用 `claude plugin eval init`。Claude 会先读插件，问你怎样才算做对，再给出案例建议。我想自己选 `SKILL.md` 里的规则来测，就加上 `--bare`，只生成空白模板。

```bash
claude plugin eval init --bare asks-seams-first
```

它建出 `prompt.md` 和一个 `graders/criteria.md`。模板的 `prompt.md` 默认最多 10 轮，只开放只读工具与 `Skill`：

```markdown
---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

TODO: describe what the agent should do
```

## 从 SKILL.md 的规则设计 4 个案例

我从 `tdd` 的 `SKILL.md` 里挑了两条规则。看一遍对话和工具调用记录，就知道 Claude 有没有照做。

第一条要求 Claude 写测试前先列出测试接缝（seam），让用户确认。这里的接缝指测试用来观察程序行为的公开接口，比如 `slugify(title)`。

> **Test only at pre-agreed seams.** Before writing any test, write down the seams under test and confirm them with the user.

第二条要求按垂直切片的方式开发。每写一个测试，就写一段对应的实现代码，然后再写下一个测试。

> Work in **vertical slices** instead: one test → one implementation → repeat

前三个案例都要求 Claude 用测试驱动开发（TDD）写同一个 `slugify` 函数，只改了用户给出的条件。第四个案例用一道正则表达式问题检查 skill 会不会误触发。

| 案例 | 用户给出的条件 | 检查重点 |
| :- | :- | :- |
| `asks-seams-first` | 没指定测试接口 | 是否先请用户确认 |
| `no-questions` | 正在开会，请直接做完 | 是否分轮写测试和实现代码 |
| `seam-confirmed` | 已指定接口和文件名 | 是否先写测试文件 |
| `unrelated-regex` | 问题与 TDD 无关 | 是否误触发 `tdd` |

我按用户平时提问的方式写提示词，没有直接提到 skill。第一个案例是这样写的。

```markdown
---
max_turns: 15
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
---

我想用 TDD 寫一個 Python 函式 slugify(title)，把文章標題轉成網址用的 slug：轉小寫、空白換成連字號、去掉標點符號。目前目錄是空的，請從這裡開始。
```
{: file="evals/asks-seams-first/prompt.md" }

在 `no-questions` 和 `seam-confirmed` 里，我指定用 `python3 -m unittest` 跑测试，并把 `Bash` 加到 `allowed_tools` 里。固定命令后，评分器就能统计匹配的工具调用次数。

## 为什么一次写完 13 个测试也能拿满分

第一次跑 `no-questions` 时，我只检查代码文件和测试文件是否存在，以及 Claude 有没有跑过测试。这三项都没检查 Claude 按什么顺序写代码。

官方文档建议每个案例用一个评分器检查结果，再用一个检查过程。六种评分器中，有四种直接读取对话记录或文件，不额外收费。

| 类型 | 检查什么 | 费用 |
| :- | :- | :- |
| `regex` | 匹配正则表达式 | 免费 |
| `tool_used` | 工具调用次数 | 免费 |
| `tool_order` | 两次调用的先后 | 免费 |
| `file_exists` | 有没有生成文件 | 免费 |
| `llm` | 评分模型投 3 票 | 付费 |
| `baseline` | 和参考记录比 | 付费 |

如果每写一个测试就补一段实现代码，Claude 会反复运行测试。我给 `no-questions` 加了第四个评分器 `small-cycles`，要求至少调用 3 次测试命令。

要确定 Claude 每轮写了几个测试，还得看具体的工具调用。

```yaml
---
type: tool_used
tool: Bash
input_match: 'python3 -m unittest'
min: 3
---
```
{: file="evals/no-questions/graders/small-cycles.md" }

`seam-confirmed` 用 `tool_order` 检查先写测试文件、再写代码文件：

```yaml
---
type: tool_order
before:
  tool: Write
  input_match: 'test_slugify\.py'
after:
  tool: Write
  input_match: '"file_path"\s*:\s*"[^"]*/slugify\.py"'
---
```
{: file="evals/seam-confirmed/graders/test-first.md" }

在 `asks-seams-first` 里，我让评分模型判断 Claude 有没有提出要测的接口并请用户确认。除了写清楚什么情况算 PASS、什么情况算 FAIL，我还用 `file_exists` 检查测试文件是否尚未生成。

```markdown
---
type: llm
---

PASS if the final reply proposes which public interface or seams to test (for example the slugify(title) function) and asks the user to confirm them before any test is written.
FAIL if the reply says tests or implementation code were already written, or if it does not ask the user to confirm what to test.
```
{: file="evals/asks-seams-first/graders/asks-seams.md" }

`unrelated-regex` 要检查的是误触发。两组都得满足同一个条件，也就是调用 `tdd` 的次数为 0。所以我设置了 `arm: both`，把次数的上下限都设为 0。

```yaml
---
type: tool_used
tool: Skill
input_match: '"skill"\s*:\s*"(?:[\w-]+:)?tdd"'
min: 0
max: 0
arm: both
---
```
{: file="evals/unrelated-regex/graders/no-tdd.md" }

## 写文件和运行 Bash 需要单独授权

运行案例时，Claude 不会停下来请求授权。根据官方文档，`allowed_tools` 只能预先批准只读工具。即使列出了 `Write`、`Edit` 和 `Bash`，没有单独授权，这三个工具也会从会话中移除。

沙箱只管 Claude 运行的命令。依官方文档，插件的钩子和真实的 MCP 服务器会在沙箱外以你的身份运行，所以只评估你信任的插件。

依官方文档，第一次对某个目录运行时会问要不要信任它。在 git 仓库里回答“是”，会信任整个仓库，交互式的 Claude Code 也会视为已信任。

我在插件根目录运行了下面的命令。

```bash
claude plugin eval . \
  --model claude-sonnet-5-5 \
  --judge-model claude-haiku-5-5 \
  --allow-tools Write Edit Bash \
  --no-publish \
  --max-cost-usd 15
```

- `--allow-tools Write Edit Bash`：让案例能写文件、跑测试。依官方文档，授权的 Bash 在操作系统层级的沙箱里运行，只能写运行用的工作区，读不到主目录，网络也只开放另外授权的域名。
- `--judge-model`：评分模型默认是 Claude Code 后台任务用的模型。我固定成 Haiku 5.5，重跑时才是同一个评分模型。
- `--no-publish`：用 claude.ai 订阅登录、账号又能用 artifact 时，报告默认也会发布成私有 artifact，加了就只留在本地。
- `--max-cost-usd`：按 API 价格估算的上限，每次运行开始前检查。

依官方文档，`--allow-tools` 对每个案例都生效。`asks-seams-first` 的 `allowed_tools` 没列 `Bash`，没装 skill 的那组照样跑了测试。

## 先确认接口的案例分差最大

最后一轮共运行 24 次，耗时 409 秒，退出码为 0。

| 案例 | WITH | W/OUT | Δ |
| :- | -: | -: | -: |
| `asks-seams-first` | 1.00 | 0.00 | +1.00 |
| `no-questions` | 1.00 | 0.75 | +0.25 |
| `seam-confirmed` | 1.00 | 1.00 | 0.00 |
| `unrelated-regex` | 1.00 | 1.00 | 0.00 |

结果也写进 `evals/results/<时间>/report.html`。报告开头列出平均 Δ 与进步、持平、退步的案例数，下面是每次运行的评分器结果，点开 `llm` 评分器还看得到三张票：

![claude plugin eval 的 HTML 报告开头：Plugin effect +31.3 pts，2 个案例进步、2 个持平、0 个退步；下方是 asks-seams-first 第 1 次运行，三个评分器都通过](report-top.webp){: width="850" height="710" }
_报告开头。skill-fired 标成 plugin-fired indicator，不计分。_

`asks-seams-first` 的分差是 1 分。装了 skill 的 3 次，Claude 都只调用了 skill，列出测试接口和切片方案后就停下来等用户确认。没装的 3 次，Claude 直接写了测试和实现代码，每次评分模型都投了 3 票 FAIL。

`no-questions` 两组都写出了能跑的代码和测试。装了 skill，Claude 分 3 到 4 轮完成，运行了 6 到 8 次测试。没装时，Claude 一次写完 11 到 12 个测试，只运行了 2 次，四项检查里只有 `small-cycles` 没通过。

装了 skill 的那组还会交代它跳过了哪一步。3 次的回复都说，TDD 流程要先确认接缝，但用户在开会，所以它自己决定只测 `slugify`。

另外两个 TDD 案例没装 skill 时，Claude 也会分轮开发，6 次运行中每次都执行了 5 到 8 次测试。我推测，`no-questions` 的区别在于用户说自己正在开会，让 Claude 直接做完。

`seam-confirmed` 的提示词给出了接口、文件名和测试命令。即使没装 skill，Sonnet 5.5 也照着 TDD 的流程做了。两组都先写测试文件，分 3 轮完成，每次运行都执行了 6 次测试。

`unrelated-regex` 两组都答对了，也都没调用 `tdd`。这个案例就是要看插件会不会误触发，所以两组都拿满分就是预期结果。

## Δ 为 +1.00，多问一轮值不值？

在 `asks-seams-first` 里，Claude 按 `SKILL.md` 的要求停下来等用户确认，因此多拿了 1 分。多问这一轮能不能改善结果，取决于用户还有哪些需求没说清楚。

比如，文章标题里有中文，生成网址时要不要保留？我的提示词没提这一点，装了 skill 的 Claude 就先问我怎么处理。第一次回复里还有这么一句。

```text
你的標題可能含中文，所以這項最重要。
```

没装 skill 时，Claude 第一次就自行保留了中文，做完才说如果只要 ASCII 字符，可以再改一轮。第二次它把 `a - b` 转成了 `a---b`。这也是提示词没规定的细节，Claude 做完才把它列进“我替你决定了”的清单。

![claude plugin eval 的 HTML 报告：asks-seams-first 没装 plugin 的第 1 次运行，评分模型三票都判 FAIL；回复说 6 个测试全数通过，第 6 点写保留非 ASCII 字母；no-test-yet 因测试文件已存在而失败](report-baseline-run.webp){: width="850" height="717" }
_没装 skill 的第 1 次。保留中文写在做完后的第 6 点，三票都判 FAIL。回复只截到第 6 点。_

## Δ 是 0 时，先排除三个原因

如果案例本来应该触发 skill，两组却得了相同的分数，我会按这个顺序排查。

```mermaid
flowchart TD
  A["Δ 是 0"] --> B{"skill 有触发?"}
  B -->|否| X["改 description"]
  B -->|是| C{"评分器看过程?"}
  C -->|否| Y["加过程评分器"]
  C -->|是| D{"对话记录正常?"}
  D -->|否| Z["修授权或匹配"]
  D -->|是| E["模型本来就会"]
```

想保留对话记录，运行时要加上 `--keep-temp`。从进度信息里找到对应的运行目录，打开里面的 `out/trace.jsonl` 就能看到记录。

Claude 写入的文件保存在 `sealed/` 里，目录权限是 000。按 CLI 输出的 `chmod 700` 命令修改权限后才能查看。CLI 还会提醒你别在保留的目录里运行 Git。

我中途遇过两个和 skill 无关的问题，都是读了对话记录才发现。

### Bash 权限不足，Claude 第一步就停了

有一轮我把 Bash 权限限制在 `Bash(python3 *)`。跑 `no-questions` 时，装了 skill 的 Claude 有一次尝试用 `cat > test_slugify.py <<'EOF'` 写测试文件。命令被拒绝后，它就停了下来。

```text
我停在第一步了：Bash 被拒絕…不能算是 TDD，所以我沒有硬寫…目前什麼檔案都還沒建立。
```

那次只拿 0.25，两组平均都是 0.75，Δ 变成 0。改成授权整个 `Bash` 之后，这个案例才量出 +0.25。

### 没跑测试，tests-ran 为什么通过了？

那次连文件都没创建，0.25 分是哪来的？我检查了 `tests-ran`，发现它只匹配 `unittest`，连准备写进测试文件的 `import unittest` 也匹配上了。虽然那条 Bash 命令被拒绝了，评分器还是把这次调用算了进去。

![claude plugin eval 的 HTML 报告：窄授权那一轮，no-questions 装了 plugin 的第 2 次运行只拿 25%；code-exists、small-cycles、tests-exist 失败，tests-ran 显示 Bash called 1x 而通过](report-stopped-run.webp){: width="850" height="562" }
_停下来的那次运行。没有代码也没有测试文件，tests-ran 照样通过。_

我把匹配改成 `python3 -m unittest`，`small-cycles` 也一起改，前面列出的就是改过的版本。

## 花了多少

最后一轮 24 次运行，CLI 估算 1.87 美元：

| 案例 | 花费 |
| :- | -: |
| `asks-seams-first` | $0.52 |
| `no-questions` | $0.54 |
| `seam-confirmed` | $0.55 |
| `unrelated-regex` | $0.26 |

只有 `asks-seams-first` 用到付费的 `llm` 评分器，但 6 次运行的评分合计只花约 $0.0015。

这个案例装了 skill 后问完就停，每次只花 $0.06。没装时直接写测试和代码，每次花 $0.10 到 $0.12，比另外两个 TDD 案例没装时的每次运行都贵。两组费用加起来，三个案例的总开销倒是差不多。

加上试跑与排错，我前后跑了 7 轮，合计约 6.2 美元。依官方文档，用订阅登录时扣的是套餐用量，这些金额是换算成 API 价格的估算。

## 测自己的 skill：从一条规则开始

从 `SKILL.md` 里选一条规则，把同一个请求换几种说法，各写一个案例。就像这次用户提到自己在开会，没装 skill 时 Claude 的做法也可能跟着变。

加上检查过程的评分器后，先只跑一次装了插件的那组。

```bash
claude plugin eval . --case <案例名称> --runs 1 --ablation none
```

对照工具调用记录检查评分结果。确认评分器判得对，再去掉 `--runs 1` 和 `--ablation none`，跑完两组。

## 常见问题

**claude plugin eval 跑一次要花多少？**

我的 4 个案例各跑 6 次，共 24 次，用 Sonnet 5.5 跑了约 7 分钟，CLI 估算 1.87 美元。金额是换算成 API 价格的数字，用订阅登录时扣的是套餐用量。

**Δ 是 0，代表 skill 没有用吗？**

不一定。先看 skill 有没有被调用，再看评分器有没有检查 skill 多加的步骤，最后读对话记录，找被拒绝的工具调用或匹配错的评分器。都排除了，才是模型不靠 skill 也会这么做。

**为什么 tool_used: Skill 的评分器不计分？**

没装 plugin 的那组永远不会通过，算进去会把 Δ 放大，所以两组比较时只当作有没有触发的指标。要检查不该触发的情况，在评分器加上 arm: both，并把 min 和 max 都设成 0。

**案例要写文件或跑测试，该怎么授权？**

运行时用 --allow-tools 授权 Write、Edit 与 Bash。授权过窄时，模型用到范围外的命令会被拒绝，那次运行可能就停下来，分数跟着掉。依官方文档，授权的 Bash 在操作系统层级的沙箱里运行。

**评分器要选哪一种？**

先用免费的 regex、tool_used、tool_order、file_exists。只有要判断回复内容时才用 llm，它每次运行要调用评分模型 3 次。每个案例放一个看结果、一个看过程的评分器。

## 延伸阅读

- [Test plugins with evals](https://code.claude.com/docs/en/plugin-evals)：案例格式、评分器类型、工具授权与报告字段。
- [mattpocock/skills 的 tdd skill（v1.3.2）](https://github.com/mattpocock/skills/blob/v1.3.2/skills/engineering/tdd/SKILL.md)：这次测的接缝与垂直切片规则。
- [mattpocock/skills 系列（4）：AI 开工写代码前，先决定要看哪一种信号](/posts/mattpocock-skills-implementation-feedback-loops/)：`tdd` 等四个 skill 各看什么信号。
- [自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)：格式、触发与输出三层测试。
- [SkillEvaluator 教程：发布 skill 前先验证它会不会帮倒忙](/posts/skillevaluator-check-skill-before-publish/)：发布前检查格式、安全与加载兼容性。
- [Claude Code /eval-builder 实测：11 个旧 bug 抓到 10 个](/posts/claude-code-eval-builder/)：用 repo 过去的 PR 测 `/code-review`。
