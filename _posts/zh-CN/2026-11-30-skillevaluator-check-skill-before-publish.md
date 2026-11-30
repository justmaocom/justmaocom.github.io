---
title: "SkillEvaluator 教程：发布 skill 前先验证它会不会帮倒忙"
description: "写好 Agent Skill 想分享出去？先用 NVIDIA 的 SkillEvaluator 跑一遍不需要 API key 的 Tier 1，检查格式和安全，并确认 Claude Code、Codex 等 agent 都能正常加载，再决定要不要做重复检查和实际评测。"
date: 2026-11-30 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, skill-authoring, testing, skillevaluator, claude-code, codex]
media_subpath: /assets/img/posts/skillevaluator-check-skill-before-publish/
image:
  path: cover.zh-CN.webp
  alt: "发布 skill 前先跑免密钥的 Tier 1：格式、安全都过关，各家 agent 也载得进去。"
mermaid: true
---

我写的 Agent Skill 在 Claude Code 里能正常加载，换到 Codex 却可能被跳过，连报错都没有。分享给同事前，可以用 NVIDIA 的 SkillEvaluator 跑一遍 Tier 1，检查加载兼容性、格式、质量和常见安全问题。

Agent Skill 是一个文件夹，里面的 `SKILL.md` 说明何时使用以及该怎么做。具体写法见上一篇《[自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)》。

> 本文以 2026 年 11 月发布的 skillevaluator 1.2.1 为准，其他版本的命令和输出可能不同。官方将其标为实验性工具（experimental），由社区尽力提供支持，没有 SLA（服务等级承诺）。
{: .prompt-info }

## SkillEvaluator 是什么，什么时候该用

SkillEvaluator 是 NVIDIA 按 Apache-2.0 许可证发布的 skill 检查工具。[官方文档](https://docs.nvidia.com/skills/skillevaluator/)将它列为 NVIDIA Verified Skills 的评估工具，通过验证的 skill 收录在 [NVIDIA/skills](https://github.com/NVIDIA/skills)。

我一般在这几种情况下用它：

- 准备公开或分享 skill 之前。
- 修改 frontmatter 后。frontmatter 是 `SKILL.md` 开头两行 `---` 之间的配置块，包含 `name`、`description` 等字段。
- 拿到别人写的 skill，想先扫描常见安全问题。
- 想在 CI（每次推送到仓库就自动运行的检查）里拦下有问题的 skill。

如果 skill 来自别人，跑完扫描还要在安装前检查附带的指令和脚本。具体看哪些文件，可以参考《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》。

如果是自己写的 skill，而且只在 Claude Code 里用，可以先用 `harness-check` 排查加载问题。

## 三层检查，各回答一个问题

Tier 1 做静态检查，Tier 2 查重，Tier 3 对比实际效果，三层可以分别运行。下表中的 harness 指负责加载 skill 的 agent 程序，比如 Claude Code、Codex 或 Copilot CLI。

下表根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/)整理，也列出了哪些检查需要 API key（调用模型服务的密钥）或 Docker（隔离运行环境）。

| 你想知道的事 | 检查 | 需要 API key？ | 需要 Docker？ |
| --- | --- | --- | --- |
| 格式是否规范、有没有扫出安全问题 | Tier 1：Validation（`tier1`） | 不需要（`--no-llm`） | 不需要 |
| 目标 agent 能否加载这个 skill | Tier 1：Harness Check（`harness-check`） | 不需要 | 不需要 |
| 同一个 skill 里有没有重复指令，或与其他 skill 重叠 | Tier 2：Deduplication（`tier2`、`similarity-check`） | 需要（模型服务） | 不需要 |
| 装了之后 agent 真的做得更好吗 | Tier 3：Live Agent Evaluation（`tier3 evaluate`） | 需要 | 需要（默认），还要一份审核过的 `evals/evals.json` |

![SkillEvaluator 的三层检查：Tier 1 的验证和 Harness Check 不需要密钥也不需要 Docker，Tier 2 重复检查需要 embedding 密钥，Tier 3 有无 skill 的对照需要模型密钥、Docker 和 evals.json](three-tiers.zh-CN.webp){: w="800" h="450" }
_下面先跑 Tier 1 的静态检查。这一步不需要 API key、GPU 或 Docker。_

