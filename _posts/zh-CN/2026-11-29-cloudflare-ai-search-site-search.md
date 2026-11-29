---
title: "Cloudflare AI Search 设置教程：给自己的网站加上语义搜索"
description: "用 Cloudflare AI Search 给网站加上自然语言搜索：创建实例、用 sitemap 爬取网站、在 Playground 试查、打开公开端点并设置授权主机与限速，再把官方搜索组件贴进任何网页。每一步都附后台截图。"
date: 2026-11-29 11:30:00 +0800
categories: [软件开发, Web应用]
tags: [cloudflare, cloudflare-ai-search, site-search, semantic-search, web-components]
media_subpath: /assets/img/posts/cloudflare-ai-search-site-search/
image:
  path: cover.zh-CN.webp
  alt: "用 Cloudflare AI Search 爬取网站，再把官方搜索组件贴进网页，读者就能用自己的话找文章。"
mermaid: true
---

一般的站内搜索只匹配关键词，读者换个说法问就找不到。Cloudflare AI Search 会爬取你的网站、建立索引，再提供一个可以直接贴进网页的搜索组件。

这篇从创建实例做到把搜索框放上网页，每一步都附上 Cloudflare 后台的截图。网站用什么架构都可以照做，最后一节再补充本站的实现取舍。

