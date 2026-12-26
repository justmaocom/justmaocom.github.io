---
title: "网站要不要保留后端？我把 FastAPI 题库站改成纯静态"
description: "小网站还需要后端吗？我把自己的采购法题库网站拆成 12 项工作，逐项看能不能交给浏览器，或者在发布前先做好，最后去掉了 FastAPI 和 PostgreSQL。附新旧两版的实测对照、去掉后少了什么，以及动手前的检查清单。"
date: 2026-12-26 12:00:00 +0800
categories: [软件开发, Web应用]
tags: [github-pages, static-site, fastapi, postgresql, software-architecture, side-project]
media_subpath: /assets/img/posts/remove-backend-static-site-github-pages/
image:
  path: cover.zh-CN.webp
  alt: "后端的 12 项工作，6 项交给浏览器、3 项在发布前做好、3 项不再需要，题库网站照样能练习。"
mermaid: true
faq:
  - question: "GitHub Pages 可以跑 FastAPI 或 PostgreSQL 吗？"
    answer: "不行。GitHub Pages 是静态网站托管服务，只发布 HTML、CSS 和 JavaScript 这类文件。需要服务器程序或数据库时，要另外找地方放。"
  - question: "没有后端，网站还能记住用户的记录吗？"
    answer: "可以，存在浏览器的 localStorage 里，关掉浏览器也还在。但记录只留在那一个浏览器里，换设备看不到，清除网站数据就没了。"
  - question: "改成纯静态后，用户看得到题库的答案吗？"
    answer: "看得到。3,592 道题的正确答案都在 questions.json 里，打开文件就能查。这份题库的答案官方本来就公开，所以我可以接受，正式考试就不适合这样做。"
  - question: "旧的练习记录有迁移到新版吗？"
    answer: "repo 里没有看到迁移旧记录的代码，新版也不会读取旧版用的标识符。如果你的用户在意旧记录，要在旧站关掉之前先导出。"
  - question: "没有数据库，题库要怎么更新？"
    answer: "在自己的电脑上重新导出 questions.json，commit 之后推到 GitHub，网站就会更新。另外有一个每周运行的检查，发现官方题库有新版就开 issue 提醒。"
---

在我的采购法题库网站做完一轮 20 题，浏览器原来要调用后端 23 次，现在是 0 次。

网站要不要保留后端，先看它做的事能不能交给浏览器，或者在发布前就做好。都可以，就能去掉。

我去掉了 FastAPI 和 PostgreSQL，删了 3,881 行，抽题、对答案和弱项统计都还在。代价是答案会公开，成绩网址也不能换浏览器打开。