```mermaid
flowchart TD
  A[写好 skill] --> B["harness-check"]
  B --> C["tier1 --no-llm"]
  C --> D{Tier 1 通过？}
  D -->|否| E[按 Fix 修改]
  E --> B
  D -->|是| F{要查重复或效果？}
  F -->|否| G[分享或接入 CI]
  F -->|是| H["Tier 2／Tier 3（可选）"]
  H --> G
```

## 安装：uv 和 pip 二选一

SkillEvaluator 支持 Python 3.12 到 3.14，下面以 3.13 为例。可以让 uv 自动安装 Python 3.13，也可以用已经装好的 Python 3.13 配合 pip。

如果还没安装 uv，可以通过安装脚本或 Homebrew 安装，完成后重新打开终端。

```bash
# macOS／Linux
curl -LsSf https://astral.sh/uv/install.sh | sh

# 或者用 Homebrew
brew install uv
```

接下来从 A、B 两种方式中选一种安装 SkillEvaluator，并查看版本号。方法 B 会创建独立的 Python 虚拟环境。

```bash
# 方法 A：uv（会自动准备 Python 3.13）
uv tool install --python 3.13 skillevaluator

# 方法 B：pip，装在虚拟环境里
python3.13 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade skillevaluator

# 确认安装成功，会输出版本号
skillevaluator --version
```

用方法 B 的话，以后每次打开新终端，都要先重新运行一次上面的 `source .venv/bin/activate`。

用方法 A 装完却找不到 `skillevaluator` 命令，运行下面这行，再打开一个新的终端：

```bash
uv tool update-shell
```

完成基础安装后，就能运行 `harness-check` 和 `quality-check`。根据官方 CLI 说明，`tier1` 默认还会调用 pip-audit 审计依赖包中的已知漏洞。我建议加装 `[security]` 这组可选依赖，把 pip-audit 一起装好。

```bash
# 方法 A：重新安装，加上 security extra
uv tool install --python 3.13 --reinstall "skillevaluator[security]"

# 方法 B：先 source .venv/bin/activate，再运行
python -m pip install --upgrade "skillevaluator[security]"
```

如果 skill 带有 `requirements.txt` 等依赖清单，缺少 pip-audit 会让 dependency 检查显示 Incomplete。补装后重新运行，才能确认这一项是否通过。

## 第一步用 `harness-check` 检查加载兼容性

`harness-check` 按各个 agent 特定版本的加载规则检查文件，给出预测结果和修复建议。根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/harness-check)，这项静态检查约一秒就能完成，不会调用模型或启动 agent。

把命令中的 `./my-skill` 换成包含 `SKILL.md` 的目录。后面的命令也用这个路径举例。

```bash
skillevaluator harness-check ./my-skill
skillevaluator harness-check ./my-skill -v                           # 查看每条规则的细节和修复方法
skillevaluator harness-check ./my-skill --harness claude-code,codex  # 只看你要支持的 agent
```

根据官方文档，结果面板用下面的符号标注每个 agent 的预测结果。

| 符号 | 结果 | 含义 |
| --- | --- | --- |
| ✓ | loads | 正常加载 |
| ! | degraded | 能加载，但有内容被截断、隐藏或忽略 |
| ✗ | not loaded | agent 会跳过整个 skill |

面板会汇总有多少个 agent 无法加载。单独运行 `harness-check` 时，只要生成了结果，即便有 ✗，退出码（exit code）也会是 0。要判断是否兼容，请查看面板里的逐项结果。

官方文档的示例用的是 GitHub 源码版的规则，比 1.2.1 多了 pi 这一家。1.2.1 检查的是 claude-code、codex、copilot-cli、hermes、openclaw、opencode，所以你看到的数量可能和文档不一样。

官方文档也列出了最常遇到的问题：

