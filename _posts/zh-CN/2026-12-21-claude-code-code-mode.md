---
title: "Claude Code Code Mode 实测：没有变快，输入 token 少了 40% 到 59%"
description: "Code Mode 让 Claude 写一段 JavaScript 一次调用多个工具。我在 hono repo 用两个任务，开与不开各跑三次：答案相同、没有变快，累计输入 token 少了 40% 到 59%，按 API 计价换算只省 6% 到 42%。也实测了 deny 规则能不能拦下脚本里的 npx。"
date: 2026-12-21 09:00:00 +0800
categories: [AI, 软件开发]
tags: [claude-code, coding-agent, code-mode]
media_subpath: /assets/img/posts/claude-code-code-mode/
image:
  path: cover.zh-CN.webp
  alt: "Code Mode 把多次工具调用收进一段代码，Claude 回头重读对话的次数变少，速度则没有变快。"
mermaid: true
faq:
  - question: "开了 Code Mode 会更快吗？"
    answer: "在我的两个任务里没有。只读统计平均 33.1 秒对 27.9 秒，跨文件编辑 62.6 秒对 61.5 秒。变少的是主对话的请求次数和累计输入 token。"
  - question: "Code Mode 能省多少费用？"
    answer: "要看任务。按 API 计价换算输入 token，只读统计少了 28% 到 42%，跨文件改注释只少了 6%。省下的大多是本来就便宜的缓存读取。"
  - question: "Code Mode 要另外付费或申请吗？"
    answer: "不用申请。根据官方文档，有 Claude 订阅、Console 账号，或 Bedrock 这类云服务商就能用。通过 gateway 连接、设置了 apiKeyHelper，或组织采用 HIPAA 配置时不能用。"
  - question: "可以在 VS Code 或 Desktop app 里用 Code Mode 吗？"
    answer: "不行。官方文档写明只支持终端里的交互式 claude，VS Code 面板、Desktop app 和云端会话都不支持。"
  - question: "可以只为某个项目打开 Code Mode 吗？"
    answer: "不能写在项目的设置文件里。Claude Code 会忽略项目设置中的这个变量，避免 clone 下来的 repo 自己打开它。想只开一次，就在启动命令前加上 CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1。"
  - question: "怎么确认当前会话有没有开 Code Mode？"
    answer: "启动界面会出现 Code Mode (experimental) is on。没有启用时会写出原因，运行 /status 也能看到同一个原因。"
---

用 Code Mode 统计 hono 里 27 个目录的测试数，模型请求从 5 次降到了 3 次，平均却多花了 5 秒。我拿统计和批量修改注释两个任务做对比，每个任务开、关各跑三次，结果完全一致，耗时都没缩短。累计输入 token 分别少了 59% 和 40%，但按 API 计价换算，改注释只省了 6%。

