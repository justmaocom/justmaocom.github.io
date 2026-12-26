---
title: "Do You Need a Backend? I Removed FastAPI and PostgreSQL"
description: "Does a small site need a backend? I listed the 12 jobs mine did, moved 9 to the browser or a pre-publish step, dropped 3, and tested what broke."
date: 2026-12-26 12:00:00 +0800
categories: [Software Development, Web Applications]
tags: [github-pages, static-site, fastapi, postgresql, software-architecture, side-project]
media_subpath: /assets/img/posts/remove-backend-static-site-github-pages/
image:
  path: cover.en.webp
  alt: "Of the backend's 12 jobs, 6 moved to the browser, 3 now run before publishing, and 3 are gone, and the quiz site still works."
mermaid: true
faq:
  - question: "Can GitHub Pages run FastAPI or PostgreSQL?"
    answer: "No. GitHub Pages is a static site host that publishes files such as HTML, CSS, and JavaScript. If you need server code or a database, you have to run it somewhere else."
  - question: "Can a site without a backend remember its users?"
    answer: "Yes, by storing data in the browser's localStorage, which is still there after the browser closes. But the data stays in that one browser. You won't see it on another device, and clearing the site data deletes it."
  - question: "Can users see the answers on a fully static quiz site?"
    answer: "Yes. The correct answers to all 3,592 questions are in questions.json, and anyone can open that file. The official question bank already publishes its answers, so I can live with that, but I wouldn't do it for a real exam."
  - question: "Did the old practice records move to the new version?"
    answer: "I found no migration code in the repo, and the new version never reads the ID the old one used. If your users care about their old records, export them before you shut down the old site."
  - question: "How do you update the questions without a database?"
    answer: "I export questions.json again on my own computer, commit it, and push it to GitHub, which updates the site. A weekly check also opens an issue when the official question bank changes."
---

Finishing a 20-question round on my procurement law quiz site used to take 23 calls to the backend's API. Now it takes none. The backend is the code and the database that run on a server, and the API is how the browser asks it for data or sends data back.

To decide whether your site needs a backend, check whether the browser can do each of its jobs, or whether you can do them before you publish. If every job fits one or the other, the backend can go. What's left is a static site: a set of files made in advance.

I removed FastAPI (a tool for writing backends in Python) and PostgreSQL (the database), deleting 3,881 lines. The site still picks questions, grades answers, and tracks weak areas. The price is that the answers are public, and a results link no longer opens in another browser.

