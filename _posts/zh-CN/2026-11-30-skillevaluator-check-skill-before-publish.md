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

我写好了一个 Agent Skill，在 Claude Code 里用得好好的，想分享给同事。Agent Skill 是一个文件夹，里面的 `SKILL.md` 告诉 AI 什么时候用、怎么做，写法见我的上一篇《[自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)》。

问题是我只在自己的环境里测过。同一份 `SKILL.md` 换到 Codex，可能直接被丢掉，而且不会有任何报错。

这篇演示发布前怎么用 NVIDIA 的 SkillEvaluator 先检查一遍。你只要会打开终端、复制命令就行。

电脑上要有 Python 3.12–3.14，或者装了 uv 这个 Python 安装工具。主线用到的检查都不需要 API key（调用云端模型用的密钥），也不需要 GPU，或用来隔离运行环境的 Docker。

> 本文基于 skillevaluator 1.2.1（2026 年 11 月发布）撰写，工具仍在快速迭代，命令和界面可能和你看到的不一样。官方标注它是实验性质（experimental），由社区尽力支持，没有 SLA（服务等级承诺）。
{: .prompt-info }

## SkillEvaluator 是什么，什么时候该用

SkillEvaluator 是 NVIDIA 开源的 skill 检查工具，许可证是 Apache-2.0。根据[官方文档首页](https://docs.nvidia.com/skills/skillevaluator/)，它是 NVIDIA Verified Skills 的一部分，也属于 [NVIDIA/skills](https://github.com/NVIDIA/skills) 这个 skill 目录。

我会在这些时候跑它：

- 准备公开或分享 skill 之前。
- 改了 description 或 frontmatter 之后。frontmatter 是 `SKILL.md` 最上面两条 `---` 之间的配置，比如 `name`、`description`。
- 从别人那里拿到 skill，想先看看它安不安全。
- 想在 CI（每次推送到仓库就自动运行的检查）里拦下有问题的 skill。

拿到别人的 skill 时，SkillEvaluator 只是其中一道检查。安装前还要亲自看哪些文件，见《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》。

反过来说，只给自己用、也只在 Claude Code 里用的小 skill，不必跑全套。跑一次后面的 `harness-check` 就够了。

## 三层检查，各回答一个问题

SkillEvaluator 把检查分成 Tier 1、Tier 2、Tier 3 三层，每一层回答一个问题，可以单独运行。表里的 harness，指的是加载并运行 skill 的那个 agent 程序，比如 Claude Code、Codex、Copilot CLI。每家读取 skill 的规则都不一样。

下表前两列取自[官方文档首页](https://docs.nvidia.com/skills/skillevaluator/)，后两列是各层需要准备的东西：

| 你想知道的事 | 检查 | 需要 API key？ | 需要 Docker？ |
| --- | --- | --- | --- |
| skill 格式对不对、安不安全 | Tier 1：Validation（`tier1`） | 不需要（`--no-llm`） | 不需要 |
| 各家 agent 能不能加载 | Tier 1：Harness Check（`harness-check`） | 不需要 | 不需要 |
| 有没有和别的 skill 重复，或者自身内部重复 | Tier 2：Deduplication（`tier2`、`similarity-check`） | 需要（embedding 模型） | 不需要 |
| 装了之后 agent 真的做得更好吗 | Tier 3：Live Agent Evaluation（`tier3 evaluate`） | 需要 | 需要（默认），还要一份审核过的 `evals/evals.json` |

Tier 1 是静态检查：只读文件，不调用模型，也不运行 skill。Tier 2 用的 embedding 模型，会把文本转成数字向量来比对相似度。Tier 3 的 `evals/evals.json`，则是你写好、审核过的测试用例。

![SkillEvaluator 的三层检查：Tier 1 的验证和 Harness Check 不需要密钥也不需要 Docker，Tier 2 重复检查需要 embedding 密钥，Tier 3 有无 skill 的对照需要模型密钥、Docker 和 evals.json](three-tiers.zh-CN.webp){: w="800" h="450" }
_只有 Tier 1 完全不需要密钥和 Docker，这篇的主线就停在这一层。_

发布前的流程是这样的：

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

用 uv 最省事，它会自动准备好 Python 3.13。还没有 uv 的话，先用下面任意一行装好，再打开一个新的终端：

```bash
# macOS／Linux
curl -LsSf https://astral.sh/uv/install.sh | sh

# 或者用 Homebrew
brew install uv
```

接着安装 SkillEvaluator。方法 B 用 pip 装在虚拟环境里，也就是一个只给这个项目用的 Python 环境：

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

这是基础安装，后面的 `harness-check` 和 `quality-check` 都够用。主线的 `tier1` 不一样：根据官方 CLI 说明，它默认还会跑 dependency（依赖包漏洞审计），要用到 pip-audit，而 pip-audit 不在基础安装里。所以我建议再安装 security 这个 extra（可选的依赖组）：

```bash
# 方法 A：重新安装，加上 security extra
uv tool install --python 3.13 --reinstall "skillevaluator[security]"

# 方法 B：先 source .venv/bin/activate，再运行
python -m pip install --upgrade "skillevaluator[security]"
```

没装的话，skill 带有 `requirements.txt` 这类依赖清单时，dependency 这一项会因为 pip-audit 跑不了而变成 Incomplete，`tier1` 就不能算通过。Tier 2、Tier 3 要安装的 extra，后面再讲。

## 第一步：用 harness-check 看各家 agent 能不能加载

`harness-check` 只读文件，不调用模型，也不运行 agent。它按照各家 agent 特定版本的规则，判断你的 skill 在每一家会被正常加载、降级，还是被丢掉，并给出修复方法。根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/harness-check)，大约一秒就能跑完。

```bash
skillevaluator harness-check ./my-skill
skillevaluator harness-check ./my-skill -v                           # 查看每条规则的细节和修复方法
skillevaluator harness-check ./my-skill --harness claude-code,codex  # 只看你要支持的 agent
```

根据官方文档，你会看到一个面板，每家 agent 一行，各标一个符号：

| 符号 | 结果 | 含义 |
| --- | --- | --- |
| ✓ | loads | 正常加载 |
| ! | degraded | 能加载，但有内容被截断、隐藏或忽略 |
| ✗ | not loaded | 整个被丢掉，模型根本看不到这个 skill |

面板角落会统计有几家没加载。这个结果只是参考，不影响是否通过。

exit code 是命令结束时返回的数字，CI 就是靠它判断是否通过。`harness-check` 只要产出了结果，exit code 就是 0。

官方文档的示例用的是 GitHub 源码版的规则，比 1.2.1 多了 pi 这一家。1.2.1 检查的是 claude-code、codex、copilot-cli、hermes、openclaw、opencode，所以你看到的数量可能和文档不一样。

官方文档也列出了最常遇到的问题：

| 问题 | 原因 | 修复方法 |
| --- | --- | --- |
| frontmatter 里有重复的 key | Codex、Copilot CLI、OpenClaw、OpenCode 解析得很严格，会丢掉整个 skill | 每个 key 只写一次 |
| `$ARGUMENTS` 没被替换 | Claude Code 会把 `$ARGUMENTS` 换成用户输入的内容，其他家大多不会；OpenCode 只有通过 /command 运行时才会替换 | 改用文字说明输入是什么 |
| description 被截断 | Codex 在 1,024 个字符处截断，Claude Code 在 1,536；Copilot CLI 超过 1,024 个 UTF-16 单位，会直接丢掉 skill | 触发条件写在最前面，整段控制在 1,024 个字符以内 |
| 通过符号链接指向的 `SKILL.md` 被跳过 | Codex、Hermes、OpenClaw 不读取符号链接（symlink）指向的 `SKILL.md` | 把 `SKILL.md` 直接复制进文件夹 |
| `disable-model-invocation` 不起作用 | Codex、Hermes、OpenCode 不识别这个配置 | Codex 改用 `agents/openai.yaml` 配置 |
| 找不到 skill | 放在了这家不读取的目录 | Claude Code 放 `.claude/skills`，Codex 放 `.agents/skills` |

修复顺序是先 ✗、再 !。标 ✗ 的那几家根本看不到你的 skill，其他问题都要等它能加载了才有意义。

## 第二步：用 `tier1 --no-llm` 跑完整的 Tier 1

`harness-check` 只管加载。完整的 Tier 1 还会做这些检查：

- schema：frontmatter 的字段和格式。
- quality：0–100 的质量分数。
- 安全扫描：用 SkillSpector 和 Bandit 查找危险写法。
- 密钥扫描：用 Gitleaks 查找不小心写进文件的密码、密钥。
- PII：个人信息和本机标识信息，比如邮箱、你电脑上的用户路径。
- dependency：用 pip-audit 检查 skill 附带的依赖包有没有已知漏洞，需要前面安装的 `[security]`。
- 脚本 lint：附带脚本的写法问题。
- 其他：版本号格式、许可证，以及藏在文字里的特殊 Unicode 字符。
- 上一步的 harness 检查。

```bash
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

`--no-llm` 让它完全不调用模型。根据官方的 CLI 说明，不加这个选项时，只要环境里配置了模型密钥，`tier1` 就会顺带跑模型检查。模型检查可能产生费用。

运行之前有两件事要知道：

- 第一次运行会自动下载 SkillSpector 和 Gitleaks 两个扫描器，需要联网，之后就用已下载的版本。根据官方文档，Gitleaks 的自动下载支持 Linux 和 macOS。第三个扫描器 Semgrep 是可选的，要自己安装。
- `-o` 指定的报告目录要放在 skill 文件夹外面。官方文档特别提醒，否则下一次扫描会把报告也一起扫进去。

跑完之后，终端会列出 findings（发现的问题）和修复建议。报告也会自动保存成两份：

- `reports/tier1/skillevaluator-tier1.html`：用浏览器打开查看。
- `reports/tier1/skillevaluator-tier1.json`：给自动化程序读取。

### 怎么看结果

根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/tier1-validation)，结果有三种：

| 结果 | 含义 | 接下来 |
| --- | --- | --- |
| Passed | 选定的静态检查都通过了 | 可以分享。但这不代表 agent 用了会做得更好 |
| Failed | 有检查没通过 | 按 Fix 改完，再运行同一条命令 |
| Incomplete | 有扫描器没跑成，证据不完整 | 不能当作通过，把扫描器补齐再跑 |

![看懂 Tier 1 报告：Passed 表示选定的静态检查都通过，Failed 按 Fix 修改后重跑，Incomplete 要先补齐扫描器；exit code 0 表示通过，1 表示失败或证据不完整，2 表示命令或配置错误](read-tier1-report.zh-CN.webp){: w="800" h="450" }
_Incomplete 不等于通过，它和 Failed 一样返回 exit code 1。_

exit code 也对应这些结果：0 表示 Tier 1 的关卡通过，1 表示有检查失败或证据不完整，2 表示命令写错或配置有误。质量分数的门槛默认是 70／100。即使分数达标，严重的 finding 仍然会让结果失败。

如果结果框里另有一行“Publication eligibility: Incomplete”，不用紧张。根据官方文档的示例，只跑 Tier 1 时，Tier 2、Tier 3 没有运行，就会显示这个状态。它和 Tier 1 本身是否通过是两回事。

看到 Incomplete，多半是扫描器没准备好，比如第一次运行时没有联网。想先确认扫描器的状态，可以运行：

```bash
skillevaluator doctor --tier 1 --checks security,code-integrity,dependency
```

根据官方说明，没装 Semgrep 时这条命令会报告失败，但正式跑 `tier1` 时，缺少 Semgrep 默认只会标记为跳过。另外要记住，`tier1` 默认就包含 dependency，它用到的 pip-audit 要安装 `skillevaluator[security]` 或 `skillevaluator[all]` 才有。后面表格里的 `validate --tiers 1` 则默认不跑 dependency。

## 只想先看格式和质量分数：quality-check

不想等扫描器下载，或者只想先改写法，可以只跑格式和质量检查。下面两行任选其一，都不需要外部扫描器：

```bash
skillevaluator quality-check ./my-skill -r cli -r json -o reports/my-skill-quality
skillevaluator tier1 ./my-skill --no-llm --checks schema,quality -o reports/tier1-focused
```

根据[官方 Quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart)，`quality-check` 会给出 0–100 的分数、A 到 F 的等级，以及需要改进的地方。JSON 报告保存在 `reports/my-skill-quality/skillevaluator-quality.json`。第二行则是只跑 Tier 1 里的 schema 和 quality 两项。

这两种都只是部分检查，通过了也不代表整个 Tier 1 都通过。

质量分数里的 Discoverability（容易被找到的程度）需要特别说明。根据官方文档，它只看 description、`SKILL.md` 里有没有 `## Purpose` 标题，以及文件夹名称。它**不能预测** agent 会不会真的调用这个 skill，这要靠上一篇的[触发测试](/posts/agent-skill-authoring-guide/)。

## 不想记命令：让 Claude Code 或 Codex 帮你跑

SkillEvaluator 也提供了一个给 agent 用的 skill。装好之后，你用日常的话问 agent，它会选对检查、调用 CLI、读报告，再告诉你要改什么。根据官方说明，分数来自 CLI，而不是 agent 自己的看法。

这个 skill 要调用 CLI，所以要先按前面的“安装”一节装好 CLI。根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/agent-skill)，用 Node.js 自带的 npx 安装：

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

