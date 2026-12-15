---
title: "用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例"
description: "以本站 PR #29 的真实记录为例，说明 GitHub Actions 固定规则检查、Codex AI 审查与人工批准各自负责什么，并提供可复制的审查提示词、补交修改后的版本核对步骤，以及何时才需要自定义 Codex Action。"
date: 2026-11-07 00:00:00 +0800
categories: [AI, 软件开发]
tags: [github-actions, coding-agent, code-review, codex, ci]
mermaid: true
media_subpath: /assets/img/posts/github-actions-ai-agent-pr-review/
image:
  path: cover.webp
  alt: "送审后先分清自动检查、AI 审查和人工批准各看了哪一版，再决定能不能合并。"
---

文章改完、提交审查，GitHub 上的自动检查亮起绿灯，AI 也没提出问题，可以合并了吗？先别急，我还会确认三件事：

- AI 看的是哪一版？
- 自动检查有没有确认外部链接仍然有效？
- 审查之后才补上的翻译修正，有没有人再看过？

这篇用本站一次真实的文章送审，说明怎么让 GitHub Actions 和 AI Agent 组成一个能追溯来龙去脉的审查流程。先认识三个最常出现的词：

- **PR（Pull Request）**：把一批修改提交出去、请人审核后再并入正式版本的申请。
- **commit**：一次保存的版本记录。PR 提交后再补的修改，也会成为新的 commit。
- **AI Agent**：能自己读取文件、比对内容并提出意见的 AI 助手。本站公开 PR 上看到的审查，来自 OpenAI 的 Codex。

其他术语会在第一次出现时说明。

我想解决的问题很具体：**每次送审，都能说清楚检查了什么、检查的是哪一版，以及还有哪些事必须由人决定。**

