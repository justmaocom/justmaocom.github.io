---
title: "npx skills add 教程：装进 Claude Code、Codex 前先审查"
description: "用 npx skills add 把同一份 Agent Skill 装给 Claude Code、Codex、Cursor。实测 1.10.0：文件放在哪、在 agent 里为什么会全装、安装前看什么，以及怎么用 skills-lock.json 锁定版本。"
date: 2026-12-03 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, claude-code, codex, cursor, supply-chain-security, skills-cli]
media_subpath: /assets/img/posts/npx-skills-add-install-review/
image:
  path: cover.zh-CN.webp
  alt: "装 skill 前先读 SKILL.md、用 lock 文件锁版本，同一份可给三个 agent 共用。"
mermaid: true
---

用 `npx skills add`，一条命令就能把同一份 Agent Skill 装到 Claude Code、Codex 和 Cursor 里。我让 Claude Code 执行这条命令时，CLI 跳过了确认，连评估结果提示要先审查的 skill 也装上了。安装前先读 `SKILL.md` 和随附的文件，再指定要装哪个 skill、给哪些 agent 用。

> 我用 skills 1.10.0（2026 年 12 月 2 日发布）做了测试，核对日期为 2026 年 12 月 3 日。这个版本需要 Node.js 22.20 或更高版本，其他版本的命令和输出可能不同。
{: .prompt-info }

## Vercel 的 `skills` CLI 支持近 80 个 agent

