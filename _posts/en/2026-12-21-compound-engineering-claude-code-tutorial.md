---
title: "Compound Engineering Plugin Tutorial: Install It and Write the Lesson Back"
description: "Compound Engineering is Every's open-source plugin for Claude Code. I used v3.41.0 to fix a time-zone bug, let ce-compound write the lesson to docs/solutions/, then added a date filter in a new session to see whether the next plan used that note."
date: 2026-12-21 20:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, compound-engineering, claude-code, claude-code-plugins, workflow]
media_subpath: /assets/img/posts/compound-engineering-claude-code-tutorial/
image:
  path: cover.en.webp
  alt: "Compound Engineering writes what each bug fix taught you to docs/solutions/, and the next plan reads those notes first."
mermaid: true
faq:
  - question: "Does Compound Engineering cost anything?"
    answer: "No. Compound Engineering is open source under the MIT license. You only pay for the coding agent you use."
  - question: "Can I use ce-compound without the full workflow?"
    answer: "Yes. After fixing a bug, run /ce-compound with a sentence describing the fix. If it finds nothing worth recording, it won't write anything."
  - question: "Should I commit docs/solutions/?"
    answer: "Yes. Committing the notes makes them available to your teammates and the agent in future sessions. ce-compound writes the files but doesn't commit them. In my test, ce-debug committed the note along with the fix."
  - question: "Does the plugin use extra tokens in every session?"
    answer: "Yes. According to claude plugin details, the 39 skill descriptions take up about 3,695 tokens per session. Claude Code loads a skill's full instructions only when you use it."
  - question: "Which tools besides Claude Code does it support?"
    answer: "The README lists 14 supported tools, including Cursor and Codex. In Codex, you invoke skills with commands like $ce-plan."
---

After you clear the chat, does your coding agent remember which fixes didn't work? I used Compound Engineering to fix a bug that made the archive list every post under the previous day's date, and `ce-compound` recorded two failed fixes. When I asked for a date filter in a fresh session, the plan cited that note in four places.

