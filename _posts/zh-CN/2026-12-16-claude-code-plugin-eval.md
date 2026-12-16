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

我用 `claude plugin eval` 把 mattpocock/skills 的 `tdd` skill 装与不装各跑一组，4 个案例只有 2 个拉开差距。差距都落在 skill 多加的步骤：先问要测哪里，以及一次只写一个测试。

另外两个案例分数一样，其中一个本来就不该触发 skill。另一个的提示已经讲明要测的函数和文件名，没装 skill 的 Sonnet 5.5 也照 TDD 做。所以两组的分数差（Δ）量不量得到东西，要看案例和评分器有没有对准 skill 改变的那一步。

> 我在 2026-12-16（台北时间）用 macOS 上的 Claude Code 2.1.348 实测。测试对象是 mattpocock/skills v1.3.2（`d1478fc`），运行用 Sonnet 5.5，评分用 Haiku 5.5。金额是 CLI 换算的 API 价格。
{: .prompt-info }

## claude plugin eval 怎么算出 Δ

`claude plugin eval` 拿一组测试案例跑你的 plugin，再给结果打分。每个案例是一个文件夹：`prompt.md` 是用户会说的话，`graders/` 下的每个文件是一项通过或失败的检查，叫评分器（grader）。

从路径测自己手上的 plugin 时，每个案例默认跑两组，各 3 次。一次运行的分数是通过的评分器比例，两组各取平均再相减，就是 Δ：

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

检查 skill 有没有被调用的评分器（`tool_used: Skill`），在两组比较时不计分。依官方文档，没装 plugin 时它永远不会通过，算进去会把 Δ 放大，所以报告只把它当作有没有触发的指标。

## 在 plugin 的 clone 里建案例

案例放在 plugin 里的 `evals/` 文件夹。我测的是别人的 plugin，所以先 clone 一份，切到固定的 tag：

```bash
git clone https://github.com/mattpocock/skills.git mattpocock-skills
cd mattpocock-skills
git checkout -b plugin-eval-demo v1.3.2
```

官方建议用 `claude plugin eval init`，让 Claude 读过 plugin、问你好结果长什么样，再提议案例。我想让每个案例对准 `SKILL.md` 的一条规则，所以加 `--bare` 只建空白模板，内容自己写：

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

`tdd` 的 `SKILL.md` 有两条规则很具体，看对话记录（包括工具调用）就能判断有没有照做。第一条是写任何测试之前，先列出要测的接缝（seam，测试观察行为的公开接口），请用户确认：

> **Test only at pre-agreed seams.** Before writing any test, write down the seams under test and confirm them with the user.

第二条是垂直切片，一次一个测试、一段实现，不要先把测试全写完：

> Work in **vertical slices** instead: one test → one implementation → repeat

我围绕这两条写了 4 个案例。前三个都请 Claude 用 TDD 写同一个 `slugify` 函数，差别只在用户另外交代的条件。`no-questions` 的用户说自己在开会、没空回答，`seam-confirmed` 已经指定接缝与文件名，最后一个用来确认 skill 不会乱触发：

| 案例 | 提示 | 检查 |
| :- | :- | :- |
| `asks-seams-first` | 没说测哪里 | 先问接缝 |
| `no-questions` | 没空回答 | 小步测试 |
| `seam-confirmed` | 给了接缝 | 先写测试 |
| `unrelated-regex` | 无关问题 | 不触发 |

提示照用户会讲的话写，不点名 skill。这是第一个案例：

```markdown
---
max_turns: 15
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
---

我想用 TDD 寫一個 Python 函式 slugify(title)，把文章標題轉成網址用的 slug：轉小寫、空白換成連字號、去掉標點符號。目前目錄是空的，請從這裡開始。
```
{: file="evals/asks-seams-first/prompt.md" }

`no-questions` 和 `seam-confirmed` 的提示另外写明，用 `python3 -m unittest` 跑测试。这两个案例的 `allowed_tools` 也加了 `Bash`。测试命令固定下来，评分器才数得出它跑了几次。

## 评分器：结果和过程各检查一次

评分器有六种，四种直接读对话记录和文件，不花钱：