| 问题 | 原因 | 修复方法 |
| --- | --- | --- |
| frontmatter 里有重复的 key | Codex、Copilot CLI、OpenClaw、OpenCode 解析得很严格，会丢掉整个 skill | 每个 key 只写一次 |
| `$ARGUMENTS` 没有被替换 | Claude Code 会代入用户输入，其他 agent 大多不会。OpenCode 只在通过 `/command` 运行时替换 | 直接说明需要用户提供什么 |
| `description` 超出长度限制 | Codex 会在 1,024 个字符处截断，Claude Code 会在 1,536 个字符处截断。超过 1,024 个 UTF-16 代码单元时，Copilot CLI 会跳过整个 skill | 把触发条件写在开头，并按目标 agent 的规则控制长度 |
| `SKILL.md` 是符号链接（symlink） | Codex、Hermes、OpenClaw 会跳过这类文件 | 把 `SKILL.md` 直接放进文件夹 |
| `disable-model-invocation` 不起作用 | Codex、Hermes、OpenCode 不识别这个配置 | Codex 改用 `agents/openai.yaml` 配置 |
| 找不到 skill | 放在了这家不读取的目录 | Claude Code 放 `.claude/skills`，Codex 放 `.agents/skills` |

先处理 ✗，让目标 agent 能加载 skill。再处理 !，避免加载时截断或忽略重要内容。

## 第二步：用 `tier1 --no-llm` 跑完整的 Tier 1

完整的 Tier 1 会检查加载兼容性和以下项目。

- schema：frontmatter 的字段和格式。
- quality：给出 0 到 100 分的质量评分。
- 安全扫描：用 SkillSpector 和 Bandit 查找危险写法。
- 密钥扫描：用 Gitleaks 查找不小心写进文件的密码、密钥。
- PII：查找邮箱地址等个人信息，以及本机用户目录等标识信息。
- dependency：用 pip-audit 检查依赖包中的已知漏洞。
- 脚本 lint：检查随附脚本的写法。
- 其他：版本号格式、许可证，以及藏在文字里的特殊 Unicode 字符。

```bash
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

根据官方 CLI 文档，只要配置了模型服务，`tier1` 默认就会调用模型，可能产生费用。`--no-llm` 会关闭模型检查。将 `-o` 指定的报告目录放在 skill 目录之外，避免下次把报告也扫进去。

首次运行可能需要联网下载 SkillSpector 和 Gitleaks，后续会复用已下载的版本。根据官方文档，Linux 和 macOS 支持自动下载 Gitleaks。Semgrep 是可选扫描器，需要时可以手动安装。

跑完之后，终端会列出 findings（发现的问题）和修复建议。报告也会自动保存成两份：

- `reports/tier1/skillevaluator-tier1.html`：用浏览器打开查看。
- `reports/tier1/skillevaluator-tier1.json`：给自动化程序读取。

### 怎么看结果

根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/tier1-validation)，结果有三种：

| 结果 | 含义 | 接下来 |
| --- | --- | --- |
| Passed | 选定的静态检查达到通过标准 | 查看目标 agent 的加载结果，再做触发测试 |
| Failed | 有检查没通过 | 按 Fix 改完，再运行同一条命令 |
| Incomplete | 缺少必要的扫描结果 | 排查报告中列出的问题，然后重跑 |

![看懂 Tier 1 报告：Passed 表示选定的静态检查都通过，Failed 按 Fix 修改后重跑，Incomplete 要先补齐扫描器；exit code 0 表示通过，1 表示失败或证据不完整，2 表示命令或配置错误](read-tier1-report.zh-CN.webp){: w="800" h="450" }
_CI 会根据退出码判断 Tier 1 是否通过。_

退出码 0 表示通过，1 表示有检查未通过或缺少必要的扫描结果。命令用法有误时会返回 2。

默认质量分数门槛是 70 分。即使分数达标，严重的问题仍会导致 Tier 1 失败。根据官方文档，加载兼容性问题默认只作提示，因此即便显示 Passed，也要单独确认目标 agent 有没有 ✗ 或 !。

根据官方文档中的示例，Tier 2 和 Tier 3 还没运行时，整体发布资格可能仍显示 `Publication eligibility: Incomplete`。判断静态检查是否通过，要看 Tier 1 的结果。

如果 Tier 1 本身显示 Incomplete，先看报告列出了哪些缺失的结果，也可以用 `doctor` 检查扫描器是否就绪。

```bash
skillevaluator doctor --tier 1 --checks security,code-integrity,dependency
```

根据官方说明，未安装 Semgrep 时，`doctor` 会报告失败。实际运行 `tier1` 时，默认会跳过 Semgrep。

## 怎么只检查格式和质量？

只想看质量评分，用第一条命令。如果还想核对 frontmatter 的格式和字段，用第二条。两条命令都不需要外部扫描器。

```bash
skillevaluator quality-check ./my-skill -r cli -r json -o reports/my-skill-quality
skillevaluator tier1 ./my-skill --no-llm --checks schema,quality -o reports/tier1-focused
```

根据[官方快速入门](https://docs.nvidia.com/skills/skillevaluator/quickstart)，`quality-check` 会给出分数、A 到 F 的等级和改进建议。JSON 报告保存在 `reports/my-skill-quality/skillevaluator-quality.json`。准备发布时，再用上一节的命令运行完整的 Tier 1。

根据官方文档，Discoverability 反映 skill 是否容易被发现。评分只看 `description`、文件夹名称和 `SKILL.md` 里的 `## Purpose` 标题。要看 agent 实际会不会调用 skill，可以做上一篇里的[触发测试](/posts/agent-skill-authoring-guide/)。