> This post covers Compound Engineering [v3.41.0](https://github.com/EveryInc/compound-engineering-plugin/releases/tag/compound-engineering-v3.41.0), released on 2026-12-15. I tested it on 2026-12-21 with Claude Code 2.1.353 and Opus 5.5.
{: .prompt-info }

## How Does a Bug Fix Find Its Way Into the Next Plan?

Compound Engineering is an open-source Claude Code plugin from Every. The name comes from the idea of compound interest. As the [README](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/README.md#the-loop) puts it, “Run one teaches it. Run two remembers.”

I tried it twice on the same project. In the first run, `ce-debug` fixed the bug and `ce-compound` left a note in `docs/solutions/`. The dotted arrows show where that note came up in the second run, first in the feature discussion and then in the plan.

```mermaid
flowchart LR
  B["ce-brainstorm"] --> P["ce-plan"]
  P --> W["ce-work"]
  D["ce-debug"] --> C["ce-compound"]
  W --> C
  C --> S["docs/solutions/"]
  S -.->|read next time| B
  S -.->|read next time| P
```

I used four skills to add the feature. I worked out the requirements with `ce-brainstorm`, then handed them to `ce-plan` for an implementation plan. `ce-work` wrote the code, simplified it, ran a review and committed the changes.

The fourth skill, `ce-compound`, decides what's worth saving. It only writes to `docs/solutions/` if it decides a note would help.

Fixing the bug and writing the note took 16 minutes. Adding a single flag, `--since`, took 44 minutes from the first discussion to the last commit.

Was it worth the time? I think that depends on whether the next task takes you back to the same code.

I recreated the terminal screenshots from the recorded output. I asked Claude Code to reply in English and left out the header, input box and status line. The rest of the text is unchanged.

## Before You Install, Check Which Skills Can Run Commands Without Asking

When I installed the plugin, Claude Code flagged four skills that can edit files or run commands without asking. I didn't use any of them in either run.

| Skill | What it does | Who can start it |
| --- | --- | --- |
| `ce-product-pulse` | Generates product reports | Only you |
| `ce-proof` | Publishes documents to Proof for sharing | You or Claude |
| `ce-resolve-pr-feedback` | Handles review comments on a PR | You or Claude |
| `ce-sweep` | Collects feedback from Slack and GitHub Issues | You or Claude |

The installer's `allowed-tools` list showed that all four could create or change any file. It also gave `ce-resolve-pr-feedback` permission to run any `bash` or `python3` command. The other three could run any shell command.

![Claude Code lists four skills that can run commands and edit files without asking. Only the user can start ce-product-pulse. Claude can start ce-proof, ce-resolve-pr-feedback and ce-sweep on its own.](term-install.webp){: w="969" h="495" }
_The installer shows which skills Claude can start on its own._

To try it in your own project, run these commands from the project root. The first adds Every's plugin marketplace, and the second installs the plugin.

```bash
claude plugin marketplace add EveryInc/compound-engineering-plugin
claude plugin install compound-engineering@compound-engineering-plugin --scope local
```

With `--scope local`, the plugin applies only to this project on this machine. Omit the flag and the default scope, `user`, enables it across all your projects. Use `--scope project` to share the setting with teammates who clone the repo.

To see the full list of skills and the estimated token count, run the following command.

```bash
claude plugin details compound-engineering@compound-engineering-plugin
```

The plugin includes 39 skills. It ships without hooks, MCP servers or custom agent definitions. According to `claude plugin details`, the skill descriptions alone take up about 3,695 tokens per session.

Claude Code loads the full instructions for a skill when you use it.

## How ce-setup Added Two Rules to CLAUDE.md

Start Claude Code in the same project directory and run `ce-setup` once.

```text
/compound-engineering:ce-setup
```

I tried it on `post-archive`, a small Node.js tool I wrote to list Markdown posts by month. It reads the date from each post's front matter, the block of metadata at the top of the file. A typical entry looks like `date: 2026-12-01`.

In my project, `ce-setup` reported that two optional tools, `agent-browser` and `ast-grep`, were missing. It didn't install either one. It made three changes to the repo.

- It created `.compound-engineering/config.yaml` and an example file with all the options commented out.
- It added `.context/compound-engineering/` to `.gitignore` so Git would ignore the skills' temporary files.
- It added a line to `CLAUDE.md` explaining where to find solutions to past problems.

You can check for that line by looking for `docs/solutions/` in the project's `CLAUDE.md`. Next, `ce-setup` asked whether to add a rule for capturing lessons after a fix. Depending on the problem, the agent could add a test, update a coding standard or write a note.

![After adding a line about docs/solutions/ to CLAUDE.md, ce-setup offers three options for recording lessons after a fix. Ask first is the recommended option. The others are Run automatically and No instruction.](term-setup-lessons.webp){: w="973" h="698" }
_The setup prompt lets you decide when the agent needs your permission to record a lesson._

I chose **Ask first**. If the agent discovers that one of its assumptions was wrong while fixing a bug, it asks me at the end whether to run `ce-compound`. **Run automatically** skips that prompt.

I declined a separate suggestion to add a rule about writing reports in plain English. Setup took about five minutes, including the time I spent answering questions. Then `ce-commit` committed the changes.

## Run One Finds a December Post Filed Under November

The next two runs are from my own project, `post-archive`. That's where the paths `src/cli.js` and `examples/posts` come from. To try this in your repo, tell `ce-debug` how to reproduce a bug you've seen and what you expected to happen.

I planted a bug in `post-archive`. The tool has no dependencies, and all four tests still passed when I ran `npm test` in Taipei. From the project root, I used `TZ` to run the same tool on Los Angeles time.

```bash
TZ=America/Los_Angeles node src/cli.js examples/posts
```

Every post showed up a day early. The archive listed the December 1 post under November, with a date of `2026-11-30`. I told `ce-debug` exactly what I saw.

```text
/compound-engineering:ce-debug A user in Los Angeles ran node src/cli.js examples/posts and the post dated 2026-12-01 shows up under 2026-11 as 2026-11-30. Every day is one day early for them. On my machine in Taipei the output is correct and npm test passes.
```

`ce-debug` reproduced the bug with `TZ`. JavaScript interprets `new Date('2026-12-01')` as midnight UTC on December 1, but `getDate()` returns the day of the month in local time.

At that instant, it's 8 a.m. on December 1 in Taipei and 4 p.m. on November 30 in Los Angeles. Anywhere behind UTC, the archive lists the post under the previous day.

Next, `ce-debug` tried reading the dates in UTC with methods like `getUTCDate()`. That fixed the dates in Los Angeles, but dates created in local time now showed up a day early in Taipei. The bug just moved to the other side of UTC.

`ce-debug` suggested using `new Date(y, m - 1, d)` to create a date object set to midnight in the local time zone. I chose **Fix it now**. It wrote a test that runs in five time zones and made sure the old code failed it before editing `src/posts.js`.

## The Cleanup Review Caught a Bug in the Fix

After the fix, `ce-debug` automatically ran `ce-simplify-code`. Five agents, all running Sonnet 5.5, reviewed the changes in parallel. Each checked one aspect of the code.

- Duplication
- Code quality
- Performance
- Whether the tests were useful
- Comments

The agent checking for duplicate code suggested a shorter way to parse the date using a string. It also spotted a problem with the first fix. For years 0 through 99, `new Date(y, m, d)` adds 1900 to the year.

The old parser read `0050-01-01` correctly as January 1 of the year 50. The new one put it in 1950.

```js
// ce-debug's first version: 0050-01-01 becomes 1950
new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));

// After simplify: a date-time string without an offset is parsed as local time
new Date(`${value}T00:00`);
```

The first fix passed in all five time zones because none of the tests used dates before the year 100. After switching to the string form, `ce-debug` reran `npm test` in all five zones. It also checked how the parser handled years below 100 and reran the command that had exposed the bug.

With only 10 lines changed, `ce-code-review` rated the risk low and used a single reviewer. The review turned up no further issues.

Before committing, `ce-debug` paused because of the **Ask first** rule in `CLAUDE.md`. Three assumptions had proved wrong, and it asked whether I wanted to record what we'd learned.

![ce-debug reports that appending T00:00 preserves years 0000 through 0099 instead of changing them to 1900 through 1999. The review found no other issues. The prompt offers Capture it or Skip before committing.](term-compound-offer.webp){: w="973" h="800" }
_Choosing Capture it runs ce-compound before ce-debug commits the fix._

## What Does ce-compound Write to docs/solutions?

I chose **Capture it**. According to [`form.md`](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/skills/ce-compound/references/form.md), `ce-compound` considers four ways to prevent the same mistake. It stops at the first one that would work.

1. **Standardize the approach.** If having two ways to do the same thing led to the mistake, `ce-compound` recommends settling on one. It leaves the change to the application code up to you.
2. **Add a check.** Write a test or add a lint rule.
3. **Update a coding standard.** Add a rule to `CODING_STANDARDS.md` if the file already exists. Otherwise, skip this step.
4. **Write a note.** Use `docs/solutions/` to explain what a reader couldn't learn from the code, tests or standards alone.

The fix already included a test that ran in multiple time zones, and the repo had no `CODING_STANDARDS.md`. The test tells you that a December 1 post belongs under December 1. But how would you know someone had already tried switching to UTC getters and ended up with the wrong dates in Taipei?

`ce-compound` wrote a single note explaining why both fixes failed.

```text
docs/solutions/logic-errors/
└── date-only-front-matter-dates-shift-a-day-west-of-utc.md
```

The note starts with a searchable YAML header listing the module, problem type, root cause and tags. The body describes the symptoms, the failed attempts, the solution and why it works. It ends with advice on preventing a recurrence and a section on related issues.

```markdown
## What Didn't Work

- **Trusting a green `npm test`.** The suite only ever ran in the developer's zone, UTC+8. ...
- **Switching `buildArchive` to UTC getters** ...
  - The bug moves to the other side of UTC instead of going away.
- **Building the date with `new Date(y, m - 1, d)`.**
  - But the multi-argument constructor maps years 0–99 to 1900–1999, so `0050-01-01` became 1950. ...
  - Review caught this before commit, and it was replaced with the string form below.
```

In full mode, `ce-compound` used two more agents. One searched the repo for notes that covered the same ground. The other checked each claim against the code.

The second agent found no errors, but it did add one detail. In time zones behind UTC, the old code showed dates a day early even for the year 50.

`ce-compound` doesn't commit files. In this run, `ce-debug` committed the fix, test and note together. It took 15 minutes and 46 seconds from my first command to that commit.

## In Run Two, ce-brainstorm Finds the Note

I cleared the conversation with `/clear` and asked for a `--since` flag. With `--since 2026-12-01`, I wanted to keep every post from December 1 onward. That includes the December 1 post and leaves out the one from November 30.

```text
/compound-engineering:ce-brainstorm add a --since YYYY-MM-DD option that only lists posts dated on or after that day
```

Right away, `ce-brainstorm` read `README.md`, the tests and the note in `docs/solutions/logic-errors/`. Its instructions don't tell it to check that directory. My guess is that the line `ce-setup` added to `CLAUDE.md` pointed it there.

![ce-brainstorm opts for a lightweight discussion because the request is straightforward. It proposes testing in multiple time zones, citing the one-day shift documented in the repo, and recommends passing the decisions to ce-plan.](term-brainstorm.webp){: w="973" h="700" }
_The earlier bug came up as soon as ce-brainstorm started discussing tests for the filter._

The requirements were clear enough for `ce-brainstorm` to skip a separate requirements document. It passed the decisions straight to `ce-plan`, along with the path to the note and two rules from it.

- Create date objects at midnight local time. Read the year, month and day in that same time zone.
- Run tests in multiple time zones whenever you change how the code handles dates.

`ce-plan` saved a 219-line plan in `docs/plans/`. One design decision, labeled KTD3, cites the note to explain how to interpret the date passed to `--since`.

```markdown
- KTD3. **Build the cutoff at local midnight using the string form `parseDate` uses (`YYYY-MM-DDT00:00`), and keep posts whose date is on or after the cutoff (`date >= cutoff`).** Posts and cutoff then share one time frame, which is the rule the solutions doc sets. The alternatives each fail:
  1. `new Date('YYYY-MM-DD')` gives UTC midnight and drops the cutoff day east of UTC.
  2. Comparing the day strings `buildArchive` makes breaks for years below 1000 (`50-01-01` sorts after `2026-12-01`) and lets `NaN-NaN-NaN` through.
  3. `toISOString()` reads the date in UTC.
```

Suppose you're in Taipei and want every post from December 1 onward. The December 1 post has a timestamp of midnight local time, but `new Date('2026-12-01')` sets the cutoff at 8 a.m. The filter would drop the very post you wanted to include.

The plan calls for appending `T00:00` to the date, just as `parseDate` does. That puts the post and the cutoff at midnight in the same time zone, so the post stays in the list.

The first run had already included tests in several time zones. The note recommended automating those runs so the full suite would always run both east and west of UTC. The plan deferred the change to the test script or continuous integration (CI) workflow.

The plan clearly drew on the note. But I deliberately chose a task in the same part of the code, and the note itself used a date filter as an example of where the bug might recur.

An agent could have figured out the right approach just by reading `parseDate` and the test that ran across time zones. The note also tells you which approaches failed and why. The first option KTD3 ruled out would have repeated the mistake from the first run.

## Why Can “No Earlier Than” Keep Posts With Invalid Dates?

`ce-plan` sent the plan to `ce-doc-review`. A single reviewer spotted a change to the command-line interface (CLI). Commands that used to work with an extra argument would now fail.

That triggered a review by four agents. Three checked scope, consistency and feasibility. The fourth looked for flaws in the plan and took the longest, at 4 minutes and 54 seconds.

In the end, the only change was to replace “no earlier than the start date” with `date >= cutoff`.

The distinction matters when the date is invalid. In JavaScript, both `date < cutoff` and `date >= cutoff` return `false` for an invalid date. If you translate “no earlier than” into code by negating the first comparison, you get `true`.

| Filter | Result for an invalid date | Keep the post? |
| --- | --- | --- |
| `!(date < cutoff)` | `true` | Yes |
| `date >= cutoff` | `false` | No |

I chose **Start ce-work**. `ce-work` implemented both parts of the plan and wrote tests for each. Five agents then looked for ways to simplify the code before a final lightweight code review.

That review caught another bug. Passing an empty string as the folder path used to print a usage message. The new version crashed and printed a stack trace.

![ce-work reports four commits on feat/since-date-filter and lists the inputs that --since accepts and rejects. It fixed the crash on an empty folder path. All 23 tests passed in the default time zone, Los Angeles and Taipei. It asks whether to run ce-compound on the three issues that came up.](term-work-done.webp){: w="971" h="1145" }
_The final report includes the fix for the empty folder path and the test that covers it._

All 23 tests passed in the default time zone and with `TZ` set to Los Angeles and Taipei. The repo had no remote, so the four commits stayed on my local `feat/since-date-filter` branch. There was no push or pull request.

## Why ce-compound Wrote Nothing in Run Two

Following the same rule in `CLAUDE.md`, `ce-work` asked whether I wanted to record what we'd learned. Along with the crash and the invalid dates that could slip through the filter, it flagged a third issue. The first batch of tests still passed even with the date-format check disabled.

JavaScript's date parser already rejected every bad input in that first batch. A later test used `+002026-12-01`. JavaScript accepts it as a date, but the extra digits and plus sign put it outside the `YYYY-MM-DD` format that `--since` requires.

With that test in place, removing the format check made the test fail. I agreed to let `ce-compound` go over all three cases. A minute and eight seconds later, it reported “Nothing was written.”

![ce-compound reports “Nothing was written.” A table pairs each of the three issues with a test and shows how the agent verified that the test catches it. The note from the first run is still accurate and needs no update.](term-compound-nothing.webp){: w="1360" h="736" }
_The existing tests already cover all three cases, so ce-compound skipped the note._

Both runs added tests. Why did only the first need a note?

```mermaid
flowchart TD
  C["ce-compound"] --> Q{"Do tests explain enough?"}
  Q -->|Run one, no| A["Why two fixes failed"]
  Q -->|Run two, yes| B["Tests cover all three"]
  A --> N["Write a note"]
  B --> S["Nothing to add"]
```

`ce-compound` confirmed that each time a safeguard was removed, the corresponding test failed. It also reread the note from the first run and found it still accurate.

What about the idea of disabling one check at a time to see if a test fails? `ce-compound` considered that a general testing practice, so it left the technique out of the project notes.

## Planning One Flag Took About as Long as Building It

I've included the time I spent answering questions and approving prompts.

| Step | Time | Subagents |
| --- | --- | --- |
| `ce-setup` | about 5 min | 0 |
| Run one `ce-debug` | 15 min 46 s | 7 |
| Run two brainstorm | about 1.5 min | 0 |
| Run two plan | about 20 min | 6 |
| Run two work | about 23 min | 5 |
| Run two compound | 1 min 8 s | 0 |

Adding `--since` took just 48 lines of executable code. Planning the change alone took about 20 minutes. Of the 18 subagents across both runs, 14 used Sonnet 5.5, one used Haiku 5.5 and three used the same model as the main session, Opus 5.5.

## Which Document Would I Open Next Time?

I looked back at the files from my earlier trials of OpenSpec and Superpowers. Each tool left me with a way to answer a different question.

| Tool | What I had after the run | What I could look up |
| --- | --- | --- |
| Compound Engineering | The note about dates in `docs/solutions/` | Why switching to UTC getters still left dates a day off |
| [OpenSpec](/posts/openspec-claude-code-tutorial/) | The main spec I chose to sync when I archived the change | Which values `--max-length` accepts now |
| [Superpowers](/posts/superpowers-claude-code-tutorial/) | The design and implementation plan for monthly totals | How I planned to calculate each month's total |

I think there's room for both OpenSpec's main spec and Compound Engineering's notes. The spec describes how the system should behave today. The notes explain what we tried and why it didn't work.

Why not just put the lesson in `CLAUDE.md`? The agent reads that file in every session, so that's where I'd put rules that always apply.

If I put the story of how the year 50 became 1950 in `CLAUDE.md`, the agent would read it even when working on a feature unrelated to dates. `ce-setup` uses one line to point the agent to `docs/solutions/`. The details stay in the note.

I'd use `ce-compound` on its own. After fixing a bug that surprised me, I'd run it once to see if a test, a coding standard or a note would help. For features that span several files and need some thought up front, I'd use the full workflow from brainstorming through implementation.

Pick a repo where you keep running into the same kind of bug and run `ce-compound` after the next fix. If it writes a note, check the next plan for that part of the code. Did `ce-plan` cite the note and rule out an approach that failed last time?

## FAQ

**Does Compound Engineering cost anything?**

No. Compound Engineering is open source under the MIT license. You only pay for the coding agent you use.

**Can I use ce-compound without the full workflow?**

Yes. After fixing a bug, run /ce-compound with a sentence describing the fix. If it finds nothing worth recording, it won't write anything.

**Should I commit docs/solutions/?**

Yes. Committing the notes makes them available to your teammates and the agent in future sessions. ce-compound writes the files but doesn't commit them. In my test, ce-debug committed the note along with the fix.

**Does the plugin use extra tokens in every session?**

Yes. According to claude plugin details, the 39 skill descriptions take up about 3,695 tokens per session. Claude Code loads a skill's full instructions only when you use it.

**Which tools besides Claude Code does it support?**

The README lists 14 supported tools, including Cursor and Codex. In Codex, you invoke skills with commands like $ce-plan.

## Further Reading

- [OpenSpec 2.0 Tutorial: From Propose to Archive, and How the Spec Grows](/posts/openspec-claude-code-tutorial/) shows how to merge each change into the main spec.
- [Superpowers for Claude Code: v7 Install and Full Workflow](/posts/superpowers-claude-code-tutorial/) explains how hooks start the planning and implementation workflow.
- [Addy Osmani's agent-skills Tutorial: From Spec to Ship](/posts/addyosmani-agent-skills-tutorial/) starts with a `SPEC.md` file and follows a feature through development.
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/) covers which rules the agent needs to read every time.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/) walks through the permissions and files to check before installation.
- [Compound Engineering's ce-compound guide](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/docs/guides/ce-compound.md) explains how the skill decides which lessons to save.
