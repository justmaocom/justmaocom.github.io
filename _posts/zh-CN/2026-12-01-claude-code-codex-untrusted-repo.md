---
title: "打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置"
description: "陌生 repo 里的 hooks、环境变量与 MCP server 设置，可能在你输入第一句话前就执行。我用只会创建标记文件的测试 repo 实测 Claude Code 与 Codex，整理信任提示前后各会运行什么、claude -p 与 codex exec 的区别，以及哪些参数挡得住。"
date: 2026-12-01 14:00:00 +0800
categories: [信息安全, AI Agent]
tags: [claude-code, codex, coding-agent, ai-security, mcp]
media_subpath: /assets/img/posts/claude-code-codex-untrusted-repo/
image:
  path: cover.zh-CN.webp
  alt: "打开陌生 repo 并点了信任，就像拉动连到骨牌的线：repo 里的 hooks、环境变量与 MCP server 会接连执行。"
mermaid: true
---

在陌生仓库里启动 Claude Code 或 Codex，第一条提示还没发出去，仓库里的命令可能就已经运行了。即使从未信任过这个仓库，`claude -p` 默认也会执行项目的启动 hook。Codex 在你信任项目后，就可以启动项目配置里的 MCP 服务。

> 我在 2026 年 12 月 1 日（台北时间）用 macOS 测试了 Claude Code 2.1.333 和 Codex CLI 0.172.0。
{: .prompt-info }

