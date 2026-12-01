---
title: OpenWiki 追得到代码变更，却证明不了文档正确
description: OpenWiki 用 Git 变更与 Grounded Claims 找出该更新的 repo wiki 页面，但来源检查全绿只代表引用没过期。从 0.5.2 源代码拆解它做到哪里，以及导入要付的成本。
date: 2026-09-19 08:20:00 +0800
categories: [AI, 文档维护]
tags: [openwiki, coding-agent, documentation]
media_subpath: /assets/img/posts/openwiki-agent-docs-maintenance/
image:
  path: cover.zh-CN.webp
  alt: "来源检查全绿只代表引用的代码没过期，叙述对不对仍要人来审。"
mermaid: true
---

`AGENTS.md` 适合放构建命令与工作规则，放不下完整的架构说明。coding agent 接手陌生 repo 时，还是得从源代码和测试找出模块关系、数据流与失败处理。

OpenWiki 把这些信息整理成 repo 内的 wiki，让 agent 需要时再读。我想查的是，代码改变后，它怎么找出要重写的页面，以及更新结果能信到什么程度。写这篇时我主要读源代码，并在本地确认过 CLI 能启动。

[LangChain 发布 OpenWiki 时](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation)主张，agent 指引文件只要指向 repo wiki，coding agent 就能按需取用文档，不必把大量说明塞进单一指引文件。这让指引文件保持简短，却多了一份会随代码过期的 wiki。

