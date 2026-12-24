---
title: OpenWiki Tracks Code Changes, Not Whether Docs Are Right
description: "OpenWiki 0.11.0 tested with Claude Code, for teams letting agents maintain repo docs. It spots stale citations, but a wrong number I planted passed."
date: 2026-09-19 08:20:00 +0800
categories: [AI, Documentation]
tags: [openwiki, coding-agent, documentation]
media_subpath: /assets/img/posts/openwiki-agent-docs-maintenance/
image:
  path: cover.en.webp
  alt: "Passing every source check only means the cited code didn't change. A wrong number in the docs stays until someone reads the code."
mermaid: true
faq:
  - question: "What is OpenWiki?"
    answer: "OpenWiki is an open-source command-line tool from LangChain that writes repo docs for coding agents and keeps them in the repo's openwiki/ folder. When the code changes, it checks the lines each statement cites and points to the pages worth rereading."
  - question: "If every OpenWiki check passes, are the docs correct?"
    answer: "No, it only means the cited code hasn't changed. On 0.11.0 I deliberately submitted 12 hours where the code says 8, and OpenWiki accepted it, then found nothing to do on the next update. To know whether a statement is right, open the cited lines and compare."
  - question: "How do I install OpenWiki?"
    answer: "You need Node.js 22.22.0 or later. Run npm install -g openwiki, then openwiki integrations install claude to connect it to Claude Code. To try it in one repo only, add --project and the repo path to the second command so your user-level settings stay untouched."
  - question: "Does OpenWiki work with Claude Code, and do I need an API key?"
    answer: "Yes. It runs on your Claude Code login and subscription quota, so you don't need an API key. Initializing my project used about 3.45 million tokens, 3.21 million of them cache reads. You only set up a model provider if you run openwiki --init directly or turn on the scheduled workflow."
  - question: "Which of my files does OpenWiki change?"
    answer: "Initialization adds an openwiki/ folder, writes a block into AGENTS.md, and creates a scheduled GitHub Actions workflow. If you already have a CLAUDE.md, it gets a block containing only @AGENTS.md. Review the whole diff afterward, not just the wiki."
---

I changed a time limit in my repo docs from 8 hours to 12, on purpose, and submitted it through the update flow of LangChain's OpenWiki, which accepted it. The next update took 5 seconds and reported the wiki as current, with the wrong number still on the page. OpenWiki can tell whether the code behind a statement changed, but it can't promise the statement is right.

What it does well is narrow things down. My test project is a virtual cat, and I changed its feeding cooldown (how long you wait before you can feed it again) from 30 to 45 seconds. OpenWiki flagged 1 stale citation, and only 1 of 11 pages was rewritten.

I'd adopt it only if someone will spot-check statements after each update, because a wrong page gets stamped as freshly verified too.