问整体质量，而且只跑免密钥的检查：

```text
我的 skill 写得好吗？它在 ./my-skill。只跑不需要 API key 的检查，不要修改文件，告诉我运行了哪些命令、需要改什么。
```

装了很多 skill 时，直接点名更稳妥。在 Claude Code 里，也可以输入 `/skillevaluator`：

```text
用 skillevaluator 这个 skill 检查 ./my-skill
```

只看加载问题：

```text
这个 skill 在 Codex 和 Copilot CLI 里能加载吗？用 harness-check 看一下，并告诉我怎么修。
```

让它直接修改。这会改动文件，我建议先 commit 一次，改坏了还能回退：

```text
帮我修改 ./my-skill 的 frontmatter，直到 harness-check 里每一家都显示 loads，改完再跑一次确认。
```

根据官方说明，这个 skill 会这样工作：

- 不需要密钥的检查，在工具已经装好时会直接运行。
- 安装 CLI、extra 或扫描器之前会先问你。使用凭据、消耗模型 token，或在你的电脑上运行 agent 之前也会先问。
- 问到“装了有没有帮助”时，它会转去跑真正的 Tier 3，不让同一个 agent 自己出题、自己打分。

下载扫描器也算安装。如果你在提问里要求“不要安装任何东西”，需要扫描器的安全检查就跑不了。想要完整的 Tier 1，就允许它下载，或者先自己运行一次前面的 `tier1` 命令。