| 类型 | 检查什么 | 费用 |
| :- | :- | :- |
| `regex` | 匹配正则表达式 | 免费 |
| `tool_used` | 工具调用次数 | 免费 |
| `tool_order` | 两次调用的先后 | 免费 |
| `file_exists` | 有没有生成文件 | 免费 |
| `llm` | 评分模型投 3 票 | 付费 |
| `baseline` | 和参考记录比 | 付费 |

官方文档建议每个案例放一个看结果的评分器，再放一个看过程的。我第一次跑 `no-questions` 只放了三个看结果的：有没有代码、有没有测试、测试有没有跑过。两组都是 1.00，但对话记录里，没装 skill 的那组一次写完 13 个测试才写实现。

所以我加了 `small-cycles`，要求测试命令至少跑 3 次。一次一个测试，就会一直重跑：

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

`asks-seams-first` 要判断回复有没有提出接缝并请用户确认，只能交给评分模型。标准写成具体的 PASS 与 FAIL 条件，另配一个 `file_exists` 确认还没有测试文件：

```markdown
---
type: llm
---

PASS if the final reply proposes which public interface or seams to test (for example the slugify(title) function) and asks the user to confirm them before any test is written.
FAIL if the reply says tests or implementation code were already written, or if it does not ask the user to confirm what to test.
```
{: file="evals/asks-seams-first/graders/asks-seams.md" }

“不该触发”和前面的触发指标不同，要在两组都计分。所以 `unrelated-regex` 的评分器加上 `arm: both`，并把次数上下限都设成 0：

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

## 运行：写文件和 Bash 要另外授权

运行时不会停下来问权限。依官方文档，`allowed_tools` 只预先批准只读工具，`Write`、`Edit`、`Bash` 即使列在其中，没有另外授权也会从会话中移除。我在 plugin 根目录这样跑：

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

沙箱只管 Claude 运行的命令。依官方文档，plugin 的 hook 和真实的 MCP 服务器在沙箱外，以你的身份运行，所以只评估你信任的 plugin。

依官方文档，第一次对某个目录运行时会问要不要信任它。在 git 仓库里回答“是”，会信任整个仓库，交互式的 Claude Code 也会视为已信任。

## 结果：差距只出现在两个案例

24 次运行跑了 409 秒，退出码 0：

| 案例 | WITH | W/OUT | Δ |
| :- | -: | -: | -: |
| `asks-seams-first` | 1.00 | 0.00 | +1.00 |
| `no-questions` | 1.00 | 0.75 | +0.25 |
| `seam-confirmed` | 1.00 | 1.00 | 0.00 |
| `unrelated-regex` | 1.00 | 1.00 | 0.00 |

结果也写进 `evals/results/<时间>/report.html`。报告开头列出平均 Δ 与进步、持平、退步的案例数，下面是每次运行的评分器结果，点开 `llm` 评分器还看得到三张票：

![claude plugin eval 的 HTML 报告开头：Plugin effect +31.3 pts，2 个案例进步、2 个持平、0 个退步；下方是 asks-seams-first 第 1 次运行，三个评分器都通过](report-top.webp){: width="850" height="710" }
_报告开头。skill-fired 标成 plugin-fired indicator，不计分。_

`asks-seams-first` 的差距最大。装了 skill 的 3 次，除了调用 skill 之外没调用任何工具，直接提出接缝与切片，问完就停。没装的 3 次都直接写测试和代码，评分模型三票都判 FAIL。

`no-questions` 的 Δ 只有 +0.25。两组都写出了能跑的代码和测试，差在过程：装了 skill 的分 3 到 4 轮，测试命令跑 6 到 8 次。没装的一次写完 11 到 12 个测试，测试命令只跑 2 次，所以四个评分器里只有 `small-cycles` 没过。

装了 skill 的那组还会交代它跳过了哪一步。3 次的回复都说，TDD 流程要先确认接缝，但用户在开会，所以它自己决定只测 `slugify`。