> 这篇分析的是 OpenWiki `0.5.2`。2026-10-19 核实时，npm 上最新已是 `0.7.2`（2026-10-10）。
>
> [`0.6.0`](https://github.com/langchain-ai/openwiki/releases/tag/v0.6.0) 起，原生 CLI 可以用 `OPENWIKI_PAGE_CONCURRENCY` [同时处理多个页面](https://github.com/langchain-ai/openwiki/blob/27b3c76cb9b28bc3bb31ccbeb4f0192b0802cf96/README.md#parallel-page-workers)。默认值仍是 1，要调高才会并行处理，通过 coding agent 集成运行时也仍然逐页处理。只有调高这个设置时，下文说的 page job“依序处理”、worker“一次只处理当前排到的 page job”才不成立。是否全面更新这篇，我之后会另行评估。
{: .prompt-info }

## OpenWiki 把 repo 文档做成可更新的 wiki

OpenWiki 是生成与维护 repo wiki 的命令行工具。我核实的是源代码 commit [`715109a`](https://github.com/langchain-ai/openwiki/tree/715109a8ab1cda6d47680fcc8170e203c751bf61)。该版本的 [`package.json`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/package.json) 标示为 `0.5.2`，要求 Node.js `22.22.0` 以上，并采用 [`MIT License`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/LICENSE#L1)。

我关注的是 code mode，也就是把生成的文档放回原 repo，一起纳入版本控制。在 code mode 运行初始化时，OpenWiki 会：

- 创建 `openwiki/` 目录。
- 在 `AGENTS.md` 与 `CLAUDE.md` 写入由它管理的指引区块。
- repo 还没有更新 workflow 时，创建 `.github/workflows/openwiki-update.yml`。

所以 `--init` 不只读取代码，也会修改 agent 指引，还可能改动 GitHub Actions 配置。这些行为可在 [`ensureCodeModeRepoSetup`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/ingestion/code-mode.ts#L47) 与 [`writeCodeModeAgentSnippets`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/ingestion/code-mode.ts#L192) 查到。

OpenWiki 写入的指引，把 `openwiki/` 定位成按需查阅的 evidence index。agent 先用 wiki 找到相关系统与文件，再回到源代码和测试确认，wiki 本身不是最终依据。这项限制写在 [`createCodeModeAgentsSnippet`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/ingestion/code-mode.ts#L423) 生成的指引中。

![短指引指向 repo wiki，wiki 再连回源代码与测试](agents-md-points-to-wiki.webp){: width="800" height="430" }
_AGENTS.md 只负责指路；wiki 是按需查阅的 evidence index，仍要回到代码确认。_

## 一次更新如何决定要改哪些页面

OpenWiki 生成 wiki 页面时，也会为页面中的重要描述建立 Claim，记录支持该描述的源代码位置。Claims 不写在 wiki 正文里，而是另外存成 sidecar 元数据文件。每一页连同它的 Claims 是一个 page job，依序处理。

一次 repo 更新依序经过四个阶段：

![OpenWiki 更新流程：Git 变更、planner、page job 与收尾检查](openwiki-update-pipeline.webp){: width="800" height="430" }
_一次更新先看代码改了什么，再决定页面、写入 Claims，最后才做整批检查。_

**Git 变更。** `getRepositoryChangedPaths` 比较上次记录的 Git commit 与当前 checkout 的 `HEAD`。尚未提交的变更也会纳入：

- 已加入 Git index 的 staged 文件
- 尚未加入 index 的 unstaged 文件
- Git 尚未跟踪的新文件

它会排除 OpenWiki 自己生成的 `openwiki/`，以及 `.openwikiignore` 指定的路径，以免把文档产物当成代码变更。实际使用的 Git 命令列在 [`src/agent/utils.ts`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/agent/utils.ts#L909)。

**Planner。** 负责规划的 planner 决定 wiki 该有哪些页面。它读取 `package.json` 这类 manifest、程序入口、主要目录与代表性测试，再依系统边界、运行环境与跨系统流程安排页面。

给 planner 的 prompt 明确禁止照源代码目录逐个文件列清单，因为目标是解释系统如何运作，不是复制文件树。这段要求可在 [`createRepositoryPlannerPrompt`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/agent/repository-prompts.ts#L43) 查到。

**Page job。** 负责写页面的 worker 一次只处理当前排到的 page job。写完页面后，它还要列出哪些 Claims 是添加、修订、确认或撤回，让 OpenWiki 知道现有描述的状态：

| 动作 | 代表 |
| --- | --- |
| 添加 | 新的描述 |
| 确认 | 现有描述仍然成立 |
| 修订 | 现有描述的内容需要修改 |
| 撤回 | 现有描述应该从文档移除 |

[`submitRepositoryPage`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/generation/repository-run.ts#L1184) 会拒绝不按队列顺序提交的页面，并在接受前确认页面文件可读。

写入页面和 Claims 时，OpenWiki 先检查 worker 读到的页面版本是否仍是最新版，以免覆盖其他更新。接着确认 sidecar 里的 Claim 找得到所引用的代码，通过后才把这个 page job 标成完成。

**收尾检查。** 所有页面处理完后，[`finalizeWikiArtifacts`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/agent/wiki-finalizer.ts#L248) 还会检查 Mermaid 图、wiki 索引、内部链接、Claim 来源与本次生成记录。

每完成一页，OpenWiki 就把结果写进本次更新的 checkpoint，所以程序中途失败时，已完成页面的记录不会跟着消失。全部页面通过验证、写入本次生成记录后，[`finishRepositoryRun`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/generation/repository-run.ts#L1487) 才会移除这份运行状态。中断时能保留部分进度，不代表未完成的 wiki 已经可以合并。

## Claims 能检查到哪里

Grounded Claims 让重要的文档描述可以回查源代码。每条 Claim 都连到一个 `repo://` URI，范围可以是整个文件，也可以缩小到一段行号。

行号移动了也找得回来。除了行号，repository resolver 还会计算引用内容的 SHA-256，并保存首尾行与相邻内容的 hash。有人在文件上方插入代码、原本的行号整段往后移时，resolver 会用原内容与上下文找出新的位置。

这段逻辑见 [`resolveLineRangeEvidence`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/claims/evidence/repository/resolver.ts#L294) 与 [`locateUnchangedLineRange`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/claims/evidence/repository/resolver.ts#L404)。

每次更新前，`runClaimsPreflight` 会解析每条 Claim 引用的代码，结果分成三种：

```mermaid
flowchart TD
  A[解析 Claim 引用的代码] --> B{文件或范围找得到？}
  B -->|找不到| U[unresolved]
  B -->|找得到| C{内容版本相同？}
  C -->|不同| S[stale]
  C -->|相同| G[全绿，引用没过期]
  class G pass
  class U,S fail
```

三个条件都成立时，OpenWiki 才把这次运行判定为 `no-op`，也就是不重新生成文档：

- Git 检查没有发现必须处理的变更。
- 所有 Claims 都没有问题。
- 每页都已有 Claims，可以当作覆盖基准。

[`preflight.ts`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/claims/brains/code/preflight.ts#L40) 与 [`repository-run.ts`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/generation/repository-run.ts#L410) 实现了这两层判定。

这项检查只回答两个问题：引用的位置是否还在，以及那个位置的内容有没有改。它不会重新判断文档里的自然语言是否正确。

假设文档写着“重试三次后会写入失败消息队列”，但被引用的代码其实只重试两次。只要那段代码没有修改，保存的 hash 就仍然相同，`stale` 与 `unresolved` 都不会出现。

所以，来源检查全绿只代表 Claim 仍连得到当初引用的内容。我认为审查者仍要读该段代码与相关测试，确认文档没有误解条件、数量或执行顺序。

![CI 面板显示来源检查全绿，开发者询问文档是否正确，审查者拿出红笔](claims-green-review-red-pen.webp){: width="800" height="430" }
_Claims 全绿后，仍需人工核对文档描述。_

## 放进日常工作，差别在哪里

### 个人项目隔几个月后再维护

维护个人项目时，你同时是开发者和文档审查者。几个月没碰项目，回来修登录错误时，你可能还记得功能在哪个目录，却忘了这些细节：

- session 在哪里续期
- 超时由哪些测试覆盖
- 部署时读取哪个环境变量

若 wiki 有一页说明登录流程，并用 Claims 连到 session 代码、测试与部署配置，coding agent 就能先读这几个位置，不必在整个 repo 搜索关键字。

个人使用也容易省略审查，因为没有人会退回错误的文档 PR。项目已分成多个模块，或每次维护相隔数月，我会建议把抽查 Claims 纳入每次更新的例行工作。项目只有少量文件，而且你每周都在修改，直接读源代码与测试通常更省时间。

### 企业值班与跨团队修改

假设值班工程师收到订单重复创建的告警，原作者却正在休假。他要先找出三个位置：接收订单的 API、发生重试的地方，以及服务生成和检查幂等键的地方。

若 wiki 的订单流程页已连到这些代码和测试，工程师与 coding agent 可以直接从引用位置开始查。wiki 不会判断这次事故的根因，但能帮工程师确认请求经过哪些服务，不必先等原作者上线。

跨团队修改时，文档落后的代价更明显。假设支付团队给事件格式加入必填的版本字段，订单与通知服务都要更新解析代码。OpenWiki 可以依 Git 变更与现有 Claims，找出可能需要改写的页面，并提出文档 PR。

审查者仍要确认文档是否写清楚旧版事件能否继续使用，以及测试是否覆盖新旧格式。团队也得先指定文档 PR 的审查人、处理期限，以及生成中断时是否接受部分结果。没有这些安排，自动生成的 PR 只会留在队列里。

项目是个人还是企业的，并不直接决定需不需要 repo wiki。每次接手都要重新找一遍入口、流程与测试，而且有人负责核对文档，wiki 才有机会省下重复查找的时间。

## 什么样的 repo 值得承担维护成本

OpenWiki 会增加模型调用、CI 配置与人工审查。导入前，我至少会确认下列成本由谁承担：

- **模型费用。** 每次生成与更新都会调用模型，[README 的 quick start](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/README.md#quick-start) 要求设置模型服务商、API 密钥与模型名称。账单、运行时间和输出质量会随模型与 repo 内容改变。
- **CI 权限。** 官方的 [`openwiki-update.yml`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/examples/openwiki-update.yml#L1) 会取回完整 Git history，让 OpenWiki 能比较前后 commit。它也需要模型密钥，以及 `contents: write` 和 `pull-requests: write` 权限，用来提交文档变更与创建 PR。这些权限要和其他能写入 repo 的自动化一样接受审查。
- **初始化的 diff。** `--init` 会改到 wiki 以外的文件，第一次运行后，审查范围要包含所有 diff，不只是生成的 wiki 页面。
- **人工审查。** Claims 会把文档描述带到确切的源代码位置，但点开链接不等于完成审查。审查者仍要比较描述、引用范围与相关测试。

适合导入的 repo 包含多个子系统，coding agent 经常要修改陌生区域，而且团队愿意审查自动文档 PR。这时 wiki 可以集中记录各系统的入口与交互方式。

小型 repo 只有几个入口，源代码和测试已能直接说明行为，就不必再维护一份内容相近的 wiki。没有审查人力时，我也不会开启定时更新，因为每次运行只会再多一个等待处理的 PR。

企业 repo 还要先排除不该交给模型处理的路径。`.openwikiignore` 会阻止 OpenWiki 的文件工具读取指定内容。启用忽略规则后，OpenWiki 的本地执行后端也会拒绝任意 shell command，因为 shell 可能绕过文件工具，直接读取被忽略的文件。

这项限制实现在 [`OpenWikiLocalShellBackend.execute`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/agent/docs-only-backend.ts#L481)。`.openwikiignore` 只限制 OpenWiki 的工具，不能取代 repo 访问权限，也不能补救已提交到 Git 的机密。

## 先用一个 repo 验证更新流程

先确认 CLI 能在本地启动。下面的命令把 OpenWiki 安装到 `/tmp` 下的新目录，不会改动测试 repo 的依赖包，也不会写进 npm 平常使用的全局安装位置。这组命令我在 macOS arm64、Node.js `25.2.1`、npm `11.6.2` 实际运行过。

OpenWiki 用 Ink 做交互式终端界面，所以要在 Terminal 这类有 PTY 的环境运行。若 stdin 不支持 raw mode，Ink 会直接打印错误。

```bash
check_prefix="$(mktemp -d /tmp/openwiki-check.XXXXXX)"
npm install --global --prefix "$check_prefix" openwiki@0.5.2 --no-audit --no-fund
PATH="$check_prefix/bin:$PATH" openwiki --help
```
{: .nolineno }

安装成功时，输出会显示版本 `0.5.2` 和 `Usage` 区块。中间的省略号是我截短的内容：

```console
>_ OpenWiki v0.5.2 agent docs for codebases
...
# Usage
   openwiki [--init|--update] [message]
```

这篇我验证了 CLI 能启动。下面的 `--init` 与 `--update` 是项目 [`README`](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/README.md#quick-start) 列出的原始命令。`--init` 会修改 agent 指引并可能新增 workflow，所以我建议第一次测试放在可丢弃的 repo，或没有其他变更的测试分支：

```bash
openwiki --init

# 修改并提交一个有测试覆盖的行为后
openwiki --update
```
{: .nolineno }

命令返回成功只代表程序跑完。要判断值不值得采用，我还会检查以下结果：

1. 看 `openwiki/`、`AGENTS.md`、`CLAUDE.md` 和新增 workflow 的完整 diff。确认 OpenWiki 改了哪些文件，以及 workflow 取得哪些权限。
2. 从 wiki 挑一页熟悉的功能，检查它有没有漏掉主要入口、异常处理或代表性测试。
3. 从该页抽查几条 Claims，逐条确认文档描述是否精确、`repo://` 范围是否真的支持它，以及相关测试是否符合描述。
4. 记录生成耗时、模型用量、错误描述数量与人工修改时间。有了这些数字，才能和手动维护文档的时间比较。

## 文档维护该自动化到哪一步

前面引用的源代码能核实 OpenWiki 怎么追踪来源，但不能证明它替每个团队省钱或省时间。所以我会分阶段导入，定时 workflow 放到最后才开：

```mermaid
flowchart TD
  A[可丢弃的 repo 试跑一轮] --> B[抽查相关页面的 Claims]
  B --> C{文档正确、成本可接受？}
  C -->|否| X[不开定时]
  C -->|是| D[真实 repo 手动运行]
  D --> E[团队审查 wiki 与 Claims]
  E --> F{质量与审查时间可接受？}
  F -->|否| X
  F -->|是| G[GitHub Actions 定期创建 PR]
  class G pass
  class X fail
```

OpenWiki 会保存每条 Claim 引用的代码位置与内容版本，所以审查者查得出来源是否仍然存在。只看文档最后生成的时间，做不到这项检查。

我认为团队审查时，还是要记录抽查发现多少错误描述、哪些主要流程没有写进 wiki，以及每次文档 PR 需要多少人工修改。若这些审查花的时间比原本手动更新文档还多，自动化只是把时间移到 PR review。

## 延伸阅读

- [Introducing OpenWiki](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation)：首发时为何用短 agent 指引连到大型 repo wiki。
- [OpenWiki README](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/README.md)：CLI、code mode、Grounded Claims 与定时更新的用法。
- [Claims preflight 实现](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/claims/brains/code/preflight.ts)：`stale` 与 `unresolved` 的实际判定。
- [Repository evidence resolver](https://github.com/langchain-ai/openwiki/blob/715109a8ab1cda6d47680fcc8170e203c751bf61/src/claims/evidence/repository/resolver.ts)：行号移动后，如何用内容 hash 与上下文重新定位 evidence。
- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：OpenWiki 写入指引区块的那份文件，本身该放什么、不该放什么。
- [用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)：自动生成的文档 PR 一样要有人审，这篇整理了自动检查、AI 审查与人工核准各看什么。
