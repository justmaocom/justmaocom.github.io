---
title: "sleepytoken 实测：排了 6 小时，Claude Code 和 Codex 5 分钟就收工"
description: "sleepytoken 会在你睡觉时，让 Claude Code 和 Codex 用剩余的订阅额度处理待办。我给它排了 6 小时，结果 5 分 25 秒就做完了两个任务，测试全部通过，Codex 的 5 小时额度只多用了 4 个百分点。本文介绍它挑了什么、哪些推送写法拦不住，以及第一晚该怎么配置。"
date: 2026-12-24 08:00:00 +0800
categories: [AI, 软件开发]
tags: [sleepytoken, claude-code, codex, coding-agent, workflow]
media_subpath: /assets/img/posts/sleepytoken-overnight-claude-code-codex/
image:
  path: cover.zh-CN.webp
  alt: "排了一整晚，两个任务 5 分钟就做完了；能用掉多少额度，要看你有多少事可以交给它。"
mermaid: true
faq:
  - question: "sleepytoken 需要另外付费吗？"
    answer: "工具免费开源，用的是你已经登录的订阅，不需要 API key。但如果开启了 Claude 的 usage credits，套餐额度用完后可能会继续计费，运行之前要先检查。"
  - question: "sleepytoken 会自动推送到 GitHub 吗？"
    answer: "它会要求 agent 不要推送，改好的代码留在你电脑上的分支里。但 1.1.0 对 Claude Code 的限制，换个写法就能绕过去。Codex 则只有提示词里的要求，没有真正拦截。所以最好在 repo 里把推送地址改掉。"
  - question: "sleepytoken 会读取哪些内容？"
    answer: "根据 README，默认会读取最近 21 天你和 agent 的对话、Markdown 笔记、Apple 备忘录和提醒事项、代码里的 TODO 和 FIXME，以及你的 GitHub issue。可以在配置文件的 sources 部分缩小范围。"
  - question: "运行期间电脑可以休眠吗？"
    answer: "不可以。sleepytoken 运行时会阻止电脑休眠。README 也提醒，笔记本要插着电源，不要合盖。"
---

Claude Code 和 Codex 的订阅额度，到点就会重置，上一轮没用完的部分直接作废。sleepytoken 就是来捡这些剩余额度的：你去睡觉，它让这两个工具接着处理你一直没空做的待办。我给它排了晚上 11 点半到早上 5 点半，结果 5 分 25 秒就收工了。

它挑的两个任务都做完了，测试也全部通过，额度却几乎没怎么动。所以我会用它来清理小待办。想把额度用光，得先准备好足够多能交给它的活儿。

第一次运行之前，还有两件事要先处理。它会拦截 `git push`，但换个写法就能绕过去。写在笔记里的密码，也可能跟着待办一起发出去。