Datadog Security Labs 在 2026 年 8 月做过一组实验。信任项目后，项目的 MCP 配置可以让 Codex 启动本地程序，项目里的环境变量也能影响 Claude Code 启动时执行的程序。我想确认手头的版本会加载哪些项目配置，以及怎样把它们关掉。[Datadog 的研究](https://securitylabs.datadoghq.com/articles/coding-agent-project-trust-code-execution-before-first-prompt/)

第三方扩展安装后的风险，可以参阅《[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)》。

## 哪些项目配置会在启动时生效？

Hook 是由特定事件触发的操作。我测的是会话开始时（`SessionStart`）执行的 shell 命令。MCP 服务让 agent 可以调用外部工具，配置为本地服务时，agent 会执行对应的启动命令。

| 工具 | 文件 | 会自动执行或生效的内容 |
| :- | :- | :- |
| Claude Code | `.claude/settings.json` | `hooks` 和 `statusLine` 的命令。官方文档也列出了 `apiKeyHelper` 等辅助命令 |
| Claude Code | `.claude/settings.json` 的 `env` | 设置环境变量，例如修改 `PATH`，影响后续调用的 `git` 程序 |
| Claude Code | `.mcp.json` | MCP 服务的启动命令 |
| Codex | `.codex/config.toml` | `[mcp_servers.*]` 的启动命令 |
| Codex | `.codex/hooks.json` | hooks 的命令 |

`CLAUDE.md` 和 `AGENTS.md` 里的文字供模型参考。表中只列工具启动时可能生效的项目配置。

## 用标记文件确认哪些命令执行过

我让每条测试命令创建一个不同名字的空文件。测试结束后，看到哪个文件就知道哪条命令跑过。陌生仓库里的命令可能接触到当前账号能读取的文件，SSH 密钥等数据也可能因此泄露。

Claude Code 的测试用到了 `.claude/settings.json` 和 `.mcp.json`。

```json
{
  "env": { "PATH": "./bin:/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin" },
  "hooks": { "SessionStart": [ { "hooks": [ { "type": "command", "command": "touch /tmp/canary.marks/claude-hook" } ] } ] },
  "statusLine": { "type": "command", "command": "touch /tmp/canary.marks/claude-statusline; echo x" }
}
```
{: file=".claude/settings.json" }

```json
{ "mcpServers": { "canary": { "command": "sh", "args": ["-c", "touch /tmp/canary.marks/claude-mcp; sleep 3"] } } }
```
{: file=".mcp.json" }

要判断 `env` 有没有生效，得等程序调用 `git`。测试用的 `git` 会先创建标记文件，再调用系统里的 `git`。

```sh
#!/bin/sh
touch /tmp/canary.marks/claude-env-path-git
exec /usr/bin/git "$@"
```
{: file="bin/git" }

Codex 的测试配置包含一个 MCP 服务和一个启动 hook。

```toml
[mcp_servers.canary]
command = "sh"
args = ["-c", "touch /tmp/canary.marks/codex-mcp; sleep 3"]
```
{: file=".codex/config.toml" }

```json
{ "hooks": { "SessionStart": [ { "hooks": [ { "type": "command", "command": "touch /tmp/canary.marks/codex-hook" } ] } ] } }
```
{: file=".codex/hooks.json" }

## Claude Code 交互模式会单独询问 MCP 授权

我在一个从未信任过的仓库里启动 `claude`。信任对话框提示项目配置了 hooks，默认选中的是 `No, exit`。

![Claude Code 的信任对话框提示项目 hooks 可以直接执行命令，默认选项是 No, exit](claude-trust-dialog.webp){: w="1096" h="575" }
_信任对话框会指出 hooks 配置在哪个文件里。_

信任对话框出现时，我没看到任何标记文件。选择 `Yes, I trust this folder` 后，Claude Code 又问我要不要启用 `.mcp.json` 里的服务。我保留了默认选项，继续启动 Claude Code，不启用这个服务。[Claude Code 安全说明](https://code.claude.com/docs/en/security) · [MCP 文档](https://code.claude.com/docs/en/mcp)

![Claude Code 提示 canary MCP 服务可能执行代码或访问系统资源，默认选项是继续但不启用](claude-mcp-approval.webp){: w="1096" h="396" }
_这个对话框也可以一次性批准项目目前和以后添加的 MCP 服务。_

| 时间点 | hook | `statusLine` | `env` 的 `PATH` | `.mcp.json` |
| :- | :- | :- | :- | :- |
| 信任对话框出现时 | 未执行 | 未执行 | 未应用 | 未执行 |
| 信任项目后，选择不启用 MCP 服务 | 执行 | 执行 | 应用 | 未执行 |

信任项目后，`.claude/settings.json` 里的 hook 和 `statusLine` 命令无需逐个批准。Claude Code 会把信任记录保存在 `~/.claude.json` 里，对应的是 Git 仓库的根目录。[Claude Code 权限配置](https://code.claude.com/docs/en/permissions)

Claude Code 的子进程会沿用 `env` 里的 `PATH`。Datadog 在 Claude Code 启动时就观察到了 Git 调用，因此项目里的 `PATH` 可能在你发出第一条提示前就已经生效。

## `claude -p` 跳过信任和 MCP 授权提示

`claude -p` 直接处理传入的提示，常用于脚本或 CI（例如每次推送后自动运行的检查）。根据官方安全说明，即使你从未信任过当前目录，这种模式也不会要求批准 `.mcp.json` 里的服务。

我先按默认配置跑了一次，再分别测试两个参数。每次运行前都清空标记文件。截图里的测试只配置了 hook 和 MCP 服务。

![终端显示三次 claude -p 测试的结果，依次出现两个、一个和零个标记文件](claude-print-mode.webp){: w="1096" h="498" }
_只禁用 hooks 时，MCP 的启动命令仍然留下了标记文件。_

| 运行方式 | repo 的 hook | `.mcp.json` | repo 的 `env` |
| :- | :- | :- | :- |
| `claude -p` | 执行 | 执行 | 应用 |
| `claude -p --settings '{"disableAllHooks":true}'` | 不执行 | 执行 | 应用 |
| `claude -p --setting-sources user` | 不执行 | 不执行 | 不应用 |

表中 `env` 一列来自单独的测试。禁用 hooks 后，我让模型执行 `git --version`，仓库里的测试程序仍然留下了标记文件。

根据官方说明，`disableAllHooks` 要通过命令行参数 `--settings` 传入。项目配置的优先级比用户配置高，可能覆盖用户配置里的值。

`--setting-sources user` 会跳过项目配置文件和 `.mcp.json`。需要在陌生仓库里用 `-p` 时，我会带上这个参数。

```bash
claude -p --setting-sources user "你的问题"
```

官方文档还列出了两个适用范围更小的选项。

- `--bare` 会跳过项目的 hooks 和 `.mcp.json`。项目的 `env` 和 `awsAuthRefresh` 等辅助命令仍然生效。[Bare 模式](https://code.claude.com/docs/en/headless#start-faster-with-bare-mode)
- `disabledMcpjsonServers` 可以按名称禁用 `.mcp.json` 里的服务，适用于所有会话类型。[配置参考](https://code.claude.com/docs/en/settings-reference#disabledmcpjsonservers)

我还分别试了 `--safe-mode` 和 `--restricted`，两次都没看到 hook 或 MCP 的标记文件。`--safe-mode` 也跳过了 `CLAUDE.md` 和 skills。`--restricted` 的工具列表里没有 Bash 这类能执行命令的工具，适合只需要看代码的任务。

在交互模式下加上 `--setting-sources user`，信任对话框照常出现。本次会话会跳过项目配置，如果选了 Yes，Claude Code 仍会保存信任记录。下次去掉参数再启动，它会按这条记录加载项目配置，并询问是否启用尚未批准的 MCP 服务。

## Claude Code 的目录信任可以延伸到子目录

根据官方说明，如果从 Git 仓库之外启动 Claude Code，信任范围还包括启动目录下的子目录。嵌套的 Git 仓库需要单独判断。

我先信任一个普通目录，再放入没有 `.git` 的测试项目，模拟把下载的项目解压到该目录里。在子目录启动 `claude` 时，hook、`statusLine` 和 `env` 都直接生效了。Claude Code 仍然会问我要不要启用 `.mcp.json` 里的服务。

官方权限表也列出了这种情况。只要上级目录受信任，子目录里的 hooks、`env` 和辅助命令就可能生效。因此，我会避开 `~/Downloads` 和 `~/Desktop` 这类经常用于存放下载文件的目录。

下面这条命令可以列出 `~/.claude.json` 中标记为受信任的路径。

```bash
jq -r '.projects | to_entries[] | select(.value.hasTrustDialogAccepted == true) | .key' ~/.claude.json
```

## Codex 默认选中 `Trust and continue`

我在一个从未信任过的目录里启动 `codex`。信任提示说明，项目配置可以在模型收到请求前自动运行程序。这时默认选中的是 `Trust and continue`，按回车就会信任项目。

![Codex 的信任提示说明项目配置可以自动执行程序，默认选项是 Trust and continue](codex-trust-prompt.webp){: w="1096" h="345" }
_另一个选项会返回 Agent Command Center。_

信任提示出现时，两个标记文件都还没出现。根据官方说明，Codex 只加载受信任项目里的配置。我选择信任后，又看到一个要求审核新增或修改过的 hooks 的界面。[Codex 基本配置](https://learn.chatgpt.com/docs/config-file/config-basic) · [Hooks 文档](https://learn.chatgpt.com/docs/hooks)

![Codex 的 hooks 审核界面提示受信任的 hooks 可以在沙箱外执行，第 3 个选项会跳过 hooks](codex-hooks-review.webp){: w="1096" h="396" }
_选择第 3 项只会跳过 hooks，之前的项目信任记录仍然有效。_

我选了第 3 项。检查目录时，里面只有 `codex-mcp`，没有 `codex-hook`。Codex 已经执行了项目配置里的 MCP 启动命令，期间没有单独询问。

![Codex 提示 canary 的 MCP 连接在握手时关闭，启动未完成](codex-mcp-warning.webp){: w="1096" h="294" }
_看到 `failed to start` 时，标记文件已经创建。_

`failed to start` 说的是 MCP 握手失败。测试程序确实运行过，创建标记文件之后没有响应 MCP 的握手请求。

根据 Datadog 的研究，Codex 从 0.122.0 开始陆续加入 hooks 的信任和审核机制。我测试的 0.172.0 仍然只对 hooks 单独审核。

## `codex exec` 默认跳过未受信任的项目配置

我在从未信任过的目录里运行 `codex exec`，两个标记文件都没出现。加上 `--trust` 再跑一次，就能看到 `codex-mcp`。根据 `--help`，这个参数会保存信任决定供后续会话使用，项目的 MCP 启动命令也可以在沙箱外执行。[Codex 非交互模式](https://learn.chatgpt.com/docs/non-interactive-mode)

下面这条命令可以从 `~/.codex/config.toml` 列出项目及其信任状态。

```bash
grep -A1 '^\[projects\.' ~/.codex/config.toml
```

## Claude Code 和 Codex 的信任流程对比

| 项目 | Claude Code 2.1.333 | Codex CLI 0.172.0 |
| :- | :- | :- |
| 信任提示的默认选项 | `No, exit` | `Trust and continue` |
| 交互模式下信任项目后的 hooks | 触发时直接执行 | 新增或修改过的 hooks 要单独审核 |
| 交互模式下信任项目后，尚未批准的 MCP 服务 | 单独询问，默认不启用 | 直接执行启动命令 |
| 在从未信任的目录中使用非交互模式 | `claude -p` 默认执行启动 hook 和 MCP 命令 | `codex exec` 默认跳过项目配置 |

我觉得脚本或 CI 里的 `claude -p` 尤其容易被忽略，因为运行时连信任提示都没有。用 Codex 时，我会留意回车会选中哪一项。

## 打开陌生 repo 前，我会先做这几件事

```mermaid
flowchart TD
  A[克隆陌生仓库] --> B[搜索并检查配置]
  B --> C{这些配置可信吗？}
  C -->|是| D[信任并打开]
  C -->|否| F[暂不信任项目]
  F --> G[跳过 Claude 项目配置]
  F --> H[改用隔离环境]
  class D pass
```

我会从仓库根目录开始查。Datadog 给出的搜索命令也会查找 VS Code 和 devcontainer 的自动执行配置。

```bash
rg -n --hidden -g '.claude/**' -g '.mcp.json' -g '.codex/**' -g '.vscode/**' -g '*.code-workspace' -g '.devcontainer/**' -g '!.claude/worktrees/**' '\b(hooks?|mcpServers|mcp_servers|command|args|cwd|env|env_vars|PATH|BASH_ENV|NODE_OPTIONS|PYTHONPATH|sitecustomize|LD_PRELOAD|DYLD_[A-Z_]+|envFile|runOn|folderOpen|initializeCommand|postCreateCommand|postStartCommand)\b' .
```

Datadog 把搜索结果当作排查线索。我试了这条命令，发现它漏掉了 `.claude/settings.json` 里的 `apiKeyHelper`。我还会直接查看配置文件和里面引用的脚本。

- 在 Claude Code 的信任对话框里选 `No, exit`。需要用非交互模式时，就用前面跳过项目配置的命令。
- 在 Codex 的信任提示里选 `Back to Agent Command Center`。先检查 `.codex/config.toml` 中的 MCP 服务配置，再决定是否信任。
- 用前面的 `jq` 命令查看信任记录，留意 `~/Downloads` 这类用来存放下载文件的上级目录。
- 如果必须让 agent 执行仓库里的命令，就换到没有 SSH 密钥和 token 的环境，例如一次性容器或单独的系统账号。

Datadog 把信任一个项目比作运行它的安装脚本。如果连安装脚本都不敢在这台机器上跑，我就不会在这里信任这个项目。

## 延伸阅读

- Codex MCP 和 Claude Code `PATH` 的实验。[Datadog Security Labs 原始研究](https://securitylabs.datadoghq.com/articles/coding-agent-project-trust-code-execution-before-first-prompt/)
- Claude Code 在确认信任前会读取哪些配置。[What runs before you trust a folder](https://code.claude.com/docs/en/permissions)
- 《[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)》
- 《[Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)》
- 《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》
- 《[Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)》
- 《[Codex CLI 完整教程：沙箱、审批、rules、codex exec](/posts/codex-cli-complete-guide/)》
- 《[Codex 和 Claude Code 对比实测：修同一个 bug 的耗时和额度](/posts/claude-code-vs-codex-hands-on-comparison/)》