> 步骤依 Cloudflare 的 [AI Search 官方文档](https://developers.cloudflare.com/ai-search/)与后台实际界面整理，核实日期是 2026-11-29（台北时间）。截图是繁体中文界面，文中引用的按钮名称照截图转成简体。搜索组件以 `@cloudflare/ai-search-snippet` 0.0.43 为准。
{: .prompt-info }

## AI Search 爬取你的网站，读者的查询直接发到 Cloudflare

AI Search 是 Cloudflare 托管的搜索服务，前身叫 AutoRAG。你创建一个“实例”（一份独立的索引与设置），接上数据源，它就会把内容切块、建成索引。依官方说明，默认开启混合搜索（hybrid search），同时匹配语义与关键词。

整个流程里，你的服务器只负责提供网页：

```mermaid
flowchart LR
  site["你的网站"] -->|sitemap| crawler["AI Search 爬虫"]
  crawler --> index[("向量与关键词索引")]
  reader["读者的浏览器"] -->|加载网页与组件| site
  reader -->|"POST /search"| endpoint["公开端点"]
  endpoint --> index
```

读者输入的文字会从浏览器直接发到 Cloudflare 的公开端点，不经过你的服务器。所以静态网站也能用，但隐私政策要写清楚，这点在后面“费用与隐私”一节说明。

## 开始前确认三件事

1. **Cloudflare 账号**：创建实例一定要有账号。官方首页写明 AI Search 所有套餐都能用。
2. **域名加入同一个账号**：用网站爬虫当数据源时，官方文档写明只能爬取已加入同一个 Cloudflare 账号的域名。文档没有要求开启 Proxy（橙色云）。
3. **网站有 sitemap**：爬虫默认读 sitemap。没有 sitemap 的网站，要改用“探索”模式从起始网址跟踪链接。

嵌入搜索组件的那一端没有这些限制。依官方说明，组件可以用在任何网站上，只要把网站的网址加进“授权主机”。

网站不在 Cloudflare 上，也可以改用其他数据源：

| 数据源 | 适合的情况 | 要求 |
| --- | --- | --- |
| 网站爬虫（Web Crawl） | 网站已经上线，有 sitemap | 域名在同一个 Cloudflare 账号 |
| 内置存储 | 自己上传 Markdown、PDF 等文件 | 无，每个实例都有 |
| R2 Bucket | 文件已经放在 R2 | 账号启用 R2；通过 API 连接时要有 service API token |
| D1 数据库（测试版） | 内容在 D1 数据表里 | 用只读 SQL 挑出要索引的行；通过 API 连接时要有 service API token |

依官方文档，在后台或用 Wrangler 连接 R2 时，会自动创建并注册 service API token。这篇以网站爬虫为主。建好之后的试查、公开端点与嵌入组件，不论哪种数据源都一样。

## 步骤 1：创建实例，数据源选 Web Crawl

进入 Cloudflare 后台左侧菜单的“AI”>“AI Search”。右上角的蓝色按钮默认是“建立命名空间”，点旁边的箭头，选“建立实例”。

![AI Search 首页：右上角“建立命名空间”按钮的下拉菜单里有“建立实例”，下方列出 justmao 与 default 两个命名空间，右侧的用量面板显示语义查询 16 / 1k](create-menu.webp){: w="1246" h="560" }

命名空间是一组实例的分类。每个账号都有一个 `default` 命名空间，只有一个网站的话用它就好。

向导的第一步要填三样东西：

- **实例名称**：后台会先带入一个随机名称。规则是最多 64 个字符，只能用小写字母、数字、下划线与单个连字符。
- **命名空间**：保留 `default`。
- **数据源**：“内建储存”一定会有，下面再选 **Web Crawl**。

![创建实例向导的第一步“为您的实例命名”：实例名称栏带入随机名称，命名空间是 default，数据源已选内建储存，下方的 Web Crawl 卡片被选中，R2 Bucket 因为账号没有启用 R2 而无法选择](wizard-source.webp){: w="720" h="590" }

点“下一步”。

## 步骤 2：填爬取目标，选 sitemap 或探索模式

“爬取目标”填网站网址，例如 `https://example.com`。后台会立刻检查域名，通过时输入框右边出现绿色勾，并显示“此网域已在您的 Cloudflare 账号中启用”。

![设定网络爬取：爬取目标填 https://justmao.com，右侧有绿色勾与“此网域已在您的 Cloudflare 账号中启用”，解析类型选了站点图，下方有解析选项、内容撷取与路径过滤条件三个可展开的区块](wizard-crawl.webp){: w="720" h="630" }

我把 `https://example.com` 填进去测试，后台返回的是“找不到 Sitemap。请检查您的 robots.txt”。后台会先找 sitemap，找不到就不能用默认的 sitemap 模式。

“解析类型”二选一：

| | 站点图（sitemap） | 探索（discover） |
| --- | --- | --- |
| 怎么找页面 | 读 sitemap 列出的网址 | 从起始网址跟踪链接 |
| 适合 | sitemap 完整且会更新的网站 | 没有 sitemap 的网站 |
| 重新爬取 | 依 `<lastmod>` 判断哪些页面变了 | 依缓存时间重新抓取，默认 1 天 |

依官方说明，sitemap 模式会依次找三个地方：你指定的 sitemap 网址、robots.txt 里的 `Sitemap:`、`/sitemap.xml`。有完整 sitemap 的网站，官方建议用 sitemap 模式。

展开“解析选项”的“显示更多”，可以设置解析模式、额外标头、特定网站地图与是否包含图片。“包含图片”默认关闭。解析模式也是二选一：

![解析模式的两个选项：静态网站“快速且具成本效益。最适合纯 HTML 页面。”，已渲染网站标示“默认”，说明是“使用无头浏览器。最适合 JavaScript 渲染的内容。”](wizard-parse-mode.webp){: w="720" h="630" }

- **静态网站**：直接下载 HTML。Jekyll、Hugo 这类生成静态页面的网站选这个就够了。
- **已渲染网站**：用无头浏览器（没有界面的浏览器）运行 JavaScript 后再读内容。内容靠前端代码渲染出来的网站要选这个。

“路径过滤条件”可以只索引部分网址。依官方说明，规则匹配的是完整网址，所以要写成 `**/blog/**`，只写 `/blog/**` 匹配不到任何页面。

网站开了 WAF、Bot 防护或 Turnstile 的话，这些规则也会拦住 AI Search 的爬虫。官方文档给的做法是新增一条自定义规则：字段选“Bot Detection ID”，等于 `122933950`，操作选“Skip”，放在第一条。

爬虫的 User-Agent 是 `Cloudflare-AI-Search`，也会遵守 robots.txt。被 robots.txt 拦下的页面会出现 `blocked_by_robots_txt` 错误。

## 步骤 3：检查默认值，点击建立

第三步“检视您的设定”列出索引与检索的默认值。后台写明“以下所有设定皆使用智慧预设值”，第一次创建不用改。

![检视您的设定：AI Gateway 是 default；索引是 Hybrid search、1024 tokens、10% 重叠；检索是改写关、重新排序关、10 条结果、分数 0.4；Cache 是相似度缓存开、强](wizard-review.webp){: w="720" h="460" }

这几个值之后都能在实例的“设定”标签页修改：

- **分块大小 1024 tokens、重叠 10%**：每篇文章会切成这种大小的块来建索引。
- **10 条结果、匹配阈值 0.4**：一次最多返回 10 个块，相似度低于 0.4 的不返回。
- **相似度缓存**：相近的查询直接返回缓存的结果。

最后一步确认名称、命名空间、数据源与目标，点“建立”。

![建立您的实例：列出实例名称、命名空间 default、数据源 Web Crawl、目标 justmao.com，右下角是蓝色的“建立”按钮](wizard-create.webp){: w="720" h="360" }

习惯用命令行的话，官方文档也提供 Wrangler 的写法。`--type web-crawler` 对应 Web Crawl，`--source` 填域名：

```bash
npx wrangler ai-search create my-search --type web-crawler --source example.com
```

## 步骤 4：等索引跑完，在 Playground 试查

创建后，实例的“概观”标签页会显示索引进度。本站的 198 个页面都已编入索引，错误是 0，最近一次计划同步花了约 6 分钟。

![实例概观：索引结果总计显示已排队 0、处理中 0、已编制索引 198、错误 0；工作区块显示最近一次计划同步已完成、耗时约 5 分 53 秒，下方是处理日志；右侧的 Source 是 Web Crawler、justmao.com](instance-overview.webp){: w="1160" h="480" }

之后 AI Search 会定期重新同步。依官方说明，新实例的同步间隔默认是 24 小时，也可以点“同步”手动触发。官方 Limits 页也写明，Workers 免费套餐每天最多爬 500 页。

索引完成后进入“Playground”标签页，在“搜寻”输入一句话试试看：

![Playground 的搜索标签页：输入“部落格怎么做三个语系”，结果第一条是“多语系网站”分类页，分数 0.662，第二条是 Jekyll 多语言博客的文章，分数 0.633；右侧可以调整改写查询、重新排序、匹配阈值与结果数量上限](playground.webp){: w="1246" h="720" }

每条结果会列出分数、标题、来源网址与命中的那段内容。右侧可以调整结果数量与匹配阈值，先在这里试出合适的值。

第一条是分类页，因为爬虫把 sitemap 里的所有页面都收进来了。只想让读者搜到文章的话，可以回到“设定”标签页，在“路径过滤”加上包含规则。

![设定标签页的路径过滤面板：分成包含规则与排除规则，各有一个输入框和新增按钮，底部提醒更新路径过滤设置会在保存后触发完整重新索引](path-filter.webp){: w="1076" h="816" }

改路径过滤会触发整个实例重新索引，最好在创建时就想好。

## 步骤 5：打开公开端点，设置授权主机与限速

网页要调用 AI Search，得先打开公开端点。进入实例的“公共端点”标签页，打开最上面的“公共端点”开关，再打开“搜寻端点”。

![公共端点标签页：公共端点开关已开；网域区块有自定义域名 search.justmao.com；搜索端点已开，网址是 https://search.justmao.com/search；聊天完成端点与 MCP 服务器关闭；安全性区块列出限速 60 requests per 60s (fixed) 与授权主机 justmao.com](public-endpoint.webp){: w="1080" h="800" }

依官方说明，公开端点的网址格式是 `https://<ID>.search.ai.cloudflare.com/`。截图里是本站换成的自定义域名，做法见后面的可选步骤。这一页有三个端点可以分别开关：

| 端点 | 路径 | 用途 |
| --- | --- | --- |
| 搜索端点 | `/search` | 返回相关的内容块，搜索框用这个 |
| 聊天完成端点 | `/chat/completions` | OpenAI 兼容的聊天，会用模型生成回答 |
| MCP 服务器 | `/mcp` | 让 AI 工具以 MCP 协议查询这个索引 |

只放搜索框的话，开搜索端点就够了。

往下滚到“安全性”，先改“授权主机”。这里决定哪些网站的网页可以从浏览器调用这个端点，一行一个：

![授权主机对话框：说明是“授权存取此 AI Search 的主机清单（每行一个）”，输入框里只有 justmao.com，下方有取消与保存按钮](authorized-hosts.webp){: w="800" h="420" }

依官方说明，数据源是网站爬虫时，默认会允许被爬的域名；其他数据源默认允许所有来源（`*`），上线前要改成自己的域名。本地预览时要另外加上本地网址，官方文档的例子是 `http://localhost:3000`。

我用 curl 确认过。请求带 `Origin: https://justmao.com` 时，响应有 `access-control-allow-origin` 标头。换成别的来源，响应就没有这个标头。

接着看“限速”：

![限速对话框：启用限速已开，请求 60，期间 1 分钟，限速技术是固定窗口，说明写固定窗口在固定间隔重置计数，滑动窗口较精确](rate-limit.webp){: w="500" h="440" }

官方文档写的默认值是每分钟 120 次，作用于同一个实例所有开启的端点。本站改成每分钟 60 次。

> 授权主机只管浏览器，不是访问控制。公开端点不需要验证，知道网址的人都能用 curl 或程序直接查询，用量也算在你的账上。限速一定要开，并按网站流量调整。
{: .prompt-warning }

在终端里调用一次 `/search`，确认端点正常。请求格式和组件发出的一样，把网址换成你的端点：

```bash
curl -X POST https://<ID>.search.ai.cloudflare.com/search \
  -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"怎么限制 coding agent 的权限"}]}'
```

响应是 JSON，`result.chunks` 是命中的块。每个块有 `score`（分数）、`text`（内容），以及 `item.key`（页面网址）和 `item.metadata` 里的标题、描述与预览图。

## 步骤 6：把搜索组件贴进网页

官方提供四个搜索组件，都是 Web Components（浏览器原生的自定义 HTML 标签），不需要 React 或其他框架：

| 组件 | 样子 |
| --- | --- |
| `search-bar-snippet` | 页面上的搜索框，结果显示在下拉列表 |
| `search-modal-snippet` | 搜索弹窗，按 Cmd/Ctrl+K 打开 |
| `chat-bubble-snippet` | 页面角落的浮动聊天按钮 |
| `chat-page-snippet` | 整页的聊天界面 |

这篇只演示搜索组件。最简单的做法是从公开端点加载组件，再把标签放进网页。这段是官方文档的示例，`<ID>` 换成你的端点：

```html
<script type="module" src="https://<ID>.search.ai.cloudflare.com/assets/v0.0.25/search-snippet.es.js"></script>

<search-bar-snippet
  api-url="https://<ID>.search.ai.cloudflare.com/"
  placeholder="Search..."
  max-results="10">
</search-bar-snippet>
```

我把 `<ID>` 换成本站的端点，插进本站的一个页面测试，搜索框可以正常查询：

![官方示例的搜索框：输入 Claude Code sandbox，下拉列表显示 Found 10 results，结果混着英文文章、英文与繁中的分类页，以及繁中、简中两篇文章](snippet-test.webp){: w="520" h="540" }

结果混进了其他语言和分类页，因为官方示例没有加任何筛选。只想搜特定路径时，可以在创建时设置路径过滤，或像本站在查询时筛选（见最后一节）。

官方示例的网址写 `v0.0.25`。我核实时，同一个端点也提供 `v0.0.43`，和 npm 上的最新版相同。

用打包工具的项目，也可以改用 npm 包：

```bash
npm install @cloudflare/ai-search-snippet
```

在前端代码的入口 `import "@cloudflare/ai-search-snippet";`，标签写法相同。

常用属性如下：

| 属性 | 作用 |
| --- | --- |
| `api-url` | 必填，公开端点的网址 |
| `placeholder` | 搜索框的提示文字 |
| `theme` | `light`、`dark` 或 `auto`（默认，跟随系统） |
| `max-results` | 一次向端点要几条结果 |
| `translations` | 界面文字的翻译，JSON 格式 |
| `show-url`、`show-date` | 在结果里显示网址与日期 |
| `request-options` | 附加在每次查询的请求内容，例如筛选条件 |
| `disable-analytics` | 停止把搜索词与点击发到端点的 `/stats` |

其中 `show-url`、`show-date` 只出现在官方的 React 示例。`request-options` 与 `disable-analytics` 文档没写，是我从 0.0.43 源码的属性列表查到的。其余都列在官方文档的属性表。

颜色与圆角可以用 `--search-snippet-` 开头的 CSS 变量调整，例如 `--search-snippet-primary-color`。

## 上线前确认费用与隐私

依官方 Limits & pricing 页，AI Search 自 2026-12-01 起开始计费。每月的免费额度与超量价格如下：

| 项目 | 每月免费额度 | 超量价格 |
| --- | --- | --- |
| 摄取（ingestion） | 500 万 tokens | 每百万 tokens 0.75 美元 |
| 存储 | 10 GB-month | 每 GB-month 2.00 美元 |
| 语义、向量、混合查询 | 1,000 次 | 每 1,000 次 0.75 美元 |
| 全文查询 | 1,000 次 | 每 1,000 次 0.10 美元 |

处理图片另计每百万 tokens 0.50 美元。AI Search 首页右侧的“用量”面板会显示当月用量，步骤 1 的截图右侧就是它。

组件会边输入边查询。0.0.43 的源码在读者停止输入约 300 毫秒后发出请求，可以用 `debounce-ms` 调整，所以输入一句话可能发出不止一次请求。

本站 11 月到截图时用了 16 次语义查询与 1.34M 摄取 tokens，都还在免费额度内。

隐私方面，要在网站的隐私政策写清楚三件事：

- 读者输入的搜索词会发到 Cloudflare。
- 组件默认会把搜索词与点击另外发到端点的 `/stats`。不想要的话加上 `disable-analytics`。
- 组件会在 localStorage 保存最近的结果与收藏。键名是 `search-snippet:recent-results` 与 `search-snippet:favorite-results`。

## 可选：把公开端点换成自己的域名

想让端点网址变成 `search.example.com` 这种形式，可以在“公共端点”标签页的“自订网域”设置。依官方文档，条件是：

- 公开端点要先打开。
- 主机名要属于同一个 Cloudflare 账号里、已激活的 zone（域名）。
- 每个实例只能设一个自定义域名，不能用通配符。
- DNS 要新增一条 CNAME 指向 `<ID>.search.ai.cloudflare.com`，而且要设成 **Proxied**，不能是 DNS only。

设好之后，可以关掉“启用公共网域”，让请求只能走自定义域名。官方文档也建议，想限制谁能查询时，在自定义域名前面再加 Cloudflare Access。

## 本站的做法（选读）

前面的步骤不需要 Jekyll，也不需要多语言。这一节记录本站集成时另外做的几个取舍，[PR #168](https://github.com/justmaocom/justmaocom.github.io/pull/168) 有完整的代码。

**三个语言各有一份 sitemap**。本站的繁中、简中、英文各自输出 sitemap，所以在“特定网站地图”填了三个网址。

![特定网站地图面板：列出 https://justmao.com/zh-CN/sitemap.xml、https://justmao.com/en/sitemap.xml、https://justmao.com/sitemap.xml 三个网址，底部提醒更新后会触发完整重新索引](sitemaps.webp){: w="1076" h="816" }

**用查询时的筛选取代路径过滤**。三个语言共用一个索引，所以不能在创建时只留一种语言。我改用组件的 `request-options`，每次查询都带上 `folder` 范围筛选，繁中页面发出的条件是这样的：

```json
{"body":{"ai_search_options":{"retrieval":{"filters":{"folder":{"$gte":"https://justmao.com/posts/","$lt":"https://justmao.com/posts0"}}}}}}
```

`0` 在字符顺序上紧接在 `/` 后面，所以这个范围刚好涵盖所有以 `https://justmao.com/posts/` 开头的网址。分类页和其他语言的文章都不会出现。

简中与英文页面把前缀换成 `/zh-CN/posts/` 与 `/en/posts/`。语言路径怎么分，见[这篇三语博客的设置](/posts/jekyll-blog-three-languages/)。

**组件放在站内**。本站用 npm 锁定 0.0.43，把 UMD 文件复制到站内，不从 Cloudflare 加载脚本。读者第一次点顶栏的搜索按钮或按 Ctrl/⌘+K 时，才加载组件，没用到搜索的读者不必多下载。

**深浅色跟着网站切换**。组件的 `theme` 不会跟着网站的深浅色切换，所以每次打开前，我按 `<html>` 的 `data-bs-theme` 设置一次。0.0.43 的深色变量只在系统是深色时才生效，本站另外在 CSS 补了 `[theme='dark']` 的变量。

**关掉组件的统计，并写进隐私政策**。本站加上 `disable-analytics`，避免搜索词绕过网站的同意流程发出，并在三个语言的隐私政策列出 localStorage 的两个键。

另外，本站用自定义域名 `search.justmao.com`，关掉了默认域名，限速设成每分钟 60 次。

## 结论

先在 Playground 确认结果合理，再打开公开端点、设好授权主机与限速，最后才把组件放上网页。上线前记得更新隐私政策，并在用量面板留意 12 月起的查询次数。

## 延伸阅读

- [AI Search 官方文档](https://developers.cloudflare.com/ai-search/)：功能总览与所有设置。
- [Add search to your website](https://developers.cloudflare.com/ai-search/how-to/add-search-to-your-website/)：官方的网站搜索教程。
- [Public endpoint](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/)：公开端点、授权主机与限速。
- [Embed search snippets](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/embed-search-snippets/)：搜索组件的属性与样式。
- [Website data source](https://developers.cloudflare.com/ai-search/configuration/data-source/website/)：爬虫的条件、路径过滤与 WAF 设置。
- [Limits & pricing](https://developers.cloudflare.com/ai-search/platform/limits-pricing/)：用量上限与计费。
- [Custom domains](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/custom-domains/)：公开端点改用自己域名的条件。