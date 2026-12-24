---
title: OpenWiki 追得到代码变更，却证明不了文档正确
description: "实测 LangChain 的 OpenWiki 0.11.0 搭配 Claude Code，给想用 coding agent 维护 repo 文档的团队参考：它能找出引用过期的页面，但我故意提交的错误描述照样过关，内容对不对仍要人核对。"
date: 2026-09-19 08:20:00 +0800
categories: [AI, 文档维护]
tags: [openwiki, coding-agent, documentation]
media_subpath: /assets/img/posts/openwiki-agent-docs-maintenance/
image:
  path: cover.zh-CN.webp
  alt: "来源检查全部通过，只代表引用的代码没变，文档里的错误数字一样会留下来。"
mermaid: true
faq:
  - question: "OpenWiki 是什么？"
    answer: "OpenWiki 是 LangChain 的开源命令行工具，给 coding agent 生成 repo 文档，放在 repo 的 openwiki/ 文件夹里。代码改了以后，它会检查每条描述引用的代码，找出该重看的页面。"
  - question: "OpenWiki 的检查全部通过，文档就一定正确吗？"
    answer: "不一定，通过只表示引用的代码没有变。我在 0.11.0 故意把 8 小时写成 12 小时交上去，它照样接受，下一次更新也判定没有事可做。描述对不对，要打开引用的那几行代码比对。"
  - question: "怎么安装 OpenWiki？"
    answer: "先准备 Node.js 22.22.0 以上，用 npm install -g openwiki 安装。接着运行 openwiki integrations install claude，就能接上 Claude Code。只想在一个 repo 试用，就在第二条命令后面加上 --project 和 repo 路径，才不会改到用户级设置。"
  - question: "OpenWiki 能配合 Claude Code 使用吗？需要另付 API 费用吗？"
    answer: "能，它沿用 Claude Code 的登录，用的是订阅额度，不必另外设置 API 密钥。我的项目初始化一次约用 345 万 tokens，其中 321 万是缓存读取。直接运行 openwiki --init 或开启定时 workflow，才需要另外设置模型服务商。"
  - question: "OpenWiki 会改动我的哪些文件？"
    answer: "初始化会新增 openwiki/ 文件夹，在 AGENTS.md 写入一个区块，并创建一个 GitHub Actions 定时任务。已经有 CLAUDE.md 的话，里面也会多一个只写着 @AGENTS.md 的区块。初始化完要看整份 diff，不能只看 wiki。"
---

我把 repo 文档里的一个时间上限从 8 小时故意改成 12 小时，按 LangChain OpenWiki 的更新流程交上去，它照样接受。下一次更新只花 5 秒，就报告 wiki 已是最新，错的数字还留在页面上。所以 OpenWiki 追得到引用的代码有没有变，但不能保证文档写得对。

它擅长的是缩小范围。我用一个虚拟猫项目来测试，把喂食的冷却时间（喂完一次，要隔多久才能再喂）从 30 秒改成 45 秒。OpenWiki 标出 1 条引用过期的描述，11 页里只改写了 1 页。

我建议有人会在每次更新后抽查描述时再采用，因为写错的页面也会标成刚验证过。