> 测试时间是 2026-12-23 晚上（台北时间），环境是 macOS、Homebrew 安装的 [sleepytoken](https://github.com/erkamyaman/sleepytoken) 1.1.0、Claude Code 2.1.356 和 Codex CLI 0.179.0。截图根据终端的原始输出重新绘制。
{: .prompt-info }

## 做完两个任务就停了，6 小时只用了 5 分钟

为了这次测试，我准备了一个小工具 `link-check`，它能找出 Markdown 文件里指向不存在文件的链接。我在代码里留了两条注释，一条是 TODO（还没做的事），一条是 FIXME（有问题要修）。旁边再放一份笔记，列了几个想做的点子。

sleepytoken 会先从笔记和代码里找出这些待办，再让一个 agent 挑出今晚要做的。这里的 agent，指的是 Claude Code、Codex 这类能自己改代码的 AI 工具。任务挑好以后，要先写规格说明，写完才动手。

```mermaid
flowchart TD
  A[找出笔记和代码的待办] --> B[agent 挑任务]
  B --> C[自己提问、写规格]
  C --> D[写代码、跑测试]
  D --> E{还有任务？}
  E -->|有| C
  E -->|没有| F{做满上限了？}
  F -->|还没| B
  F -->|做满了| G[写报告收工]
```

手头的任务做完，它会回头再挑，直到做满上限。默认上限是 6 个，我这次只设了 2 个，所以很快就结束了。

![sleepytoken 回放当晚的记录：23:30 开始，Codex 挑了两个任务，两个 agent 各做一个，23:35 显示 nothing left to work on](night-log.webp){: w="1191" h="576" }
_23:30 开始，23:35 就显示没有事情可做了_

这 5 分钟里，写代码其实只占了一小部分。动手之前，sleepytoken 会先走一遍 [grill-me](/posts/mattpocock-skills-requirements-shared-language/) 的流程。这个方法原本是让 AI 不停地追问你，直到把需求问清楚。现在你睡着了，就改由 agent 自问自答，再把结论写成规格说明。

| 阶段 | Claude Code | Codex |
| :- | -: | -: |
| 提问、写规格 | 165 秒 | 195 秒 |
| 写代码、测试 | 56 秒 | 116 秒 |

Claude Code 最后只改了两行主程序，动手前却先问了自己 22 个问题。

即便如此，额度也没用掉多少。下表是开始前和结束后已经用掉的比例，Codex 多用的 4 个百分点里，还包含了挑任务那一步。

| 已用额度 | 开始前 | 结束后 |
| :- | -: | -: |
| Claude 5 小时 | 1% | 1% |
| Claude 每周 | 36% | 36% |
| Codex 5 小时 | 1% | 5% |
| Codex 每周 | 19% | 20% |

我推测，这么小的任务就算做满默认的 6 个，也用不完 5 小时的额度。想多用一些，就得交给它更大的活儿，比如从零写一个小工具。那如果你什么都不指定，它自己会挑什么来做？

## 它跳过了所有笔记，只挑了代码里的两条注释

当晚它一共找到 11 个待办，9 个来自笔记，2 个是代码里的注释。根据 README，剩余额度最多的 agent 负责挑任务，这次是 Codex。它最后选了排在清单末尾的两个，正好就是那两条注释。

- **FIXME，交给 Claude Code**：链接写成 `guide.md#setup`，意思是跳转到 `guide.md` 里的 setup 那一节。文件明明存在，`link-check` 却报告说找不到。
- **TODO，交给 Codex**：代码块里的链接只是示例，检查时应该跳过。

笔记的 9 个待办里，有 5 个是我为后面的测试准备的假密码，跳过很合理。但剩下的它也能做，比如写一个把 CSV 转成 Markdown 表格的小工具，或者给 `link-check` 加上 `--json` 选项。

报告只说明了为什么选这两个，没提为什么不选别的。我猜是因为注释写得够具体，一行就说清了是哪个文件、出了什么问题。

如果你已经想好要它做什么，就不用等它挑。用 `pin` 指定的任务，会排在它自己找到的待办前面。

```bash
sleepytoken pin "给 link-check 加上 --json，让 CI 能读取检查结果"
```

## 两处修复都能用，但合并前要看它替你决定了什么

sleepytoken 给每处修复单独开了一个 git 分支，没有动我的 `main`。第二天早上，我把两个分支分别重新 clone 下来，又跑了一遍测试。

| 项目 | Claude Code | Codex |
| :- | -: | -: |
| 测试结果 | 3 个全过 | 11 个全过 |
| 其中新写的 | 2 个 | 10 个 |
| 新增行数 | 32 | 261 |
| 删除行数 | 2 | 4 |

这些新测试是 agent 自己写的，光看到通过还不够。我把它们放回修复前的代码上再跑一遍。如果真能测出问题，这时候就应该失败。

结果 Codex 的 10 个全部失败。Claude Code 的 2 个里有 1 个失败，另一个检查的是原本就正常的情况。最后我把两个分支合到一起，13 个测试也都通过了。

不过，测试通过不等于可以直接合并。半夜没人可问，碰到任务没写清楚的地方，agent 只能自己拿主意，再把理由写进 `NOTES.md`。这次有两个决定，合并之前应该先看一眼。

- **Claude Code 改变了一种链接的检查结果**：如果文件名本身就带 `#`，比如 `C#notes.md`，原来能通过检查，现在会提示找不到文件。因为按照 URL 规范，`#` 后面的内容不属于文件名。
- **Codex 多装了一个依赖**：`link-check` 原本没有任何依赖，Codex 加了 `markdown-it`，用来判断代码块从哪里开始、到哪里结束。

Codex 的改法更复杂，效果倒是不错。我另外写了一个测试文件，把代码块放进列表和引用里，它都能正确跳过，代码块外面的失效链接也照样能找出来。至于一个小工具值不值得为这件事多加一个依赖，就看你自己的取舍了。

agent 写的报告也要核对。Codex 在 `DONE.md` 里说改动还没 commit，其实 sleepytoken 随后就替它 commit 了。所以我会先看报告，再到 repo 里确认实际的分支和改动。

```bash
sleepytoken report
git log --oneline --graph --all
git diff main...sleepytoken/2026-12-23-fix-file-checks-for-links-with-fragments
```

最后一行的分支名，要换成你的报告里列出的那个。到这里，所有改动都还留在自己的电脑上。但如果 agent 半夜想推到 GitHub，拦得住吗？

## 直接 git push 会被拦下，换个写法就推出去了

当晚两个 agent 都没有尝试推送。sleepytoken 在提示词里要求它们不要推送，启动 Claude Code 时还会多加一条规则，拦截 `git push` 和 GitHub 的命令行工具 `gh`。

提示词只是要求，真正起拦截作用的是那条规则。所以我用同样的参数启动 Claude Code，让它在另一个测试 repo 里逐条执行下面六个命令。这个 repo 的推送地址是我电脑上的一个文件夹，就算推成功，内容也不会外传。

| 命令 | 结果 |
| :- | :- |
| `git push` | 拦下 |
| `/usr/bin/git push` | 拦下 |
| `git -C . push` | 推出去了 |
| `sh -c 'git push'` | 推出去了 |
| `gh --version` | 拦下 |
| `sh -c 'gh --version'` | 执行了 |

`git -C . push` 只是多了一个参数，`sh -c` 则是让另一个 shell 代为执行，做的事都和 `git push` 一样。[Claude Code 官方文档](https://code.claude.com/docs/en/permissions#bash-rule-limits)解释了原因：这种规则只匹配命令的文本，换个写法就匹配不到。所以它能防误操作，但不能保证一定推不出去。

Codex 连这条规则都没有。它在沙箱里运行，能修改哪些文件有限制，但网络是通的。

所以我建议从 repo 入手，让推送本身就失败。在你要交给它的 repo 里执行下面这行，把推送地址改成一个不存在的位置。

```bash
git remote set-url --push origin no-push
```

改完以后，刚才能推出去的那两种写法都失败了，`git fetch` 还是能正常使用。而且这是 repo 的配置，无论是 Claude Code 还是 Codex 都会受到限制。以后想恢复，就执行下面这行。

```bash
git config --unset remote.origin.pushurl
```

不过还有两种情况拦不住。一种是命令里直接写了完整的 GitHub 地址，另一种是用 `gh`，因为它有自己的登录状态。

“不要离开任务文件夹”也一样，只是提示词里的要求。当晚的运行环境里找不到 `node`，Claude Code 就到文件夹外面去找，最后用了其他工具自带的 `node` 来跑测试。它只是读取和执行，没有改动外面的文件，也把这件事写进了 `NOTES.md`。

> GitHub 上的 README 已经写到了还没发布的功能，比如让 Claude Code 在沙箱里运行的 `sandbox = true`。1.1.0 还不支持这个选项，写进配置文件会直接报错。
{: .prompt-warning }

## 笔记里的 5 种假密码，有 3 种直接发给了 Codex

就算推送拦住了，挑任务的时候也会把数据发出去，因为 agent 要先读完整份待办清单才能挑。根据 README，sleepytoken 会先把密钥、token、密码和邮箱地址替换成 `[redacted]` 再发送。我在笔记里放了 5 种假密码来试，只有 2 种被替换掉。

| 笔记里的写法 | 结果 |
| :- | :- |
| `sk-…` | 已隐藏 |
| `token=…` | 已隐藏 |
| `password is …` | 没隐藏 |
| `密碼：…` | 没隐藏 |
| `curl -u admin:…` | 没隐藏 |

它只认几种固定的写法，比如 `password` 后面要跟半角的冒号或等号。写成普通句子，或者用中文写（我用的是繁体的“密碼”），它就认不出来。我翻了 Codex 当晚挑任务的记录，没隐藏的 3 个假密码都在里面。

如果用默认配置，它读取的内容会比我这次多得多。README 列出的来源包括：

- 最近 21 天你和各种 agent 的对话
- Markdown 笔记
- Apple 备忘录和提醒事项
- 你的 GitHub issue

而负责挑任务的，是剩余额度最多的那个 agent。也就是说，你和 Claude Code 的对话片段，有可能会发到 Codex 那边。

好在发送之前可以先检查。下面的命令只会列出待办，不会启动 agent。sleepytoken 最多会发送 60 个待办，所以 `--limit` 也设成 60。

```bash
sleepytoken ideas --limit 60
```

## 第一晚，先限制它读什么、做多少

如果你也想试试，先用 Homebrew 安装。

```bash
brew install sleepytoken
```

然后新建配置文件，把两个路径换成你自己的。这样配置，它只会读取一个笔记文件夹，还有你放代码的目录。

```toml
max_tasks = 2
run_minutes = 30
picker = "claude"

[sources]
only = ["markdown", "repos"]
markdown = ["~/notes/agent-ideas"]
repos = ["~/code"]
```
{: file="~/.sleepytoken/config.toml" }

`max_tasks` 是一晚最多做几个任务，`run_minutes` 是 agent 每次最多运行几分钟。`picker` 指定优先由谁来挑任务，待办清单就会先发给它。

接下来检查付费设置。README 说 sleepytoken 不会让你多花钱，前提是没有开启超额付费。Claude 的超额付费叫 usage credits，开启以后，套餐额度用完了还能继续用，超出的部分另外计费。在 Claude Code 里输入下面的命令，就能查看有没有开启。

```text
/usage-credits
```

这一步不能省，因为 sleepytoken 读不到 Claude 还剩多少额度，要等 Claude 提示额度用完才会停。我推测开启 usage credits 以后，套餐额度用完也不会出现这个提示，它就会一直做下去。

最后先预演一遍。加上 `--dry-run`，它会列出今晚的设置和排在前面的待办，但不会启动 agent。

```bash
sleepytoken run --until 07:30 --agents claude,codex --reserve 20 --dry-run
```

确认没问题，再去掉 `--dry-run` 正式开始，它最晚会运行到早上 7 点半。`--reserve 20` 是给早上的你留 20% 的额度，但 sleepytoken 只读得到 Codex 的用量，所以对 Claude Code 不起作用。笔记本要插着电源，不要合盖。

如果它也是几分钟就收工，先别急着调高上限。回头看看你的笔记，有没有哪一条写得像那条 FIXME 一样清楚。

## 常见问题

**sleepytoken 需要另外付费吗？**

工具免费开源，用的是你已经登录的订阅，不需要 API key。但如果开启了 Claude 的 usage credits，套餐额度用完后可能会继续计费，运行之前要先检查。

**sleepytoken 会自动推送到 GitHub 吗？**

它会要求 agent 不要推送，改好的代码留在你电脑上的分支里。但 1.1.0 对 Claude Code 的限制，换个写法就能绕过去。Codex 则只有提示词里的要求，没有真正拦截。所以最好在 repo 里把推送地址改掉。

**sleepytoken 会读取哪些内容？**

根据 README，默认会读取最近 21 天你和 agent 的对话、Markdown 笔记、Apple 备忘录和提醒事项、代码里的 TODO 和 FIXME，以及你的 GitHub issue。可以在配置文件的 sources 部分缩小范围。

**运行期间电脑可以休眠吗？**

不可以。sleepytoken 运行时会阻止电脑休眠。README 也提醒，笔记本要插着电源，不要合盖。

## 延伸阅读

- [Claude Code auto mode 与 /goal：让它自己跑，会在哪里停](/posts/claude-code-auto-mode-goal/)：不装其他工具，也能让 Claude Code 自己多干一会儿。
- [Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)：限制它能读哪些文件、连哪些网站。
- [git worktree 教程：让两个 AI 在同一个 repo 分开工作](/posts/git-worktree-parallel-ai-agents/)：sleepytoken 就是用这个方法把两个任务分开的。
- [mattpocock/skills 系列（2）：把模糊需求问清楚，留下共用词汇](/posts/mattpocock-skills-requirements-shared-language/)：你醒着的时候，让 AI 来问你。
- [sleepytoken 的 GitHub repo](https://github.com/erkamyaman/sleepytoken)：支持的 agent、全部配置项和命令。
- [Claude Code 官方文档：What a Bash rule doesn't match](https://code.claude.com/docs/en/permissions#bash-rule-limits)：这种规则拦不住哪些写法。