> Tested on 2026-12-24 (Taipei time) with OpenWiki `0.11.0` running inside Claude Code `2.1.356`, using Opus 5.6 and a subscription login, on macOS 27.2 with Node.js 25.2.1. The test repo is my public project [herdr-buddy](https://github.com/justmaocom/herdr-buddy), a virtual cat that lives in the Herdr App and needs feeding and cleaning up after. It has 17 JavaScript files, 6 of them tests.
>
> I counted one run per case. The one where I edited a wiki page by hand had to be redone; the section "Hand Edits Are Blocked Only Some of the Time" explains why. I didn't try `openwiki --init` in the native CLI or the scheduled workflow.
{: .prompt-info }

## What Is OpenWiki? A Repo Wiki That Updates With the Code

OpenWiki is an open-source command-line tool from LangChain. It writes repo docs for coding agents and keeps them under version control in the repo's `openwiki/` folder. It uses the [MIT License](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/LICENSE#L1) and needs [Node.js `22.22.0` or later](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/package.json).

`AGENTS.md`, the file that tells coding agents your project rules, is a good place for build commands and working conventions. It has no room for a full architecture write-up. [When LangChain announced OpenWiki](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation), it argued that this file should only point the way, with the architecture in a wiki that agents read when they need it.

![A short instruction file points to the repo wiki, and the wiki links back to source code and tests](agents-md-points-to-wiki.webp){: width="800" height="430" }
_AGENTS.md only points the way. The wiki is an index you open when you need it, and you still check the code to confirm._

The price is one more document that goes stale along with the code, so what matters is how it gets updated. There are two ways to run OpenWiki:

| Mode | Model | This test |
| :- | :- | :- |
| In your agent | Agent's login | Tested |
| Native CLI | Your provider | Not tried |

The [README](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#quick-start) recommends the first, which works with Claude Code, Codex, Cursor, and others. In [the second](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#run-openwiki-directly), you run `openwiki --init` and OpenWiki calls the model itself.

### Files That Initialization Adds

I asked Claude Code to initialize the project. It took 6 minutes 51 seconds, including the time it spent waiting for me to approve commands. It wrote 11 content pages and 6 index pages, plus two files outside `openwiki/`:

- `AGENTS.md`: a block managed by OpenWiki that tells agents when to consult the wiki.
- `.github/workflows/openwiki-update.yml`: a GitHub Actions workflow that updates the wiki daily. Once it reaches your default branch, it runs on schedule.

The project had no `CLAUDE.md`, and none appeared. According to [the source](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/ingestion/code-mode.ts#L74-L85), OpenWiki creates only `AGENTS.md` when it's missing. If you already have a `CLAUDE.md`, it gets a block containing just `@AGENTS.md`.

[The instructions written into `AGENTS.md`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/ingestion/code-mode.ts#L704) are clear: treat source code and tests as authoritative, and don't hand-edit generated pages.

## Which Pages Does an Update Change? Git First, Then Citations

Each important statement on a page is also stored as a Claim: the statement plus the line numbers of the code it cites, kept in `openwiki/.claims/`. Initialization wrote 59 Claims with 116 citations. An update uses Git changes and those citations to work through four stages:

![OpenWiki update flow: Git changes, planner, page jobs, and final checks](openwiki-update-pipeline.webp){: width="800" height="430" }
_An update first looks at what changed in the code, then decides on pages and writes Claims, and only runs the batch-wide checks at the end._

**Git changes.** [`getRepositoryChangedPaths`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/utils.ts#L1063) compares the commit from the last update with the current `HEAD`, and counts uncommitted changes too. It skips `openwiki/` itself and any path listed in `.openwikiignore`.

**Planner.** Planning decides which pages to rewrite, organized by system boundaries and cross-system flows. [The planner prompt](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/repository-prompts.ts#L43) forbids listing files one by one to mirror the source tree. Since `0.8.0`, it also sees the [commit messages](https://github.com/langchain-ai/openwiki/pull/1103) that landed after each page's last update.

**Page job.** Each page is one page job. After writing it, the agent reports which Claims it added, confirmed, revised, or retracted, and [`submitRepositoryPage`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1511) checks that the citations resolve. Inside a coding agent, pages run one at a time. The native CLI can [work on up to 8 at once](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#parallel-page-workers), with a default of 1.

**Final checks.** When every page is written, [`finalizeWikiArtifacts`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/wiki-finalizer.ts#L271) checks Mermaid diagrams, indexes, internal links, and Claim sources. Progress is saved after each page, and [`finishRepositoryRun`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1848) clears that run state only after everything passes, so an interrupted run can resume.

### Four Changes, One Update Each

I made four changes in turn. For each one I opened a new Claude Code session and used the same sentence to ask for an update:

| Change | Check | Pages | Time |
| :- | :- | -: | -: |
| First wiki commit | 0 stale | 0 | 20 s |
| Nothing new | Skipped | 0 | 7 s |
| Added 4 lines | 0 stale | 0 | 23 s |
| Cooldown 45 s | 1 stale | 1 | 33 s |

The first update wasn't skipped, which surprised me: initialization had created `AGENTS.md` and the workflow outside `openwiki/`, so committing them counted as a change. Claude Code looked at them and rewrote nothing. Only the second run was a true no-op, meaning OpenWiki found nothing to do and stopped.

The third change only added comments at the top of two source files, pushing every line below them down. OpenWiki found the new positions by [hashing the cited content](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts#L424) and raised no false alarm. A hash is an ID calculated from the content, so any edit to the content changes it.

OpenWiki doesn't write the new line numbers back, though. After the update, 17 citations pointed at the wrong lines, so check the content when you review, not just the numbers.

### A Stale Statement Isn't Always Wrong

In the cooldown change, the Claim marked stale said, "Every accepted care action except Clean wakes a sleeping Buddy." That was still true. The lines it cited just happened to be the ones I edited.

The text that really was out of date, "30 s", sat in a table on the page with no Claim covering it. Claude Code noticed it while reading the diff, fixed it, and added a Claim for it. It also told me that `README.md`, `RECIPE.md`, and the spec still said 30 seconds, but left those alone because they aren't part of the wiki.

So "stale" gets you to the right page. Which sentence needs changing is something you find out by reading it.

## Every Check Passed and the Error Stayed

Before each update, [`runClaimsPreflight`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/brains/code/preflight.ts#L40) resolves the code each Claim cites, with three possible results:

```mermaid
flowchart TD
  A[Resolve cited code] --> B{File or range found?}
  B -->|Not found| U[unresolved]
  B -->|Found| C{Same content version?}
  C -->|Different| S[stale]
  C -->|Same| G[Green: citation current]
  class G pass
  class U,S fail
```

This compares only the location and content of the citation. It never asks whether the statement matches what the code means. Since `0.10.1`, new and revised Claims [must cite a line range](https://github.com/langchain-ai/openwiki/pull/1268) instead of a whole file, which leaves reviewers less to read.

### Submitting a Wrong Number Through the Normal Flow

I tested this with a wrong number. When Herdr is closed or its window isn't visible, only the first 8 hours count toward the cat's condition. The code says so:

```js
export const AWAY_CAP_MS = 8 * 60 * MINUTE_MS;
```
{: file="mods/herdr-buddy/lib/constants.js" .nolineno }

I changed 8 hours to 12 in both the page and its Claim, left the citation pointing at that line, and used a small script to submit it through OpenWiki's own tools. I planted this error to imitate an agent misreading a number; OpenWiki didn't make it.

An update with no code changes would normally be skipped, so the script passed a `force` parameter to make it run anyway. In the source, `force` bypasses only that decision to skip. Submission and the final checks run as usual.

No model took part in the submission. The result shows that OpenWiki's checks don't stop this kind of error; it says nothing about how often an agent would make one.

The submission went through, and the page got a new verification time. Then I asked Claude Code for an update with the usual prompt, this time without `force`. OpenWiki called it a no-op and finished in 5 seconds. The page now looks like this (`...` marks what I left out):

```markdown
verified:
  - by: openwiki/0.11.0
    at: 2026-12-24T02:43:59.628Z
...
- **Away cap.** At most 12 hours count.
```
{: file="openwiki/concepts/care-and-time.md" .nolineno }

It was a no-op because [three conditions](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L560-L616) all held, and none of them checks whether the statement is right:

- [The Git check](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/utils.ts#L147) found no changes to handle.
- Every Claim's citations were fine.
- Every page had a record from the last time it was completed.

### Hand Edits Are Blocked Only Some of the Time

I also tried editing just the Markdown and leaving the Claim alone. OpenWiki [stores a hash of each page](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/page-manifest.ts#L462). This time the hash didn't match, and the update was refused before it started:

```console
invalid_state: Cannot advance page coverage for /openwiki/concepts/care-and-time.md; Markdown and verified Claims are not durable.
```

I ran this case twice. The first commit message gave away that it was a test, and Claude Code could read it, so I threw that run out and repeated it with a neutral message. OpenWiki refused both with the same error.

What OpenWiki detects is that the file was touched. When I reworded the same sentence so that it stayed correct, the same message blocked that too.

It also lets hand edits through. When I put the wrong edit in the same commit as a one-line code comment, the update completed, OpenWiki recorded the wrong page as the new version, and the next run was a no-op. According to [the source](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/generation/repository-run.ts#L1113-L1156), OpenWiki makes that comparison before an update only when nothing outside `openwiki/` has changed. The code comment was such a change, so the comparison never ran.

Both of these runs, the correct rewording and the edit with a code comment, came from a script with no model involved. In the second, the script started the update and immediately reported that no pages needed rewriting. A real agent might read that page along the way and notice the wrong number. I didn't test that.

Back to the Markdown-only edit. When the repeat run was refused, Claude Code checked the Git history first and found the commit that changed 8 to 12. Then it read the source, tests, and spec, saw 8 hours in all of them, and stopped to ask me which number was right.

Git history led it to the edited line, but going back to the code is how it could tell which number was right. I think that's the reviewer's job too: open the cited lines and compare them with the statement.

![A CI panel shows all-green source checks, a developer asks whether the docs are correct, and a reviewer pulls out a red pen](claims-green-review-red-pen.webp){: width="800" height="430" }
_The docs say three retries; the code retries twice. As long as that code doesn't change, the source check stays green._

## Where It Helps: Returning to Old Code and Cross-Team Changes

### Coming Back to a Personal Project After a Few Months

Come back after a few months to fix a login bug, and you may remember which directory the feature lives in but forget the details:

- Where the session gets renewed
- Which tests cover timeouts
- Which environment variable the deploy reads

If the wiki has a page on the login flow with Claims linking to those spots, the coding agent can start there instead of searching the whole repo. On a personal project, though, nobody will reject a wrong doc PR. I'd suggest making spot checks part of every update.

### On-Call and Cross-Team Changes at a Company

Say an on-call engineer gets an alert about duplicate orders while the original author is on vacation. If the wiki's order-flow page already links to the API that receives orders, the retry logic, and the idempotency-key check, the engineer can start from those citations. (An idempotency key is an ID that marks repeat requests so they aren't processed twice.) The wiki won't find the root cause, but it shows which services the request passes through.

Stale docs cost more when several teams share an interface. Say the payments team adds a required version field to an event format: OpenWiki can use Git changes and existing Claims to find the pages to reread. Reviewers still have to confirm whether old events keep working and whether tests cover both formats.

Since `0.6.0`, agents can also [search the wiki](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#search-your-wiki) with `openwiki_search`, or link [wikis from several repos](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#create-wiki-workspaces) into one group. I didn't test how well search works.

## Is It Worth Adopting? Count Quota, Permissions, and Review Time

Before adopting it, I'd at least settle who carries these three costs:

- **Quota or API spend.** Inside Claude Code, it uses your subscription quota. Initialization used about 3.45 million tokens in total: 3.21 million were cache reads and about 35,000 were output. The five-hour quota went from 21% to 24%, but `/usage` showed a 2x quota boost at the time and other work was running on the same account, so take the percentage as a rough guide.
- **CI permissions.** The generated workflow needs `contents: write`, `pull-requests: write`, and an `OPENAI_API_KEY` that is billed separately. If you don't plan to use the schedule, delete the file before you merge.
- **Human review.** Decide who reviews doc PRs and how quickly. Without that, the generated PRs just queue up.

### Limits and Poor Fits

- **Small repos.** With only a few entry points, I'd read the source and tests directly and keep the rules in `AGENTS.md`. A wiki would mostly repeat them.
- **Numbers that must not be wrong.** I'd put them in tests. When I changed the cooldown without touching the tests, 2 of 174 tests failed right away. The 12 hours I submitted through the normal flow didn't trigger a single failure.
- **Nobody to review.** I wouldn't turn on scheduled updates, because each run only adds another PR waiting for someone.

This test has limits too. The project is small, I counted one run per case, and I used only Claude Code with Opus 5.6. Don't expect the same times or token counts in your repo.

### Files You Don't Want a Model to Read

`.openwikiignore` [lists paths to leave out](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#ignoring-paths). In the native CLI, OpenWiki's own file tools enforce it, and the shell [allows only `pwd` and `git rev-parse HEAD`](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/agent/docs-only-backend.ts#L87-L90).

Inside Claude Code it's different, because Claude Code reads files with its own tools. From [the source](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts#L195-L199), I infer that OpenWiki can only reject Claims that cite those paths. It can't stop the agent from reading them.

I tried this once on a made-up project. Claude Code skipped the ignored folder as told, and none of its fake data reached the wiki. One run doesn't guarantee that every time, so I'd suggest also blocking sensitive paths in the agent's own permission settings.

[Telemetry is on by default](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md#telemetry). The README says it collects only anonymous usage data. To turn it off, set the environment variable `OPENWIKI_TELEMETRY_DISABLED` to `1`.

## Try It on Your Own Repo

Add `--project` when you install the integration. Without it, OpenWiki [installs at user level](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/integrations/install/registry.ts#L51-L52), writing to `~/.claude/skills/openwiki` and `~/.claude.json`, and every project loads it from then on.

These commands create a new folder in your home directory, put OpenWiki and a copy of the repo in it, and remove the remote so you can't push by accident. Replace the first line with your own repo:

```bash
REPO=https://github.com/justmaocom/herdr-buddy.git
LAB="$(mktemp -d ~/openwiki-lab.XXXXXX)"
npm install --global --prefix "$LAB/tool" openwiki@0.11.0 --no-audit --no-fund
git clone "$REPO" "$LAB/repo"
cd "$LAB/repo"
git switch -c openwiki-lab
git remote remove origin

export PATH="$LAB/tool/bin:$PATH"
export OPENWIKI_CONFIG_DIR="$LAB/state" OPENWIKI_TELEMETRY_DISABLED=1
openwiki integrations install claude --project "$LAB/repo"
git add -A
git commit -m "chore: add OpenWiki integration"
claude
```
{: .nolineno }

Claude Code first asks whether you trust the folder, then whether to use the openwiki server in `.mcp.json`. That settings file lists the outside tools this project wants Claude Code to connect to.

The second question defaults to no, so pick `Use this MCP server`. You just installed that file yourself, but read the one in someone else's repo before you accept it; [what runs when you open an untrusted repo](/posts/claude-code-codex-untrusted-repo/) shows why.

Then paste this sentence from the README to initialize:

```text
Initialize this repository's OpenWiki from the current source and tests.
```

Commit the result. Change a behavior that has a test, commit again, and ask for an update:

```text
Update this repository's OpenWiki for changes since its last successful run.
```

After both runs, check these in order:

1. Read the whole diff, including `AGENTS.md` and the workflow. Confirm which files changed and which permissions it asks for.
2. Pick a page about a feature you know well. See whether it misses a main entry point, error handling, or a representative test.
3. Pull a few Claims and compare each one with the cited code and tests. Write down how many were wrong and how long it took.

Once you decide to keep it, the README's install command is `npm install -g openwiki`, with no temporary folder.

## How Far to Automate? Turn On the Schedule Last

The spot check came out fine. I drew 10 of the 59 Claims at random, using a fixed method that would pull the same 10 again.

A separate AI agent, also Opus 5.6, compared each statement with its cited lines and tests, so this wasn't a human review. It found none that were wrong. One cited only a document, with no code to back it up, and another left out a condition.

In [LangChain's own evaluation](https://www.langchain.com/blog/self-correcting-memory-openwiki) of `0.4.0`, 97.8% of 2,000 statements were supported by the code and 1.7% couldn't be verified. Neither set of numbers vouches for your repo, so I'd roll it out in stages and turn on the schedule last:

```mermaid
flowchart TD
  A[Trial run, throwaway repo] --> B[Spot-check related Claims]
  B --> C{Docs right, cost OK?}
  C -->|No| X[No schedule]
  C -->|Yes| D[Run by hand, real repo]
  D --> E[Team reviews wiki and Claims]
  E --> F{Quality and review time OK?}
  F -->|No| X
  F -->|Yes| G[Actions opens PRs on schedule]
  class G pass
  class X fail
```

I think the number most worth recording is how long the spot checks take. If that's longer than editing the docs yourself, automation has only moved the time into PR review.

## FAQ

**What is OpenWiki?**

OpenWiki is an open-source command-line tool from LangChain that writes repo docs for coding agents and keeps them in the repo's `openwiki/` folder. When the code changes, it checks the lines each statement cites and points to the pages worth rereading.

**If every OpenWiki check passes, are the docs correct?**

No, it only means the cited code hasn't changed. On `0.11.0` I deliberately submitted 12 hours where the code says 8, and OpenWiki accepted it, then found nothing to do on the next update. To know whether a statement is right, open the cited lines and compare.

**How do I install OpenWiki?**

You need Node.js `22.22.0` or later. Run `npm install -g openwiki`, then `openwiki integrations install claude` to connect it to Claude Code. To try it in one repo only, add `--project` and the repo path to the second command so your user-level settings stay untouched.

**Does OpenWiki work with Claude Code, and do I need an API key?**

Yes. It runs on your Claude Code login and subscription quota, so you don't need an API key. Initializing my project used about 3.45 million tokens, 3.21 million of them cache reads. You only set up a model provider if you run `openwiki --init` directly or turn on the scheduled workflow.

**Which of my files does OpenWiki change?**

Initialization adds an `openwiki/` folder, writes a block into `AGENTS.md`, and creates a scheduled GitHub Actions workflow. If you already have a `CLAUDE.md`, it gets a block containing only `@AGENTS.md`. Review the whole diff afterward, not just the wiki.

## Further Reading

- [Introducing OpenWiki](https://www.langchain.com/blog/introducing-openwiki-an-open-source-agent-for-repo-documentation): why the launch used a short agent instruction file pointing to a large repo wiki.
- [OpenWiki README](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/README.md): installation, Grounded Claims, ignore rules, and scheduled updates.
- [Claims preflight implementation](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/brains/code/preflight.ts): the actual rules for `stale` and `unresolved`.
- [Repository evidence resolver](https://github.com/langchain-ai/openwiki/blob/777fd9f70eb0aa11ffaee519167b99a3d2d34419/src/claims/evidence/repository/resolver.ts): how content hashes and context relocate citations after line numbers shift.
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/): what belongs, and what doesn't, in the file OpenWiki writes its instruction block into.
- [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/): auto-generated doc PRs still need a human reviewer. This post covers what automated checks, AI review, and human approval each look at.
