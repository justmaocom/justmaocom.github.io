---
title: "Cloudflare security-audit 教程：AI 分六阶段找代码漏洞"
description: "Cloudflare 官方的 security-audit skill 让 Claude Code、Codex 分六个阶段审查 repo，疑似漏洞交给另一个 agent 验证。从安装、审查小目录，讲到 confirmed 等三种判定怎么读。"
date: 2026-12-02 14:00:00 +0800
categories: [信息安全, 代码安全]
tags: [cloudflare-security-audit, cloudflare, agent-skills, application-security, vulnerability-scanning, claude-code]
media_subpath: /assets/img/posts/cloudflare-security-audit-skill/
image:
  path: cover.zh-CN.webp
  alt: "找到漏洞的 agent 不能自己验证，每个疑点最后分成三种结论。"
mermaid: true
---

Cloudflare 的 security-audit 可以让 Claude Code 或 Codex 审查自己的代码。这个 agent skill 包含操作说明和辅助脚本，完整审计分为六个阶段。每条疑似漏洞都交给另一个 agent 核实，报告会分别列出已确认的漏洞和证据还不充分的线索。

> 2026-12-02 核对了 [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill) 的 [commit `c1c8a8c`](https://github.com/cloudflare/security-audit-skill/tree/c1c8a8c1471069fb0e188eeaff69b8e8db6564a8)（2026-09-15，台北时间）。安装示例使用 skills CLI 1.9.1，具体流程以安装后的 `SKILL.md` 为准。
{: .prompt-info }

## 公开版 skill 一次只审计一个仓库

Cloudflare 按 MIT 许可证公开了 security-audit。README 提到，Cloudflare 一开始用它检查单个代码仓库，后来才在此基础上做出了可以跨仓库检查的内部系统。

这个 skill 使用现有 agent 的模型和额度。按 README 的要求，agent 要能调用工具，也要能把任务同时分给多个子 agent。两个检查输出格式的脚本需要 Node.js。

如果你用过 OpenAI 的 `cs scan`，它是独立的命令行工具，有自己的安装方式和扫描报告。具体可参照 [Codex Security 教程](/posts/codex-security-cs-scan-repo/)。

按 `SKILL.md` 的约定，审计以阅读源代码为主，验证只在本地进行，已部署的服务不在范围内。我会把报告当作代码审查结果，正式的渗透测试需要另行安排。

## 六个阶段分别由谁负责？

根据 `SKILL.md` 的写入隔离（Write isolation）规则，主 agent 负责协调流程，共享文件也统一由它写入。子 agent 分别检查代码、核实线索。图中的三条分支对应第一次验证的三种判定。

```mermaid
flowchart TD
  A[侦察与覆盖表] --> B[分区找漏洞]
  B --> C[另派 agent 验证]
  C --> D{验证结果}
  D --> E[confirmed]
  D --> F[needs_validation]
  D --> G[rejected]
  E & F & G --> H[写入 findings.json]
  H --> I[新 agent 再验证]
  I --> J[生成报告]
```

覆盖表 `coverage-ledger.json` 记录待审查的单元和各自的进度。第一阶段先梳理代码结构、接收输入的位置和信任边界，也就是不同权限之间的分界。检查覆盖范围时，会看覆盖表是否漏掉了入口或代码路径。

第一次验证是为了判断线索能否成立。第二次回到 `findings.json` 里的记录，核对源码位置和证据，确保报告里的结论有据可查。

## 沙箱条件不齐，就只读源代码

按 `SKILL.md` 的规定，构建项目、运行测试或执行被审查的代码，都需要由操作系统强制隔离的沙箱。沙箱必须满足以下条件。

- 禁止访问外部网络。
- 从空白环境开始，只传入明确允许的环境变量。
- 代码和工具链保持只读，程序只能写入指定的临时目录。
- 限制 CPU、内存、进程数、文件大小、磁盘用量和运行时间。

有一项做不到，审计就只读源代码。必须运行程序才能确认的线索会列入 `needs_validation`，并标明缺了哪项条件。

我认为普通的开发环境很难同时满足这些要求。即便只读代码，我也建议限制 agent 访问 SSH 密钥和 token。具体设置见 [Claude Code 沙箱教程](/posts/claude-code-sandbox-setup/)。

打开不熟悉的仓库时，项目配置可能在审计开始前就触发命令。哪些配置会生效，可参照[打开陌生仓库之前](/posts/claude-code-codex-untrusted-repo/)。

按 `SKILL.md` 的说明，审查单元和待验证线索越多，用量就越大。我建议第一次找个自己熟悉的小仓库或子目录。了解代码是怎么运行的，看报告时更容易判断证据够不够。

报告默认保存在仓库外。里面会写明漏洞位置和复现信息，分享前先确认接收方有权查看。

## 步骤 1　安装后查看锁定文件里的 commit

`skills` 是安装 Agent Skills 格式的命令行工具。我固定 CLI 版本、指定 agent，并用 `DISABLE_TELEMETRY=1` 关掉它的使用统计。在要审的项目根目录，装给 Claude Code：

```bash
DISABLE_TELEMETRY=1 npx -y skills@1.9.1 add cloudflare/security-audit-skill --skill security-audit --agent claude-code -y
```
{: .nolineno }

装给 Codex，就把 agent 换成 `codex`：

```bash
DISABLE_TELEMETRY=1 npx -y skills@1.9.1 add cloudflare/security-audit-skill --skill security-audit --agent codex -y
```
{: .nolineno }

我在空项目中试过给两种 agent 安装。Claude Code 的 skill 在 `.claude/skills/security-audit`。Codex 的在 `.agents/skills/security-audit`。

两次安装都会在项目根目录生成 `skills-lock.json`。下面节录其中 security-audit 对应的字段。

```json
{
  "source": "cloudflare/security-audit-skill",
  "commit": "c1c8a8c1471069fb0e188eeaff69b8e8db6564a8",
  "skillPath": "skills/security-audit/SKILL.md"
}
```
{: .nolineno }

`commit` 记录实际安装的版本，可以和开头标注的版本对照。

项目级安装会把 skill 目录和 `skills-lock.json` 留在仓库里。README 也说明了用户级安装方式。

skills CLI 会提醒你，skill 可以使用 agent 已有的权限。使用前可以先看看里面有哪些文件。

我检查过这个 commit，能执行的文件只有两个校验脚本和相应的测试。其他文件是说明文档、许可证，以及定义报告格式的 JSON schema。

脚本只用了 Node.js 内置的 `fs`、`path` 和 `util`。检查第三方工具权限时，可参考[装了第三方 skill 和 MCP 之后](/posts/coding-agent-supply-chain-permission-risks/)。

卸载命令会删除各个 agent 目录下的副本，并更新 `skills-lock.json`。

```bash
DISABLE_TELEMETRY=1 npx -y skills@1.9.1 remove security-audit -y
```
{: .nolineno }

## 步骤 2　分清指导模式和完整审计

按 `SKILL.md` 的说明，普通的安全问答和针对特定代码的审查走指导模式。完整审计会生成报告文件。请求的意思不明确时，agent 会先确认你需要哪种模式。

| 请求内容 | 模式 | 是否生成报告 |
| --- | --- | --- |
| 询问某段代码是否安全，或排查已知问题 | 指导模式 | 否 |
| 要求完整审查或交付报告 | 完整审计 | 是 |

README 给了三个示例，分别指定审计范围或报告保存位置。

```text
security audit this codebase
find security vulnerabilities in ./src
do a security review, output to ~/audits/my-project
```
{: .nolineno }

`SKILL.md` 把完整审计分为三种档位（profile）。主要区别在于覆盖范围和复查的程度。

| 档位 | 报告中的覆盖情况 |
| --- | --- |
| `quick` | 只查一轮，覆盖范围有限 |
| `standard`（默认） | 多轮检查覆盖情况，报告会列出遗漏 |
| `deep` | 审查单元划得更细，上次审计已查过且源码未变的单元还会再独立查一遍 |

审计范围可能只包括一个目录、一个子系统，或者两个 commit 之间的改动。

预算是可选的，可以由你指定，目标较大时主 agent 也可能主动提议。预算按 agent 的调用次数计算，用完时，审计可能还没完成。

默认的报告目录为 `~/security-audit-skill/<repo-name>/run-<N>`，其中 `N` 是下一个可用编号。报告要输出到仓库里，得由用户指定一个已被版本控制完整忽略的目录。

## 步骤 3　读报告先看审计覆盖了哪些代码

我看 `REPORT.md` 时，会先翻开头的审计范围和末尾的覆盖统计。弄清楚查过哪些代码、还有哪些没查之后，再看漏洞清单。没有 `confirmed` 记录，只能说明这次审计没能确认任何漏洞。

| 文件 | 内容 |
| --- | --- |
| `REPORT.md` | 总报告，包括审计范围、安全概况、发现的问题、加固建议和覆盖统计 |
| `FINDINGS-DETAIL.md` | 严重程度为 `medium` 及以上的已确认漏洞，附源码追踪和复现记录 |
| `NEEDS-VALIDATION.md` | 每条线索还缺什么证据，以及怎么核实 |
| `findings.json` | 三种判定的结构化记录，供程序读取 |
| `coverage-ledger.json` | 各审查单元的进度和状态 |
| `architecture.md` | 代码架构和信任边界 |
| `run-metadata.json` | 审计范围、档位、预算和 commit |

三种判定说明证据查到了哪一步。

| 判定 | 依据 | 是否标注严重程度 |
| --- | --- | --- |
| `confirmed` | 有完整的源码追踪，也在本地观察到了具体结果 | 是 |
| `needs_validation` | 源码显示可能有问题，但缺少关键事实 | 否 |
| `rejected` | 线索已被验证结果推翻 | 否 |

按 `SKILL.md` 的说明，`needs_validation` 可能缺的是实际部署配置，或代理服务器的具体行为。补齐证据之后，才能确认是否构成漏洞。报告会说明缺了什么，供系统负责人核对配置，或在隔离的本地环境中验证。

`rejected` 会留在 `findings.json`，方便下一次审计识别已经推翻的线索。有了新证据，相关代码仍可重新检查。

漏洞确认后，严重程度以证据表明的影响为上限。按 `SKILL.md` 的定义，如果未经身份验证的攻击者可以执行代码、访问整个数据存储，或接管任意账号，就属于 `critical`。

`REPORT.md` 会写清每个已确认漏洞的影响、代码需要满足的安全条件和改动范围最小的修复办法。加固建议单独列出，也会提到代码里已有的防护。实际修改由维护者完成。

## 修好以后，再补查上次漏掉的部分

修复后先加一个回归测试，让同样的问题再出现时能被测试发现。接下来我会看上一次的覆盖表，找出哪些部分值得补查。

README 提到，再次审计会参考之前的覆盖表和 `findings.json`。Cloudflare 在自己的测试中发现，单次审计找出的漏洞大约占多次合计的一半。

按 `SKILL.md` 的要求，之前的 `confirmed` 记录仍需重新核对。如果相关代码有改动，要用现在的代码重查原来的证据。

## 延伸阅读

- [cloudflare/security-audit-skill](https://github.com/cloudflare/security-audit-skill)：源代码、README 与 SKILL.md。
- [Build your own vulnerability harness](https://blog.cloudflare.com/build-your-own-vulnerability-harness/)：Cloudflare 说明这个 skill 怎么演变成内部的漏洞扫描系统。
- [Codex Security 教程：用 cs scan 扫描自己的 repo](/posts/codex-security-cs-scan-repo/)：用 OpenAI 的命令行工具扫描 repo。
- [Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)：让 agent 执行的命令碰不到密钥与 token。
- [打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)：审别人的 repo 前先看这篇。
- [装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)：安装第三方 skill 前的检查清单。
- [OWASP Agentic Top 10 检查表：AI 工作流十项风险与修复方法](/posts/owasp-agentic-top-10-ai-workflow-checklist/)：给 coding agent、MCP 与 CI 做十题自查。
- [自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)：看懂 skill 由哪些文件组成。