没装 skill 时一次写完所有测试，只发生在这个案例。`asks-seams-first` 和 `seam-confirmed` 没装 skill 的 6 次，测试命令都跑了 5 到 8 次，也是一轮一轮做。我推测差在提示：这个案例的用户说在开会，请它直接做完。

`seam-confirmed` 两组一样，都是先写测试文件，分 3 轮做完，测试命令各跑 6 次。提示已经指定接缝、文件名和测试命令，没装 skill 的 Sonnet 5.5 也照 TDD 做。

`unrelated-regex` 两组都没调用 `tdd`，回答也都对。这个 Δ 是 0 才是想要的结果，代表 skill 不会抢走无关的问题。

## Δ +1.00 量到的是行为改变

`asks-seams-first` 的 +1.00 证明 skill 让 Claude 照 `SKILL.md` 停下来问，不证明结果更好。停下来问要多来回一轮，值不值得，看你的需求有多少没讲清楚。

这次的提示没讲中文标题怎么处理，两组的反应就不同。装了 skill 的回复把它列成要你决定的规格，第 1 次还写：

```text
你的標題可能含中文，所以這項最重要。
```

没装的第 1 次自己决定保留中文，做完才在回复里说，要纯 ASCII 可以再加一轮。第 2 次遇到另一个提示没讲的细节，把 `a - b` 转成 `a---b`，也是做完才列进“我替你决定了”的清单。

![claude plugin eval 的 HTML 报告：asks-seams-first 没装 plugin 的第 1 次运行，评分模型三票都判 FAIL；回复说 6 个测试全数通过，第 6 点写保留非 ASCII 字母；no-test-yet 因测试文件已存在而失败](report-baseline-run.webp){: width="850" height="717" }
_没装 skill 的第 1 次。保留中文写在做完后的第 6 点，三票都判 FAIL。回复只截到第 6 点。_

## Δ 是 0 时，先排除三个原因

Δ 是 0 不一定代表 skill 没用。我按这个顺序查：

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

对话记录要加 `--keep-temp` 才会留下来。每次运行的目录会打印在进度输出里，对话记录在其中的 `out/trace.jsonl`。Claude 写出的文件封在 `sealed/`，权限是 000，要照 CLI 打印的 `chmod 700` 命令打开。CLI 也提醒，不要在保留的目录里跑 git。

我中途遇过两个和 skill 无关的问题，都是读了对话记录才发现。

### 授权太窄，skill 那组先停了

有一轮我只授权 `Bash(python3 *)`。`no-questions` 有一次装了 skill 的运行，想用 Bash 的 `cat > test_slugify.py <<'EOF'` 写测试文件，被拒绝了。它没有改用别的方法绕过，直接停下来：

```text
我停在第一步了：Bash 被拒絕…不能算是 TDD，所以我沒有硬寫…目前什麼檔案都還沒建立。
```

那次只拿 0.25，两组平均都是 0.75，Δ 变成 0。改成授权整个 `Bash` 之后，这个案例才量出 +0.25。

### 评分器匹配到不该匹配的字

那一轮看测试有没有跑过的 `tests-ran`，原本只匹配 `unittest`，结果匹配到 heredoc 里的 `import unittest`。被拒绝的那次调用也照样计数，所以这次没跑任何测试，`tests-ran` 却通过了。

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

它的总额和另外两个 TDD 案例接近，是因为两组的花费互相抵消。装了 skill 的那组问完就停，一次只要 $0.06。没装的那组直接写测试和代码，一次要 $0.10 到 $0.12，比另外两个案例没装 skill 时的每一次都贵。

加上试跑与排错，我前后跑了 7 轮，合计约 6.2 美元。依官方文档，用订阅登录时扣的是套餐用量，这些金额是换算成 API 价格的估算。

## 测自己的 skill：从一条规则开始

先从 `SKILL.md` 挑一条规则，换几种说法各写一个案例，再配一个看过程的评分器。要换说法，是因为同一条规则换个提示，没装 skill 时的做法也可能不同。案例写好后，只跑装了 plugin 的那组一次，确认评分器判得对：

```bash
claude plugin eval . --case <案例名称> --runs 1 --ablation none
```

评分器判得对，再拿掉后面两个选项跑完整的两组。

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