## 让 Claude Code 或 Codex 运行检查

安装 SkillEvaluator 提供的 skill 后，可以直接请 agent 运行检查。它会调用命令行工具（CLI），根据生成的分数和报告给出修改建议。

先按前面的步骤装好 CLI，再根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/agent-skill)，用 Node.js 自带的 npx 把 skill 安装到项目中。

```bash
npx skills add NVIDIA/SkillEvaluator                    # 交互式选择要装给哪些 agent
npx skills add NVIDIA/SkillEvaluator -a claude-code -y  # 装到 .claude/skills/skillevaluator
npx skills add NVIDIA/SkillEvaluator -a codex -y        # 装到 .agents/skills/skillevaluator
npx skills list                                         # 确认已经装好
```

没有 Node.js 的话，也可以手动复制。下面是装给 Claude Code 的例子，Codex 要改放到 `.agents/skills`：

```bash
git clone --depth 1 https://github.com/NVIDIA/SkillEvaluator.git
mkdir -p .claude/skills && cp -r SkillEvaluator/skills/skillevaluator .claude/skills/
```

装好之后，要**新开一个 agent 会话**，skill 才会加载。

想了解整体质量，可以请 agent 只运行不需要密钥的检查。

```text
我的 skill 写得好吗？它在 ./my-skill。只跑不需要 API key 的检查，不要修改文件，告诉我运行了哪些命令、需要改什么。
```

装了多个 skill 时，可以直接点名要用哪个。在 Claude Code 里也可以输入 `/skillevaluator`。

```text
用 skillevaluator 这个 skill 检查 ./my-skill
```

如果只关心加载结果，可以指定要检查的 agent。

```text
这个 skill 在 Codex 和 Copilot CLI 里能加载吗？用 harness-check 看一下，并告诉我怎么修。
```

如果要让 agent 直接修改文件，我建议先提交当前版本，方便回退。

```text
帮我修改 ./my-skill 的 frontmatter，直到 harness-check 里每一家都显示 loads，改完再跑一次确认。
```

根据官方说明，这个 skill 会按以下方式处理授权和评测。

- 工具已经装好时，直接运行不需要密钥的检查。缺少 CLI、可选依赖或扫描器时，如果你还没授权，它会先确认能否安装。
- 使用凭据、消耗模型 token 或在本地启动 agent 前，会先征得你的同意。
- 要评测实际效果时，会先请你指定值得测试的任务和评价标准，再按 Tier 3 流程评测。

如果禁止安装，检查就无法使用尚未下载的扫描器。要运行完整的 Tier 1，可以允许 agent 下载，或先自己运行前面的 Tier 1 命令。

## 示例：解决 skill 在不同 agent 中的加载问题

我拿上一篇的示例 B `meeting-notes-to-todos` 做了一个简化版，故意放进两个常见错误：

1. frontmatter 里写了两次 `license`。复制别人的模板时，很容易就多出一行。
2. 正文用 `$ARGUMENTS` 代表用户粘贴的会议纪要。

修改前的 `SKILL.md`：