## 示例：修好一个只有 Claude Code 能加载的 skill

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

在 Claude Code 里，这个 skill 看起来完全正常。加上 `-v` 跑一次 harness-check，查看每一家的细节：

```bash
skillevaluator harness-check ./my-skill -v
```

`./my-skill` 代表这个 skill 的文件夹。根据官方文档，文件夹名称必须和 `name` 一致，所以实际的文件夹要叫 `meeting-notes-to-todos`。

官方文档的示例恰好是同样的两个问题。根据那份说明，你会看到：

- Claude Code 标 ✓，正常加载。
- Codex、Copilot CLI、OpenClaw、OpenCode 标 ✗。重复的 key 让它们解析 YAML 失败，整个 skill 被丢掉。
- Hermes 标 !。`$ARGUMENTS` 不会被替换，模型看到的就是这串原文。
- 面板下方还有一行提示：重复的 key 也让 Tier 1 的 schema 检查失败。

我改了四处。前两处让各家都能加载，后两处是为了 Tier 1 的质量分数：

1. 删掉一行 `license`，只保留 `MIT`。
2. 把 `$ARGUMENTS` 改成文字，写明输入是“用户粘贴的会议纪要”。
3. description 补上用户实际会怎么问（要做哪些事、谁负责什么），以及什么时候不该用。
4. 补上 `## Purpose`、`## Steps`、`## Limitations`、`## Troubleshooting` 四个标题。根据官方文档，Discoverability 会找 `## Purpose`，Reliability（可靠性）会找 Limitations、Troubleshooting 这类标题。

