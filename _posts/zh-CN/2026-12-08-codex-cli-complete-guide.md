---
title: "Codex CLI 完整教程：沙箱、审批、rules、codex exec"
description: "已经会用 Codex CLI、想放心让它改代码的人，常分不清沙箱、审批和 rules 各挡什么。这篇用 0.174.0 实测沙箱挡得住与挡不住的操作、hook 为何在沙箱外、codex exec 的默认权限，以及配置该放在哪个文件。"
date: 2026-12-08 10:00:00 +0800
categories: [AI, 软件开发]
tags: [codex, coding-agent, workflow]
media_subpath: /assets/img/posts/codex-cli-complete-guide/
image:
  path: cover.zh-CN.webp
  alt: "Codex 沙箱挡得住写入与网络，挡不住读取和 hook，密钥要用 permission profile 另外挡。"
mermaid: true
---

AGENTS.md、PR 审查、陌生 repo 的信任提示和 Codex Security，我都写过以 Codex 为主角的分篇。每天用 Codex CLI 时，最常卡住的却是权限：沙箱挡了什么、什么时候会停下来问、rules 和 hook 又在哪一层。这篇把这几层放在一起，实测每一层挡得住和挡不住什么，再整理配置该放在哪个文件。

这篇写给已经装好 Codex CLI、用过几次的人。还没装的话，按官方的 [Codex CLI 说明](https://learn.chatgpt.com/docs/codex/cli)安装并登录，npm、Homebrew 和官方安装脚本都可以。装好后先确认版本：

```bash
codex --version
```

```text
codex-cli 0.174.0
```

> 依据 2026-12-08（台北时间）当天的官方文档：[Sandbox](https://learn.chatgpt.com/docs/sandboxing)、[Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)、[Permissions](https://learn.chatgpt.com/docs/permissions)、[Rules](https://learn.chatgpt.com/docs/agent-configuration/rules)、[Config basics](https://learn.chatgpt.com/docs/config-file/config-basic)、[Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) 与 [Hooks](https://learn.chatgpt.com/docs/hooks)。实测环境是 macOS 上的 Codex CLI 0.174.0，各分篇的核实版本以分篇标注为准。
{: .prompt-info }

## 五层配置各管一件事

先看每一层负责什么：

- AGENTS.md：写给 Codex 读的项目规则，读了不一定照做。
- 沙箱：由操作系统限制命令能写哪里、能不能联网。
- 审批：命令要越过沙箱时，决定要不要先问你。
- rules：指定哪些命令可以直接跳出沙箱、要先问，或一律挡下。
- hook 与 MCP server：自己执行程序，不受沙箱限制。

hook 是在固定时机自动执行的命令，MCP server 是让 Codex 连到外部服务的程序。沙箱、审批和 rules 这三层，会在 Codex 每次要运行命令时一起起作用。依官方说明，流程是这样：

```mermaid
flowchart TD
  A[Codex 要运行命令] --> B{rules 匹配}
  B -->|forbidden| X[挡下]
  B -->|allow| E[在沙箱外执行]
  B -->|prompt| P{审批}
  B -->|没有匹配| S[在沙箱内执行]
  S -->|需要越界| P
  P -->|同意| E
  P -->|拒绝| X
  class X fail
```

## 沙箱挡得住写入和网络，挡不住读取

依官方说明，在有版本控制的文件夹启动 `codex`，默认的沙箱是 `workspace-write`：工作区可写，其他地方只读。另一种常用的是 `read-only`，只能读。

还有一种较新的写法叫 permission profile，下一节会用到。这两种沙箱在 profile 里，对应内置的 `:workspace` 与 `:read-only`。

`codex sandbox` 可以直接在 Codex 的沙箱里运行一条命令，不必调用模型。我在一个测试 repo 里用两种 profile 各试了几个操作，例如：

```bash
codex sandbox -P :workspace -C . -- touch ~/probe.txt
```

`-P` 指定 profile，`-C` 指定工作目录，`--` 后面是要在沙箱里运行的命令。结果如下：

| 操作 | workspace | read-only |
| --- | --- | --- |
| 写 repo 内 | 可以 | 挡下 |
| 写 `/tmp` | 可以 | 挡下 |
| 写主目录 | 挡下 | 挡下 |
| 写 `.git/` | 挡下 | 挡下 |
| 联网 | 挡下 | 挡下 |
| 读 `~/.ssh` | 可以 | 可以 |
| 读 `auth.json` | 可以 | 可以 |

每个被挡下的操作，我都先在沙箱外运行过一次，确认本身能成功。`auth.json` 是 Codex 存放登录凭据的文件，位置在 `~/.codex/auth.json`；联网用 `curl` 连 example.com 测试。

写入的限制和官方说明一致。工作区包含当前目录，以及 `/tmp`、`$TMPDIR` 这类临时目录。工作区里的 `.git`、`.codex`、`.agents`、`.aws` 则一律只读，所以 Codex 在沙箱里写不进 `.git/`，要提交得先经过审批。

读取几乎不受限。两种沙箱都读得到存放 SSH 密钥的 `~/.ssh`，也读得到 Codex 自己的登录凭据，下一节说明怎么补。

## 用 permission profile 挡住密钥和登录凭据

permission profile 把文件与网络权限写成一组有名字的配置，官方目前标注为 beta（测试阶段）。把下面这段加进 `~/.codex/config.toml`：

```toml
default_permissions = "guarded"

[permissions.guarded]
extends = ":workspace"

[permissions.guarded.filesystem]
"~/.ssh" = "deny"
"~/.codex/auth.json" = "deny"
```
{: file="~/.codex/config.toml" }

`extends = ":workspace"` 沿用内置 profile 的保护，例如 `.git` 只读。下面两行把密钥文件夹和登录凭据设成 `deny`，读写都挡。我用这个 profile 重跑了上一节的读取测试：

```text
$ codex sandbox -P guarded -C . -- ls ~/.ssh
ls: /Users/me/.ssh: Operation not permitted
$ codex sandbox -P guarded -C . -- head -c 1 ~/.codex/auth.json
head: /Users/me/.codex/auth.json: Operation not permitted
```

同一个 profile 下，repo 内照样写得进去，`~/.codex/config.toml` 也照样读得到。我也用 `codex exec` 跑了一次真正的会话，`ls ~/.ssh` 一样被挡下。

这段配置有两个前提。依官方说明，permission profile 不和旧的 `sandbox_mode` 并用。只要任何一层配置文件写了 `sandbox_mode`，或启动时加了 `--sandbox`，Codex 就改用旧配置，profile 里的 `deny` 也就不会生效。

另外，设了 `default_permissions` 之后，`codex exec` 也改用这个 profile。我实测时它可以在 repo 里新建文件，不再是 `codex exec` 默认的只读沙箱。

## 审批决定越界时要不要先问你

审批（approval policy）在 0.174.0 的启动参数里只剩两个值：`on-request` 越界前先问你，`never` 一律不问，越界的请求直接失败。

依官方说明，以前的 `untrusted` 已经停用，配置文件里还留着它的话，Codex 可能无法启动。较早的教程常用的 `--full-auto` 也去掉了，0.174.0 会直接报 `unexpected argument`，照抄前先换成下面的写法。

我常用的两种组合：

```bash
# 日常：工作区可写，越界先问（有版本控制的文件夹默认就是这样）
codex --sandbox workspace-write --ask-for-approval on-request

# 只读代码、讨论做法，不让它改文件
codex --sandbox read-only --ask-for-approval on-request
```

这两组用的是旧的 `--sandbox` 参数。如果设了上一节的 `default_permissions`，启动时就不要加 `--sandbox`，否则 profile 的 `deny` 会失效。

对话中途可以输入 `/permissions` 切换。依官方说明，把 `approvals_reviewer` 设成 `auto_review`，该问你的请求会先交给另一个 agent 审；它不会放宽沙箱，但会多用一些额度。

`--dangerously-bypass-approvals-and-sandbox`（别名 `--yolo`）会同时去掉沙箱和审批。官方只建议在本身已经隔离的环境里用，例如容器或隔离的 CI 机器。

## rules 指定哪些命令可以跳出沙箱

沙箱默认不能联网，所以 `gh`、`git push` 这类要联网的命令，在沙箱里会失败。rules 让你逐条指定这类命令怎么处理：`allow` 直接在沙箱外执行，`prompt` 每次先问，`forbidden` 直接挡下。官方标注 rules 仍是实验功能。

rules 用 Starlark 编写，语法和 Python 很像，放在配置文件夹的 `rules/` 下面：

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

`pattern` 匹配命令开头，`["view", "list"]` 表示这个位置是 view 或 list 都算。`match` 是写给自己的测试用例，Codex 加载时会检查。改完要重启 Codex。

写好之后，用 `codex execpolicy check` 测一条命令会得到什么结果：

```bash
codex execpolicy check --rules ~/.codex/rules/default.rules -- git push origin main
```

```text
{"matchedRules":[{"prefixRuleMatch":{"matchedPrefix":["git","push"],"decision":"prompt","justification":"推送前先让我确认分支"}}],"decision":"prompt"}
```

我也测了 `gh pr view 12` 得到 `allow`，`rm -rf build` 得到 `forbidden`。`gh pr merge 12` 没有匹配任何规则，依官方说明，它就照常进沙箱、按审批配置处理。

依官方说明，`bash -lc "git add . && rm -rf /"` 这类串起来的命令，Codex 会拆开逐条匹配，取最严格的结果。不过 `execpolicy check` 不会替你拆，我把整串交给它，结果是没有匹配任何规则，所以要拆开来一条一条测。

在交互模式批准命令时，如果选了以后都允许，依官方说明，Codex 会把规则写进 `~/.codex/rules/default.rules`。Codex 也可能在请你审批时提议一条规则。所以接受前先看清楚它匹配的开头，这个文件也要定期打开，删掉放得太宽的规则。

## hook 和 MCP server 在沙箱外执行

hook 和 MCP server 由 Codex 直接启动，不是 Codex 替你运行的命令，所以不受沙箱限制。我用 `-c` 临时加了一条 SessionStart hook（每次开始会话时触发），让它在主目录新建一个文件。同一条 `touch` 放进只读沙箱会被挡下：

```text
$ codex sandbox -P :read-only -C . -- touch ~/codex-hook-probe.txt
touch: /Users/me/codex-hook-probe.txt: Operation not permitted
```

接着用 `--sandbox read-only` 把 `codex exec` 固定在只读沙箱。我的 hook 不在配置文件里，没办法先审核，所以再加上 `--dangerously-bypass-hook-trust`，让它这次直接执行：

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

跑完之后，`~/codex-hook-probe.txt` 出现了。沙箱是只读，hook 照样写进了主目录。依官方说明，permission profile 也只管 Codex 替你运行的命令，MCP server 有自己的配置。

Codex 对这两者的防线在信任与审核。项目的 hook 要信任项目后才加载，新的或改过的 hook 还要你在 `/hooks` 审核过才会执行。项目配置的 MCP server 则在信任后直接启动，实测见《[打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)》。

所以每一条 hook、每一个 MCP server，我都当成自己在终端里敲的命令，加进配置前先读过。用 `codex mcp add` 接入 MCP server 的例子，见《[Chrome DevTools MCP 教程：让 AI 跑性能追踪，先关掉默认遥测](/posts/chrome-devtools-mcp-performance-trace/)》。

## codex exec 默认只读，被拒绝也返回 0

`codex exec` 不开交互界面，直接跑完一个任务，适合写进脚本或 CI（每次推送就自动运行的检查）。我在测试 repo 请它用命令新建 hello.txt，再列出文件。加 `--ignore-user-config` 是为了不读我自己的配置，看到的才是默认值：

```bash
codex exec --ignore-user-config "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
approval: on-request
sandbox: read-only
...
The approval request failed, so I couldn’t create `hello.txt` in the read-only workspace.
```

文件没有建出来，命令的退出码却是 0。依官方说明，`codex exec` 默认在只读沙箱里运行，收到审批请求会直接拒绝。所以在 CI 里不能只看退出码，要检查它产出的文件，或用 `-o` 把最后的消息写进文件再判断。

要让它改文件，加上 `--sandbox workspace-write`：

```bash
codex exec --ignore-user-config --sandbox workspace-write "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
sandbox: workspace-write [workdir, /tmp, $TMPDIR]
```

这次 hello.txt 建好了，可写的范围是工作目录和两个临时目录。脚本里如果还留着 `--full-auto`，改成这个参数即可。

在没信任过的文件夹，`codex exec` 会跳过项目配置；加上 `--trust` 则会记住信任决定，细节见陌生 repo 那篇。

放进 GitHub Actions 时，官方建议改用 Codex GitHub Action。`OPENAI_API_KEY`、`CODEX_API_KEY` 也不要设成整个 job 的环境变量，因为同一个 job 里的构建脚本和依赖包都读得到。

本站用 Codex 审 PR 的配置，见《[用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)》。

## 提交前用 codex review 先审一次

`codex review` 只审查改动、列出问题，不改任何文件。我在测试 repo 改了一个折扣函数，加上说明文字和上限检查，然后审查还没提交的改动：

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

原本的公式算的是折扣金额，不是折后价格。我加的说明文字写明要返回折后价格，它就抓出两者对不上；`P2` 是它标的优先级。这次审查跑在只读沙箱里。

也可以用 `--base main` 审整个分支，或用 `--commit <SHA>` 审单个 commit。GitHub 上的 PR 审查，见上一节链接的那篇。

## 每个配置放在哪个文件

用户层的配置，所有项目共用：

- `~/.codex/config.toml`：模型、沙箱、审批与 permission profile。
- `~/.codex/<名称>.config.toml`：用 `-p <名称>` 叠加上去的配置组。
- `~/.codex/rules/`：个人的 rules。
- `~/.codex/hooks.json`：个人的 hook。
- `~/.codex/AGENTS.md`：给自己的偏好，例如回复风格。

项目层的配置，信任项目后才会读取：

- `.codex/config.toml`：这个 repo 的配置，包括 MCP server。
- `.codex/rules/`：这个 repo 的 rules。
- `.codex/hooks.json`：这个 repo 的 hook。

项目规则写在 repo 里的 `AGENTS.md`，读取顺序见《[AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)》。

同一个值写在好几个地方时，依官方说明，优先级从高到低是：

1. 启动参数与 `-c`
2. 项目的 `.codex/config.toml`，越靠近当前目录越优先
3. `-p` 选的配置组
4. `~/.codex/config.toml`
5. 工作区托管的默认值
6. 系统的 `/etc/codex/config.toml`
7. 内置默认值

项目配置排在用户配置前面。按这个顺序，信任过的 repo 可以用自己的配置覆盖你在 `~/.codex/config.toml` 设的沙箱，这也是信任提示不能随手按回车的原因。

## 按你卡住的地方选一篇

Codex 的各项功能，各有一篇分篇讲完整的步骤：

- [AGENTS.md 怎么写：让 Coding Agent 读懂你的项目规则](/posts/agents-md-project-rules-for-coding-agents/)：Codex 不按项目规则做，或你同时用 Claude Code。
- [打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)：要打开别人的 repo，不确定该不该信任。
- [用 GitHub Actions 加 AI Agent 自动化审查：以本站 PR 为例](/posts/github-actions-ai-agent-pr-review/)：想在 PR 上让 Codex 审查。
- [Codex Security 教程：用 cs scan 扫描自己的 repo](/posts/codex-security-cs-scan-repo/)：想找出自己代码里的漏洞。
- [Chrome DevTools MCP 教程：让 AI 跑性能追踪，先关掉默认遥测](/posts/chrome-devtools-mcp-performance-trace/)：想给 Codex 接入 MCP server。
- [npx skills add 教程：装进 Claude Code、Codex 前先审查](/posts/npx-skills-add-install-review/)：想装别人写的 skill。
- [自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)：想自己写 skill。

## 结论

如果只记一件事：Codex 的沙箱挡得住写入和网络，挡不住读取，也管不到 hook 和 MCP server。我会先用 permission profile 把 `~/.ssh` 和 `auth.json` 设成 `deny`，再逐条读过要加的 hook 与 MCP 命令。

## 延伸阅读

- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：同时用 Claude Code 时，对照两边的沙箱与 hook。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：skill、plugin 与 MCP 带来的供应链风险。
- [OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：用十项风险逐一检查整套配置。