> 2026-12-24（台北时间）实测 OpenWiki `0.11.0`，接在 Claude Code `2.1.356` 里运行，模型是 Opus 5.6，用订阅登录。电脑是 macOS 27.2，Node.js 是 25.2.1。测试对象是我的公开项目 [herdr-buddy](https://github.com/justmaocom/herdr-buddy)，一只养在 Herdr App 里、需要喂食和清理的虚拟猫。它有 17 个 JavaScript 文件，其中 6 个是测试。
>
> 每种情况只取一次结果。直接手改 wiki 页面那轮重跑过一次，经过写在“直接手改页面，不一定会被拦下”那节。原生 CLI 的 `openwiki --init` 和定时 workflow 都没有试过。
{: .prompt-info }

## OpenWiki 是什么：放在 repo 里、跟着代码更新的 wiki

OpenWiki 是 LangChain 的开源命令行工具，给 coding agent 生成 repo 文档，放在 repo 的 `openwiki/` 文件夹里一起做版本控制。它采用 [MIT License](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/LICENSE#L1)，要求 [Node.js `22.22.0` 以上](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/package.json)。

`AGENTS.md` 是给 coding agent 看的项目规则文件，适合放构建命令和工作规则，放不下完整的架构说明。[LangChain 发布 OpenWiki 时](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation)主张让这份文件只负责指路，架构说明放进 wiki，agent 需要时再读。

![短指引指向 repo wiki，wiki 再连回源代码与测试](agents-md-points-to-wiki.webp){: width="800" height="430" }
_AGENTS.md 只负责指路；wiki 是需要时才查的索引，查完仍要回到代码确认。_

代价是 repo 里多了一份会随代码过期的文档，所以后面要看的是它怎么更新。运行 OpenWiki 有两种方式：

| 方式 | 模型 | 这次 |
| :- | :- | :- |
| 接在 agent 里 | 沿用它的登录 | 测过 |
| 原生 CLI | 自己选服务商 | 没试过 |

[README](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#quick-start) 建议第一种，Claude Code、Codex、Cursor 等工具都能接。[第二种](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#run-openwiki-directly)是运行 `openwiki --init`，由 OpenWiki 自己调用模型。

### 初始化会多出哪些文件

我让 Claude Code 初始化这个项目，花了 6 分 51 秒，包含等我批准命令的时间。它写了 11 个内容页和 6 个索引页，另外还在 `openwiki/` 外面新增两个文件：

- `AGENTS.md`：写入由 OpenWiki 管理的区块，告诉 agent 什么时候该查 wiki。
- `.github/workflows/openwiki-update.yml`：每天更新一次 wiki 的 GitHub Actions 定时任务，进了默认分支就会按时运行。

项目原本没有 `CLAUDE.md`，初始化后也没有多出来。按[源代码](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/ingestion/code-mode.ts#L74-L85)的写法，OpenWiki 只在缺少 `AGENTS.md` 时新建它。已经有 `CLAUDE.md` 的话，里面会多一个只写着 `@AGENTS.md` 的区块。

[写进 `AGENTS.md` 的指引](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/ingestion/code-mode.ts#L704)说得很清楚：以源代码和测试为准，也不要手改生成的页面。

## 一次更新会改哪些页面：先看 Git，再看引用

每页的重要描述都会另外存成 Claim，也就是一句描述加上它引用的代码行号，放在 `openwiki/.claims/`。这次初始化写了 59 条 Claims，共 116 处引用。更新时，OpenWiki 靠 Git 变更和这些引用，走完四个步骤：

![OpenWiki 更新流程：Git 变更、planner、page job 与收尾检查](openwiki-update-pipeline.webp){: width="800" height="430" }
_一次更新先看代码改了什么，再决定页面、写入 Claims，最后才做整批检查。_

**Git 变更。** [`getRepositoryChangedPaths`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/utils.ts#L1063) 比较上次更新的 commit 和当前的 `HEAD`，还没提交的变更也算在内。它会排除 `openwiki/` 自己，以及 `.openwikiignore` 列出的路径。

**Planner。** 规划时要决定改写哪些页面，按系统边界和跨系统的流程安排，[给 planner 的提示词](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/repository-prompts.ts#L43)禁止照源代码目录逐个文件列清单。从 `0.8.0` 起，它也会看每页上次更新之后的 [commit 信息](https://github.com/langchain-ai/openwiki/pull/1103)。

**Page job。** 每页是一个 page job，写完后要交代哪些 Claims 是新增、确认、修订或撤回。提交时，[`submitRepositoryPage`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1511) 会检查引用找不找得到。接在 coding agent 里时一页一页来，原生 CLI 可以[同时处理最多 8 页](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#parallel-page-workers)，默认是 1。

**收尾检查。** 全部写完后，[`finalizeWikiArtifacts`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/wiki-finalizer.ts#L271) 检查 Mermaid 图、索引、内部链接和 Claim 来源。每完成一页就存一次进度，全部通过后 [`finishRepositoryRun`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1848) 才移除这份运行状态，所以中途失败可以接着跑。

### 四种变更，各跑一次更新

我依次做了四种变更，每次都开新的 Claude Code 对话，用同一句话让它更新：

| 变更 | 检查结果 | 改写 | 耗时 |
| :- | :- | -: | -: |
| 提交初始化产物 | 0 条过期 | 0 页 | 20 秒 |
| 没有新变更 | 直接跳过 | 0 页 | 7 秒 |
| 上方加 4 行 | 0 条过期 | 0 页 | 23 秒 |
| 冷却 30→45 秒 | 1 条过期 | 1 页 | 33 秒 |

第一次更新没有直接跳过，和我预期的不同。原因是初始化生成的 `AGENTS.md` 和 workflow 在 `openwiki/` 外面，提交后也算变更。Claude Code 看过后没改任何页面，再跑一次才是真正的 no-op，也就是判定没有事可做、直接结束。

第三种只在两个代码文件的最上方加注释，让下面的行号往后移。OpenWiki 用[引用内容的哈希值](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts#L424)找回新位置，没有误报过期。哈希值是根据内容算出来的一串标识，内容一改，它就会变。

但 OpenWiki 不会把新行号写回去，更新后有 17 处引用的行号指到别的行，所以审查时要核对内容，不能只看行号。

### 标成过期的描述，不一定写错

改冷却时间那次，被标成过期的 Claim 说“除了清洁，每个照顾动作都会叫醒睡着的宠物”。这句话其实还是对的，只是它引用的那几行刚好被改到。

真正过时的“30 s”写在页面的表格里，没有任何 Claim 覆盖。它是 Claude Code 读 diff 时自己发现并改掉的，还补上一条 Claim。它也提醒我 `README.md`、`RECIPE.md` 和规格文件仍写着 30 秒，但没有动它们，因为那些文件不属于 wiki。

所以“过期”只负责把你带到该看的页面，页面里哪一句要改，还是得读过才知道。

## 检查全部通过，错的描述还是留着

每次更新前，[`runClaimsPreflight`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/brains/code/preflight.ts#L40) 会解析每条 Claim 引用的代码，结果分成三种：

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

这里只比对引用的位置和内容，不看描述和代码的意思合不合。从 `0.10.1` 起，新增和修订的 Claim [一定要写行号范围](https://github.com/langchain-ai/openwiki/pull/1268)，不能再引用整个文件，审查时要读的范围因此变小。

### 按流程交上去一个错的数字

我用一个错的数字测试这件事。按这个项目的规则，Herdr 关闭或窗口不可见期间，只有前 8 小时会计入，用来推算宠物的状态。代码是这样写的：

```js
export const AWAY_CAP_MS = 8 * 60 * MINUTE_MS;
```
{: file="mods/herdr-buddy/lib/constants.js" .nolineno }

我把页面和 Claim 里的 8 小时都改成 12 小时，引用仍然指着上面这一行，再写一个小脚本，调用 OpenWiki 自己的提交工具交上去。这个错是我故意放的，不是 OpenWiki 写错，用来模拟 agent 读错数字。

代码没有变化时，更新本来会直接跳过，所以脚本加了 `force` 参数，让更新照常运行。从源代码看，`force` 只绕过“要不要跳过”这一步判断，后面的提交和收尾检查都照常执行。

提交这一步没有经过模型。所以它证明的是 OpenWiki 的检查拦不住这种错，不能说明 agent 犯这种错的频率有多高。

提交成功，页面的验证时间也更新了。接着我用普通的提示词让 Claude Code 再更新一次，这次没有用 `force`。OpenWiki 判定 no-op，5 秒就结束，页面变成这样（`...` 是我省略的内容）：

```markdown
verified:
  - by: openwiki/0.11.0
    at: 2026-12-24T02:43:59.628Z
...
- **Away cap.** At most 12 hours count.
```
{: file="openwiki/concepts/care-and-time.md" .nolineno }

会判定 no-op，是因为[三个条件](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L560-L616)都成立，但它们都不检查描述对不对：

- [Git 检查](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/utils.ts#L147)没有发现要处理的变更。
- 所有 Claims 的引用都没有问题。
- 每页都有上次完成时的记录。

### 直接手改页面，不一定会被拦下

我也试过只改 Markdown，不动 Claim。OpenWiki [记了每页的哈希值](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/page-manifest.ts#L462)，这次发现对不上，更新还没开始就被拒绝：

```console
invalid_state: Cannot advance page coverage for /openwiki/concepts/care-and-time.md; Markdown and verified Claims are not durable.
```

这一轮我跑过两次。第一次的 commit 信息写明了测试意图，Claude Code 读得到，所以那次作废，换成中性的信息重跑。两次被拒绝时的报错相同。

OpenWiki 认的是文件有没有被动过。我把同一句改写成意思一样、仍然正确的说法，也被同一条报错拦下。

反过来，手改和一行代码注释放在同一个 commit 时，更新顺利完成，错的页面被记成新版本，下一次就是 no-op。从[源代码](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1113-L1156)看，只有 `openwiki/` 以外没有变更时，OpenWiki 才会在更新开始前做这项比对。这次多了那行注释，所以没有比对。

改写成正确说法的那次，和手改加注释的那次，都是用脚本跑的，没有经过模型。手改加注释那次，脚本开始更新后，直接报告没有页面需要改写。换成真正的 agent，中途可能会读到那一页，发现数字不对，这部分我没有测。

再说只改 Markdown 的那轮。重跑被拒绝后，Claude Code 先看 Git 记录，找到把 8 改成 12 的那个 commit。它再查源代码、测试和规格，发现写的都是 8 小时，然后停下来问我该用哪个数字。

Git 记录让它找到被改的那一行，但要判断哪个数字才对，靠的是回头读代码。所以我认为审查者要做的也是这件事：打开引用的那几行，和描述比一次。

![CI 面板显示来源检查全绿，开发者询问文档是否正确，审查者拿出红笔](claims-green-review-red-pen.webp){: width="800" height="430" }
_文档写重试三次，代码只重试两次。只要那段代码没改，来源检查就会一直是绿的。_

## 日常工作用在哪里：隔很久再接手、跨团队改接口

### 个人项目隔几个月后再维护

几个月没碰项目，回来修登录错误时，你可能还记得功能在哪个目录，却忘了这些细节：

- session 在哪里续期
- 超时由哪些测试覆盖
- 部署时读取哪个环境变量

如果 wiki 有一页说明登录流程，并用 Claims 连到这几个位置，coding agent 就能从那里开始读，不必在整个 repo 搜索关键字。不过个人项目没有人会退回错误的文档 PR，所以我会建议把抽查 Claims 排进每次更新。

### 企业值班与跨团队修改

假设值班工程师收到订单重复创建的告警，原作者正在休假。如果 wiki 的订单流程页已经连到接收订单的 API、重试的地方，以及检查幂等键（用来识别同一个请求、避免重复处理的标识）的代码，他就能从引用位置开始查。wiki 不会判断事故的根因，但能先确认请求经过哪些服务。

跨团队改接口时，文档落后的代价更明显。假设支付团队给事件格式加了必填的版本字段，OpenWiki 可以从 Git 变更和现有 Claims 找出要重看的页面。旧版事件还能不能用、测试有没有覆盖新旧格式，仍要审查者确认。

从 `0.6.0` 起，agent 也能用 `openwiki_search` [搜索 wiki](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#search-your-wiki)，或把[多个 repo 的 wiki](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#create-wiki-workspaces) 连成一组来查。搜索的效果我这次没有测。

## 值不值得引入：先算额度、权限和审查时间

引入前，我至少会确认这三项由谁承担：

- **额度或 API 费用。** 接在 Claude Code 里用的是订阅额度。这次初始化合计约 345 万 tokens，其中 321 万是缓存读取，输出约 3.5 万。五小时额度从 21% 变成 24%，但当时 `/usage` 标着 2x 加倍额度，账号也有别的工作在跑，这个百分比只能粗略参考。
- **CI 权限。** 生成的 workflow 需要 `contents: write`、`pull-requests: write`，以及一个 `OPENAI_API_KEY`，费用另计。不打算用定时更新，就在合并前删掉这个文件。
- **人工审查。** 团队要先指定谁审文档 PR、多久内处理。没有这些安排，自动生成的 PR 只会一直排队。

### 限制与不适合的情况

- **小型 repo。** 只有几个入口时，我建议直接读源代码和测试，规则写进 `AGENTS.md` 就够了，不必多维护一份内容相近的 wiki。
- **不能出错的数字。** 我建议写成测试。我只改冷却时间、不改测试时，174 个测试立刻有 2 个失败；按流程交上去的那个 12 小时，却没有触发任何失败。
- **没有人力审查。** 我不会开定时更新，因为每次运行只会再多一个等待处理的 PR。

这次测试也有局限。项目很小，每种情况只取一次结果，只用 Claude Code 和 Opus 5.6，所以耗时和用量不能直接套到你的 repo。

### 不该交给模型的文件

`.openwikiignore` 可以[列出不要读的路径](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#ignoring-paths)。原生 CLI 由 OpenWiki 自己的文件工具执行这项限制，shell 也[只放行 `pwd` 和 `git rev-parse HEAD`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/docs-only-backend.ts#L87-L90)。

接在 Claude Code 里就不同了，读文件的是 Claude Code 自己的工具。按[源代码](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts#L195-L199)，我推论 OpenWiki 这时只能拒绝引用这些路径的 Claim，拦不住 agent 读文件。

我另外用一个假项目试了一次，Claude Code 有按规则跳过被忽略的文件夹，里面的假数据也没出现在 wiki。只跑一次不能保证每次都这样，所以我建议敏感路径再用 agent 自己的权限设置拦一层。

OpenWiki 的[遥测默认开启](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#telemetry)，README 说只收集匿名的使用统计。不想发送的话，把环境变量 `OPENWIKI_TELEMETRY_DISABLED` 设成 `1`。

## 在自己的 repo 试跑一次

安装集成时要加 `--project`。不加的话，它会[装在用户级](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/integrations/install/registry.ts#L51-L52)，写进 `~/.claude/skills/openwiki` 和 `~/.claude.json`，之后每个项目都会加载。

下面的命令在 home 目录建一个新文件夹，把 OpenWiki 和一份 repo 都放进去，再移除 remote，避免不小心推送。把第一行换成你自己的 repo：

```bash
REPO=https://github.com/justmaocom/herdr-buddy.git
LAB="$(mktemp -d ~/openwiki-lab.XXXXXX)"
npm install --global --prefix "$LAB/tool" openwiki@0.11.0 --no-audit --no-fund
git clone "$REPO" "$LAB/repo"
cd "$LAB/repo"
git switch -c openwiki-lab
git remote remove origin

export PATH="$LAB/tool/bin:$PATH"
export OPENWIKI_CONFIG_DIR="$LAB/state" OPENWIKI_TELEMETRY_DISABLED=1
openwiki integrations install claude --project "$LAB/repo"
git add -A
git commit -m "chore: add OpenWiki integration"
claude
```
{: .nolineno }

Claude Code 会先问你信不信任这个文件夹，再问要不要用 `.mcp.json` 里的 openwiki。`.mcp.json` 是配置文件，记录这个项目要让 Claude Code 连接哪些外部工具。

第二个问题默认是不用，要改选 `Use this MCP server`。这个文件是你刚才自己装的，可以放心用；别人的 repo 附带的就要先看过，原因见[用 Claude Code 和 Codex 打开陌生 repo 的测试](/posts/claude-code-codex-untrusted-repo/)。

接着贴上 README 给的这句话，让它初始化：

```text
Initialize this repository's OpenWiki from the current source and tests.
```

完成后先提交，改一个有测试的行为再提交一次，然后让它更新：

```text
Update this repository's OpenWiki for changes since its last successful run.
```

两次跑完，按这个顺序看：

1. 看整份 diff，包括 `AGENTS.md` 和 workflow，确认它改了哪些文件、要了哪些权限。
2. 挑一页你熟悉的功能，看它有没有漏掉主要入口、异常处理或代表性测试。
3. 抽几条 Claims，打开引用的代码和测试逐条比对。记下写错几条、花了多少时间。

确定要用以后，README 的装法是 `npm install -g openwiki`，不必再放进临时文件夹。

## 自动化到哪一步：定时更新放最后

这次抽查的结果不差。我从 59 条 Claims 里随机抽出 10 条，抽法固定，可以重新抽出同一批。

逐条比对的是另一个 AI agent，同样是 Opus 5.6，所以这不是人工检查。它核对了描述、引用范围和测试，没有找到写错的。其中一条只引用文档，没有代码可以佐证，另一条少写了一个条件。

LangChain 在 `0.4.0` 版[自己做的评测](https://www.langchain.com/blog/self-correcting-memory-openwiki)里，2,000 条描述有 97.8% 得到代码支持，1.7% 无法确认。这两组数字都不能替你的 repo 担保，所以我会分阶段引入，定时更新放到最后才开：

```mermaid
flowchart TD
  A[可丢弃的 repo 试跑一轮] --> B[抽查相关页面的 Claims]
  B --> C{文档正确、成本可接受？}
  C -->|否| X[不启用定时更新]
  C -->|是| D[真实 repo 手动运行]
  D --> E[团队审查 wiki 与 Claims]
  E --> F{质量与审查时间可接受？}
  F -->|否| X
  F -->|是| G[GitHub Actions 定期创建 PR]
  class G pass
  class X fail
```

我觉得最该记的数字是抽查花掉的时间。如果它比你直接改文档还久，自动化只是把时间移到 PR 审查。

## 常见问题

**OpenWiki 是什么？**

OpenWiki 是 LangChain 的开源命令行工具，给 coding agent 生成 repo 文档，放在 repo 的 `openwiki/` 文件夹里。代码改了以后，它会检查每条描述引用的代码，找出该重看的页面。

**OpenWiki 的检查全部通过，文档就一定正确吗？**

不一定，通过只表示引用的代码没有变。我在 `0.11.0` 故意把 8 小时写成 12 小时交上去，它照样接受，下一次更新也判定没有事可做。描述对不对，要打开引用的那几行代码比对。

**怎么安装 OpenWiki？**

先准备 Node.js `22.22.0` 以上，用 `npm install -g openwiki` 安装。接着运行 `openwiki integrations install claude`，就能接上 Claude Code。只想在一个 repo 试用，就在第二条命令后面加上 `--project` 和 repo 路径，才不会改到用户级设置。

**OpenWiki 能配合 Claude Code 使用吗？需要另付 API 费用吗？**

能，它沿用 Claude Code 的登录，用的是订阅额度，不必另外设置 API 密钥。我的项目初始化一次约用 345 万 tokens，其中 321 万是缓存读取。直接运行 `openwiki --init` 或开启定时 workflow，才需要另外设置模型服务商。

**OpenWiki 会改动我的哪些文件？**

初始化会新增 `openwiki/` 文件夹，在 `AGENTS.md` 写入一个区块，并创建一个 GitHub Actions 定时任务。已经有 `CLAUDE.md` 的话，里面也会多一个只写着 `@AGENTS.md` 的区块。初始化完要看整份 diff，不能只看 wiki。

## 延伸阅读

- [Introducing OpenWiki](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation)：首发时为何用短 agent 指引连到大型 repo wiki。
- [OpenWiki README](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md)：安装、Grounded Claims、忽略规则与定时更新的用法。
- [Claims preflight 实现](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/brains/code/preflight.ts)：`stale` 与 `unresolved` 的实际判定。
- [Repository evidence resolver](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts)：行号移动后，如何用内容哈希与上下文重新定位。
- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：OpenWiki 写入指引区块的那份文件，本身该放什么、不该放什么。
- [用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)：自动生成的文档 PR 一样要有人审，这篇整理了自动检查、AI 审查与人工批准各看什么。
