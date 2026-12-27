---
title: "Do You Need a Backend? I Removed FastAPI and PostgreSQL"
description: "Not sure your small site needs a backend? I removed mine, then tested the old and new versions. Here's how to decide, what you'd lose, and when to keep it."
date: 2026-12-26 12:00:00 +0800
categories: [Software Development, Web Applications]
tags: [github-pages, static-site, fastapi, postgresql, software-architecture, side-project]
media_subpath: /assets/img/posts/remove-backend-static-site-github-pages/
image:
  path: cover.en.webp
  alt: "My quiz site works without its backend: the browser does 6 of the 12 old jobs, I do 3 before publishing, and 3 are no longer needed."
mermaid: true
faq:
  - question: "Can GitHub Pages run FastAPI or PostgreSQL?"
    answer: "No. GitHub Pages only publishes finished files such as HTML, CSS, and JavaScript. A FastAPI program or a PostgreSQL database has to run somewhere else."
  - question: "Can a site remember its visitors without a backend?"
    answer: "Yes, but only in the browser they used. The site can save data in the browser's localStorage, which is still there after the browser closes. That data won't show up on another device, and it can be deleted, either by the visitor or by the browser itself."
  - question: "Can users see the answers on a quiz site with no backend?"
    answer: "On mine, yes. The correct answers to all 3,592 questions are in questions.json, and anyone can open that file. The official question bank already publishes its answers, so I'm fine with that, but I wouldn't do it for a real exam."
  - question: "Did the old practice records move to the new version?"
    answer: "As far as I can tell, no. I found no code in the project that moves them, and the new version never reads the ID they were saved under. If your users care about their old records, export them before you shut down the old site."
  - question: "How do you update the questions without a database?"
    answer: "I export questions.json again on my own computer and send it to GitHub, which updates the site. A weekly check also leaves me a to-do item on GitHub when the official question bank changes."
---

In December 2026, I took the backend out of my quiz site for Taiwan's procurement law exam. Visitors can still practice, have each answer graded, and see which topics they're weak in. A 20-question round used to make 23 calls to the backend. Now it makes none. I also don't have a server or a database to look after anymore.

A backend is the part of a site that runs on a server instead of in the visitor's browser. Mine had two parts: a Python program built with a tool called FastAPI, and a PostgreSQL database. Each call, or API call, was the browser asking that program for something or sending it something, such as an answer. The 23 calls don't include loading the pages themselves.

If you're wondering whether your own site needs a backend, go through what your backend does, one job at a time. Some jobs can be done by the visitor's browser. Others can be done once, by you, before you publish. If that takes care of everything, you can drop the backend and publish a static site, which is just a set of finished files.

There's a catch. On my site, anyone can now look up the answers, and a link to a results page no longer opens in another browser, or even in a new tab.