> 这是我自己的项目 [gpa-question-webapp](https://github.com/justmaocom/gpa-question-webapp)。旧版以 commit `b29fe3f` 为准，新版以 `074c1ce` 为准，查证时间是 2026-12-26（台北时间）。两版都在 macOS 本机运行，旧版用 Docker 29.8.2，再用 Playwright 1.66.0 的 Chromium 各做一轮练习。
{: .prompt-info }

## 先看结论：要跨设备、多人共用或保密，才保留后端

这里说的后端，是在服务器上运行的程序和数据库。云函数和托管数据库也算，不一定要自己维护主机。

| 你的网站需要 | 后端 | 依据 |
| :- | :- | :- |
| 每个人看到的内容都一样 | 不用 | [GitHub](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages) |
| 记录只在同一个浏览器看 | 不用 | 本文实测 |
| 换设备也看得到记录 | 要 | 本文实测 |
| 多人共用会变动的数据 | 要 | 我的判断 |
| 不能先让人看到的答案 | 要 | 本文实测 |
| 用密钥调用别人的服务 | 要 | [Stripe](https://docs.stripe.com/keys) |
| 不能篡改的成绩或权限 | 要 | [OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html) |

我的题库网站只涉及前两行，所以去得掉。但要确定只涉及前两行，得先把后端做的每件事都列出来。

## 原来的后端做 12 件事，浏览器接走 6 件

我按照 `b29fe3f` 的路由（网址对应到哪段代码）和数据表，列出后端的每一项工作，再对应到新版由谁来做。左栏链接到旧代码，右栏链接到新代码。

| 旧版的工作 | 现在谁来做 |
| :- | :- |
| [抽题、打乱顺序](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L32-L97) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/index.html#L298-L338) |
| [对答案](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L100-L170) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L178-L192) |
| [拦下重复作答](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L119-L128) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L139-L169) |
| [算这次的成绩](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L228-L280) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/results.html#L79-L138) |
| [统计各类别弱项](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L173-L225) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/weakness.html#L79-L153) |
| [保存作答记录](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/models/database.py#L93-L133) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/app.js#L4-L10) |
| [返回四个页面](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/main.py#L14-L40) | [发布前](https://github.com/justmaocom/gpa-question-webapp/tree/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs) |
| [列出类别和题数](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/categories.py#L11-L42) | [发布前](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/home_page.py#L11-L32) |
| [导入、更新题库](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/ingestion/base.py#L28-L100) | [发布前](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/cli.py#L28-L102) |
| [另一个随机取题 API](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/questions.py#L12-L47) | 不需要，没有页面用它 |
| [健康检查](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/health.py#L6-L8) | 不需要，没有服务器了 |
| [数据库结构和迁移](https://github.com/justmaocom/gpa-question-webapp/tree/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/alembic/versions) | 不需要，没有数据库了 |

“发布前”是指我在自己的电脑上跑一次导出命令，把生成的文件 commit 进 repo。GitHub Pages 只负责把这些文件发出去。

换成你的网站，每一项工作都可以按下面的顺序问。

```mermaid
flowchart TD
  A[后端的一项工作] --> B{还有人用吗？}
  B -->|没有| X[直接删掉]
  B -->|有| C{要保密或共用？}
  C -->|要| K[留在后端]
  C -->|不用| D{人人结果都一样？}
  D -->|一样| P[发布前做好]
  D -->|不一样| W[交给浏览器]
```

表里的“列出类别和题数”最容易看错。旧版首页由 FastAPI 返回，看起来内容应该都在 HTML 里，实际上只有“載入中...”（加载中）。14 个类别要等 JavaScript 调用 API 才会出现，不执行 JavaScript 的爬虫就看不到。

刚改成纯静态时，这个问题还在，直到 12 月 24 日的 [`1a9c85a`](https://github.com/justmaocom/gpa-question-webapp/commit/1a9c85a07d6431100e1f0a2d51aecd4472b9f71b) 才把类别和题数写进首页。解决它的是发布前那次导出，跟有没有后端无关。

## 为什么去得掉：旧版的记录本来就跟着浏览器

12 项里，我觉得最需要想清楚的是保存记录，因为数据库看起来就是为了它存在。[`5ece02a`](https://github.com/justmaocom/gpa-question-webapp/commit/5ece02ae6083db792cff7bab5aaca3eaa3275bc6) 的 commit 信息写的理由是：弱项记录原本就是一个浏览器一份，后端没有东西要服务了。

旧版没有登录功能，靠一串随机的标识符（UUID）认人。第一次练习时，[浏览器会生成这串 UUID](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/templates/index.html#L58-L65)，存进 localStorage，也就是浏览器替每个网站保管数据的地方。作答记录则存在服务器的 PostgreSQL 里，要用这串 UUID 才查得到。

所以换一个浏览器，UUID 不同，就查不到原来的记录。我在旧版导入第 1 类的 56 题，用两个互相独立的浏览器环境打开，A 先做完 20 题，再到 B 看弱项分析。

![旧版的弱项分析页：左边的浏览器 A 显示整体正确率 60%、答对 12 题，右边的浏览器 B 显示还没有练习记录](old-two-browsers.webp){: w="1114" h="712" }
_同一个旧版网站，左边是做完 20 题的 A，右边是还没练习的 B_

我把几种情况在两版都试了一次。

| 情况 | 旧版 | 新版 |
| :- | :- | :- |
| 换浏览器看弱项 | 没有记录 | 没有记录 |
| 清除网站数据后看弱项 | 没有记录 | 没有记录 |
| 换浏览器打开成绩页 | 看得到 | 看不到 |
| 做 3 题后刷新页面 | 进度归零 | 进度还在 |

就弱项记录来说，两版对用户没有差别。清除网站数据之后，旧版的记录其实还在 PostgreSQL 里，我把原来的 UUID 填回浏览器，数字又出现了。可是网站没有地方让你填，一般人也不会记下那串标识符。

既然只有这个浏览器用得到，新版就直接把统计存进 localStorage。

```javascript
function loadStats() {
    return JSON.parse(localStorage.getItem('gpa_stats')) || {sessions: 0, categories: {}};
}

function saveStats(stats) {
    localStorage.setItem('gpa_stats', JSON.stringify(stats));
}
```
{: file="docs/app.js" }

我在新版做完 20 题后，浏览器里存的就是下面这些：练习过几次，以及每个类别作答几题、答对几题。

```json
{
  "sessions": 1,
  "categories": {
    "1": {"name": "政府採購全生命週期概論", "total": 20, "correct": 14}
  }
}
```

## 我怎么改：先加入静态版，再移除后端

我做这个网站，是因为[老婆报名了采购法资格考试](/posts/gpa-question-webapp-study-loop/)。她考过之后，我就想把网站关掉，旧站也在 2026 年 10 月关了。后来想到还有别的考生在努力备考，他们也需要它，就又重新开放了。

现在线上的是静态版，主要改动都在 12 月 4 日的两个 commit 里。[`311c0ee`](https://github.com/justmaocom/gpa-question-webapp/commit/311c0ee6173dc2f9973c4d0c6769677cb5099362) 先在 `docs/` 加入静态网站和导出命令，`5ece02a` 再移除 API、模板、数据模型、数据库迁移和 Docker 配置。

![旧版的题目和作答都要经过 FastAPI 和 PostgreSQL，新版在发布前把 PDF 导出成 questions.json，再由浏览器抽题、对答案和存统计](before-after.zh-CN.webp){: w="800" h="450" }

移除后端的 commit 动了 41 个文件，加 107 行、删 3,881 行，其中 882 行是包锁定文件 `uv.lock`。直接依赖的 Python 包从 11 个减到 2 个，都是解析题库文件用的。

分成两个 commit 的好处，是想反悔时可以只还原删除那一步。不过这条退路会过期。我在 12 月 26 日的版本上试着还原 `5ece02a`，已经有 5 个文件冲突。

这两个 commit 只隔 78 秒，题库文件又过了 41 分钟才加入，所以别把它当成“先上线试用再删”的范例。我建议中间留一段时间，让静态版先上线，按同一套流程走过一遍再删。我就是把两版并排跑，才看到成绩页的差别。

测试也要一起搬。`5ece02a` 删掉了 21 个 API 测试，包括对答案和弱项排序。现在 repo 里的 26 个测试全部通过，但检查的是解析、导出和页面，没有测到浏览器里的计分，我觉得这是目前还欠的一块。

## 去掉后要接受什么

### 答案变成公开的

旧版返回题目时不附正确答案，作答之后服务器才告诉你。新版把整份题库交给浏览器，[`questions.json`](https://justmao.com/gpa-question-webapp/questions.json) 里的 3,592 道题都带着正确答案，打开文件就看得到。

这份题库的题目和答案，[台湾的公共工程委员会](https://web.pcc.gov.tw/psms/plrtqdm/questionPublic/indexReadQuestion)本来就公开，所以我可以接受。换成正式考试就不行。

### 成绩页只能在原来的标签页看

`5ece02a` 的 commit 信息说，静态版做得到服务器原来做的每一件事。我实测找到一个例外。

旧版的成绩页网址带着练习编号，我把 A 的网址拿到 B 打开，看得到 12 / 20。新版把这次的作答放在 sessionStorage，[根据 MDN 的说明](https://developer.mozilla.org/en-US/docs/Web/API/Window/sessionStorage)，它只属于一个标签页，关掉就清除。所以在同一个浏览器打开新标签页，也只会看到“無法載入結果”（无法加载结果）。

### 记录更简略，也没有备份

旧版的数据库留着每一题的作答，新版只留每个类别的总数。以后想加“只练错过的题目”，就得先改存储格式。

存在 localStorage 的记录也可能被浏览器清掉。[根据 MDN 的说明](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria)，Safari 开启防止跨站跟踪时，如果使用浏览器的七天里都没有点过这个网站，就会删除它存的数据。旧版的 UUID 也放在 localStorage，会遇到同样的问题。

旧的记录也没有跟过来。repo 里没有看到迁移代码，新版也不会读取旧版的 UUID。

### 更新题库要重新发布

以前把新题目导入数据库，网站马上就有。现在要在自己的电脑上重新导出 `questions.json`，commit 之后推到 GitHub。

为了知道官方题库什么时候改版，12 月 6 日的 [`de3d2f9`](https://github.com/justmaocom/gpa-question-webapp/commit/de3d2f97521dc6c90774e63896646a71d4fa4222) 加了一个 GitHub Actions 定时任务，每周检查一次，有新版就开 issue。

定时任务也不能完全放着不管。它设定在周一早上 9 点，到 12 月 26 日为止自动跑了三次，实际时间是 17:31、23:20 和 14:57。[GitHub 的文档](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)也写明，高峰时段会延后，公开的 repo 如果 60 天没有任何活动，定时任务会自动停用。

### 第一次要下载整份题库

旧版只返回你选的那 20 题。新版一打开首页就下载整份 `questions.json`，原始大小 1,143,338 bytes，用 gzip 压缩后是 216,088 bytes。

我觉得两百多 KB 对这个网站还可以，但题库如果大上十倍，我会先按类别拆成几个文件。

## 什么时候要保留后端

如果题库网站以后要做下面这几件事，我会把后端加回来。

- **登录后在手机和电脑上接着练**：记录要放在两边都连得到的地方，localStorage 做不到。
- **让老师看全班的成绩**：很多人的数据要集中在一起，还要管谁能看谁的。
- **用来正式考试**：答案不能先发到浏览器，成绩也不能在浏览器里算，因为用户可以自己改 localStorage。OWASP 的建议也是，就算浏览器检查过，服务器还是要再验证一次。
- **用 AI 解释答案**：调用 AI 服务要用密钥，放进网页就等于公开。Stripe 的文档也写明，密钥不能放在浏览器运行的代码里。
- **收费**：GitHub Pages 的[使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)写明，不能用来经营网络生意，也不该用来传输密码或信用卡号。

GitHub Pages 是静态网站托管服务，只发布 HTML、CSS 和 JavaScript 这类文件。所以真的需要后端时，FastAPI 和 PostgreSQL 都得另外找地方放。

不过，需要其中一项，不代表整个后端都要留着。我会只替那一项写一个小服务，其他页面照样做成静态文件。

## 动手前先检查这几件事

下面的清单可以直接复制，按顺序做。

- [ ] 列出每条路由、每张数据表和每个定时任务
- [ ] 逐项标上：浏览器、发布前、不需要、留在后端
- [ ] 用另一个浏览器打开现在的网站，记下哪些东西还看得到
- [ ] 打开准备公开的文件，找有没有答案、密钥和个人信息
- [ ] 量数据文件压缩后的大小
- [ ] 决定旧记录要不要迁移，要迁移就在旧站关掉之前导出
- [ ] 把计分、权限这类测试搬到新版
- [ ] 让静态版先上线，按同一套流程走一遍
- [ ] 把旧网址重定向到新网址
- [ ] 最后才删后端，单独放一个 commit

量压缩后的大小用这行命令，把网址换成你的文件。

```bash
curl -sS -H 'Accept-Encoding: gzip' -o /dev/null -w '%{size_download}\n' https://justmao.com/gpa-question-webapp/questions.json
```

它会打印出实际下载了多少 bytes，我在 12 月 26 日量到的是 `216088`。

如果只有时间做一项，我建议做第三项。它会告诉你，用户现在到底有没有用到服务器上的那份数据。

## 常见问题

**GitHub Pages 可以跑 FastAPI 或 PostgreSQL 吗？**

不行。GitHub Pages 是静态网站托管服务，只发布 HTML、CSS 和 JavaScript 这类文件。需要服务器程序或数据库时，要另外找地方放。

**没有后端，网站还能记住用户的记录吗？**

可以，存在浏览器的 localStorage 里，关掉浏览器也还在。但记录只留在那一个浏览器里，换设备看不到，清除网站数据就没了。

**改成纯静态后，用户看得到题库的答案吗？**

看得到。3,592 道题的正确答案都在 questions.json 里，打开文件就能查。这份题库的答案官方本来就公开，所以我可以接受，正式考试就不适合这样做。

**旧的练习记录有迁移到新版吗？**

repo 里没有看到迁移旧记录的代码，新版也不会读取旧版用的标识符。如果你的用户在意旧记录，要在旧站关掉之前先导出。

**没有数据库，题库要怎么更新？**

在自己的电脑上重新导出 questions.json，commit 之后推到 GitHub，网站就会更新。另外有一个每周运行的检查，发现官方题库有新版就开 issue 提醒。

## 延伸阅读

- [采购法 PDF 题库变成不靠题序记忆的练习网站](/posts/gpa-question-webapp-study-loop/)：旧版怎么解析 PDF、出题和计算弱项。
- [Jekyll 多语言博客：用 polyglot 维护繁简英三版](/posts/jekyll-blog-three-languages/)：另一个放在 GitHub Pages 的静态网站，三种语言都在发布前生成。
- [Cloudflare AI Search 设置教程：给自己的网站加上语义搜索](/posts/cloudflare-ai-search-site-search/)：静态网站只把搜索这一项交给外部服务。
- [agent-browser 入门：让 AI 自己打开浏览器检查成果](/posts/agent-browser-ai-test-web-pages/)：删后端之前，可以请 AI 把两版的流程各走一遍。
- [MDN：Window.localStorage](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage)：数据什么时候会留着、什么时候会清掉。
- [GitHub Pages 的使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)：网站大小、流量和禁止的用途。