> This is my own project, [gpa-question-webapp](https://github.com/justmaocom/gpa-question-webapp). The old version is commit `b29fe3f` (a commit is one saved change to the code), and the new one is `074c1ce`. I checked both on December 26, 2026 (Taipei time).
>
> I ran them locally on macOS, the old one in Docker 29.8.2, which packages a program with everything it needs to run. Then I did a practice round on each in Chromium, using Playwright 1.66.0, a tool that controls a browser with code.
{: .prompt-info }

## The short answer: keep a backend for synced, shared, secret, or tamper-proof data

Cloud functions and managed databases count as a backend too, even if you never touch the server yourself.

| You need | Backend | Source |
| :- | :- | :- |
| Same content for all | No | [GitHub](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages) |
| Data in one browser | No | My test |
| Data on all devices | Yes | My test |
| Shared, changing data | Yes | My view |
| Hidden answers | Yes | My test |
| Secret API keys | Yes | [Stripe](https://docs.stripe.com/keys) |
| Tamper-proof data | Yes | [OWASP](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html) |

Three of these rows need a note on where the answer comes from:

- **Data on all devices**: in my test, I switched to another browser on the same computer. I didn't switch to a second device.
- **Secret API keys**: the docs from Stripe, a payments company, describe two kinds of keys. A publishable key can go in the browser, and a secret key can't.
- **Tamper-proof data**: this means scores or permissions that users must not be able to change. The row is my own judgment, based on a principle from OWASP, a web security nonprofit. Its page is about input validation: whatever the browser checks, the server has to check again.

My quiz site only needs the first two rows, so the backend could go. To be sure of that, I first had to list everything it did.

## The backend did 12 jobs, and the browser took 6

I went through the routes (which URL runs which code) and database tables in `b29fe3f`, listed every job, and matched each one to whatever does it now. The left column links to the old code and the right column to the new code.

| Old job | Done by |
| :- | :- |
| [Pick questions](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L32-L97) | [Browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/index.html#L298-L338) |
| [Grade answers](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L100-L170) | [Browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L178-L192) |
| [Block repeat answers](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L119-L128) | [Browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/practice.html#L139-L169) |
| [Score the round](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L228-L280) | [Browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/results.html#L79-L138) |
| [Find weak areas](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/sessions.py#L173-L225) | [Browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/weakness.html#L79-L153) |
| [Store answers](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/models/database.py#L93-L133) | [Browser](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs/app.js#L4-L10) |
| [Serve four pages](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/main.py#L14-L40) | [Pre-publish](https://github.com/justmaocom/gpa-question-webapp/tree/074c1ce74a44ec01b6626210f19dede7c8c23a52/docs) |
| [List categories](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/categories.py#L11-L42) | [Pre-publish](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/home_page.py#L11-L32) |
| [Import questions](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/ingestion/base.py#L28-L100) | [Pre-publish](https://github.com/justmaocom/gpa-question-webapp/blob/074c1ce74a44ec01b6626210f19dede7c8c23a52/src/ingestion/cli.py#L28-L102) |
| [Second random API](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/questions.py#L12-L47) | Gone, never called |
| [Health check](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/api/routes/health.py#L6-L8) | Gone, no server |
| [Database migrations](https://github.com/justmaocom/gpa-question-webapp/tree/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/alembic/versions) | Gone, no database |

"Pre-publish" means I run an export command on my own computer and commit the files it writes to the repo, where the code and its history are kept. GitHub Pages, GitHub's hosting service for static sites, only has to serve them.

The "migrations" in the last row are scripts that update the database when its structure has to change.

For your own site, you can put each job through these questions in order.

```mermaid
flowchart TD
  A[One backend job] --> B{Still used?}
  B -->|No| X[Delete it]
  B -->|Yes| C{Synced or shared?}
  C -->|Yes| K[Keep the backend]
  C -->|No| E{Secret or tamper-proof?}
  E -->|Yes| K
  E -->|No| D{Same for everyone?}
  D -->|Yes| P[Do it pre-publish]
  D -->|No| W[Let browser do it]
```

In the table above, "List categories" is the easiest row to misread. Whether the home page's content is written into its HTML (the page file itself) is a separate question from whether you have a backend.

FastAPI served the old home page, so you'd expect the content to be in the HTML. But the category area held only a loading message until JavaScript called the API and filled in the list. A crawler, the kind of program a search engine uses to read pages, never saw the list if it didn't run JavaScript.

Removing the backend didn't fix that either. The categories and counts only made it into the home page HTML on December 24, in [`1a9c85a`](https://github.com/justmaocom/gpa-question-webapp/commit/1a9c85a07d6431100e1f0a2d51aecd4472b9f71b), when the pre-publish export started writing them there.

## Why it could go: the old records already belonged to one browser

Of the 12 jobs, I think storing records deserves the most thought, because it looks like the whole reason to have a database. [`5ece02a`](https://github.com/justmaocom/gpa-question-webapp/commit/5ece02ae6083db792cff7bab5aaca3eaa3275bc6) is the commit that removed the backend, and its message gives this reason: the weak-area data was already separate for each browser, so the backend had nothing left to do.

The old version had no login and recognized people by a random ID called a UUID. [The browser created it](https://github.com/justmaocom/gpa-question-webapp/blob/b29fe3fc0ccd9ba8b534a974d4c7921a78e007bb/src/templates/index.html#L58-L65) on the first practice round and kept it in localStorage, where a browser stores data for each site. The answers went into PostgreSQL on the server, and only that UUID could find them.

So a different browser has a different UUID and can't find your records. I tested that.

For questions, I took the 56 in category 1 of the new version's bank, converted them to the old format, and imported them. Then I opened the old version in two isolated browser environments on the same computer. I finished 20 questions in A and looked at the weak-area page in B.

![The weak-area page in the old version: browser A on the left shows 60% accuracy with 12 correct, and browser B on the right shows no practice records](old-two-browsers.webp){: w="1114" h="712" }
_The same old site, with its interface in Traditional Chinese. On the left, A shows 60% overall accuracy after 20 questions. On the right, B hasn't practiced yet and says there are no practice records_

I tried several situations on both versions.

| Situation | Old | New |
| :- | :- | :- |
| Weak areas, new browser | Empty | Empty |
| Weak areas, data cleared | Empty | Empty |
| Results, new browser | Opens | Fails |
| Progress after a reload | Lost | Kept |

For weak areas, users can't tell the two versions apart. After I cleared the site data, the old records were still in PostgreSQL, and putting the same UUID back into the browser brought the numbers back. But the site has nowhere to enter a UUID, and most people would never write theirs down.

Since only the same browser can use these records, the new version simply keeps the totals in localStorage.

```javascript
function loadStats() {
    return JSON.parse(localStorage.getItem('gpa_stats')) || {sessions: 0, categories: {}};
}

function saveStats(stats) {
    localStorage.setItem('gpa_stats', JSON.stringify(stats));
}
```
{: file="docs/app.js" }

After 20 questions on the new version, this is what my browser held: how many rounds I'd done, and how many questions I'd answered and got right in each category. The Chinese text after `name` is the name of category 1.

```json
{
  "sessions": 1,
  "categories": {
    "1": {"name": "政府採購全生命週期概論", "total": 20, "correct": 14}
  }
}
```

## How I did it: add the static site, then remove the backend

I built this site because [a family member signed up for the Government Procurement Act certification exam](/posts/gpa-question-webapp-study-loop/). Once they passed, I wanted to shut it down, and the old site closed in October 2026. Later I realized that other people still working toward the exam needed it too, so I opened it again.

What's online now is the static version, and two commits on December 4 did most of the work. [`311c0ee`](https://github.com/justmaocom/gpa-question-webapp/commit/311c0ee6173dc2f9973c4d0c6769677cb5099362) added the static site under `docs/` and an export command. `5ece02a` then removed the API, templates, data models, database migrations, and Docker setup.

![In the old version, questions and answers went through FastAPI and PostgreSQL. In the new one, PDFs are exported to questions.json before publishing, and the browser picks questions, grades answers, and stores totals](before-after.en.webp){: w="800" h="450" }

The removal touched 41 files, adding 107 lines and deleting 3,881. Of the deleted lines, 882 came from `uv.lock`, a lockfile that records which version of each package to install. The Python packages the project uses directly went from 11 to 2, and both of those parse the question bank files.

With two commits, you can undo the deletion on its own if you change your mind, but that option expires. On December 26, I tried reverting `5ece02a` on top of `074c1ce`, the latest commit at the time, and 5 files already conflicted. Each conflict means choosing by hand which version to keep.

Only 78 seconds separate the two commits, and the question file arrived 41 minutes after that, so don't take this as an example of trying the static site live before deleting. I'd suggest leaving a gap: put the static version online, walk through the same steps on it, and then delete the backend. I only noticed the results page difference because I ran both versions side by side.

Move your tests as well. `5ece02a` deleted 21 API tests, including the ones for grading and for sorting weak areas. All 26 tests in the repo pass today, but they cover parsing, exporting, and the pages, not the scoring in the browser. I think that's a gap this project still has.

## What you give up

### The answers are public

The old version sent questions without the correct answers, and the server told you only after you answered. The new one hands the browser the whole bank. All 3,592 questions in [`questions.json`](https://justmao.com/gpa-question-webapp/questions.json) come with their answers, and anyone can open the file.

Taiwan's [Public Construction Commission](https://web.pcc.gov.tw/psms/plrtqdm/questionPublic/indexReadQuestion) already publishes these questions and answers, so I can live with that. For a real exam, I couldn't.

### The results page works only in its original tab

The commit message on `5ece02a` says the static site does everything the server did. My test found one exception.

The old results URL contained the round's ID, so when I opened A's link in B, I saw the score, 12 / 20.

The new version keeps the round in sessionStorage, the browser's temporary storage. [Per MDN](https://developer.mozilla.org/en-US/docs/Web/API/Window/sessionStorage), it belongs to a single tab and is cleared when that tab closes. So even a new tab in the same browser shows only an error saying the results can't be loaded.

### Records hold less and have no backup

The old database kept every answer. The new version keeps only totals for each category, so a feature like "practice the ones I missed" would need a new storage format first.

The browser may also delete what's in localStorage. [Per MDN](https://developer.mozilla.org/en-US/docs/Web/API/Storage_API/Storage_quotas_and_eviction_criteria), when Safari's cross-site tracking prevention is on, it deletes whatever a site's scripts have saved, localStorage included, after seven days of browser use without a click or tap on that site. The old UUID was in localStorage too, so it had the same problem.

The old records didn't come along either. I found no migration code in the repo, and the new version never reads the old UUID.

### New questions need a new release

Importing questions into the database used to update the site right away. Now I export `questions.json` again on my own computer, commit it, and push it to GitHub.

To find out when the official bank changes, [`de3d2f9`](https://github.com/justmaocom/gpa-question-webapp/commit/de3d2f97521dc6c90774e63896646a71d4fa4222) on December 6 added a scheduled check that runs once a week. It uses GitHub Actions, GitHub's service for running tasks automatically, and opens an issue (a to-do item on GitHub) when there's a new version.

You can't fully forget about the schedule, though. It's set for 9:00 on Monday mornings, and its three automatic runs up to December 26 started at 17:31, 23:20, and 14:57. The [GitHub docs](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule) say that scheduled runs can be delayed under high load, and that a public repo's schedules are disabled after 60 days without activity.

### The first visit downloads the whole bank

The old version sent only the questions for that round. The new home page downloads all of `questions.json`, which is about 1.1 MB (1,143,338 bytes). With gzip, a compression format widely used on the web, that shrinks to about 216 KB (216,088 bytes).

I think a couple of hundred KB is fine for this site. If the bank grew tenfold, I'd split it into one file per category first.

## When to keep a backend

I'd bring the backend back if the quiz site ever needed to do any of these.

- **Sign in and continue on another device**: the records have to live somewhere both devices can reach, and localStorage can't do that.
- **Let a teacher see the whole class**: many people's data has to sit in one place, with rules about who can see whose.
- **Run a real exam**: answers can't reach the browser early, and scores can't be computed there, because users can edit their own localStorage. The OWASP principle above applies here too: validate on the server even when the browser has already checked.
- **Explain answers with AI**: calling an AI service takes a secret key, and putting it in a web page makes it public. The Stripe docs also say never to use a secret key in code that runs in the browser.
- **Charge money**: this one takes a new host as well as a backend. The [GitHub Pages limits](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits) say you can't use it as a free web host to run an online business, and that it shouldn't be used to send passwords or credit card numbers.

GitHub Pages only publishes files such as HTML, CSS, and JavaScript. So if you do need a backend, FastAPI and PostgreSQL have to run somewhere else.

Needing one of these doesn't mean keeping the whole backend, though. I'd write one small service for that job and leave every other page static.

## Check these before you start

Copy this list and work through it in order.

- [ ] List every route, every table, and every scheduled job
- [ ] Mark each one: browser, pre-publish, not needed, or keep
- [ ] Open your current site in another browser and note what you can still see
- [ ] Open the files you're about to publish and look for answers, secret keys, and personal data
- [ ] Check how big your data file is after compression
- [ ] Decide whether to move old records, and export them before the old site shuts down
- [ ] Move the tests for grading and scoring to the new version
- [ ] Put the static version online and walk through the same steps
- [ ] Redirect the old URL to the new one
- [ ] Delete the backend last, in a commit of its own

This command measures the compressed size. Replace the URL with your own file's.

```bash
curl -sS -H 'Accept-Encoding: gzip' -o /dev/null -w '%{size_download}\n' https://justmao.com/gpa-question-webapp/questions.json
```

It prints how many bytes were downloaded. On December 26, I got `216088`, or about 216 KB.

If you only have time for one, I'd pick the third. Personal records that still show up in another browser are where your users actually rely on the data on your server. When I tested the old version, the weak-area records were gone in another browser, but the results page still opened from its original link.

## FAQ

**Can GitHub Pages run FastAPI or PostgreSQL?**

No. GitHub Pages is a static site host that publishes files such as HTML, CSS, and JavaScript. If you need server code or a database, you have to run it somewhere else.

**Can a site without a backend remember its users?**

Yes, by storing data in the browser's localStorage, which is still there after the browser closes. But the data stays in that one browser. You won't see it on another device, and clearing the site data deletes it.

**Can users see the answers on a fully static quiz site?**

Yes. The correct answers to all 3,592 questions are in questions.json, and anyone can open that file. The official question bank already publishes its answers, so I can live with that, but I wouldn't do it for a real exam.

**Did the old practice records move to the new version?**

I found no migration code in the repo, and the new version never reads the ID the old one used. If your users care about their old records, export them before you shut down the old site.

**How do you update the questions without a database?**

I export questions.json again on my own computer, commit it, and push it to GitHub, which updates the site. A weekly check also opens an issue when the official question bank changes.

## Further reading

- [A Shuffled Procurement Exam Quiz So You Can't Just Memorize the Order](/posts/gpa-question-webapp-study-loop/): how the old version parsed PDFs, picked questions, and found weak areas.
- [Multilingual Jekyll Blog With Polyglot and hreflang](/posts/jekyll-blog-three-languages/): another static site on GitHub Pages, with all three languages built before publishing.
- [Cloudflare AI Search Setup: Semantic Search for Your Site](/posts/cloudflare-ai-search-site-search/): a static site that hands just one job, search, to an outside service.
- [agent-browser Tutorial: Let AI Test Its Own Web Pages](/posts/agent-browser-ai-test-web-pages/): have an AI walk through both versions before you delete the backend.
- [MDN: Window.localStorage](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage): when the data stays and when it's cleared.
- [GitHub Pages limits](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits): site size, bandwidth, and prohibited uses.
