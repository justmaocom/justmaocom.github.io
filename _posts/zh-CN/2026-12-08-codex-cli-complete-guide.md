---
title: "Codex CLI 完整教程：沙箱、审批、rules、codex exec"
description: "已经会用 Codex CLI、想放心让它改代码的人，常分不清沙箱、审批和 rules 各拦什么。这篇用 0.174.0 实测沙箱拦得住与拦不住的操作、hook 为何在沙箱外、codex exec 的默认权限，以及配置该放在哪个文件。"
date: 2026-12-08 10:00:00 +0800
categories: [AI, 软件开发]
tags: [codex, coding-agent, workflow]
media_subpath: /assets/img/posts/codex-cli-complete-guide/
image:
  path: cover.zh-CN.webp
  alt: "Codex 沙箱拦得住写入与网络，拦不住读取和 hook，密钥要用 permission profile 另外拦。"
mermaid: true
---

平时让 Codex CLI 改代码，我最常遇到的是权限问题。在同一个仓库里，它可以直接修改文件，提交时却要先获批。我做了几组测试，看看沙箱、审批和 rules 分别在什么时候起作用，以及该去哪个文件里调整。

还没安装的话，可以按 [Codex CLI 官方文档](https://learn.chatgpt.com/docs/codex/cli)用 npm、Homebrew 或官方脚本安装并登录。装好后，在终端确认版本。

```bash
codex --version
```

```text
codex-cli 0.174.0
```

> 我用 macOS 上的 Codex CLI 0.174.0 做了测试，查阅官方文档的日期是 2026-12-08（台北时间）。正文里标明 0.180.0 的测试，是 2026-12-31 在 macOS 上补做的。文末链接的文章各自标明了验证版本。
>
> [Sandbox](https://learn.chatgpt.com/docs/sandboxing) · [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security) · [Permissions](https://learn.chatgpt.com/docs/permissions) · [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules) · [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic) · [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) · [Hooks](https://learn.chatgpt.com/docs/hooks)
{: .prompt-info }

## Codex 什么时候会请求审批？

要回答这个问题，先看看和权限有关的五项设置。

- **AGENTS.md** 给 Codex 提供项目指示，比如怎么跑测试。Codex 会读取这些指示，执行时仍有可能遗漏。
- **沙箱** 由操作系统限制命令能读写哪些文件、能不能联网。
- **审批** 决定命令需要到沙箱外执行时，Codex 能不能提出审批请求。
- **rules** 可以对匹配的命令单独放行、要求审批或拦截。
- **hook** 是 Codex 在指定时机自动运行的程序，**MCP server** 则提供 Codex 能调用的工具。两者的程序都在命令沙箱之外运行，所以沙箱拦不住它们。

其中沙箱、审批和 rules 会一起决定命令怎么执行。按官方文档，Codex 运行 shell 命令前会先匹配 rules。下图展示的是允许交互式审批、也没有设 `deny` 时的流程（`deny` 用来禁止读写指定文件，后面会讲）。

```mermaid
flowchart TD
  A[Codex 要运行命令] --> B{rules 匹配}
  B -->|forbidden| X[拦截]
  B -->|allow| E[在沙箱外执行]
  B -->|prompt| P{审批}
  B -->|没有匹配| S[在沙箱内执行]
  S -->|需要越界| P
  P -->|同意| E
  P -->|拒绝| X
  class X fail
```

## 默认沙箱限制写入和联网，仍能读取文件

按官方文档，在有版本控制的目录启动 `codex`，默认使用 `workspace-write`：命令可以写入工作区，也能读取工作区之外的文件。另一种常用的 `read-only` 模式只允许读取。[官方文档](https://learn.chatgpt.com/docs/agent-approvals-security)还提到，如果你还没信任这个文件夹，Codex 可能会先以只读模式启动（2026-12-31 查证）。

沙箱也可以改用 permission profile 配置，这两种模式分别对应内置的 profile `:workspace` 和 `:read-only`。

`codex sandbox` 可以直接在沙箱里运行一条命令，不需要调用模型。我在测试仓库里用它对比了这两个 profile。

```bash
codex sandbox -P :workspace -C . -- touch ~/probe.txt
```

`-P` 选择 profile，`-C` 指定工作目录，`--` 后面跟要测试的命令。结果如下。

| 操作 | workspace | read-only |
| --- | --- | --- |
| 写入仓库 | 允许 | 拦截 |
| 写入 `/tmp` | 允许 | 拦截 |
| 写入主目录 | 拦截 | 拦截 |
| 写入 `.git/` | 拦截 | 拦截 |
| 联网 | 拦截 | 拦截 |
| 读取 `~/.ssh` | 允许 | 允许 |
| 读取 `auth.json` | 允许 | 允许 |

`~/.ssh` 存放 SSH 密钥，`~/.codex/auth.json` 存放 Codex 的登录凭据，联网则是用 `curl` 访问 example.com。表里拦下的操作，我都先在沙箱外运行过，确认命令本身能成功。

按官方文档，`:workspace` 默认允许写入当前目录、`/tmp` 和 `$TMPDIR`。工作区里的 `.git`、`.codex`、`.agents` 和 `.aws` 仍然是只读的。

默认设置下，即使 Codex 能改代码，`git commit` 也需要先获批，才能在沙箱外写入 `.git`。

按[官方发布说明](https://github.com/openai/codex/releases/tag/rust-v0.180.0)，0.180.0 起，符合条件时，这类请求默认交给自动审批（Auto-review，也叫自动审核）。自动审批就是由另一个 AI 代你审，条件见后面讲审批设置的那一节。

## 用 permission profile 保护密钥和登录凭据

两个内置 profile 都能读取 `~/.ssh` 和 `auth.json`。要拦住读取，可以自己定义一个 permission profile，把文件和网络权限保存为一组有名称的配置。官方仍将这项功能标为 beta（测试阶段）。

把下面这段配置加到 `~/.codex/config.toml`。

```toml
default_permissions = "guarded"

[permissions.guarded]
extends = ":workspace"

[permissions.guarded.filesystem]
"~/.ssh" = "deny"
"~/.codex/auth.json" = "deny"
```
{: file="~/.codex/config.toml" }

`guarded` 会继承 `:workspace` 的权限，所以 `.git` 等目录依然只读；新增的两条 `deny` 则禁止读写 SSH 密钥目录和登录凭据。换用这个 profile 重跑读取测试，两个都被拦下了。

```text
$ codex sandbox -P guarded -C . -- ls ~/.ssh
ls: /Users/me/.ssh: Operation not permitted
$ codex sandbox -P guarded -C . -- head -c 1 ~/.codex/auth.json
head: /Users/me/.codex/auth.json: Operation not permitted
```

用上 `guarded` 后，仓库内仍能写入，`~/.codex/config.toml` 也可以读取。我又用 `codex exec` 跑了一次，`ls ~/.ssh` 同样被拦下。

在 0.180.0 中，设了 `deny` 之后，命令即使获批或被 rules 放行，也不会完全离开沙箱。按这一版的[源码](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/orchestrator.rs#L211-L244)，审批通过后只会放宽能写入的范围，`deny` 和网络设置都照旧。我实测时，放行后的命令连本机都连不上（见后面讲 rules 的那一节），但没有测它能不能读到设了 `deny` 的文件。

按官方文档，只要加载的配置文件里有旧的 `sandbox_mode`，或者启动时传入了 `--sandbox`，Codex 就会改用旧式沙箱配置。这时 `guarded` 里的 `deny` 就不会生效。

要确认自己是否属于这种情况，在仓库根目录运行下面这条命令，查看个人和项目的配置文件里有没有 `sandbox_mode`。

```bash
grep -sn sandbox_mode ~/.codex/config.toml .codex/config.toml
```

如果没有任何输出，启动 Codex 的命令也没有加 `--sandbox`，`guarded` 里的 `deny` 才会生效。

`codex exec` 默认是只读的，但配置文件里的 `default_permissions` 对它同样生效。我设置了 `default_permissions = "guarded"` 再跑 `codex exec`，它就能在仓库里创建文件。如果你的脚本靠 `codex exec` 默认只读来保护自己，设置这个 profile 后要重新确认。

## 审批设置决定 Codex 能不能征求你的同意

在 0.174.0 中，审批策略（approval policy）的启动参数 `--ask-for-approval` 只接受两个值。`on-request` 允许 Codex 在需要到沙箱外运行时提出审批请求，但不决定由谁来审。`never` 不会发起审批，需要获批的操作直接失败。

官方文档说明，旧的 `untrusted` 审批选项已经停用，留在配置文件里可能导致 Codex 无法启动。0.174.0 也移除了 `--full-auto`，传入这个参数会报 `unexpected argument`。

没有设置 permission profile 时，我常用下面两种组合。

```bash
# 日常：工作区可写，越界先问（有版本控制的文件夹默认就是这样）
codex --sandbox workspace-write --ask-for-approval on-request

# 只读代码、讨论做法，不让它改文件
codex --sandbox read-only --ask-for-approval on-request
```

如果已经按上一节设置了 `default_permissions`，启动时要去掉这里的 `--sandbox`，profile 里的 `deny` 才会生效。进入交互会话后，也可以用 `/permissions` 切换权限。

按官方文档，设置 `approvals_reviewer = "auto_review"` 后，原本要停下来问你的请求会改走自动审批。审批者是另一个 AI，由它放行或拒绝。要到沙箱外运行的命令就属于这类请求，已经能直接运行的操作不经过它，沙箱范围也不变。

按官方发布说明，0.180.0 起，符合条件的 `workspace-write` 会话不用设置这一项，默认就走自动审批。上面第一种组合启动的就是 `workspace-write` 会话。条件一共五项，例如没有自己指定过审批者、连的是 OpenAI 官方端点（接口地址）。

想自己审的话，就设置 `approvals_reviewer = "user"`。完整的条件和改法见《[Codex 自动审批能拦住删文件和外传吗？四种操作实测](/posts/codex-auto-review-tested/)》。

额度方面，[官方文档](https://learn.chatgpt.com/docs/sandboxing/auto-review)写明，使用 ChatGPT 套餐时，符合条件的自动审核（Auto-review）不计入 Codex 的用量限制（2026-12-29 查证）。

`--dangerously-bypass-approvals-and-sandbox`（别名 `--yolo`）会同时关闭沙箱和审批。官方仅建议在已经隔离的环境中使用，比如容器或隔离的 CI 运行环境。

## 用 rules 给常用命令设置例外

`gh`、`git push` 这类命令需要联网，在沙箱里会失败。如果你想让 Codex 直接用 `gh pr view` 查看 PR，但 `git push` 必须先获批，可以用 rules。对匹配的命令，`allow` 允许在沙箱外运行（前提是没有设 `deny`），`prompt` 要求审批，`forbidden` 直接拦截。

按前面的做法设了 `guarded` 之后，在 0.180.0 中只加 `allow` 规则，命令还是连不上网，审批通过了也一样。所以要联网的命令，我建议你自己在终端里运行，`guarded` 不用改。代价是 Codex 不能自己查 PR。

设了 `deny`，放行后还是连不上，这是我在 2026-12-31 用 0.180.0 的 `codex exec` 测出来的，审批请求由默认的自动审批处理。我让 Codex 每次都运行同一个脚本，脚本只向本机（127.0.0.1）发一个请求。有 `deny` 的跑了 4 次，没有 `deny` 的跑了 2 次，其他配置相同，结果如下。

| 放行方式 | 有 `deny` | 没有 `deny` |
| --- | --- | --- |
| `allow` 规则 | 2 次都连不上 | 1 次，连上 |
| 自动审批 | 3 次都连不上 | 1 次，连上 |

表里的次数加起来是 7，实际只跑了 6 次，因为有 1 次在两行里各算了一次。那次设了 `deny`，`allow` 规则放行后没连上，Codex 又申请审批，获批后还是连不上。

按 0.180.0 的[源码](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/sandboxing.rs#L261-L275)，有 `deny` 时，`allow` 规则不会放宽任何权限。再看[处理审批的那段源码](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/orchestrator.rs#L211-L244)，只要设了 `deny`，`prompt` 规则获批后也不会打开网络。不过 `prompt` 规则和由人来审批的情况，我都没有实测。

这 6 次都只连本机，没有连过外网，也没有跑真正的 `gh` 或 `git push`。测试用的 `guarded` 拦的是一个假的密钥文件，不是真的 `~/.ssh`。这份配置用启动参数 `-c` 传入，规则放在测试项目里，都没有写进 `~/.codex/`。

如果还是想让 Codex 自己联网，另一个办法是在 `guarded` 里打开网络，把下面这段加到 `~/.codex/config.toml`。按[官方文档](https://learn.chatgpt.com/docs/permissions)（2026-12-31 查证），打开后命令就能联网；如果没有另外启用 Codex 的网络代理功能，连接不受限制。

```toml
[permissions.guarded.network]
enabled = true
```
{: file="~/.codex/config.toml" }

代价是沙箱里的命令都能直接联网，不用先经过审批。`deny` 以外、命令读得到的文件，都可能被传出去。

我另外用 0.180.0 的 `codex sandbox` 试过这个配置（同样用 `-c` 传入），能连上本机，设了 `deny` 的文件还是读不到，外网没有测。

所以就算打开了网络，走 SSH 的 `git push` 仍可能失败，因为它读不到 `~/.ssh` 里的密钥。这种 `git push` 我没有实测，也没测过 `gh` 在沙箱里能不能拿到登录信息。

我不建议为了联网去掉 `deny`。去掉之后，沙箱里的命令又能读到密钥，放行的命令也不再受沙箱限制。

官方文档仍将 rules 标为实验功能。规则文件放在配置目录的 `rules/` 下，用 Starlark 编写，语法类似 Python。下面示例里的 `gh pr view` 和 `git push` 两条，适用于没有设 `deny` 的情况。

```python
# 推送前先问我
prefix_rule(
    pattern = ["git", "push"],
    decision = "prompt",
    justification = "推送前先让我确认分支",
    match = ["git push origin main"],
)

# 看 PR 不必问
prefix_rule(
    pattern = ["gh", "pr", ["view", "list"]],
    decision = "allow",
)

# 不准直接 rm -rf
prefix_rule(
    pattern = ["rm", "-rf"],
    decision = "forbidden",
    justification = "用 git clean -n 先列出要删的文件",
)
```
{: file="~/.codex/rules/default.rules" }

按[官方文档](https://learn.chatgpt.com/docs/sandboxing/auto-review)，匹配到 `prompt` 的命令也可能触发自动审批（2026-12-31 查证）。所以 0.180.0 起，符合条件时（见上一节），上面的 `git push` 可能由另一个 AI 来审，不一定会问你。

想自己确认，就在 `~/.codex/config.toml` 里设置 `approvals_reviewer = "user"`。这一行要放在文件最前面，在 `[permissions.guarded]` 这类方括号开头的行之前，否则会被当成那一段的设置。

`pattern` 匹配命令的开头，`["view", "list"]` 表示这个位置的两个值都可以匹配。`match` 里放的是测试用例，Codex 会在加载规则时检查用例是否匹配。改完后重启 Codex。

写好后，可以用 `codex execpolicy check` 确认一条命令会匹配哪条规则。

```bash
codex execpolicy check --rules ~/.codex/rules/default.rules -- git push origin main
```

```text
{"matchedRules":[{"prefixRuleMatch":{"matchedPrefix":["git","push"],"decision":"prompt","justification":"推送前先让我确认分支"}}],"decision":"prompt"}
```

我还测了 `gh pr view 12` 和 `rm -rf build`，分别得到 `allow` 和 `forbidden`。`gh pr merge 12` 没有匹配到任何规则，按官方文档，会照常走沙箱和审批流程。

按官方文档，对于用 `&&` 等运算符串起来的简单命令，Codex 会拆开逐条匹配，采用最严格的结果。严格程度依次是 `forbidden`、`prompt`、`allow`，所以只要有一段被拦下，整串都不会运行。`execpolicy check` 却不会拆：我把整串命令交给它，结果没有匹配到任何规则，所以要把各段分开测试。

在交互模式下，Codex 有时会在请求审批时建议以后都允许同类命令。按官方文档，选了这个选项，规则就会写入 `~/.codex/rules/default.rules`。同意前先看清楚规则会放行哪些命令，以后也可以从这个文件里删掉范围过宽的规则。

## hook 和 MCP server 在命令沙箱之外运行

hook 和 MCP server 是 Codex 自己启动的程序，不是它替你执行的命令。我用一个在主目录里创建文件的 `touch` 来验证，先确认只读沙箱会拦下它。

```text
$ codex sandbox -P :read-only -C . -- touch ~/codex-hook-probe.txt
touch: /Users/me/codex-hook-probe.txt: Operation not permitted
```

接着我用 `-c` 把同一个 `touch` 临时设成 `SessionStart` hook，它会在会话开始时触发。再用 `--sandbox read-only` 在只读沙箱里运行 `codex exec`。这条 hook 只在这次启动时传入，所以又加了 `--dangerously-bypass-hook-trust` 跳过信任检查。

```bash
codex exec --sandbox read-only \
  -c 'hooks.SessionStart=[{hooks=[{type="command",command="touch /Users/me/codex-hook-probe.txt"}]}]' \
  --dangerously-bypass-hook-trust "Reply with the single word ok."
```

```text
sandbox: read-only
hook: SessionStart
hook: SessionStart Completed
```

运行结束后，主目录里出现了 `~/codex-hook-probe.txt`：沙箱是只读的，hook 照样写了进去。按官方文档，permission profile 也只管沙箱里的命令，MCP server 另有自己的权限配置。

Codex 对这两者的把关在于信任和审核。它只会加载受信任项目里的 hook，新增或改过的 hook 还要在 `/hooks` 中审核后才会运行。项目配置里的 MCP server 则会在信任项目后直接启动，实测见《[打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)》。

所以准备添加 hook 或 MCP server 时，我会先看它们会运行什么，就像检查自己要在终端里敲的命令一样。

想用 `codex mcp add` 接入 MCP server，可以参考《[Chrome DevTools MCP 教程：让 AI 跑性能追踪，先关掉默认遥测](/posts/chrome-devtools-mcp-performance-trace/)》。

## codex exec 默认只读，写入失败时退出码也可能是 0

`codex exec` 可以在脚本或 CI（比如每次推送后自动运行的检查）里执行任务，无需打开交互界面。我让它在测试仓库里创建 `hello.txt`，然后列出文件。加 `--ignore-user-config` 是为了让 Codex 跳过我的用户配置文件，看到的才是默认行为。

```bash
codex exec --ignore-user-config "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
approval: on-request
sandbox: read-only
...
The approval request failed, so I couldn’t create `hello.txt` in the read-only workspace.
```

输出显示的审批设置是 `on-request`，但这次非交互运行的审批请求被拒绝了。`hello.txt` 没有创建，`codex exec` 的退出码却是 `0`。

按官方文档，`codex exec` 默认使用只读沙箱。所以在 CI 里不能只看退出码：如果任务应该生成文件，就检查文件是否生成、内容是否正确。也可以用 `-o` 把 Codex 的最后一条消息保存到文件里，交给脚本判断。

脚本需要写入工作区时，可以加上 `--sandbox workspace-write`。原来靠 `--full-auto` 取得工作区写入权限的脚本，也可以改用这个参数。

```bash
codex exec --ignore-user-config --sandbox workspace-write "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
sandbox: workspace-write [workdir, /tmp, $TMPDIR]
```

这次成功创建了 `hello.txt`。输出里也列出了可写的位置，包括工作目录、`/tmp` 和 `$TMPDIR`。

前面的只读测试是用 0.174.0 跑的，审批请求直接被拒。按官方发布说明，0.180.0 起，`codex exec` 加了 `--sandbox workspace-write`，符合条件时，审批请求默认交给自动审批。一旦放行，命令就在沙箱外运行，可能改到上面这些位置以外的文件。

另外，`codex exec` 只加载已信任项目的配置；加上 `--trust` 会保存这次的信任决定，之后的会话也会沿用。信任后会加载哪些配置，见前面链接的陌生仓库实测。

在 GitHub Actions 里，官方建议使用 Codex GitHub Action。把 `OPENAI_API_KEY` 或 `CODEX_API_KEY` 只传给需要密钥的步骤，因为设成整个 job 的环境变量后，构建脚本和依赖包也能读到。

本站用 Codex 审查 PR 的做法见《[用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)》。

## 提交前用 codex review 检查改动

`codex review` 会列出它在改动里发现的问题，怎么改由你决定。我给测试仓库里的折扣函数加了说明和折扣上限，然后请 Codex 审查还没提交的改动。

```bash
codex review --uncommitted
```

```text
- [P2] Return zero when the discount is capped at 100% — discount.py:3-4
  For discounts above 100%, the new cap sets `percent` to 100, but the return
  expression then gives back the full original price. The function now promises
  to return the price after the discount, so a capped discount should make the
  item free.
```

我在说明里写的是返回折后价，但公式算出来的是折扣金额。Codex 指出，当折扣达到 100% 时，这个公式会返回原价，而折后价应该是 0。这次审查在只读沙箱里完成，`P2` 是 Codex 标注的优先级。

也可以用 `--base main` 审查当前分支相对于 `main` 的改动，或用 `--commit <SHA>` 审查某次提交。要在 GitHub 上审查 PR，见上一节链接的本站实例。

## 用户配置和项目配置分别放在哪

所有项目共用的配置放在 `~/.codex/` 里。

- `~/.codex/config.toml` 存放模型、沙箱、审批和 permission profile 的设置。
- `~/.codex/<名称>.config.toml` 是通过 `-p <名称>` 选择的一组配置。
- `~/.codex/rules/` 和 `~/.codex/hooks.json` 分别存放个人的 rules 和 hook。
- `~/.codex/AGENTS.md` 用来写各个项目通用的个人偏好，比如回复风格。

信任项目后，Codex 还会读取仓库里的配置。

- `.codex/config.toml` 存放项目配置，包括 MCP server。
- `.codex/rules/` 和 `.codex/hooks.json` 分别存放项目的 rules 和 hook。

写给 Codex 的项目指示放在仓库里的 `AGENTS.md`。读取顺序见《[AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)》。

如果同一个值配在多处，按官方文档，Codex 会按以下优先级取值。

1. 启动参数与 `-c`
2. 项目的 `.codex/config.toml`，离当前目录越近，优先级越高
3. `-p` 选择的配置组
4. `~/.codex/config.toml`
5. 工作区托管的默认值
6. 系统的 `/etc/codex/config.toml`
7. 内置默认值

项目配置的优先级比 `~/.codex/config.toml` 高，可能会覆盖你设好的沙箱。所以信任仓库前，先看一下它的 `.codex/config.toml`。

## 按使用场景找示例

- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)｜让 Codex 和 Claude Code 共用项目指示
- [Codex 和 Claude Code 对比实测：修同一个 bug 的耗时和额度](/posts/claude-code-vs-codex-hands-on-comparison/)｜决定手头的任务交给 Codex 还是 Claude Code
- [打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)｜确认信任仓库后会加载什么
- [用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)｜让 Codex 在 GitHub 上审查 PR
- [Codex Security 教程：用 cs scan 扫描自己的 repo](/posts/codex-security-cs-scan-repo/)｜扫描自己的代码
- [Chrome DevTools MCP 教程：让 AI 跑性能追踪，先关掉默认遥测](/posts/chrome-devtools-mcp-performance-trace/)｜给 Codex 接入 MCP server
- [npx skills add 教程：装进 Claude Code、Codex 前先审查](/posts/npx-skills-add-install-review/)｜检查第三方 skill
- [自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)｜编写和测试自己的 skill

## 改完配置，在实际工作的仓库里再测一次

Codex 的沙箱拦得住写入和联网，拦不住读取，也管不到 hook 和 MCP server。所以我会先用 permission profile 禁止读取 `~/.ssh` 和 `auth.json`。设了之后，`gh` 这类要联网的命令，我建议你自己在终端里运行，原因见讲 rules 的那一节。

配置好后，在平时工作的仓库里重跑读取测试，确认实际加载的配置拦住了 `~/.ssh` 和 `auth.json`。

## 延伸阅读

- 对照 Claude Code 的沙箱和 hook。见《[Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)》。
- 了解第三方扩展带来的供应链风险。见《[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)》。
- 用 OWASP 的清单检查整套配置。见《[OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)》。