```markdown
---
name: meeting-notes-to-todos
description: Turns meeting notes into a to-do list with owners and due dates. Use when the user shares meeting notes and asks for follow-ups.
license: MIT
license: Apache-2.0
---

# Meeting notes to todos

Read the notes in $ARGUMENTS and output a Markdown table with columns Task, Owner, Due.
```

把这份文件保存为 `meeting-notes-to-todos/SKILL.md`。根据官方文档，目录名要和 `name` 一致。运行下面的命令时，把 `./my-skill` 换成实际目录。

```bash
skillevaluator harness-check ./my-skill -v
```

官方文档用这两个问题演示了兼容性检查。对照 1.2.1 支持的 agent，可以看到以下结果。

- Claude Code 标 ✓，正常加载。
- Codex、Copilot CLI、OpenClaw、OpenCode 标 ✗。重复的 key 让它们解析 YAML 失败，整个 skill 被丢掉。
- Hermes 标 !。`$ARGUMENTS` 不会被替换，模型看到的就是这串原文。
- 面板下方还有一行提示：重复的 key 也让 Tier 1 的 schema 检查失败。

我改了四处。前两处让各家都能加载，后两处是为了 Tier 1 的质量分数：

1. 删掉一行 `license`，只保留 `MIT`。
2. 删掉 `$ARGUMENTS`，直接要求读取用户粘贴的会议纪要。
3. description 补上用户实际会怎么问（要做哪些事、谁负责什么），以及什么时候不该用。
4. 补上 `## Purpose`、`## Steps`、`## Limitations`、`## Troubleshooting` 四个标题。根据官方文档，`## Purpose` 会影响 Discoverability 评分。`## Limitations` 和 `## Troubleshooting` 则会影响 Reliability（可靠性）评分。

根据官方文档，默认的质量配置还会检查 `## Prerequisites` 或 `## Requirements`。这个示例没有前置条件，我只保留了用得上的章节。

修改后的 `SKILL.md`：

```markdown
---
name: meeting-notes-to-todos
description: Turns meeting notes or a transcript into a to-do list with owners and due dates. Use when the user shares meeting notes and asks what needs to be done or who does what. Do not use for a plain summary with no tasks.
license: MIT
---

# Meeting notes to todos

## Purpose

Turn the meeting notes the user pastes into a Markdown to-do table.

## Steps

1. Read the notes the user provides.
2. List each task with its owner and due date.
3. Output a table with columns Task, Owner, Due. Write "TBD" when the notes do not say.

## Limitations

Does not schedule meetings or edit existing to-do lists.

## Troubleshooting

- Error: no tasks found. Cause: the notes are only a summary. Solution: tell the user no action items were found.
```

![对比修改前后的 frontmatter 和正文，示例展示如何处理重复的 license 和 $ARGUMENTS](harness-fix.zh-CN.webp){: w="800" h="450" }
_示意图展示了修改顺序，先解决加载问题，再补齐说明。_

改完后再跑一次这两项检查：