> **查证范围**：我在 2026-11-07 查阅了本站源代码与公开 PR，2026-11-24 重新核对 Codex 与 GitHub 文档。站点配置以 commit [`15a6041`](https://github.com/justmaocom/justmaocom.github.io/tree/15a6041c0974248f91f3dd678a35ace5d1bec995) 为准，案例是已合并的 [PR #29](https://github.com/justmaocom/justmaocom.github.io/pull/29)。文末的自定义 Codex Action 只是扩展示例。
{: .prompt-info }

## 审查后还会改内容，就要记清楚审了哪一版

遇到下面任一种情况，我认为就值得把“谁检查了什么、检查的是哪一版”记清楚：

- 审查结束后还会补交修改，例如改字、修翻译、换链接。
- 同一篇内容有多个语言版本，或文中描述了外部工具的行为。
- 已经有自动检查和 AI 审查，却说不出它们各自覆盖到哪里。

本文的案例 PR #29，就同时遇到前两种情况。

## 本站现有的两种自动检查

### Actions：按固定规则检查

**GitHub Actions** 是 GitHub 内置的自动化服务。仓库（repository，存放网站源文件与修改记录的地方）发生你指定的事件时，它就按配置执行任务。几个相关的词：

- **workflow**：一份自动化配置。
- **job**：workflow 里各自执行的工作单元。
- **CI**（Continuous Integration，持续集成）：每次修改都自动重跑同一套检查。CI 用的 workflow 也可以负责部署，但部署不算检查。

本站的 [Build and Deploy workflow](https://github.com/justmaocom/justmaocom.github.io/blob/15a6041c0974248f91f3dd678a35ace5d1bec995/.github/workflows/pages-deploy.yml) 有三个 job：

| job | 做什么 | 成功代表什么 |
| --- | --- | --- |
| `build` | 用 Ruby 3.4 构建正式版（production）网站，检查各语言网址，再用 html-proofer 检查网页链接 | 网站能顺利生成；受检查的网址格式与站内链接符合规则 |
| `lib` | 执行 `npm ci` 与 `npm run sync-lib`，比对 `assets/lib` | 提交的前端资源和锁定版本的 npm 包一致 |
| `deploy` | 前两个 job 都成功后，部署到 GitHub Pages（GitHub 的网站托管服务） | 发布出去的是通过这些检查的构建产物 |

三种事件会触发这个 workflow，只有 PR 不会走到部署：

```mermaid
flowchart LR
  PR[pull_request] & PS["push 到 main／master"] & WD[手动触发] --> B[build] & L[lib]
  B & L -->|都成功| D{是 PR 触发？}
  D -->|是| N[不部署]
  D -->|否| DP[deploy 到 GitHub Pages]
  class DP pass
  class N fail
```

`deploy` 的执行条件是 `github.event_name != 'pull_request'`，所以 PR 的检查不会直接发布网站。直接推送到 `main`／`master` 或手动触发也会部署，不一定要经过合并 PR。

push 和 `pull_request` 的路径过滤也不一样。push 有 `paths-ignore`，但只排除 `.gitignore`、`README.md` 与 `LICENSE`。`pull_request` 没有路径过滤，所以只新增文章的 PR 仍会运行 `build` 和 `lib`。

固定规则有明确的边界，通过不代表内容没有问题：

- html-proofer 带了 `--disable-external` 参数，**外部链接是否有效，不在检查范围内**。
- `check-i18n.rb` 会检查各语言的 `og:url`、搜索数据、feed、sitemap 等网址。但它不会判断英文是否自然，也不会发现简体中文是否还留着台湾用语。

### Codex：在 PR 里做 AI 审查

另一种检查出现在 PR 的讨论区。[PR #29 的 Codex 摘要](https://github.com/justmaocom/justmaocom.github.io/pull/29#issuecomment-6655342679) 显示开 PR 时已经跑完一次 Codex Code Review，摘要表格的触发栏写着 PR opened。

这条评论来自 Codex 的 GitHub 集成（账号 `chatgpt-codex-connector`），这个集成不在上面那份 workflow 里。所以 workflow 中找不到 `openai/codex-action`（文末介绍的 Codex Action），不代表本站没有 AI 审查。这次审查也不是由 Actions 启动的。

在我看来，和固定规则相比，AI 审查的长处是能读懂文字、比对前后说法，找出需要推理才看得出的疑点。

## 案例：PR #29 审完之后，内容又改了

这个 PR 是我送审的。它新增 [pstack 系列导读](/posts/pstack-series-guide/) 的三语版本，并修改四篇旧文在三个语言版本中的导航链接。本站三个语言版本怎么维护，我写在[Jekyll 多语言博客：用 polyglot 维护繁简英三版](/posts/jekyll-blog-three-languages/)。

要判断“审的是哪一版”，得先认得版本编号。每个 commit 都有一组由英文字母和数字组成的唯一编号，称为 **SHA**，文中只列出前七位。PR 当前最新的那个 commit，称为 **head**。

这个案例只需要看两个版本：

- [`6857f1f`](https://github.com/justmaocom/justmaocom.github.io/commit/6857f1fc9eae761b018d8c48ad6b77c017d991ab)：初版。Codex 摘要记载的受审 commit 就是这一版，状态为完成，没有 findings（审查提出的问题）。
- [`ff4455b`](https://github.com/justmaocom/justmaocom.github.io/commit/ff4455b570ad97936f0cce3083fdf8c4ccfecee3)：合并前的 head。初版之后，先有一个 commit 修改三语文字。最后这个 commit 再把指向 GitHub 目录的链接从 `blob` 改成 `tree`，并把简体中文的“关光”改成“关掉”。

由此我只能得出有限的结论：**摘要里那次 Codex 审查对应的是初版 `6857f1f`，不能拿来证明最后的 `ff4455b` 也经过同一次审查。** 公开摘要没有列出的检查，我不推测 Codex 做过。我也不据此断言后来的修改完全没人看过。

在我看来，最后这个 commit 里的两项修正正好说明为什么需要分工：

- GitHub 链接的路径对不对，要查原始资料，或另外做外部链接检查。
- “关光”这类用词，要靠语言审稿。

网站构建成功、AI 没提出问题，都无法单独覆盖这两件事。

## 分工：固定规则、AI 推理、人工批准

我会先沿用本站已有的 Actions 与 Codex 集成，让 Actions、Codex 和人在同一个 PR 里各自提供证据：

```mermaid
flowchart TD
  A[开 PR 或补交 commit] --> B[Actions：构建与固定规则]
  A --> C[Codex：审查变更]
  B --> D[核对 CI 版本与受审 head SHA]
  C --> D
  D --> E[人：查引用、读译文、确认范围]
  E --> F{需要修改吗}
  F -->|需要| A
  F -->|可以接受| G[人工批准与合并]
  class G pass
```

**固定规则交给 Actions。** front matter（文章开头记录标题、日期等信息的配置区）能不能解析、网站能不能构建、各语言网址有没有放错位置，都有明确的对错，也能重复检查。想先在自己的电脑上检查，可以在本站仓库运行：

```bash
bash tools/test.sh
```

它会重建正式版网站，再检查各语言网址、SEO 输出与站内链接，但不包含 `lib` job 的 npm 资源比对。CI 失败时，就算 AI 没提出问题，我也不会把这次修改算作通过。

**需要推理的疑点交给 AI Agent。** 例如：

- 文章说某个 action 默认会为所有用户的 PR 执行，但引用的版本其实限制了触发者的权限。
- 三种语言对同一个选项的说明互相矛盾。

要求 Agent 指出具体的文件、段落、依据与影响，会比一句“帮我全面审查”更容易验证。

**引用、语气与发布决定由人负责。** 尤其是“我实测过”“本站目前已启用”这类句子，要有实际执行记录或配置支持。AI 提出的建议，也要回到来源核对。

没有 findings 只表示这次审查没有提出问题，不能取代编辑校对、事实核查或合并批准。

专门扫描漏洞的 Codex Security 也是如此：据官方文档，报告没有发现不代表没有漏洞。扫描的做法见[Codex Security 教程：用 cs scan 扫描自己的 repo](/posts/codex-security-cs-scan-repo/)。

![自动检查确认固定规则，AI 找出内容疑点，人核对来源并决定是否合并。](review-roles.webp){: w="800" h="450" }
_三件事分开做：固定规则、需要推理的疑点，以及能不能合并。_

## 沿用现有的 Codex 集成，补交后再核对新版

### 步骤一：用现有的 Codex 集成触发审查

我不会急着多装一个 bot（自动执行任务的机器人账号）。[Codex 官方文档](https://learn.chatgpt.com/docs/third-party/github) 说明了两种启动方式：在 Codex 设置中为仓库开启自动审查，或在 PR 中发表评论：

```text
@codex review
```

一次性的重点可以接在后面，例如官方文档的这行：

```text
@codex review for issues in the database migration
```

PR #29 那条公开评论列出的触发方式有三种：

- 开启 PR
- 把草稿标成可审查
- 评论 `@codex review`

它没有把补交 commit 列进去。但设置页还能另外选择 Review trigger，所以单凭这一条评论，我无法推断补交后会不会自动重审。到 Codex 设置页确认自动审查在哪些事件触发，再决定补交 commit 后由谁、在什么时候要求重审。

步骤二的审查要求也可以接在 `@codex review` 后面一起发出。每次都要沿用的话，做法也在步骤二。

### 步骤二：附上审查要求（可复制）

以文章为主的仓库，我建议给 Agent 下面这份审查要求：

```text
只审查本次 PR 引入的问题，并列出受审的 head SHA。
核对文章对工具行为的描述，是否符合文中固定的来源版本。
比较繁体中文、英文、简体中文的命令、数字、限制条件是否一致。
指出没有记录支持的“已实测”“已启用”等主张。
每个问题附文件、段落、依据、影响与修复建议。
无法取得来源或只看过部分变更时，明说限制，不宣称全部通过。
```

这份要求表达的是我希望审查关注的方向，不保证逐项回复。原因之一是，我查阅时官方文档写明 GitHub 上的 Code Review 只标出 P0、P1 这类高优先级问题（最严重、最该先处理的问题）。若要逐段校对文字，或一定要拿到固定字段的完整报告，需要另外设计流程。

要长期沿用，官方文档的做法是把规则写进仓库里的 `AGENTS.md`（写给 Agent 读的项目规则文件），并用 `## Code Review Rules` 当标题。

Codex 在 GitHub 上读的是仓库里的文件。但我目前把 `AGENTS.md` 列在 `.gitignore`（不纳入版本控制的文件清单），所以这份规则不会出现在公开 PR 里。

要让团队和 GitHub 上的审查共用这份规则，必须另外决定如何跟踪这个文件。`AGENTS.md` 的写法见我写的 [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)。

### 步骤三：补交 commit 后，确认审到的是新版

合并前，我想看到的不是一句“审完了”。以 PR #29 来说，文章在审查后又改过，旧的审查只属于旧版，新版要重新核对。

![文章更新后，旧版的审查记录仍属于旧版，新版需要重新确认检查范围。](review-latest-revision.webp){: w="800" h="450" }
_旧版上的审查便条不能直接拿来证明新版；改过的段落要重新看过。_

下面这份记录是我建议的格式，不是案例中已存在的记录：

```text
PR：#29
目前 head：ff4455b
CI：连到检查此版本的 workflow run，列出 build／lib 结果
AI：列出受审 head、报告链接、未涵盖范围
人工：核对 GitHub 目录链接，读过三语修正段落
待处理：列出尚未解决的问题；没有则明写无
```

检查顺序保持简单：

1. **先处理 CI 失败。** 网站构建不起来、翻译网址错了，就先修这些可以复现的问题。
2. **逐项看 AI 建议的依据。** 接受就修改，不接受就留下理由。报告缺上下文时补充资料，不要硬把它算成通过。若因变更太大、读不到来源或超时而只完成部分审查，也要标记为未完成，不把没有结果解读成没有问题。
3. **有新 commit，就重新核对版本。** CI 检查的 head 和 AI 受审的 head 都要对得上最新版，必要时重审。
4. **最后才由人批准与合并。** GitHub 的必要检查（required checks）与批准（approval），要在 ruleset 或 branch protection（分支保护规则）里设置。仓库里有 workflow 配置文件，不代表它已经是合并门槛。

第 3 项核对 CI 版本时有个细节：CI 实际检出的不是 PR head。

本站这份 workflow 检出代码时没有另外指定版本，检出的是 `GITHUB_SHA` 指向的版本。根据 [GitHub 文档](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request)，`pull_request` 的 `GITHUB_SHA` 是 PR 与目标分支合成的 merge commit（临时合并后的版本）。

```mermaid
flowchart LR
  H["PR head：ff4455b"] --> M[临时的 merge commit]
  T[目标分支] --> M
  M -->|默认 checkout 检出| C["CI：build／lib"]
  C -->|检查结果标在| H
```

GitHub 仍把检查结果标在 PR head 上，所以和 AI 受审的版本比对时，看的是 head。PR #29 最后一次 `build`／`lib` 标在 `ff4455b`，就是合并前的 head。

另外，PR 有合并冲突时，`pull_request` workflow 不会运行，要先解决冲突。

## 进阶：何时才需要自定义 Codex Action

> 以下是扩展示例，不是本站现行的流程。
{: .prompt-info }

[`openai/codex-action`](https://github.com/openai/codex-action/tree/bdf19a4a223ec2549a3e2274a0cf61556bc07675) 适合这几种需求：

- 需要固定的报告格式。
- 让文章和代码使用不同的审查提示。
- 把结果接到已有的审核工具。

它会在 runner（实际执行 Actions 任务的机器）上安装 Codex CLI（Codex 的命令行工具），通过 API 执行任务。API key（调用服务用的密钥）与用量都要自行配置与管理。这和本站 PR 里看到的 Codex GitHub 集成，是不同的接入方式。

下面只示范**审查 job 里的 Codex 步骤（step）**，不是粘贴就能运行的完整 workflow。前面的步骤必须先做好这些事：

- 准备受信任的审查规则、完整的 PR diff（修改前后的差异）与所需上下文。
- 记下 base／head SHA（比较基准与最新版本的编号）。
- 检查变更有没有被截断。

**不要先执行 PR 提供的安装脚本，再把 API key 带进同一个环境。**

{% raw %}
```yaml
- name: Review the prepared PR diff
  id: review
  uses: openai/codex-action@bdf19a4a223ec2549a3e2274a0cf61556bc07675 # v1.13
  with:
    openai-api-key: ${{ secrets.OPENAI_API_KEY }}
    permission-profile: ":read-only"
    safety-strategy: drop-sudo
    prompt-file: review-input/prompt.md
```
{% endraw %}

`openai-api-key` 从 GitHub 的 secrets（加密保存的机密配置）读取密钥，`prompt-file` 指向事先准备好的审查提示词。另外两项用来限制 Codex 的权限。

`:read-only` 限制 Codex 执行的命令能访问哪些文件与网络。`drop-sudo` 限制的是 Codex 进程本身的权限。设置时有两种组合不能用：

- 同时填写 `permission-profile` 和旧的 `sandbox` input：action 会在 Codex 启动前就失败。
- `safety-strategy: read-only` 搭配 permission profile：它会改走旧的只读 sandbox，所以不能一起用。它也不是 `:read-only` 的另一种写法。

这个示例依据的是固定在特定版本的 [README](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/README.md)。它说明 permission profiles 需要 Codex CLI `0.138.0` 以上，我查阅时仍是 beta（测试阶段）。

`uses` 那一行最后的长编号就是 SHA，用来固定 action 的版本。但它只固定 action 本身，不会自动固定它安装的 Codex CLI 或使用的模型。正式引入时，还要选定测过的 `codex-version`、模型与报告格式，记录这些版本，并确认 runner 支持所需的隔离机制。

[官方安全文档](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/docs/security.md)建议把 Codex 放在 job 的最后一步，并说明可以把输出交给新的 job。README 的示例就把审查和发表评论拆成两个 job：

```mermaid
flowchart LR
  subgraph review[审查 job]
    P[准备规则与 diff] --> R[Codex 放最后一步]
  end
  subgraph post[发评论 job]
    N[只给发评论权限] --> X[在 PR 发表评论]
  end
  R -->|"job output、needs"| N
```

评论的内容来自 `steps.review.outputs.final-message`。先把它映射为审查 job 的 output，再由新的发评论 job 通过 `needs` 读取。

README 的示例用 `env` 把报告交给发评论步骤，安全文档也要求不受信任的值经 `env` 传进 shell。据此，我建议把报告当作数据，不要插进 shell 或 JavaScript 源代码里执行。

另外两项是我自己的建议：

- 先采用建议模式，让人读完再决定要不要修。“action 执行成功”不等于“内容获得批准”。
- 自定义的结果回传程序在发出结果前，重新读取一次 PR 的 head。若 head 已经改变，就把旧报告标记为过期，并安排审查最新版本。

`concurrency` 可以让同一个分组不要同时运行。它的行为是：

- 只写分组时，新的 run 默认会等待，并取消还在排队的旧 run。
- 要连进行中的也停掉，必须另外设置 `cancel-in-progress: true`。

本站的 Build and Deploy workflow 两项都设了，会取消同一 ref 上尚未完成的构建或部署。用在自定义审查时，它也只能停掉还没跑完的 run，不能撤回已经发出的报告，所以取代不了上面的 head 核对。

### 触发条件与权限也要一起设计

[GitHub 的事件文档](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request) 说明了 `pull_request` 默认处理哪些活动：

| 活动 | 意思 | 默认处理 |
| --- | --- | --- |
| `opened` | 开启 | 是 |
| `synchronize` | 推送新的 commit | 是 |
| `reopened` | 重新开启 | 是 |
| `ready_for_review` | 草稿转为正式 | 否；要在草稿转正式时审查，才需明确列出 |

若要跳过草稿，则另加 draft 条件。

`synchronize` 能覆盖补交的 commit，但不代表 Codex Action 一定能执行：

- 它默认只接受对仓库有写入权限的触发者。
- 来自 fork（别人复制出去的仓库副本）的 PR，通常拿不到 Actions secrets，也就没有 API key 可运行。

能不能把结果留在 PR 上，是另一件事。`GITHUB_TOKEN` 是 workflow 运行时自动获得的令牌，权限取决于 PR 来自哪里：

- 来自 fork 的 PR：这个令牌是只读的。
- 同一个仓库的 PR：看 workflow 或仓库怎么设置权限。

本站现有 workflow 在顶层把 `contents` 设成 `read`，也没有给 `pull-requests: write`。所以那份 workflow 不能用 `GITHUB_TOKEN` 发表审查评论。自定义审查若要发表评论，得在另一个 job 明确授予发评论权限。

遇到 fork PR 没有 secret，或触发者没有权限时，应明确跳过或等维护者处理，不要为了让它运行而放宽所有人的权限。我建议第一版只处理同一仓库内、可信任协作者的 PR；有外部贡献需求时，再把信任、隔离与结果回传方式设计完整。

**不要为了取得 secret，就改用 `pull_request_target`，再 checkout（检出）并执行外部 PR 的代码。** PR 的文字、diff 和新增的 `AGENTS.md`，都可能夹带不可信任的指令。提示词里的提醒有帮助，但真正的权限仍要靠 runner、token 与隔离设置约束。

也不要为了方便，用 `allow-users: "*"` 对所有人开放 API 用量。这些限制在 [GitHub 安全指南](https://docs.github.com/en/actions/reference/security/secure-use) 与上述 Codex Action 安全文档中都有说明。

## 下一步：回头看实际记录

这套审查流程运行一段时间后，统计三件事：哪些建议被采用、哪些只是噪音、每次审查花了多少时间与用量。

本站的案例给我的提醒是：先把现有证据串好，往往就能改善审查。Actions 负责可复现的检查，Agent 提出有依据的疑点，人核对引用、文字与发布范围。三者都对应到同一份变更，批准才有意义。

## 参考资料与延伸阅读

- [本站 workflow：`15a6041` 版本](https://github.com/justmaocom/justmaocom.github.io/blob/15a6041c0974248f91f3dd678a35ace5d1bec995/.github/workflows/pages-deploy.yml)与 [PR #29](https://github.com/justmaocom/justmaocom.github.io/pull/29)：现状与案例的依据。
- [Codex Code Review 官方文档](https://learn.chatgpt.com/docs/third-party/github)：GitHub 集成、自动审查、审查规则与手动触发。
- [Codex Action 固定版本 README](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/README.md)与[安全文档](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/docs/security.md)：input、输出、权限与 job 分工。
- [GitHub：workflow 触发事件](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request)、[安全指南](https://docs.github.com/en/actions/reference/security/secure-use)、[受保护分支](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches)：事件、token 与合并门槛。
- [pstack 系列（3）：写完代码之后，先证明它能用再合并](/posts/pstack-build-verify-merge/)：把验证和送审排进 Agent 的工作流程。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：为什么读取文件、运行命令与持有凭据要分开考虑。
- [Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)：提交 PR 之前，先在 Claude Code 的会话里自动排版、跑测试。
- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：提交 PR 之前，Claude Code 本地的规则、hooks、沙箱与 worktree 怎么设置。
- [Claude Code /eval-builder 实测：11 个旧 bug 抓到 10 个](/posts/claude-code-eval-builder/)：想衡量 AI 审查在自己的 repo 抓不抓得到 bug，可以拿过去的 PR 当测试集。
- [Codex CLI 完整教程：沙箱、审批、rules、codex exec](/posts/codex-cli-complete-guide/)：在本地或脚本里运行 Codex 时，沙箱、审批与 `codex exec` 的默认权限。
- [AI 写代码更快了，产品为什么还是交付不了？我如何理解 AI 原生开发流程](/posts/ai-native-sdlc-playbook/)：从需求到上线的六个阶段里，PR 评审的前后各接着什么。
