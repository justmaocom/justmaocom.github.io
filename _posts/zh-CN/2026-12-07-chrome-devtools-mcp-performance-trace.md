---
title: "Chrome DevTools MCP 教程：让 AI 跑性能追踪，先关掉默认遥测"
description: "Chrome DevTools MCP 让 Claude Code、Codex 录制性能追踪，读出 LCP 和拖慢页面的原因。我在 1.15.0 实测：用一个配置文件关掉默认开启的使用统计与 CrUX 查询，并避开 service worker 让数字失真的陷阱。"
date: 2026-12-07 20:30:00 +0800
categories: [AI, 软件开发]
tags: [chrome-devtools-mcp, mcp, coding-agent, web-performance, telemetry]
media_subpath: /assets/img/posts/chrome-devtools-mcp-performance-trace/
image:
  path: cover.zh-CN.webp
  alt: "装 Chrome DevTools MCP 前先用配置文件关掉遥测，测性能时用干净的浏览器测第一次访问，数字才不会被缓存美化。"
mermaid: true
---

AI 改完前端，页面有没有变慢，光看代码是看不出来的。这时可以让它通过 [Chrome DevTools MCP](https://github.com/ChromeDevTools/chrome-devtools-mcp) 打开 Chrome 录一份性能追踪，看主要内容多久才显示出来、哪些请求阻塞了渲染。第一次启动前，我建议先关掉两个默认开启、可能向 Google 发送数据的功能。

MCP 是让 AI 调用外部工具的协议。这篇只讲性能追踪，要验收按钮、表单这些页面功能，可以参考《[agent-browser 入门：让 AI 自己打开浏览器检查成果](/posts/agent-browser-ai-test-web-pages/)》。

> 配置和命令以 2026-12-02 发布的 1.15.0 版为准，见 [README](https://github.com/ChromeDevTools/chrome-devtools-mcp/tree/chrome-devtools-mcp-v1.15.0)、[配置文档](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/configuration.md)和[工具参考](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/tool-reference.md)。我在 2026-12-07 用 macOS、Node.js 25.2.1 和 Google Chrome 158 做了测试，日期均为台北时间。
{: .prompt-info }

## 安装前先写配置文件，关掉使用统计与 CrUX

README 里提到两个默认开启的功能，都可能向 Google 发送数据。

- **使用统计**。Google 会收集工具调用的成功率、延迟和运行环境信息。它和 Chrome 浏览器自己的使用统计是分开的，关掉其中一个，另一个不会跟着关。
- **CrUX 查询**。CrUX（Chrome 用户体验报告）汇总了真实用户的性能数据。性能工具可能把追踪记录里的网址发给 CrUX API，把查到的数据和本次测试结果放在一起。

直接启动服务时，可以用 `--no-usage-statistics` 和 `--no-performance-crux` 分别关掉这两项。但通过插件安装时，启动命令由插件指定，这两个参数不能加在安装命令后面。

换成环境变量也只能关掉一项：`CHROME_DEVTOOLS_MCP_NO_USAGE_STATISTICS` 能关闭使用统计，CrUX 却没有对应的环境变量。

所以我建议安装前先把两项都写进全局配置，插件、`mcp add` 和命令行工具都能读到这份文件。但根据官方配置文档，服务只使用找到的第一份配置，不会合并多份。查找顺序是：

1. `--config` 指定的文件
2. 插件专用配置
3. 全局配置

前两种只要有一种存在，全局配置就不会生效。

在 macOS 或 Linux 上，先创建默认的配置目录。

```bash
mkdir -p ~/.config/cd4a
```

然后把下面的配置保存到 `~/.config/cd4a/config.json`。

```json
{
  "usageStatistics": false,
  "performanceCrux": false,
  "isolated": true
}
```
{: file="~/.config/cd4a/config.json" }

Windows 上的配置文件放在 `%LOCALAPPDATA%\Google\cd4a\config.json`。如果 macOS 或 Linux 设置了 `XDG_CONFIG_HOME`，服务会优先查找 `$XDG_CONFIG_HOME/cd4a/config.json`。

`usageStatistics` 和 `performanceCrux` 分别控制使用统计和 CrUX 查询。根据源码，关闭使用统计后，服务就不会创建负责发送统计数据的组件。

`isolated` 让服务每次启动 Chrome 时都使用临时的用户数据目录（profile）。登录状态、Cookie 和缓存都存在这个目录里，关闭浏览器后就会清理掉。

我在 MCP 模式下去掉 `isolated` 后，发现服务重启时会继续用 `~/.cache/chrome-devtools-mcp/chrome-profile`。README 也提醒，agent 能读取它所控制的浏览器里的所有数据，所以我让服务每次都用临时 profile。

> 官方配置文档提醒，不要给 agent 配置文件及其所在目录的写入权限。否则，agent 可以更改 Chrome 可执行文件的路径，或者移除网址屏蔽规则。Claude Code 的写入权限可以参考《[Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)》。
{: .prompt-warning }

保存配置后，再单独启动一次服务，看看有哪几条提示。顺序不能反过来，因为服务在启动时读取配置，没读到就会按默认启用使用统计。

```bash
npx -y chrome-devtools-mcp@1.15.0 < /dev/null
```

`< /dev/null` 让服务在打印提示后直接退出，无需等待 MCP 客户端连接。我这次只看到一段关于浏览器数据的警告。

```text
chrome-devtools-mcp exposes content of the browser instance to the MCP clients allowing them to inspect,
debug, and modify any data in the browser or DevTools.
Avoid sharing sensitive or personal information that you do not want to share with MCP clients.
```

根据源码，CrUX 查询和使用统计各有一段启用后才会出现的提示。

- `Performance tools may send trace URLs to the Google CrUX API`
- `Google collects usage statistics`

如果启动时只有浏览器数据的警告，说明这两项都关了。

## 安装到 Claude Code 或 Codex

在 Claude Code 里装插件，会一起装上 MCP 服务和 7 个官方 skill。skill 是给 agent 看的工具使用说明。其中 `debug-optimize-lcp` 专门排查 LCP，也就是从页面开始加载到最大可见内容渲染完成所用的时间。

安装前可以按《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》里的方法检查插件内容，再在 Claude Code 里依次输入下面两条命令。

```text
/plugin marketplace add ChromeDevTools/chrome-devtools-mcp
/plugin install chrome-devtools-mcp@chrome-devtools-plugins
```

重启 Claude Code 后，用 `/skills` 确认加载成功。1.15.0 版插件会把 MCP 服务固定在 1.15.0。

如果只用 MCP 服务，在 Claude Code 里可以直接通过命令添加。

```bash
claude mcp add chrome-devtools --scope user -- npx -y chrome-devtools-mcp@1.15.0
```

Codex 用下面这条命令。

```bash
codex mcp add chrome-devtools -- npx -y chrome-devtools-mcp@1.15.0
```

官方示例用的是 `@latest`，我改成固定 1.15.0，什么时候升级由自己决定。这两条命令都不用加参数，Claude Code 和 Codex 都会沿用前面写好的全局配置。

## 让 agent 跑一次性能检查

可以按 README 的例子，先给 agent 一个网址，看它能不能跑完一次性能检查。

```text
检查 https://example.com/ 的性能
```

下图是通过重新加载页面来录制的流程。根据工具参考，`performance_start_trace` 启用 `reload` 或 `autoStop` 时，要先用 `navigate_page` 打开目标网址。

```mermaid
flowchart TD
  A[让 agent 检查性能] --> B[navigate_page]
  B --> C[performance_start_trace]
  C --> D["摘要：LCP、CLS、insight"]
  D --> E[performance_analyze_insight]
  E --> F[修改代码]
  F --> C
```

两项都启用时，`performance_start_trace` 会重新加载页面、自动停止录制，再返回摘要。摘要里的 insight 是 DevTools 根据本次追踪给出的分析项，例如阻塞渲染的请求。

为了看到工具返回的原始内容，我改用同一个软件包里的 `chrome-devtools` 命令行工具（CLI），按上图测了一次本站首页。CLI 会在后台启动服务并读取同一份配置文件，默认用临时 profile 启动 Chrome，不显示窗口。

```bash
npm i -g chrome-devtools-mcp@1.15.0
chrome-devtools navigate_page 1 --url "https://justmao.com/"
chrome-devtools performance_start_trace 1 --reload --autoStop --ignoreCache
```

工具名后面的 `1` 是标签页编号，`--ignoreCache` 会跳过 HTTP 缓存。下面是这次测试的摘要节选，省略了录制的时间范围和各项 insight 的说明。

```text
## insight set id: NAVIGATION_0

URL: https://justmao.com/
Metrics (lab / observed):
  - LCP: 372 ms, event: (eventKey: r-4075, ts: 239266772208), nodeId: 17
  - LCP breakdown:
    - TTFB: 149 ms, bounds: {…}
    - Render delay: 224 ms, bounds: {…}
  - CLS: 0.00, event: (eventKey: c-4980, ts: 239266884832)
Metrics (field / real users): n/a – no data for this page in CrUX
Available insights:
  - insight name: LCPBreakdown
  - insight name: CLSCulprits
  - insight name: RenderBlocking
  - insight name: NetworkDependencyTree
  - insight name: ImageDelivery
  - insight name: FontDisplay
  - insight name: ThirdParties
  - insight name: Cache
  - insight name: LegacyJavaScript
```

- **LCP**。这次的明细分成两段：TTFB 是从开始加载到收到第一个字节，Render delay 是从那之后到 LCP 元素渲染出来。
- **CLS**。布局偏移的累积分数。这次是 0，说明录制期间没有计入分数的布局偏移。
- **`Metrics (field / real users)`**。这一栏显示 CrUX 的真实用户数据。根据源码，关闭 CrUX 查询后会显示 `n/a`，因为工具直接跳过了查询。所以 `n/a` 和后面那句 no data 只代表这次没去查，CrUX 里可能其实有这个页面的数据。
- **`Available insights`**。本次追踪里可以展开看的分析项。完整输出附有官方说明和示例问题。

想看哪些请求阻塞了渲染，可以调用 `performance_analyze_insight`。参数是摘要里的 insight set id `NAVIGATION_0` 和 insight 名称 `RenderBlocking`。

```bash
chrome-devtools performance_analyze_insight 1 NAVIGATION_0 RenderBlocking
```

本站首页有 5 个阻塞渲染的请求，涉及两个 JavaScript 文件和三个 CSS 文件。每条都带有请求耗时、优先级和响应头，agent 可以顺着这些线索找到需要检查的文件。

工具里还有 `lighthouse_audit`，但根据 1.15.0 的工具参考，它不包含性能，只检查无障碍、SEO、最佳实践和面向 agent 的浏览体验。所以想看性能，我建议直接让 agent 录制性能追踪。

## 测首次访问时，从空白标签页开始录

我在同一个浏览器里又跑了一遍上一节的录制命令，TTFB 从 149 ms 降到 6 ms。`RenderBlocking` 里每条请求的 `fromServiceWorker` 也从 `f` 变成了 `t`，说明这次的响应由 service worker 处理。

Service worker 是在浏览器后台运行的脚本，可以拦截请求并用缓存响应。本站启用了 Chirpy 的离线功能，浏览器第一次打开网站时就会安装这个脚本。

等 service worker 激活后，再重新加载页面就可能用到它的缓存。从源码看，`--ignoreCache` 也帮不上忙：它只会跳过 HTTP 缓存，已经激活的 service worker 仍然可以处理请求。

上一节我打开页面后立刻开始录制，service worker 还没接管请求，所以 TTFB 有 149 ms。另一次我打开页面等了 20 秒再录，TTFB 就只剩 1 ms。我推测，agent 如果开了页面又隔一会儿才录，也容易测到缓存。

要测首次访问，先用全新的 profile 启动 Chrome，在空白标签页开始录制，然后再打开目标网址。因为打开网址前就要开始录，`reload` 和 `autoStop` 都得关掉，等页面加载完再手动停止。

```bash
chrome-devtools stop
chrome-devtools performance_start_trace 1 --no-reload --no-autoStop
chrome-devtools navigate_page 1 --url "https://justmao.com/"
chrome-devtools performance_stop_trace 1
```

`stop` 会关闭后台的浏览器，下一个命令会用新的临时 profile 启动 Chrome。这次测到的 TTFB 是 316 ms，检查过的请求里 `fromServiceWorker` 都是 `f`。我又录了三次重新加载，三次都用到了 service worker 的缓存，对比如下。

| 测法 | TTFB | insight |
| --- | --- | --- |
| 首次访问 | 316 ms | 9 项 |
| 重新加载（缓存） | 1-6 ms | 6-8 项 |

重新加载列出的 insight 比较少，三次都没有 `ImageDelivery`。LCP 方面，首次访问是 599 ms，三次重新加载是 77 到 379 ms，但大部分耗在 Render delay 上，每次相差也不少。所以我会先看 TTFB，再对照 `fromServiceWorker`，判断这一轮有没有测到缓存。

通过 MCP 录制时，服务每启动一个新的 Chrome，`isolated` 就给它一个临时 profile。所以只要 agent 还没在这个 Chrome 里打开过目标网站，就可以直接用下面的提示让它录制。

```text
先开始录制性能追踪，不要重新加载页面。接着打开 https://example.com/，加载完成后停止录制，再分析结果。
```

如果当前的 Chrome 已经打开过目标网站，先重启 MCP 服务，让它用新的 profile 启动 Chrome，再做测试。前端改完后用同样的首次访问流程再测一次，前后的数据才好比较。

## 延伸阅读

- [Chrome DevTools for agents 官方文档](https://developer.chrome.com/docs/devtools/agents)：功能介绍与安装方式。
- [配置说明](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/configuration.md)：所有参数与配置文件的位置。
- [工具参考](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/tool-reference.md)：每个工具的参数。
- 《[agent-browser 入门：让 AI 自己打开浏览器检查成果](/posts/agent-browser-ai-test-web-pages/)》：让 AI 操作页面、验收功能。
- 《[Modern Web Guidance 实测：让 coding agent 跟上网页新写法](/posts/modern-web-guidance-coding-agent/)》：官方建议搭配 DevTools for agents 使用的写法指南。
- 《[Claude Code plugin 安全安装：装之前先看哪些文件](/posts/claude-code-plugin-safe-install/)》：装 plugin 前要看的文件。
- 《[Claude Code 沙箱设置教程：挡住 SSH 密钥与 token](/posts/claude-code-sandbox-setup/)》：限制 agent 能读写的范围。