[vercel-labs/skills](https://github.com/vercel-labs/skills) 是 Vercel Labs 以 MIT 许可证发布的 CLI，npm 包名是 `skills`。它从 Git 仓库（比如 GitHub 或 GitLab 仓库）或本地目录查找 skill，再放到 agent 会读取的目录里。

每个 skill 都有一份 `SKILL.md`，告诉 agent 什么时候用、具体怎么做。写法见《[自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)》。

Vercel 在 [1.10.0 版的 README](https://github.com/vercel-labs/skills/blob/v1.10.0/README.md) 里列出了支持的 agent，OpenCode 也在名单上。公开的 skill 可以在 [skills.sh](https://skills.sh) 搜索。

搜索时别只看名次和安装量。2026 年 12 月 21 日，安装量很不自然的恶意 skill 登上了榜首，用的还是官方 skill 的名称。手法和检查方式见《[skills.sh 榜首是恶意 skill：LeaderboardCoup 手法与自查脚本](/posts/skills-sh-leaderboardcoup-check/)》。

| 命令 | 做什么 |
| --- | --- |
| `add <来源> --list` | 列出来源里有哪些 skill，不安装 |
| `use <来源>@<skill>` | 打印要交给 agent 的提示词，不安装 |
| `add <来源> --skill <skill> -a <agent>` | 选择要安装的 skill 和安装目标 |
| `list` | 列出已安装的 skill，并将项目内的 skill 与 `skills-lock.json` 比对 |
| `check` | 检查上游是否有更新，以及项目内的 skill 是否被修改 |
| `install` | 按 `skills-lock.json` 恢复 skill |
| `remove` | 移除 skill |

在 CI（每次推送后自动运行的检查）和团队脚本中，我会把命令里的 `npx skills` 换成 `npx skills@1.10.0`，固定 CLI 的版本。

## 安装前先用 `--list` 看来源里有哪些 skill

我用 Vercel 的 [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills) 举例，先在项目根目录列出可用的 skill。

```bash
npx skills add vercel-labs/agent-skills --list
```

这次一共列出 9 个 skill 的名称和简介，项目里没有新增 skill 文件。下面是其中两个。

```text
◇  Found 9 skills
│
◇  Available Skills
│
│    web-design-guidelines
│
│      Review UI code for Web Interface Guidelines compliance. Use when asked to "review my UI", ...
│
│    writing-guidelines
│
│      Review docs/prose for Writing Guidelines compliance. Use when asked to "review my docs", ...
│
└  Use --skill <name> to install specific skills
```
{: .nolineno }

简介里能看到 skill 大致用来做什么。想弄清楚 agent 会执行哪些操作，还得看 `SKILL.md` 和里面提到的文件。

## 读 `SKILL.md`，看 agent 会执行哪些命令

我会先在 GitHub 打开 skill 所在的目录，比如 `skills/writing-guidelines/`。想看 CLI 会给 agent 什么样的提示词，可以用 `use` 打印出来。

```bash
npx skills use vercel-labs/agent-skills@writing-guidelines | less
```

我执行后确认，项目里没有多出任何 skill。只想审查内容时，别加 `--agent`，这个选项会让 CLI 启动 agent 并把生成的提示词交给它。

agent 按 skill 的指示操作时，用的是它当前已有的权限。我一般先看这几处。

- 让 agent 执行的命令，以及随附的脚本，例如 `scripts/` 或 `.sh` 文件。
- 哪些步骤会在运行时从网上下载内容，并把下载的内容当作指示。
- agent 会读写哪些文件，需要哪些凭据或环境变量。

同一个仓库里的 `web-design-guidelines` 把检查规则打包在 skill 里，`writing-guidelines` 则会在每次审查时重新下载规则。

| | `web-design-guidelines` | `writing-guidelines` |
| --- | --- | --- |
| 规则从哪来 | 随 skill 附带的 `references/command.md` | 每次运行用 WebFetch 抓 GitHub `main` 分支上的 `command.md` |
| 怎样固定规则版本 | 附上上游 commit 和 SHA-256（内容哈希），并要求使用随附的文件 | 每次读取当时的 `main` |
| 12 月 3 日的 Snyk 评估 | Low Risk | Med Risk，2 个问题 |

`writing-guidelines` 的 `SKILL.md` 写着“Fetch fresh guidelines before each review”。只要 GitHub 上的 `command.md` 改了，你这边即使没重新安装，agent 下次也会用到新规则。

Snyk 在 Vercel 的这个 skill 上发现了两个问题。

- 第三方内容可能带来间接提示注入（prompt injection，把指令藏在 agent 会读到的内容里）。
- skill 没有固定外部规则的版本，安装的文件里也就无从核对下次会读到什么。

我把这类评估当成审查线索。结果也会变，我在 12 月 22 日再看，skills.sh 上 `writing-guidelines` 的 Snyk 结果已经变成 Fail。

后面会用到的 `skills-lock.json` 可以固定 `writing-guidelines` 的版本，锁住的也只是安装到项目里的文件。

## 指定 `--skill` 和 `-a`，一份 skill 装给三个 agent

我看完后选了 `web-design-guidelines`。命令里用 `--skill` 指定名称，再用 `-a` 列出安装目标。

```bash
npx skills add vercel-labs/agent-skills --skill web-design-guidelines -a claude-code -a codex -a cursor
```

在终端执行这条命令，CLI 会先问你要装到 Project（项目级）还是 Global（全局）。选好后，再选 Symlink（符号链接，指向另一个路径）或 Copy（复制文件），默认选 Symlink。

我选的是 Project 和 Symlink。看过安装摘要和安全评级后，CLI 会问“Proceed with installation?”，这次默认是 Yes。下面是我运行时的摘要和评级，路径已缩短。

```text
◇  Installation Summary
│  ./.agents/skills/web-design-guidelines
│    universal: Codex, Cursor
│    symlink → Claude Code
│
◇  Security Risk Assessments
│                         Gen     Socket     Snyk
│  web-design-guidelines  Safe    0 alerts   Low Risk
│
└  Done!  Review skills before use; they run with full agent permissions.
```
{: .nolineno }

安装完成后，CLI 又问了一次是否要另外安装 `find-skills`，默认是 Yes。

![安装完成后，CLI 问要不要另外安装 find-skills，默认选在 Yes](find-skills-prompt.webp){: w="921" h="522" }
_CLI 只会询问一次是否加装 `find-skills`。_

我按下 Enter，CLI 就把 `find-skills` 装到 `~/.agents/skills/`，同时在 `~/.claude/skills/` 下建了全局链接。Snyk 将它评为 Med Risk，但 CLI 没有再要求确认。不需要的话，在第一次提示时就选 No。

## 文件放在共享目录，Claude Code 通过链接读取

回到刚才装的 `web-design-guidelines`。我查看了项目里的两个 skill 目录，一共只有一份实际文件。

```bash
ls -la .claude/skills .agents/skills
```

```text
.agents/skills:
drwxr-xr-x  web-design-guidelines

.claude/skills:
lrwxr-xr-x  web-design-guidelines -> ../../.agents/skills/web-design-guidelines
```
{: .nolineno }

```mermaid
flowchart LR
  A["vercel-labs/agent-skills"] --> B[".agents/skills/"]
  B --> C["Codex、Cursor 直接读"]
  B -->|symlink| D[".claude/skills/"]
  D --> E["Claude Code 读"]
  A --> F["skills-lock.json"]
```

Codex 和 Cursor 都能直接读取 `.agents/skills/`，CLI 把这类 agent 归为 `universal`。`.claude/skills/` 下的符号链接用相对路径指向同一份文件。

| Agent | 项目范围（默认） | 全局范围（`-g`） |
| --- | --- | --- |
| Claude Code | `.claude/skills/`（符号链接） | `~/.claude/skills/`（符号链接） |
| Codex | `.agents/skills/` | `~/.agents/skills/` |
| Cursor | `.agents/skills/` | `~/.agents/skills/` |

我也测试了这三个 agent 的全局安装。CLI 把 skill 放到 `~/.agents/skills/`，再从 `~/.claude/skills/` 建立链接。

Vercel 的 [agent 对照表](https://github.com/vercel-labs/skills/blob/main/docs/agents.md)把 Cursor 的全局路径写成 `~/.cursor/skills/`，但我测试的 1.10.0 没有创建这个目录。Cursor 也会读取 `~/.agents/skills/`，写稿时的 [Cursor 文档](https://cursor.com/docs/context/skills)和 [Cursor 团队在论坛上的回复](https://forum.cursor.com/t/skills-in-agents-skills-are-not-loaded-by-the-cli/155358/11)都提到了这个路径。

其他 agent 只要读取 `.agents/skills/`，也能发现这份 skill。我执行 `npx skills list` 时，列表里就多了 Gemini CLI 等安装时没指定的 agent。

```text
Agents: Antigravity CLI, Claude Code, Codex, Cursor, Gemini CLI +1 more
```
{: .nolineno }

我改用 `-a claude-code`，只安装到 Claude Code。这次 CLI 直接把文件放到 `.claude/skills/<skill>`，`.agents/skills/` 是空的。

环境不支持符号链接时，可以加 `--copy`。我用前面安装到三个 agent 的命令又试了一次，`.claude/skills/<skill>` 成了普通目录，CLI 把文件复制到了各个目标目录。

## 在 agent 里执行会跳过确认

我让 Claude Code 执行 `npx skills add`，CLI 一开始就打印了这行。

```text
●   claude-code_2-1-335_agent  Agent detected — installing non-interactively
```
{: .nolineno }

CLI 检测到 agent 后，就像带了 `-y` 一样，会跳过终端里的选择和确认。我交给 Claude Code 的命令只写了来源。

```bash
npx skills add vercel-labs/agent-skills
```

CLI 把 9 个 skill 全部装进 `.agents/skills/`，又给 Claude Code 建了链接。安装摘要里列出了 20 个能读取共享目录的 agent。

```text
universal: Amp, Cline, Codex, Cursor, Deep Agents +15 more
```
{: .nolineno }

其中 4 个 skill 出现在“Review before installing”列表里，CLI 仍然把它们装上了。

```mermaid
flowchart TD
  A["npx skills add 来源"] --> B{跳过确认？}
  B -->|否| C[逐项询问再确认]
  B -->|"是（-y 或在 agent 里）"| D{"有 --skill？"}
  D -->|否| E[来源里的 skill 全装]
  D -->|是| F{"有 -a？"}
  F -->|否| G[由 CLI 选安装目标]
  F -->|是| H[按指定目标安装]
  class C,H pass
  class E fail
```

请 agent 代装，或者在终端里用 `-y` 时，把 `--skill` 和 `-a` 都写全，免得 CLI 替你选。

## 安全评级会阻止安装吗？

> **2026 年 12 月 22 日更新**：下面是 1.10.0 的结果。根据 [1.12.1 的发布说明](https://github.com/vercel-labs/skills/releases/tag/v1.12.1)，在 agent 里或没有终端交互时，评为 `CRITICAL` 的 skill 会被拦下，中、高风险只警告。加上 `-y` 或 `--bypass-audit` 会跳过这道检查，用 `skills install` 从 lock 文件恢复时也不审查。
{: .prompt-info }

在这次测试中，风险标记只影响确认时的默认选项。跳过确认后，CLI 仍会安装。评级来自 skills.sh，汇总了 Gen Agent Trust Hub、Socket 和 Snyk 的结果。

- 我在终端里试着安装 Snyk 评为 Med Risk 的 `writing-guidelines`。确认提示默认选 No，按下 Enter 就取消了安装。
- 我阻断 CLI 到 skills.sh 的连接后又试了一次。取不到评级时，CLI 省略了评级表，安装确认也恢复为默认选 Yes。
- 从源代码看，CLI 只会查询经 GitHub 确认为公开的仓库，私有仓库和其他 Git 服务都不在查询范围内。我用本地目录和 `file://` 的本地 Git 仓库试过，两次都没有评级表。

![在终端安装 writing-guidelines：Snyk 标为 Med Risk，确认问题默认选在 No](flagged-skill-confirm.webp){: w="1008" h="774" }
_有风险标记时，评级表下会出现“Review before installing”。_

点 Review 链接可以查看评估内容和日期。Snyk 在 2026 年 6 月 12 日的评估中指出，`writing-guidelines` 每次使用都会从 GitHub 下载规则。

根据[官方说明](https://github.com/vercel-labs/skills/blob/main/docs/troubleshooting.md#telemetry)，CLI 默认会发送匿名使用数据，包括公开 GitHub 仓库和 skill 的名称。其他类型的远程来源也可能发送名称。设置 `DISABLE_TELEMETRY=1` 或 `DO_NOT_TRACK=1` 时，安全评级查询也会一并关闭。我在 1.12.1 试过，关掉遥测后加上 `--audit`，CLI 还是会查评级。

```bash
DO_NOT_TRACK=1 npx skills add vercel-labs/agent-skills --skill writing-guidelines -a codex
```

我执行了上面的命令，输出里的评级表确实消失了。安装公司内部 Git 服务上的 skill 时，我会关掉遥测，再自己读 `SKILL.md`。

## 用 `skills-lock.json` 锁定版本，`check` 找出被改过的 skill

把 skill 安装到项目中时，CLI 会将来源和版本写入 `skills-lock.json`。我用 `@` 加完整的 commit 哈希来指定版本，也可以在 `@` 后面填 Git tag。

```bash
npx skills add vercel-labs/agent-skills@5a37a6329fbad3666c3207392a6a7c0110e92efb --skill web-design-guidelines -a claude-code -a codex
```

```json
{
  "skills": {
    "web-design-guidelines": {
      "commit": "5a37a6329fbad3666c3207392a6a7c0110e92efb",
      "computedHash": "5994e4cfd86144903d2ba750f862b9e36af15e3297aac983679e347b99f6cb71",
      "ref": "5a37a6329fbad3666c3207392a6a7c0110e92efb",
      "skillPath": "skills/web-design-guidelines/SKILL.md",
      "source": "vercel-labs/agent-skills",
      "sourceType": "github"
    }
  },
  "version": 2
}
```
{: file="skills-lock.json" }

`commit` 记录 CLI 安装的上游 commit，`computedHash` 用于核对 `.agents/skills/<skill>` 里的文件内容。`ref` 记录通过 `@` 指定的版本。省略 `@` 时，锁文件仍会记录 `commit`。

提交 `skills-lock.json` 后，团队成员或 CI 就能用它恢复同一版本的 skill。

```bash
npx skills install --frozen-lockfile
```

我删掉测试项目里的 `.agents/` 和 `.claude/` 再执行还原。CLI 按照锁文件中的 commit 下载了文件，并重新创建了 Claude Code 的链接。

接着我用空的主目录模拟一个新环境，CLI 只恢复了 `.agents/skills/`。我创建一个空的 `~/.claude` 再试，CLI 就识别出了 Claude Code，并在 `.claude/skills/` 下建立了链接。

CI 环境通常没有 `~/.claude`。如果流程需要 Claude Code 的链接，就在还原时显式指定 `-a claude-code`。

```bash
npx skills install --frozen-lockfile -a claude-code
```

我在模拟的新环境里试了这条命令，CLI 在 `.claude/skills/` 里补上了链接。

`--frozen-lockfile` 会核对下载内容的哈希。我把 `computedHash` 改成一串 0，CLI 拒绝还原。

```text
■  Failed to restore web-design-guidelines from vercel-labs/agent-skills/…: Cannot install with --frozen-lockfile because skills-lock.json is not up to date:
│    web-design-guidelines has changed since skills-lock.json was written
│  Run again with --no-frozen-lockfile to update it.
```
{: .nolineno }

CLI 返回 1（exit code，也就是命令结束时返回的状态码）。它没有改写锁文件，也没有创建那两个 skill 目录。

只设置 `CI=true` 也会启用同样的检查。我去掉 `--frozen-lockfile` 和 `CI=true` 再试，CLI 正常安装了 skill，并用下载内容的哈希更新了锁文件。

安装完成后，可以用 `check` 看项目里的文件有没有被改过。我拿前面没用 `@` 安装的 skill 做了测试。

```bash
npx skills check
echo $?
```

刚装好时，`check` 输出“All project skills are up to date”，返回 0。我在 `SKILL.md` 末尾加了一行，再执行一次。

```text
✓ All project skills are up to date
✎ web-design-guidelines has local changes

1 skill(s) differ from skills-lock.json; run npx skills install --force to restore them
```
{: .nolineno }

这次返回 1。`npx skills list` 也把这份 skill 标为“modified (differs from the lock)”。

本地文件的比对只适用于项目级安装。我在全局安装的 `SKILL.md` 末尾加了一行，`check` 和 `check -g` 都输出“All global skills are up to date”，返回 0。

对于没固定版本的 skill，上游有更新时，`check` 也会返回 1。我装了 11 月 9 日的旧 commit，再去掉锁文件里的 `ref`，模拟安装后才有上游更新的情况。这时 `check` 打印了版本差异的链接。

```text
↑ web-design-guidelines has an update
  Repository changes: https://github.com/vercel-labs/agent-skills/compare/f766b64a952cd9bd5595c8d00f56cdb5c0b61ae2..5a37a6329fbad3666c3207392a6a7c0110e92efb

1 skill(s) can be updated; run npx skills update to install
```
{: .nolineno }

如果 CI 执行了 `check`，检测到上游更新也会让检查失败。我把它当成提醒，先打开链接看改动，再决定要不要更新。

```bash
npx skills update web-design-guidelines
```

我保留 `ref`，用同一个旧 commit 再测了一次。`check` 输出“All project skills are up to date”，返回 0。要是固定到了某个 commit，就得自己看看上游有没有发布新版本。

## `remove` 会删除 skill 文件和链接

```bash
npx skills remove web-design-guidelines
```

命令执行后，`.agents/skills/` 里的 skill 文件和 `.claude/skills/` 里的链接都删掉了。CLI 把 `skills-lock.json` 更新成了 `{"skills": {}, "version": 2}`。

`npx skills remove --all` 只会删除锁文件中记录的 skill。另一次测试中，我在两个目录里各放了一份手写的 `my-notes`。CLI 删掉了 `web-design-guidelines`，并提示已跳过 `my-notes`。

```text
▲  [SKILLS_REMOVE_UNTRACKED_SKIPPED] Skipped 1 untracked skill(s) not recorded in the lock file: my-notes
│  ╰▶ fix: Remove them by name, e.g. skills remove <name>
```
{: .nolineno }

换成 plugin，卸载后留下的东西可能更多。例如我实测 [claude-mem](/posts/claude-mem-install-privacy/) 时，它的数据库就没有被删掉，还留在 `~/.claude-mem`。

## 把审过的版本留在项目里

给团队安装 skill 时，我会指定自己读过的 commit，再把 `skills-lock.json` 和项目代码一起提交。如果 skill 要执行脚本或读取凭据，我会再对照《[装了第三方 skill 和 MCP 之后，你的 Coding Agent 多了哪些破口？](/posts/coding-agent-supply-chain-permission-risks/)》里的检查清单。

## 延伸阅读

- 《[skills.sh 榜首是恶意 skill：LeaderboardCoup 手法与自查脚本](/posts/skills-sh-leaderboardcoup-check/)》
- skills CLI 的完整命令与选项。[CLI reference](https://github.com/vercel-labs/skills/blob/main/docs/commands.md)
- 《[自己写 Agent Skill：从 SKILL.md 结构到触发测试与维护](/posts/agent-skill-authoring-guide/)》
- 《[SkillEvaluator 教程：发布 skill 前先验证它会不会帮倒忙](/posts/skillevaluator-check-skill-before-publish/)》
- 《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》
- 《[打开陌生 repo 之前：Claude Code 与 Codex 会自动执行哪些项目设置](/posts/claude-code-codex-untrusted-repo/)》
- 《[mattpocock/skills 系列（1）：先设置项目规则，再用 ask-matt 找下一步](/posts/mattpocock-skills-setup-routing-guide/)》
