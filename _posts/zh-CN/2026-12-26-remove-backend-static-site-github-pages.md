---
title: "网站要不要保留后端？我把 FastAPI 题库站改成纯静态"
description: "小网站到底要不要留后端？如果记录要换设备看、数据要多人共用，或者有内容怕别人看到或乱改，就得留；都没有，就可以考虑去掉。我把自己的题库网站改成了纯静态，新旧两版都实测过，这篇告诉你去掉后端会少什么，动手前要检查哪些事。"
date: 2026-12-26 12:00:00 +0800
categories: [软件开发, Web应用]
tags: [github-pages, static-site, fastapi, postgresql, software-architecture, side-project]
media_subpath: /assets/img/posts/remove-backend-static-site-github-pages/
image:
  path: cover.zh-CN.webp
  alt: "后端原来做的 12 件事，6 件交给浏览器，3 件在发布前做好，3 件不用再做，题库网站照样能刷题。"
mermaid: true
faq:
  - question: "GitHub Pages 能跑 FastAPI 或 PostgreSQL 吗？"
    answer: "不能。GitHub Pages 只负责把做好的 HTML、CSS、JavaScript 这类文件发给访客，不能运行后端程序和数据库。需要后端的话，得另外找地方部署。"
  - question: "没有后端，网站还能记住用户的记录吗？"
    answer: "能。记录可以存在浏览器的 localStorage 里，关掉浏览器再打开也还在。但它只留在这一个浏览器里，换设备就看不到，清除网站数据后也就没了。"
  - question: "改成纯静态后，用户能看到题库的答案吗？"
    answer: "能。3,592 道题的正确答案都在 questions.json 里，打开文件就能看到。这份题库的答案官方本来就公开，所以我可以接受，正式考试就不适合这样做。"
  - question: "旧版的练习记录搬到新版了吗？"
    answer: "就我查到的，没有。项目代码里没有看到搬旧记录的部分，新版也不会读取旧版用来认人的那串编号。如果你的用户在意旧记录，要在旧站关闭之前先导出。"
  - question: "没有数据库，题库怎么更新？"
    answer: "在自己的电脑上重新导出 questions.json，提交并推送到 GitHub，网站就会更新。另外有一个每周运行一次的检查，发现官方题库有新版，就在 GitHub 上自动开一条提醒（issue）。"
---

你的小网站，真的用得上后端吗？2026 年 12 月，我把自己题库网站的后端，也就是跑在服务器上的那套程序和数据库，整个去掉了。抽题、对答案、统计弱项，现在照样能用。

这个网站是给准备台湾采购法考试的人刷题用的。以前做一轮 20 题，除了网页本身要由后端发来，还得通过接口（API）找后端 23 次，比如要题目、交答案。现在是 0 次，服务器和数据库也不用再维护了。代价也有：题库的答案谁都能看到，成绩页也只能在原来的标签页里看，网址拿到别处就看不到成绩了。

你的网站能不能也这样改，就看后端现在做的事能不能挪到别处：要么交给用户的浏览器，要么在发布之前就做好。如果都可以，后端就能去掉，网上只需要放一批做好的文件，这就是标题里说的“纯静态”。