根据官方文档，默认的质量配置还会找 `## Prerequisites`（或 `## Requirements`）。这个 skill 没有前置条件，我没有硬加；`quality-check` 如果提醒你，可以自己决定要不要补。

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

![修改前后对照：删掉重复的 license、把 $ARGUMENTS 改成文字说明、补上 Purpose、Limitations、Troubleshooting 三个段落后，各家 agent 从 ✗ 或 ! 变成 ✓](harness-fix.zh-CN.webp){: w="800" h="450" }
_示意图，不是实际输出：先修会让 skill 被丢掉的问题，再补和质量相关的标题。_

改完后再跑一次这两项检查：

```bash
skillevaluator harness-check ./my-skill
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

目标是 `harness-check` 里每一家都标 ✓，`tier1` 的 exit code 为 0。还有没通过的，就按报告里的 Fix 再改一轮。

## Tier 2 和 Tier 3：可能要花钱，需要证据时再跑

Tier 2（重复检查）回答的是：这个 skill 内部有没有重复的指示，或者和一整批 skill 互相重叠。它要另外安装 `skillevaluator[tier2]`，并配置一个 embedding 服务，比如 NVIDIA Build 或 OpenAI。检查 skill 内部的重复时，还会用到对话模型。

根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication)，在 1.2.1 上用 NVIDIA Build 时，要自己指定 `SKILL_EVAL_EMBEDDING_MODEL` 这个环境变量。原因是 1.2.1 默认的 embedding 模型，服务端已经下线了。

Tier 3（实际评测）回答的是：装了 skill 之后，agent 真的做得更好吗？它需要准备这些：

- 另外安装 `skillevaluator[all]`。
- 模型的 API key。
- Docker。只有你信任的 skill，才改用 `--env-mode local` 直接在本地运行。
- 一份审核过的测试用例 `evals/evals.json`。

根据[官方文档](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation)，它会让同一批任务在有 skill 时跑一次、没有 skill 时跑一次，再由独立的评审模型打分，两者的差距叫 Skill Lift。根据官方说明，只要有任何一次尝试出错或超时，结果就是 INCOMPLETE，不会给出分数。

这两层都会把 skill 的内容发送到模型服务，可能产生费用；用 NVIDIA Build 还要先注册账号。我的建议是等 Tier 1 全部通过、而且确实需要证据时再跑。

## 接入 CI（选读）

想让每次修改 skill 都自动检查，可以在 GitHub 仓库的目录里运行 `ci init`。我建议先用第一行预览，它不需要登录，也不会写入任何文件：

```bash
skillevaluator ci init --mode preview --no-input  # 只预览，不写入文件
skillevaluator ci init                            # 交互式配置 GitHub 的 Tier 1 检查
```

根据官方说明，要让它直接开 PR 把检查流程加进仓库，需要已登录的 GitHub CLI。用 GitLab 或者想手动配置，见官方的 [Bring Skill Evaluation to Your Repository](https://docs.nvidia.com/skills/skillevaluator/repository-integration)，里面有 GitHub 和 GitLab 的模板。

## 什么情况用什么命令

表中的命令都省略了开头的 `skillevaluator`：

| 情况 | 用这个 | 需要 key？ |
| --- | --- | --- |
| 只想知道 Codex、Copilot 等能不能加载 | `harness-check ./my-skill` | 不需要 |
| 准备公开，要完整的静态和安全检查 | `tier1 ./my-skill --no-llm -o reports/tier1` | 不需要 |
| 想用同一条命令，以后再加上 Tier 2、Tier 3 | `validate ./my-skill --tiers 1 -o reports/v1`（同样只跑 Tier 1，但默认不含 dependency，要审计依赖包请用上一行的 `tier1`；报告文件名带时间戳） | 不需要 |
| 先看质量分数和写法建议 | `quality-check ./my-skill -r cli` | 不需要 |
| 不想记命令 | 安装 SkillEvaluator skill，直接问 agent | 不需要（Tier 1） |
| 想让模型给写法建议 | `rubric-eval` 或 `tier1 --llm` | 需要，可能产生费用 |
| 怀疑和别的 skill 重复 | `tier2`／`similarity-check` | 需要 |
| 想证明装了 skill 真的有帮助 | `tier3 evaluate`（有 skill 和没有 skill 各跑一次） | 需要，还要 Docker 和测试用例 |
| 每次修改 skill 都自动检查 | `ci init`，或官方的 GitHub／GitLab 模板 | 取决于具体检查 |

## 接下来：Tier 1 通过后，再测它会不会被调用

Tier 1 通过，说明 skill 能加载、格式规范，也没扫出明显的安全问题。它会不会在对的时候被调用，SkillEvaluator 的静态检查回答不了。下一步是按上一篇的[触发测试](/posts/agent-skill-authoring-guide/)，在真实的 agent 里跑一轮。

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