> 2026-12-21（台北时间），我在 macOS 上用 Claude Code 2.1.353 测了 [honojs/hono](https://github.com/honojs/hono) 的 `d21b2d8`（版本号 5.0.3）。模型是 Opus 5.5（xhigh effort），权限沿用我的默认设置 auto mode，终端截图根据原始输出重新绘制。
{: .prompt-info }

## 脚本可以连续调用工具，算完再把结果发给模型

要按测试密度给目录排序，Claude 可以先调用 `Bash` 列出目录，拿到列表后再决定下一条命令。每次需要模型接着做判断，Claude Code 都得把已有的对话再发一遍。

根据[官方文档](https://code.claude.com/docs/en/code-mode)，打开 Code Mode 后，Claude 可以把整个过程写成一段 JavaScript。Claude Code 会在当前会话里用名为 `REPL` 的工具运行这段脚本。

脚本调用的还是 `Bash`、`Read`、`Edit` 这些工具。它可以并行执行几条命令，也可以拿到目录列表后逐个统计，最后只把排名返回给模型。

```mermaid
sequenceDiagram
    participant M as Claude
    participant R as Claude Code
    participant T as 工具
    participant H as 对话记录
    Note over M,H: 普通模式
    M->>R: 调用 Bash
    R->>T: 执行
    T-->>H: 完整输出写入
    H-->>M: 下次请求整段重读
    Note over M,H: Code Mode
    M->>R: 发送 JavaScript
    R->>T: 几十次调用
    T-->>R: 结果交给代码
    R-->>H: 只写入返回值
    H-->>M: 下次请求重读
```

看统计结果时，要分清两种次数。**工具调用**指执行了多少次读文件、跑命令之类的操作。**主对话请求**指 Claude Code 在这段对话里向模型发了多少次请求，一次请求生成的脚本就能调用上百次工具。

## 在终端里试用一次 Code Mode

这是个默认关闭的实验性功能，需要 Claude Code 2.1.323 或更高版本。官方文档给出的唯一开启方式是把环境变量 `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE` 设为 `1`。没有对应的命令行参数，`/config` 里也没有这个开关。

要复现实测，先拿到我测的那个版本。v5.0.3 之后，`src/middleware` 又改了 6 个文件，切到 `d21b2d8`，统计结果才会和下文一致。

```bash
git clone https://github.com/honojs/hono.git
cd hono
git checkout d21b2d8
```

在 hono 仓库的根目录用下面这行启动。变量写在启动命令前面，只对这次启动生效。

```bash
CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude
```

如果想每次启动都开启，就把变量加到用户配置文件 `~/.claude/settings.json` 的 `env` 里。文件中已经有 `env` 的话，只添加下面这一个变量，保留其他配置。

```json
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_CODE_MODE": "1"
  }
}
```
{: file="~/.claude/settings.json" }

项目里的 `.claude/settings.json` 不生效。Claude Code 会忽略项目配置中的这个变量，防止克隆下来的仓库自行启用 Code Mode。

首次启动时，先看确认窗口的最后一段。在 auto mode 下，负责判断风险的分类器会在运行前审核整段脚本一次，之后不会逐条审核脚本发起的工具调用。如果接受这一点，再选 **Yes, turn on Code Mode**。

![Code Mode 第一次启动时的确认界面，选项停在 Yes, turn on Code Mode](confirm.webp){: w="1107" h="567" }
_第一次启动时的确认界面_

启动界面出现 `Code Mode (experimental) is on` 就说明已经开启。如果提示无法启用，原因会显示在同一行，也可以用 `/status` 查看。根据官方文档，可以先核对以下几项。

- 只支持在终端中交互式运行 `claude`。VS Code 面板、桌面应用和云端会话都不支持。
- 支持 Opus 5.5、Sonnet 5.5、Haiku 5.5 和 Fable 5.2。用 `--model` 指定模型时要写全名，例如 `claude-opus-5-5`。
- 通过网关连接、设置了 `apiKeyHelper` 或组织启用了 HIPAA 配置时，都无法使用。
- 启用 Code Mode 后，computer use 功能会关闭。

想关闭就删除这个变量，或把它设为 `0`，再新建会话。只要有一处设为 `0`，其他地方的 `1` 就不起作用。要在整个组织内禁用，可以在托管配置（managed settings）的 `env` 中设为 `0`。

## 实测一：统计 27 个目录，为什么少发两次请求反而更慢？

hono 的 `src/middleware` 下有 27 个目录，每个目录对应一个中间件。我想找出测试密度最低的 5 个，也就是每 100 行源代码对应的测试数最少的 5 个。在仓库根目录启动 Claude Code 后，我用的提示词如下，原文是繁体中文。

```text
不要修改任何文件。src/middleware 下每个文件夹是一个 middleware。请算出每个 middleware 的：测试数（*.test.ts 与 *.test.tsx 中匹配正则表达式 ^\s*(it|test)(\.\w+)*\( 的行数）、源代码行数（其他 .ts 与 .tsx 文件的总行数，以 wc -l 为准），以及每 100 行源代码的测试数。用表格列出测试密度最低的 5 个 middleware，数字保留两位小数。
```

我另写了一个脚本核对，六次生成的表格都算对了。测试密度最低的是 `ip-restriction`，279 行源代码有 9 个测试，每 100 行就是 9 ÷ 279 × 100 ≈ 3.23 个。

每次测试都用新会话。表格的数据都取自 `~/.claude/projects/` 下的对话记录，开、关两列分别是三次测试的平均值。

| 项目 | 开 | 不开 |
| :- | -: | -: |
| 耗时（秒） | 33.1 | 27.9 |
| 主对话请求 | 3 | 5 |
| 累计输入 token | 10.9 万 | 26.9 万 |
| 输出 token | 2,926 | 2,441 |
| 结束时的 context | 3.9 万 | 5.6 万 |

打开 Code Mode 后，累计输入从 26.9 万降到 10.9 万 token，降了约 59%。这里把每次请求的输入都加了起来，包括读写缓存的部分。同一段内容发三次就计三次，所以不能直接拿这个百分比估算费用降幅。

再看最后一行的上下文（context）。它只统计最后一次请求的输入和这次回复的输出，所以开启时只有 3.9 万 token。要看累计输入为什么差这么多，还得拆开看请求次数和每次的输入量。

- **请求次数从 5 次降到了 3 次。** 关闭时，Claude 分 4 次调用 `Bash`，第 5 次才给出答案。开启时，前两次各生成一段脚本，第 3 次就能回答。
- **第一次请求就少了 17,262 个 token。** 统计任务开启时输入 34,068 个，关闭时输入 51,330 个。改文件的任务对应的是 34,027 和 51,289。12 次测试中，同一任务的初始输入量很稳定，两个任务的差值也一样。

我猜差别主要来自工具说明。普通模式要带上每个内置工具的说明，Code Mode 主要带 `REPL` 的说明。初始输入里还包括我的全局规则和插件，换个环境，实际差值可能会变。

模型请求少了，统计却从 27.9 秒增加到 33.1 秒，因为时间大多不是花在工具上。关闭时，4 次 `Bash` 实际执行加起来只有 2.4 到 3.0 秒，其余二十几秒都在等模型回复。

开启 Code Mode 后，模型要写的反而更多。JavaScript 比一行 shell 命令长，输出 token 平均多了近 500 个。脚本用 `for` 循环依次读取目录，每次测试调用 89 到 220 次工具，但这些调用本身都很快。

还有一点，为什么统计一次要写两段脚本？打开对话记录就能看到第一次出了什么错。

## 按 Ctrl+O 展开 Code，查看第一次报错的命令

默认界面只有一行摘要，比如 `Searched for 57 patterns, read 29 files`。从这行摘要看不出哪条命令出了错。

按 `Ctrl+O` 打开完整对话记录，找到折叠的 `Code(...)` 行。行数旁边有 `click to show`，点击就能展开脚本，下面还列出了每次工具调用及其结果。

![Ctrl+O 对话记录里展开的 Code 行，显示用 find、rg、wc 计算测试密度的 JavaScript](code-expanded.webp){: w="1352" h="802" }
_实测一的第一段代码，取自另外重跑的一次_

代码里用 `` $`...` `` 跑 shell 命令，用 `file()` 读文件，用 `edit()` 改文件。同一个会话里，前一段代码的变量下一段还能用。

看图中调用 `find` 的那一行。`*.ts` 没加引号，我的 zsh 先把它当成文件名通配符来匹配，找不到对应文件就报了 `no matches found`。

出错之后，脚本并没有停下来，还把这行错误信息当成文件名，交给 `cat` 和 `wc` 统计行数。其中一次，27 个目录都这样跑了一遍。Claude 要等整段脚本结束才看到错误，在第二段脚本里改用数组传参，这才算出了结果。

关闭 Code Mode 时，Claude 每跑完一条命令都会先看结果。脚本里的调用之间少了这一步，前面错了，后面照样执行。统计错了大不了重跑，换成改文件，同一个错误可能会套用到每个文件上。

开启 Code Mode 的三次测试都碰到了这个问题。上表的耗时和 token 数已经包含了重试。

## 实测二：给 5 个文件补上 7 个 `@see`，六次改动完全一致

这次我让 Claude 批量修改注释。hono 的中间件主函数大多在 JSDoc 注释里用 `@see` 指向官方文档。缺少链接的地方，就按 `cors/index.ts` 的写法补上。

```text
src/middleware 下有些 middleware 的主函数，JSDoc 没有链接到官方文档的 @see。请找出这些函数，参照 cors/index.ts 的格式，在 JSDoc 中加上 @see {@link https://hono.dev/docs/middleware/builtin/<文件夹名称>}。只改 JSDoc，不要动其他代码。完成后列出改了哪些文件、哪些函数。
```

两种模式下，Claude 都先检查了链接是否有效。用 `curl` 访问 `powered-by` 和 `serve-static` 对应的网址时，服务器返回了 404，所以这两处都没加链接。

六次生成的 `git diff` 逐字节相同。7 个函数分布在 5 个文件中，其中 `combine` 一个文件就有 3 个函数要补链接。

| 项目 | 开 | 不开 |
| :- | -: | -: |
| 耗时（秒） | 62.6 | 61.5 |
| 主对话请求 | 7.0 | 9.7 |
| 累计输入 token | 35.2 万 | 58.6 万 |
| 输出 token | 5,745 | 6,344 |
| 结束时的 context | 6.3 万 | 7.0 万 |

这次累计输入降了 40%，降幅小于只读任务的 59%。统计时脚本算完就能直接返回结果，改注释却要让 Claude 看到原文。第一次开启 Code Mode 的测试中，第三段脚本就把 9 个文件的全文或片段发回了对话。

两种模式各跑一次，甚至可能得出相反的结论。开启时三次请求数分别为 6、6、9，关闭时为 10、8、11。要是刚好比的是 9 次和 8 次，看起来反倒是开了 Code Mode 要多发一次请求。

关着 Code Mode 也能批量修改。第一次 Claude 逐个文件调用 `Edit`，后两次它在 `Bash` 里写了段 Python 脚本，一次改完 5 个文件。

打开后，三次都是用一段 JavaScript 调用 5 次 `edit()` 完成修改。其中两次还用了 `Promise.all` 并行检查 9 个网址。

## 按 API 计价换算，改注释只省了 6%

累计输入 token 大部分是从缓存读出来的。关闭 Code Mode 时，只读统计有 86%、改注释有 93% 是缓存读取。根据[官方的缓存计价](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)，Opus 5.5 读缓存只按普通输入的 0.05 倍计费，写入 1 小时缓存按 2 倍计费。

我这 12 次测试的缓存写入都是 1 小时的。把缓存读取、缓存写入和没走缓存的输入按倍率加权，换算成普通输入的 token 数，三次平均如下，不含输出 token。

| 任务 | 开 | 不开 | 差距 |
| :- | -: | -: | -: |
| 只读统计 | 5.2 万 | 8.8 万 | −42% |
| 改注释 | 10.7 万 | 11.4 万 | −6% |

改注释省得少，原因有两个。开启 Code Mode 省下的几乎都是缓存读取，本来就只按 0.05 倍计费。写入缓存的量反而多了一点，平均 4.6 万对 4.3 万。

写入变多，我猜和读原文的方式有关。关闭时，三次都只读要改的那几行，用 `Read` 指定行数，或用 `sed -n` 打印出来。开启的第一次，第三段脚本却一次就返回了约 2 万个字符，这些新内容都得写进缓存。

只读统计的 −42% 也要打个折扣。关闭时的第一次写入缓存 5.6 万 token，另外两次约 3.0 万，看起来是第一次还没有可以复用的缓存。去掉这一次，差距是 −28%。

## auto mode 审核整段脚本，hook 可以逐次记录工具调用

如果脚本先搜索文件，再根据结果决定修改路径，审核脚本时能看到最终路径吗？根据官方文档，auto mode 的分类器能拦截它判断有风险的脚本，但看不到运行时才算出来的路径。

`deny` 和 `ask` 规则不受影响，照样按工具原名匹配每次调用。换成其他权限模式，遇到需要批准的调用，Claude Code 也会逐个询问。

为了核对实际调用了哪些工具，我用了 `PreToolUse` hook。它会在工具执行前运行。下面是简化版，需要先安装 `jq`，然后把配置保存为 hono 根目录下的 `hook.json`。

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash|Read|Edit|REPL",
        "hooks": [
          { "type": "command", "command": "jq -r '.tool_name' >> /tmp/tool-calls.log" }
        ]
      }
    ]
  }
}
```
{: file="hook.json" }

在同一目录下启动 Claude Code，用 `--settings` 临时加载配置。每次调用匹配 `matcher` 的工具，hook 都会把工具名追加到 `/tmp/tool-calls.log`。

```bash
CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude --settings hook.json
```

重新跑一次只读统计，就可以把日志里的工具名和对话记录逐项对照。我单独做这次验证时记录了 3 次 `REPL`，这 3 段脚本一共调用了 111 次 `Bash` 和 29 次 `Read`。两边的次数完全吻合。

这个示例只记录调用。要禁止某些命令，可以配置 `deny` 规则，或在 hook 里判断是否拒绝执行。根据官方文档，脚本里的命令传给 hook 时，前面可能多出 `cd 'app' &&` 这样的前缀，所以 hook 要匹配整条命令，不能只看开头。

如果想自己审核每段脚本，就把 `REPL` 加到用户配置的 `permissions.ask` 列表里。这样即使在 auto mode 下，执行前也会弹出确认窗口。

```json
{
  "permissions": {
    "ask": ["REPL"]
  }
}
```
{: file="~/.claude/settings.json" }

确认窗口只显示 Claude 写的一行摘要，并注明没有任何机制会比对这行摘要和代码。先按 `Ctrl+O` 展开 `Code` 检查脚本，再按一次返回。根据官方文档，在 auto mode 下手动批准后，即使分类器原本会拦截这段脚本，它也会执行。

官方文档还说明，沙箱只限制脚本执行的 shell 命令。JavaScript 本身以及文件读取、网络请求和 MCP 工具调用都在沙箱外运行。

脚本运行时可以按 `Esc` 停止，但已经写入文件的修改不会自动撤销，所以批量修改之前，先提交手头的改动。

## 脚本自己跑了 npx，deny 规则拦得住

实测二我没有要求检查格式，开启 Code Mode 的三次却都在脚本里跑了 `npx eslint`，其中两次还跑了 `npx prettier`。关闭时的三次里，只有一次跑了 `npx prettier`。

测试用的仓库没有安装依赖，npx 就从 npm 下载了 eslint 10.17.0 和 prettier 3.10.3。auto mode 没有拦截，下载的包就直接执行了。

不想让脚本自己下载包来执行，就把 npx 加进 `deny`。`npm exec` 做的事和 npx 一样，但规则匹配的是命令文本，要另外写一条。

```json
{
  "permissions": {
    "deny": ["Bash(npx *)", "Bash(npm exec *)"]
  }
}
```
{: file="~/.claude/settings.json" }

我用 `--settings` 加载这两条规则，让 Claude 在一段脚本里依次执行下面三条命令。

```bash
npx prettier --version
cd src && npx prettier --version
npm exec -- prettier --version
```

三条都被拦下，错误信息是 `Permission denied for Bash`，前面加了 `cd src &&` 的那条也一样。

被拦下的调用不会让脚本停下来。脚本用了 `.nothrow()`，被拦的命令只返回退出码 1 和这条错误信息，接着就执行下一行。这和前面 `find` 出错时一样，脚本得自己检查结果。

规则只写 npx 时，Claude 会自己避开。我第一次没说明这是测试，它看到规则后，三条命令都不肯执行。说明之后，它仍然判断 `npm exec` 等于绕过规则，自己跳过了。

这是模型的判断，不是规则拦下的。等价的命令，还是要自己写进 `deny`。

## 关掉 Code Mode 后恢复会话，就无法在原会话里重新开启

如果还想在原会话里用 Code Mode，恢复时就要保持开启。官方文档说关闭后会拒绝恢复，更新日志则显示 2.1.339 已经改了这一行为。我在 2.1.353 上用刚才测试 hook 的会话验证了两次。

**第一次恢复会话。** 我退出后把变量设为 `0`，再用 `claude --continue` 恢复会话。界面提示下次回复前会切换为普通工具，以后也会一直使用普通工具。

接着我又问了一个问题。这次请求向缓存写入 56,695 个 token，之前每次只写入一两千个。切换工具后，工具说明也跟着变了，大段对话需要重新写入缓存。

**第二次恢复会话。** 我把变量改回 `1`，再次恢复同一个会话，界面提示它仍会使用普通工具。要用 Code Mode，得新建会话。

## 我只在需要读取大量文件时开启 Code Mode

统计整个仓库时，我会用环境变量启动一个开启 Code Mode 的新会话。这类任务只需要把结果返回，按 API 计价换算也省了三到四成。批量修改文件时，Claude 得先读原文，换算后只省 6%，我就不特意开启了。

这些数字的适用范围有限。每种情况只跑了三次，只用了 Opus 5.5，也只用了内置工具。工具输出很大的 MCP、子代理和后台执行，我都没有测。

我没把它写进常用配置。实验性功能随时可能变动或下线，恢复会话的行为就已经和文档不一致了。考虑到 auto mode 的分类器只审核整段脚本，我还会用 `deny` 规则拦下 npx 这类会下载包的命令。

第一次试用时，可以先跑上面的只读统计。核对一下 `ip-restriction` 每 100 行是不是有 3.23 个测试，再按 `Ctrl+O` 看 Claude 是怎么算的。

## 常见问题

**开了 Code Mode 会更快吗？**

在我的两个任务里没有。只读统计平均 33.1 秒对 27.9 秒，跨文件编辑 62.6 秒对 61.5 秒。变少的是主对话的请求次数和累计输入 token。

**Code Mode 能省多少费用？**

要看任务。按 API 计价换算输入 token，只读统计少了 28% 到 42%，跨文件改注释只少了 6%。省下的大多是本来就便宜的缓存读取。

**Code Mode 要另外付费或申请吗？**

不用申请。根据官方文档，有 Claude 订阅、Console 账号，或 Bedrock 这类云服务商就能用。通过 gateway 连接、设置了 apiKeyHelper，或组织采用 HIPAA 配置时不能用。

**可以在 VS Code 或 Desktop app 里用 Code Mode 吗？**

不行。官方文档写明只支持终端里的交互式 claude，VS Code 面板、Desktop app 和云端会话都不支持。

**可以只为某个项目打开 Code Mode 吗？**

不能写在项目的设置文件里。Claude Code 会忽略项目设置中的这个变量，避免 clone 下来的 repo 自己打开它。想只开一次，就在启动命令前加上 CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1。

**怎么确认当前会话有没有开 Code Mode？**

启动界面会出现 Code Mode (experimental) is on。没有启用时会写出原因，运行 /status 也能看到同一个原因。

## 延伸阅读

- [Claude Code auto mode 与 /goal：让它自己跑，会在哪里停](/posts/claude-code-auto-mode-goal/)：分类器挡什么、什么时候暂停。
- [Claude Code hooks 教程：自动排版、跑测试与敏感文件提醒](/posts/claude-code-hooks-automate-checks/)：`PreToolUse` hook 的写法。
- [Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)：沙箱管得到哪些命令。
- [Claude Code 子代理、Agent Teams、动态工作流怎么选](/posts/claude-code-subagents-agent-teams-workflows/)：子代理的 `tools` 加上 `REPL` 才会用 Code Mode。
- [Claude Code 官方文档：Code Mode](https://code.claude.com/docs/en/code-mode)：要求、限制与权限的完整说明。