> This is my own project, and [the code is on GitHub](https://github.com/justmaocom/gpa-question-webapp). On December 26, 2026 (Taipei time), I ran the old and new versions on my Mac and did a practice round on each in Chromium, the browser that Chrome is built on.
>
> If you write code and want to repeat the test, the old version is `b29fe3f` in the project's history and the new one is `074c1ce`. I ran the old one in Docker 29.8.2 and controlled the browser with Playwright 1.66.0. For questions, I gave the old one the 56 in category 1 of the new question bank, converted to its format.
{: .prompt-info }

## The Short Answer: Keep a Backend to Share, Hide, or Protect Data

Find the rows that match your site. A single Yes means you need a backend, at least for that part.

| What you need | Backend? | Based on |
| :- | :- | :- |
| Same pages<br>for everyone | No | [GitHub](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages) |
| Data kept in<br>one browser | No | My test |
| Data on all of a<br>visitor's devices | Yes | My test |
| Data people<br>share and edit | Yes | My view |
| Answers users<br>can't look up | Yes | My test |
| Keys that must<br>stay secret | Yes | [Stripe](https://docs.stripe.com/keys) |
| Scores users<br>can't change | Yes | My view and<br>[OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html) |

Cloud services count too. If another company runs code for your visitors or stores their data, that's still a backend, even if you never touch a server.

Three of the rows need some explanation:

- **Data on all of a visitor's devices**: I tested this by switching to another browser on the same computer, not to a second device.
- **Keys that must stay secret**: a key is like a password that your code uses to sign in to another service. Stripe, a payments company, has two kinds. Its docs say a publishable key can go in the browser and a secret key can't.
- **Scores users can't change**: this covers permissions too. OWASP, a nonprofit that works on web security, says that when people enter something into a site, the server has to check it even if the browser already has. Applying that to scores and permissions is my own judgment.

My quiz site only needs the first two rows, so the backend could go. To check that, I listed everything it used to do.

## The Browser Took Over 6 of the Backend's 12 Jobs

I went through the old version's code and database and wrote down every job the backend did. Then I checked what handles each one now. The browser does 6, I do 3 before publishing, and 3 are no longer needed.

The left column links to the old code, and the right column links to the new code.

| Backend's old job | Now |
| :- | :- |
| [Pick the questions](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L32-L97) | [In the browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/index.html#L298-L338) |
| [Grade each answer](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L100-L170) | [In the browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L178-L192) |
| [Block repeat answers](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L119-L128) | [In the browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L139-L169) |
| [Add up the score](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L228-L280) | [In the browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/results.html#L79-L138) |
| [Find weak areas](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L173-L225) | [In the browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/weakness.html#L79-L153) |
| [Save practice records](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/models/database.py#L93-L133) | [In the browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/app.js#L4-L10) |
| [Build all four pages](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/main.py#L14-L40) | [Before publishing](https://github.com/justmaocom/gpa-question-webapp/tree/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs) |
| [List the categories](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/categories.py#L11-L42) | [Before publishing](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/home_page.py#L11-L32) |
| [Import the questions](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/ingestion/base.py#L28-L100) | [Before publishing](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/cli.py#L28-L102) |
| [Extra question picker](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/questions.py#L12-L47) | Gone, no<br>page used it |
| [Report server status](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/health.py#L6-L8) | Gone, no server |
| [Update the<br>database structure](https://github.com/justmaocom/gpa-question-webapp/tree/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/alembic/versions) | Gone, no database |

"Before publishing" means the work is finished before anything goes online. The four pages are already written and sit in the project as ordinary files. For the rest, I run an export command on my own computer. It writes the questions to a file called `questions.json` and puts the categories and their question counts into the home page. Then I send all of those files to GitHub, and GitHub Pages, its hosting service for static sites, hands them to visitors.

To sort the jobs on your own site, take them one at a time through the questions below. "Shared" means the data has to reach another device or another person. "Off-limits" means users must not see it or must not change it.

```mermaid
flowchart TD
  A[One backend job] --> B{Is it still used?}
  B -->|No| X[Delete it]
  B -->|Yes| C{Is user data shared?}
  C -->|Yes| K[Keep the backend]
  C -->|No| E{Off-limits to users?}
  E -->|Yes| K
  E -->|No| D{Same result for everyone?}
  D -->|Yes| P[Do it before publishing]
  D -->|No| W[The browser does it]
```

One row in the table is easy to misread: "List the categories." Having a backend didn't mean the list was already in my home page when it loaded. The old page showed a loading message in that spot until JavaScript, the code that runs in the browser, got the list from the backend.

That matters for search engines, which read pages with programs called crawlers. A crawler that didn't run JavaScript never saw the list.

Removing the backend didn't fix that, either. The categories and their question counts only became part of the page itself on December 24, when [the export command started writing them there](https://github.com/justmaocom/gpa-question-webapp/commit/1a9c85a07d6431100e1f0a2d51aecd4472b9f71b). Whether your content is in the page and whether you have a backend are two separate questions.

## Why I Could Remove It: Each Browser Already Had Its Own Records

Of the 12 jobs, I think saving practice records deserves the most thought, because it looks like the whole reason to have a database.

I removed the backend in [`5ece02a`](https://github.com/justmaocom/gpa-question-webapp/commit/5ece02ae6083db792cff7bab5aaca3eaa3275bc6). That's a commit, a saved set of changes with a message explaining them. The message gives this reason: the static site could pick questions, grade answers, and track weak areas, and the weak-area data was already separate for each browser. That left the backend with nothing to do.

The weak-area data was separate because the old version had no accounts. The first time someone practiced, [their browser made up a random ID](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/templates/index.html#L58-L65) and kept it in localStorage, a storage area that browsers set aside for each site. Their answers went into the database on the server, and the weak-areas page needed that ID to find them.

A different browser didn't have that ID, so the weak-areas page there couldn't find those records. To test that, I opened the old site in two browser windows on the same computer. I set them up to share no data, so each one acted like a separate browser. I finished 20 questions in browser A, then opened the weak-areas page in browser B.

![The old site's weak-areas page in two browsers: A, on the left, shows 60% accuracy with 12 correct, and B, on the right, shows no practice records](old-two-browsers.webp){: w="1114" h="712" }
_The old site, which is in Traditional Chinese. Left: browser A shows 60% accuracy after 20 questions. Right: browser B, where I hadn't practiced, says there are no practice records_

I tried four situations on both versions. In the last one, I refreshed the page after answering 3 questions.

| What I checked | Old site | New site |
| :- | :- | :- |
| Weak areas in<br>another browser | No records | No records |
| Weak areas after<br>clearing site data | No records | No records |
| Results page in<br>another browser | Opens | Won't open |
| Progress after<br>a page refresh | Resets | Stays |

The new version did better on the refresh and worse on the results page. For weak areas, the old and new sites gave the same result.

On the old site, clearing the browser's data didn't delete the records on the server. I got the numbers back by putting the same ID into the browser's storage myself. But the site gave visitors nowhere to enter an ID, and most people would never write theirs down.

Since a visitor's weak areas only showed up in the browser they'd practiced in anyway, the new version just keeps each category's totals there, in localStorage. This is the code that loads and saves them:

```javascript
function loadStats() {
    return JSON.parse(localStorage.getItem('gpa_stats')) || {sessions: 0, categories: {}};
}

function saveStats(stats) {
    localStorage.setItem('gpa_stats', JSON.stringify(stats));
}
```
{: file="docs/app.js" }

After a 20-question round on the new site, this is what my browser had saved: 1 round finished, 20 questions answered in category 1, and 14 of them right. The Chinese text is the category's name.

```json
{
  "sessions": 1,
  "categories": {
    "1": {"name": "政府採購全生命週期概論", "total": 20, "correct": 14}
  }
}
```

## How I Did It: Add the Static Site, Then Remove the Backend

I built this site because [a family member signed up for the Government Procurement Act certification exam](/posts/gpa-question-webapp-study-loop/). After they passed, I wanted to shut it down, and the old site closed in October 2026. Later I realized that other people preparing for the exam needed it too, so I opened it again.

The site online today is the static version, and most of the change happened in two commits on December 4. [`311c0ee`](https://github.com/justmaocom/gpa-question-webapp/commit/311c0ee6173dc2f9973c4d0c6769677cb5099362) added the static site and the export command. Then the removal commit, `5ece02a`, took out the FastAPI program, its page templates, the database code, and the setup files for Docker, the tool that ran it all.

![Before: the browser, FastAPI, and PostgreSQL pass questions and answers back and forth, with 23 API calls in a 20-question round. After: an export command writes questions.json before publishing, and the browser picks questions, grades answers, and stores totals, with 0 API calls](before-after.en.webp){: w="800" h="450" }

The removal touched 41 files, adding 107 lines and deleting 3,881. Of the deleted lines, 882 came from `uv.lock`, a file that only records which version of each add-on package to install. The number of Python packages the project uses directly went from 11 to 2, and both of those are for reading the official question files.

Because the removal is a commit of its own, I can undo it without undoing anything else. But that gets harder as the code moves on. On December 26, I tried undoing it on top of the newest version, `074c1ce`, and 5 files had conflicts. For each conflict, I'd have to choose by hand which version of the code to keep.

Don't copy my timing, though. I removed the backend 78 seconds after adding the static site, and I didn't add the question file until 41 minutes after that. So this isn't an example of trying the new site live before deleting the old code.

I'd suggest you do try it first. Put the static version online, go through the same steps you'd take on the old site, and only then delete the backend. I only noticed the problem with the results page because I ran both versions side by side.

If your site has automated tests, meaning code that checks whether the site works, they have to move too. Removing the backend deleted 21 tests of the old API, including the ones for grading and for sorting weak areas. All 26 of the current tests pass, but they only cover reading the question files, exporting, and the pages. None of them covers the scoring in the browser, and I think that's a gap this project still has.

## What You Give Up

### Anyone Can See the Answers

The old version sent out each question without the correct answer, and the server gave the answer only after the visitor had picked one. The new version gives the browser the whole question bank. All 3,592 questions in [`questions.json`](https://justmao.com/gpa-question-webapp/questions.json) come with their answers, and anyone can open that file.

Taiwan's [Public Construction Commission](https://web.pcc.gov.tw/psms/plrtqdm/questionPublic/indexReadQuestion) already publishes these questions with the answers, so I'm fine with that. For a real exam, I wouldn't be.

### The Results Page Only Works in the Original Tab

The message on the removal commit says the static site does everything the server did. My test found one exception.

On the old site, the address of a results page included an ID for that round. When I opened browser A's link in browser B, I saw the score, 12 out of 20.

The new version keeps the visitor's answers for the round in sessionStorage, the browser's temporary storage. According to [MDN](https://developer.mozilla.org/en-US/docs/Web/API/Window/sessionStorage), a reference site for web developers, that storage belongs to a single tab and is cleared when the tab closes. So even a new tab in the same browser shows only an error saying the results can't be loaded.

### Practice Records Are Less Detailed and Have No Backup

The old database kept every answer a visitor gave. The new version keeps only the totals for each category. If I wanted to add something like "practice the ones I missed," I'd first have to change what gets saved.

The browser may also delete those totals. Safari has a setting that prevents cross-site tracking. [According to MDN](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria), when it's on and someone uses Safari for seven days without a click or tap on a site, Safari deletes what that site's code has saved, including localStorage. The old version kept each browser's random ID in localStorage, so it had the same problem.

As far as I can tell, the old records didn't come along, either. I found no code in the project that moves them, and the new version never reads the old ID.

### Changing the Questions Means Publishing Again

On the old site, importing new questions into the database updated the site right away. Now I have to export `questions.json` again on my own computer and send it to GitHub.

I also need to know when the official question bank changes. On December 6, I [added a weekly check](https://github.com/justmaocom/gpa-question-webapp/commit/de3d2f97521dc6c90774e63896646a71d4fa4222) that runs on GitHub Actions, GitHub's service for automated tasks. When the check finds a newer question bank, it opens an issue, which works like a to-do item on GitHub.

The timing isn't exact, though. The check is set for Mondays at 9:00 a.m. Taipei time, but its three automatic runs up to December 26 started at 5:31 p.m., 11:20 p.m., and 2:57 p.m. [GitHub's docs](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule) say scheduled runs can be delayed when the service is busy, and that a public project's schedules are turned off after 60 days without activity.

### The First Visit Downloads Every Question

The old version sent only the questions for the current round. The new home page downloads all of `questions.json`, which is about 1.1 MB (1,143,338 bytes). With gzip, a common way to compress files sent over the web, that shrinks to about 216 KB (216,088 bytes).

I think that's fine for this site. If the question bank grew to ten times its size, the first thing I'd do is split it into one file per category.

## When to Keep a Backend

I'd bring the backend back if the quiz site ever had to do any of these:

- **Let people sign in and continue on another device**: their records would have to live somewhere both devices can reach, and localStorage can't do that.
- **Let a teacher see the whole class**: everyone's data has to be in one place, with rules about who can see whose.
- **Give a real exam**: the correct answers have to stay out of the browser until they're needed. The score has to be calculated on the server, because users can change what's saved in their own browser. On my site, that includes the answers they've given in a round, which are in sessionStorage, and their totals, which are in localStorage. I'd apply the OWASP rule here too: even if the browser has checked something, check it again on the server.
- **Explain answers with AI**: calling an AI service takes a secret key, and putting that key in a web page makes it public. Stripe's docs say the same about its own secret keys: never use them in code that runs in the browser.
- **Charge money**: I'd need a different host as well as a backend. The [GitHub Pages limits](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits) say you can't use it as free hosting to run an online business, and that it shouldn't be used to send passwords or credit card numbers.

GitHub Pages only publishes finished files, so if you do need a backend like FastAPI and PostgreSQL, it has to run somewhere else. That doesn't mean everything has to move with it. I'd write one small service for the job that needs it and leave the rest of the site static.

## Check These Before You Start

Copy this list and work through it in order.

- [ ] List everything your backend does: every URL it responds to, every database table, and every scheduled job
- [ ] Mark each job: browser, before publishing, not needed, or keep
- [ ] Open your current site in another browser and note what you can still see
- [ ] Open the files you're about to publish and look for answers, secret keys, and personal data
- [ ] Check how big your data file is after compression
- [ ] Decide whether to move old records, and export them before the old site shuts down
- [ ] Move the tests for grading and scoring to the new version
- [ ] Put the static version online and go through the same steps as on the old site
- [ ] Redirect the old address to the new one
- [ ] Delete the backend last, in a commit of its own

For the file size, run this command in a terminal, with your own file's address in place of mine:

```bash
curl -sS -H 'Accept-Encoding: gzip' -o /dev/null -w '%{size_download}\n' https://justmao.com/gpa-question-webapp/questions.json
```

It prints the number of bytes downloaded. On December 26, I got `216088`, or about 216 KB.

If you only have time for one item, I'd pick the third: open your current site in another browser. Any personal records you can still see there are coming from your server, and that's what your users would lose. When I tried it on my old site, the weak-areas page was empty, but the results link still opened. On the new site, that link is what stopped working.

## FAQ

**Can GitHub Pages run FastAPI or PostgreSQL?**

No. GitHub Pages only publishes finished files such as HTML, CSS, and JavaScript. A FastAPI program or a PostgreSQL database has to run somewhere else.

**Can a site remember its visitors without a backend?**

Yes, but only in the browser they used. The site can save data in the browser's localStorage, which is still there after the browser closes. That data won't show up on another device, and it can be deleted, either by the visitor or by the browser itself.

**Can users see the answers on a quiz site with no backend?**

On mine, yes. The correct answers to all 3,592 questions are in questions.json, and anyone can open that file. The official question bank already publishes its answers, so I'm fine with that, but I wouldn't do it for a real exam.

**Did the old practice records move to the new version?**

As far as I can tell, no. I found no code in the project that moves them, and the new version never reads the ID they were saved under. If your users care about their old records, export them before you shut down the old site.

**How do you update the questions without a database?**

I export questions.json again on my own computer and send it to GitHub, which updates the site. A weekly check also leaves me a to-do item on GitHub when the official question bank changes.

## Further Reading

- [A Shuffled Procurement Exam Quiz So You Can't Just Memorize the Order](/posts/gpa-question-webapp-study-loop/): how the old version read the official PDFs, picked questions, and found weak areas.
- [Multilingual Jekyll Blog With Polyglot and hreflang](/posts/jekyll-blog-three-languages/): another static site on GitHub Pages, with all three languages built before publishing.
- [Cloudflare AI Search Setup: Semantic Search for Your Site](/posts/cloudflare-ai-search-site-search/): a static site that hands one job, search, to an outside service.
- [agent-browser Tutorial: Let AI Test Its Own Web Pages](/posts/agent-browser-ai-test-web-pages/): how an AI can open a browser and check the web pages it built. You could also have it go through your old and new versions before you delete the backend.
- [MDN: Window.localStorage](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage): when saved data stays and when it's cleared.
- [GitHub Pages limits](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits): site size, bandwidth, and what you can't use it for.