> 这是我自己的项目 [gpa-question-webapp](https://github.com/justmaocom/gpa-question-webapp)。新旧两版我都在自己的电脑上跑起来，各做了一轮练习，核对日期是 2026-12-26（台北时间）。
>
> 想对照代码的话，旧版看 `b29fe3f`，新版看 `074c1ce`。这是每次提交代码时生成的编号，下文出现的类似编号也是。测试用的是 macOS 和 Chromium 浏览器。旧版用 Docker 29.8.2（打包、运行程序的工具）启动，做题用 Playwright 1.66.0（自动操作浏览器的工具）完成。
{: .prompt-info }

## 先看结论：换设备要看、多人要共用、怕别人看到或乱改，才需要后端

对照这张表，看看你的网站符合哪几行。

| 你的网站 | 后端 | 依据 |
| :- | :- | :- |
| 每个人看到的内容都一样 | 不用 | [GitHub](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages) |
| 记录只在同一个浏览器里看 | 不用 | 本文实测 |
| 换了设备，还要看到记录 | 要 | 本文实测 |
| 多人共用一份会变的数据 | 要 | 我的判断 |
| 答案不能提前让人看到 | 要 | 本文实测 |
| 要用到不能公开的密钥 | 要 | [Stripe](https://docs.stripe.com/keys) |
| 成绩或权限不能让人乱改 | 要 | 我的判断<br>[OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html) |

这里说的后端，也包括放在云平台上、不用自己维护的程序和数据库，比如云函数和托管数据库。另外有三行要多说一句：

- **换设备**：我是在同一台电脑上换了个浏览器来测的，没有真的换一台设备。
- **不能公开的密钥**：这种密钥相当于你的网站使用别家服务时的密码。比如支付服务 Stripe 的文档说，publishable key（可以公开的密钥）能放在浏览器里，secret key（要保密的密钥）不行。
- **成绩或权限**：OWASP 是推广网站安全的组织，它那一页讲的是用户填的内容要怎么检查：浏览器检查过了，服务器还要再查一遍。我觉得成绩和权限也是这个道理，所以这一行写的是我的判断，OWASP 只是参考。

我的题库网站只符合前两行，所以后端可以去掉。想知道你的网站符合哪几行，先把后端做的事一件件列出来。

## 后端原来做 12 件事，一半交给了浏览器

旧版的后端是用 FastAPI（写后端用的 Python 工具）写的，数据存在 PostgreSQL 数据库里。我翻了一遍旧版的代码和数据表，列出后端做的每件事，再看新版改由谁来做。想看代码可以点表里的链接，左边是旧版，右边是新版。

| 旧版后端做的事 | 现在谁来做 |
| :- | :- |
| [抽题、打乱顺序](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L32-L97) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/index.html#L298-L338) |
| [对答案](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L100-L170) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L178-L192) |
| [不让同一题答两次](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L119-L128) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L139-L169) |
| [算这一轮的成绩](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L228-L280) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/results.html#L79-L138) |
| [统计每类题的弱项](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L173-L225) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/weakness.html#L79-L153) |
| [保存答题记录](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/models/database.py#L93-L133) | [浏览器](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/app.js#L4-L10) |
| [提供四个网页](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/main.py#L14-L40) | [发布前](https://github.com/justmaocom/gpa-question-webapp/tree/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs) |
| [列出类别和题数](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/categories.py#L11-L42) | [发布前](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/home_page.py#L11-L32) |
| [导入、更新题库](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/ingestion/base.py#L28-L100) | [发布前](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/cli.py#L28-L102) |
| [另一个随机<br>出题的接口](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/questions.py#L12-L47) | 不需要，没有页面用它 |
| [检查服务器是否正常](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/health.py#L6-L8) | 不需要，没有服务器了 |
| [建数据表、改表结构](https://github.com/justmaocom/gpa-question-webapp/tree/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/alembic/versions) | 不需要，没有数据库了 |

“发布前”的意思是，我先在自己的电脑上把文件准备好，再提交到 GitHub 上的代码仓库。四个网页是事先写好的，剩下的工作交给一条导出命令，它只做两件事：生成题库文件 `questions.json`，并把类别和题数写进首页。GitHub Pages 是 GitHub 提供的网站托管服务，只负责把这些做好的文件发给访客。

你也可以照着下面这张图，把自己网站后端做的事一件件过一遍。图里的“记录”也包括多人共用、会变的数据，但不包括网页、题库这类人人看到都一样的内容。

```mermaid
flowchart TD
  A[后端做的一件事] --> B{还有人用吗？}
  B -->|没有| X[直接删掉]
  B -->|有| C{记录要换设备看或共用？}
  C -->|要| K[留在后端]
  C -->|不用| E{怕别人看到或乱改？}
  E -->|怕| K
  E -->|不怕| D{每个人结果都一样？}
  D -->|一样| P[发布前做好]
  D -->|不一样| W[交给浏览器]
```

如果你在意搜索引擎能不能读到网页内容，要留意一点：这和有没有后端是两回事，要看内容有没有直接写在网页里。表里的“列出类别和题数”就是例子。

旧版的首页由后端发出来，类别那一块却只写着“載入中...”（加载中）。要等网页里的 JavaScript 程序从后端拿到数据，类别列表才会出现。搜索引擎会派程序（爬虫）来读网页，不运行 JavaScript 的爬虫就看不到这份列表。

刚去掉后端的时候，这个问题还在。直到 12 月 24 日的 [`1a9c85a`](https://github.com/justmaocom/gpa-question-webapp/commit/1a9c85a07d6431100e1f0a2d51aecd4472b9f71b) 这次提交，导出命令才开始在发布前把类别和题数直接写进首页。

## 为什么能去掉：旧版的弱项记录，换个浏览器本来就看不到

这 12 件事里，我觉得最需要想清楚的是保存答题记录，因为数据库看起来就是为它准备的。去掉后端的那次提交是 [`5ece02a`](https://github.com/justmaocom/gpa-question-webapp/commit/5ece02ae6083db792cff7bab5aaca3eaa3275bc6)，提交信息里写的理由是：弱项记录本来就是一个浏览器一份，后端已经没有事要做了。

旧版没有登录功能，弱项分析靠一串随机编号认人。你第一次练习时，[浏览器会生成这串编号](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/templates/index.html#L58-L65)，存进 localStorage，也就是浏览器给每个网站存数据的地方。答题记录虽然存在服务器的数据库里，但没有这串编号，弱项分析就不知道哪些是你的。

所以换个浏览器，编号就不一样了，弱项分析里也就看不到原来的记录。我实际试了一次。

我在同一台电脑上打开两个互相独立的浏览器环境，先在 A 里做完 20 题，再到 B 里看弱项分析。测试用的题，是把新版题库第 1 类的 56 题转成旧格式，再导入旧版的。

![旧版的弱项分析页：左边的浏览器 A 显示整体正确率 60%、答对 12 题，右边的浏览器 B 显示还没有练习记录](old-two-browsers.webp){: w="1114" h="712" }
_同一个旧版网站（界面是繁体中文）。左边的 A 做完了 20 题，整体正确率 60%；右边的 B 还没练过，所以显示没有练习记录_

除了换浏览器，我还试了另外几种情况，新旧两版都测了。

| 情况 | 旧版 | 新版 |
| :- | :- | :- |
| 换个浏览器看弱项 | 没有记录 | 没有记录 |
| 清除网站数据后看弱项 | 没有记录 | 没有记录 |
| 换个浏览器打开成绩页 | 能看到 | 看不到 |
| 做 3 题后刷新页面 | 进度归零 | 进度还在 |

只看弱项记录，两版对用户来说没有差别。清除网站数据之后，旧版的记录其实还在数据库里，我把原来的编号填回浏览器，数字又出来了。可是网站上没有地方可以填，一般人也不会去记这串编号。

刷新页面那一项，反而是新版更好：做到一半刷新，进度还在。

既然弱项记录只有同一个浏览器用得到，新版就直接把它存进 localStorage。下面这段代码负责读取和保存，看不懂也不影响往下读。

```javascript
function loadStats() {
    return JSON.parse(localStorage.getItem('gpa_stats')) || {sessions: 0, categories: {}};
}

function saveStats(stats) {
    localStorage.setItem('gpa_stats', JSON.stringify(stats));
}
```
{: file="docs/app.js" }

我在新版做完 20 题，浏览器里存下来的就是这些：练了几次，每个类别答了几题、答对几题。`name` 后面的繁体中文是第 1 类的名称。

```json
{
  "sessions": 1,
  "categories": {
    "1": {"name": "政府採購全生命週期概論", "total": 20, "correct": 14}
  }
}
```

## 我是怎么改的：先加静态版，再删后端

我做这个网站，是因为[家人报名了采购法资格考试](/posts/gpa-question-webapp-study-loop/)。家人考过之后，我就想把网站关掉，旧站也在 2026 年 10 月关了。后来想到还有别的考生在努力备考，他们也需要这个网站，就又重新开放了。

现在线上的是静态版，主要的改动在 12 月 4 日的两次提交里。第一次是 [`311c0ee`](https://github.com/justmaocom/gpa-question-webapp/commit/311c0ee6173dc2f9973c4d0c6769677cb5099362)，加入静态版网页和导出命令。第二次就是前面说的 `5ece02a`，删掉后端的接口、网页模板、数据库相关的代码和 Docker 配置。

![旧版的题目和答题都要经过 FastAPI 和 PostgreSQL，新版在发布前把 PDF 导出成 questions.json，再由浏览器抽题、对答案和存统计](before-after.zh-CN.webp){: w="800" h="450" }

删后端的那次提交动了 41 个文件，加了 107 行，删了 3,881 行。删掉的行里，有 882 行来自 `uv.lock`，这个文件只用来记录第三方包（别人写好、直接拿来用的代码）各装了哪个版本。项目直接用到的 Python 第三方包从 11 个减到 2 个，剩下的 2 个都用来解析题库文件。

分成两次提交，好处是反悔时可以只撤销“删后端”这一步。不过后来的改动一多，撤销就没那么容易了。12 月 26 日，我在当时最新的 `074c1ce` 上试着撤销 `5ece02a`，有 5 个文件冲突，每一处都要自己决定留哪个版本。

这两次提交只隔了 78 秒，题库文件又过了 41 分钟才加进代码仓库。所以别把我的做法当成“先上线试用，再删后端”的范例。

我建议中间留一段时间：先让静态版上线，把旧版的操作在新版上走一遍，再删后端。我就是把两版放在一起跑，才发现成绩页不一样。

用来自动检查功能是否正常的测试，也要跟着搬过去。`5ece02a` 删掉了 21 个接口测试，对答案和弱项排序都在里面。现在的 26 个测试全部通过，但检查的是题库解析、导出和页面，没有测到浏览器里的计分。我觉得这是目前还缺的一块。

## 去掉后端，要付出哪些代价

### 答案谁都能看到

旧版出题时不会附上正确答案，你答完之后，服务器才告诉你。新版把整份题库都交给浏览器，[`questions.json`](https://justmao.com/gpa-question-webapp/questions.json) 里的 3,592 道题都带着正确答案，打开文件就能看到。

这份题库的题目和答案，[台湾的公共工程委员会](https://web.pcc.gov.tw/psms/plrtqdm/questionPublic/indexReadQuestion)本来就公开，所以我可以接受。换成正式考试就不行。

### 成绩页只能在原来的标签页里看

`5ece02a` 的提交信息说，服务器原来做的每一件事，静态版都做得到。我实测找到一个例外，就是成绩页。

旧版成绩页的网址里带着这次练习的编号。我把 A 的网址拿到 B 里打开，照样能看到 12 / 20 的成绩。

新版把这一轮的答题情况放在 sessionStorage，也就是浏览器里的临时存储。[根据 MDN 的说明](https://developer.mozilla.org/en-US/docs/Web/API/Window/sessionStorage)（MDN 是网页技术的文档网站），这种存储只属于一个标签页，关掉标签页就会清除。所以哪怕是同一个浏览器，在新标签页里打开成绩页，也只会看到“無法載入結果”（无法加载结果）。

### 记录更简略，也没有备份

旧版的数据库里存着每一题的答题情况，新版长期留下来的只有每个类别的总数。以后想加“只练错题”的功能，就得先改记录的存法。

新版的记录只存在浏览器里，还可能被浏览器清掉。[根据 MDN 的说明](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria)，Safari 开启“阻止跨网站跟踪”后，如果最近使用浏览器的七天里，你都没在这个网站上点击或操作过，网页程序存下的数据就会被删除。localStorage 里的数据也包括在内，旧版认人用的编号同样存在那里，会遇到一样的问题。

就我查到的，旧版的记录也没有搬过来。我在项目代码里没有看到搬旧记录的部分，新版也不会读取旧版的编号。

### 更新题库要重新发布

以前把新题导入数据库，网站上立刻就有。现在要在自己的电脑上重新导出 `questions.json`，再提交并推送到 GitHub。

为了知道官方题库什么时候更新，我在 12 月 6 日的 [`de3d2f9`](https://github.com/justmaocom/gpa-question-webapp/commit/de3d2f97521dc6c90774e63896646a71d4fa4222) 里加了一个每周运行一次的检查。它用的是 GitHub Actions，也就是 GitHub 的自动运行服务，发现有新版，就在 GitHub 上自动开一条提醒（issue）。

这个检查不一定准时，也可能自己停掉。它设定在每周一早上 9 点，到 12 月 26 日为止自动运行了三次，实际时间是 17:31、23:20 和 14:57。[GitHub 的文档](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)也说，高峰时段可能会延迟；公开的仓库如果 60 天没有任何活动，定时任务会自动停用。

### 第一次打开要下载整份题库

旧版只会发来你这一轮要做的题。新版一打开首页，就会下载整份 `questions.json`。文件原本约 1.1 MB（1,143,338 字节），用 gzip（网页传输常用的压缩格式）压缩后约 216 KB（216,088 字节）。

我觉得两百多 KB 对这个网站来说还可以。如果题库变成现在的十倍，我会先按类别拆成几个文件。

## 要登录、收费或正式考试，还是得有后端

如果题库网站以后要做下面这几件事，我会把后端加回来。

- **登录后在手机和电脑上接着练**：记录要放在两边都能读到的地方，localStorage 做不到。
- **让老师看全班的成绩**：很多人的数据要集中存放，还要管好谁能看谁的。
- **用来正式考试**：答案不能提前发到浏览器，成绩也不能在浏览器里算，因为用户自己就能改浏览器里存的数据。我觉得前面提到的 OWASP 那条原则在这里也适用：浏览器检查过了，服务器还要再查一遍。
- **用 AI 讲解答案**：使用 AI 服务要有不能公开的密钥，放进网页就等于公开了。Stripe 的文档也说，secret key 不能放在浏览器运行的代码里。
- **收费**：除了要加后端，网站也得换个地方放。GitHub Pages 的[使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)写明，不能把它当成免费主机来做线上生意，也不该用它传输密码或信用卡号。

GitHub Pages 运行不了 FastAPI 和 PostgreSQL，所以真的需要后端时，得另外找地方部署。不过，就算需要上面某一项功能，也不用把整个后端都留着。我会只为那一项写一个小服务，其他页面照样做成静态文件。

## 动手之前，先过一遍这份清单

清单可以直接复制，按顺序做。不写代码的话，可以发给帮你做网站的人一起看。

- [ ] 列出后端的每个网址和接口、每张数据表、每个定时任务
- [ ] 给每一项写上去处：浏览器、发布前、不需要、留在后端
- [ ] 换个浏览器打开现在的网站，记下还能看到哪些内容
- [ ] 打开准备公开的文件，检查有没有答案、不能公开的密钥和个人信息
- [ ] 看看数据文件压缩后有多大
- [ ] 决定旧记录要不要搬，要搬就在旧站关闭之前导出
- [ ] 把对答案、计分这类测试搬到新版
- [ ] 先让静态版上线，把旧版的操作在新版上走一遍
- [ ] 让旧网址自动跳转到新网址
- [ ] 最后再删后端，单独提交一次

想知道文件压缩后有多大，可以在终端（输入命令的窗口）里运行下面这行，把末尾的网址换成你自己文件的网址。

```bash
curl -sS -H 'Accept-Encoding: gzip' -o /dev/null -w '%{size_download}\n' https://justmao.com/gpa-question-webapp/questions.json
```

它会显示实际下载了多少字节。我在 12 月 26 日测到的是 `216088`，约 216 KB。

如果只有时间做一项，我建议做第三项，换个浏览器打开现在的网站。换了浏览器还能看到个人记录，就说明用户真的在用服务器上的数据，去掉后端之前要先想好怎么办。我的旧版换了浏览器，弱项记录就看不到了，成绩页用原来的网址却还能打开。到了新版，同样的做法就看不到成绩了。

## 常见问题

**GitHub Pages 能跑 FastAPI 或 PostgreSQL 吗？**

不能。GitHub Pages 只负责把做好的 HTML、CSS、JavaScript 这类文件发给访客，不能运行后端程序和数据库。需要后端的话，得另外找地方部署。

**没有后端，网站还能记住用户的记录吗？**

能。记录可以存在浏览器的 localStorage 里，关掉浏览器再打开也还在。但它只留在这一个浏览器里，换设备就看不到，清除网站数据后也就没了。

**改成纯静态后，用户能看到题库的答案吗？**

能。3,592 道题的正确答案都在 questions.json 里，打开文件就能看到。这份题库的答案官方本来就公开，所以我可以接受，正式考试就不适合这样做。

**旧版的练习记录搬到新版了吗？**

就我查到的，没有。项目代码里没有看到搬旧记录的部分，新版也不会读取旧版用来认人的那串编号。如果你的用户在意旧记录，要在旧站关闭之前先导出。

**没有数据库，题库怎么更新？**

在自己的电脑上重新导出 questions.json，提交并推送到 GitHub，网站就会更新。另外有一个每周运行一次的检查，发现官方题库有新版，就在 GitHub 上自动开一条提醒（issue）。

## 延伸阅读

- [采购法 PDF 题库变成不靠题序记忆的练习网站](/posts/gpa-question-webapp-study-loop/)：旧版怎么解析 PDF、怎么出题、怎么算弱项。
- [Jekyll 多语言博客：用 polyglot 维护繁简英三版](/posts/jekyll-blog-three-languages/)：另一个放在 GitHub Pages 上的静态网站，三种语言都在发布前生成。
- [Cloudflare AI Search 设置教程：给自己的网站加上语义搜索](/posts/cloudflare-ai-search-site-search/)：网站还是静态的，只把搜索交给外部服务。
- [agent-browser 入门：让 AI 自己打开浏览器检查成果](/posts/agent-browser-ai-test-web-pages/)：删后端之前，可以让 AI 把两版的操作各走一遍。
- [MDN：Window.localStorage](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage)：数据什么时候会保留，什么时候会被清掉。
- [GitHub Pages 的使用限制](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)：网站大小、流量和禁止的用途。