```bash
skillevaluator harness-check ./my-skill
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

确认目标 agent 都标为 ✓，并且 `tier1` 返回 0。还有问题时，按报告中的 Fix 修改后再跑一次。

## 需要查重或评估效果时，再运行 Tier 2 和 Tier 3

Tier 2 可以找出同一个 skill 里的重复指令，也能比较多个 skill 是否有重叠。先安装 `skillevaluator[tier2]`，再配置 NVIDIA Build 或 OpenAI 等服务。向量模型（embedding 模型）将文本转换成向量以比较相似度，检查单个 skill 的重复指令时还会用到对话模型。

根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication)，1.2.1 默认使用的 NVIDIA Build 向量模型端点已经下线。用这个版本时，需要通过 `SKILL_EVAL_EMBEDDING_MODEL` 指定可用的模型。

Tier 3 通过真实任务评估 skill 对 agent 表现的影响。运行前需要准备以下几项。

- 另外安装 `skillevaluator[all]`。
- 评分模型和待测 agent 所需的凭据。
- Docker。只有你信任的 skill，才改用 `--env-mode local` 直接在本地运行。
- 一份审核过的测试用例 `evals/evals.json`。

根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation)，agent 会在启用和停用 skill 的条件下分别完成同一批任务，由独立的评分模型给两组结果打分。分数差称为 Skill Lift。根据官方说明，如果试跑出错或超时，要先确认报告是否完整，再解读分数。

使用云端服务运行这两层时，skill 内容会发送给服务商，可能产生费用。使用 NVIDIA Build 还需要账号。我建议先通过 Tier 1，再按需要查重或评测。

## 接入 CI（选读）

要在每次修改 skill 时自动检查，可以在 GitHub 仓库目录里运行 `ci init`。我建议先用第一条命令预览配置，这一步不需要登录，也不会写入文件。

```bash
skillevaluator ci init --mode preview --no-input  # 只预览，不写入文件
skillevaluator ci init                            # 交互式配置 GitHub 的 Tier 1 检查
```

根据官方说明，如果选择通过 PR 添加检查流程，需要先登录 GitHub CLI。使用 GitLab 或手动配置时，可以参考 [Bring Skill Evaluation to Your Repository](https://docs.nvidia.com/skills/skillevaluator/repository-integration) 中的模板。

## 什么情况用什么命令

表中的命令都省略了开头的 `skillevaluator`：

| 情况 | 用这个 | 需要 key？ |
| --- | --- | --- |
| 只想知道 Codex、Copilot 等能不能加载 | `harness-check ./my-skill` | 不需要 |
| 准备公开，要完整的静态和安全检查 | `tier1 ./my-skill --no-llm -o reports/tier1` | 不需要 |
| 先跑 Tier 1，之后再加其他层级 | `validate ./my-skill --tiers 1 -o reports/v1`（默认跳过依赖审计，报告文件名带时间戳） | 不需要 |
| 先看质量分数和写法建议 | `quality-check ./my-skill -r cli` | 不需要 |
| 不想记命令 | 安装 SkillEvaluator skill，直接问 agent | 不需要（Tier 1） |
| 想让模型给写法建议 | `rubric-eval` 或 `tier1 --llm` | 需要，可能产生费用 |
| 怀疑和别的 skill 重复 | `tier2`／`similarity-check` | 需要 |
| 对比启用 skill 前后的表现 | `tier3 evaluate` | 需要，还要运行环境（默认 Docker）和测试用例 |
| 每次修改 skill 都自动检查 | `ci init`，或官方的 GitHub／GitLab 模板 | 取决于具体检查 |

## 静态检查通过后，在目标 agent 中做触发测试

Tier 1 通过后，先确认目标 agent 的加载结果都是 ✓。接着在你准备支持的 agent 里做上一篇的[触发测试](/posts/agent-skill-authoring-guide/)，确认它会在什么情况下调用 skill。

## 延伸阅读

官方文档：

- [SkillEvaluator 文档首页](https://docs.nvidia.com/skills/skillevaluator/)：三层检查总览
- [Quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart)：用自带示例跑第一次 `quality-check`
- [Installation](https://docs.nvidia.com/skills/skillevaluator/installation)：pip、uv 和各层的 extra
- [Tier 1: Validation](https://docs.nvidia.com/skills/skillevaluator/tier1-validation)：静态检查和怎么看报告
- [Tier 1: Harness Check](https://docs.nvidia.com/skills/skillevaluator/harness-check)：各家 agent 的加载规则和修复方法
- [Evaluate Skills from Your Agent](https://docs.nvidia.com/skills/skillevaluator/agent-skill)：装给 agent 用的 skill
- [Tier 2: Deduplication](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication)：重复和重叠检查
- [Tier 3: Live Agent Evaluation](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation)：有无 skill 的实际对照
- [GitHub：NVIDIA/SkillEvaluator](https://github.com/NVIDIA/SkillEvaluator)、[PyPI：skillevaluator](https://pypi.org/project/skillevaluator/)：源码和版本记录

本站相关文章：

- [自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)：本篇的前篇，从写法到触发测试
- [Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)：拿到别人的 skill 或 plugin 时
- [OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：从供应链到权限，检查整套配置
- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：同时用 Codex 和 Claude Code 时的项目规则
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：skill 以外的 Claude Code 功能
- [mattpocock/skills 与 pstack 对比：两套 skill 该装哪一套](/posts/mattpocock-skills-vs-pstack/)：想先挑现成的 skill
