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
    answer: "No. Compound Engineering is an MIT-licensed open-source plugin. You only pay for your coding agent's usage."
  - question: "Can I use ce-compound without the full workflow?"
    answer: "Yes. After you fix a problem, run /ce-compound with a one-line note. It first decides whether the lesson is worth keeping, and writes nothing if it isn't."
  - question: "Should I commit docs/solutions/?"
    answer: "Yes. The next session and your teammates read these notes from the repo. ce-compound writes files but doesn't commit them. In my test, ce-debug put the note and the fix in the same commit."
  - question: "Does the plugin add tokens to every session?"
    answer: "Yes. claude plugin details estimates about 3,695 tokens for the 39 skill descriptions. A skill's full content loads only when it runs."
  - question: "Which tools besides Claude Code does it support?"
    answer: "The README lists 14 supported tools, including Cursor and Codex. In Codex, you call a skill as $ce-plan."
---

Does your coding agent remember the wrong turns from the last bug fix when you open a new session? I used Compound Engineering to fix a date bug that only showed up in US time zones. After the fix, ce-compound wrote the cause and two failed fixes to `docs/solutions/`.

Then I added a date filter in a new session, and the plan cited that note and built the cutoff date by its rule. At the end of that run, ce-compound found that tests already covered the new lessons, so it wrote nothing. It only writes down what tests can't hold.

The cost is time. The bug fix plus the note took 16 minutes, and one `--since` flag took 44 minutes from discussion to commit. I think it pays off only when the next task touches the same code.

Compound Engineering is an open-source plugin from Every. In Claude Code it adds 39 skills. "Compound" means compound interest: after each piece of work, you write what you learned back to the repo so the next piece is easier.

> This post covers Compound Engineering [v3.41.0](https://github.com/EveryInc/compound-engineering-plugin/releases/tag/compound-engineering-v3.41.0), released on 2026-12-15. I tested it on 2026-12-21 with Claude Code 2.1.353 and Opus 5.5.
{: .prompt-info }

## Four steps, then one more that writes back to the repo

Per the [README](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/README.md#the-loop), the core of Compound Engineering is four skills. A bug fix starts from `ce-debug` instead.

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

`ce-brainstorm` pins down what to build, and `ce-plan` writes the implementation plan. `ce-work` writes the code from the plan, then simplifies, reviews and commits it. `ce-compound` writes lessons the code can't show to `docs/solutions/`, and the agent reads that folder before it plans next time.

The README sums up the loop in one line: "Run one teaches it. Run two remembers." So I ran it twice to see whether run two remembered.

I rendered the terminal screenshots from recorded screen text. I asked Claude Code to reply in English and removed its header, input box and status line. The rest is the original output.

## Before you install, check which skills run commands without asking

Run these two lines from your project root. The first adds Every's plugin marketplace, and the second installs the plugin.

```bash
claude plugin marketplace add EveryInc/compound-engineering-plugin
claude plugin install compound-engineering@compound-engineering-plugin --scope local
```

`--scope local` turns the plugin on for this project on this machine only. Without the flag, the scope is `user`, which covers all your projects. Use `--scope project` if teammates should get it when they clone the repo.

After the install, Claude Code lists four skills with broad permissions. Their `allowed-tools` let them run any command or change any file without asking. `ce-product-pulse` starts only when you call it yourself, but Claude can start the other three on its own.

![Actual terminal output: after a successful install, Claude Code lists the permissions of four skills. ce-product-pulse starts only when you run it; ce-proof, ce-resolve-pr-feedback and ce-sweep can run commands or change files without asking, and Claude can choose to start them](term-install.webp){: w="969" h="495" }
_The install lists the skills that can run commands without asking (actual output)._

Here's what these four skills do. None of them ran in my test.

- `ce-product-pulse`: generates product reports.
- `ce-proof`: publishes documents to Proof for sharing.
- `ce-resolve-pr-feedback`: handles review comments on a PR.
- `ce-sweep`: collects feedback from Slack and GitHub Issues.

To see the full list and the token cost, run this.

```bash
claude plugin details compound-engineering@compound-engineering-plugin
```

The plugin has only skills, with no hooks, MCP servers or agent definitions. By its estimate, the 39 skill descriptions add about 3,695 tokens to every session. A skill's full content loads when you call it.

## ce-setup added two rules to CLAUDE.md

I tested it on `post-archive`, a small Node.js tool I wrote. It reads a folder of Markdown posts and lists them by month, using the `date: 2026-12-01` line in each post's front matter. It has four tests and no dependencies.

After the install, run the setup once inside Claude Code.

```text
/compound-engineering:ce-setup
```

`ce-setup` checked optional tools and reported that `agent-browser` and `ast-grep` were missing, but it didn't install them. Then it changed these files.

- It created `.compound-engineering/config.yaml` and an example file, with every option commented out.
- It added `.context/compound-engineering/`, the skills' scratch folder, to `.gitignore`.
- It added a line to `CLAUDE.md` that says `docs/solutions/` holds solutions to past problems.

Finally, it asked whether to add one more rule to `CLAUDE.md`: after fixing a problem, record the lesson as a test, a standard or a note in `docs/solutions/`.

![Actual terminal output: ce-setup adds a CLAUDE.md line that explains docs/solutions/, then asks whether to add a rule for recording lessons, with the options Ask first (recommended), Run automatically and No instruction](term-setup-lessons.webp){: w="973" h="698" }
_ce-setup asks whether the agent should record lessons after a fix (actual output)._

I picked the recommended **Ask first**. From then on, when the agent fixes a problem that overturned an earlier belief, it asks once at the end whether to run `ce-compound`. **Run automatically** runs it without asking.

It also offered a rule for plain-English reports, which I declined. The setup took about five minutes, including my answers, and `ce-commit` committed it.

## Run one: a date bug that only shows up in Los Angeles

I planted a bug in `post-archive`. In Taipei everything looks right and `npm test` passes. In the Los Angeles time zone, every post shows up a day early.

```bash
TZ=America/Los_Angeles node src/cli.js examples/posts
```

The post dated `2026-12-01` lands under `2026-11` as `2026-11-30`. I passed the symptom to `ce-debug` as is.

```text
/compound-engineering:ce-debug A user in Los Angeles ran node src/cli.js examples/posts and the post dated 2026-12-01 shows up under 2026-11 as 2026-11-30. Every day is one day early for them. On my machine in Taipei the output is correct and npm test passes.
```

`ce-debug` reproduced the bug with `TZ` and wrote out the causal chain. JavaScript reads `new Date('2026-12-01')` as UTC midnight, but the code reads it back with the local-time `getDate()`. Los Angeles is 8 hours behind UTC, so it gets 4 pm on November 30.

It also tried another fix: switching to UTC getters such as `getUTCDate()`. Los Angeles came out right, but dates built in local time were now a day off in Taipei. The bug just moved to the other side of UTC.

Its proposed fix built local midnight with `new Date(y, m - 1, d)`. I chose "Fix it now." It first wrote a test that runs in five time zones and confirmed the old code failed it, then changed `src/posts.js`.

## The cleanup review caught a bug in the fix

After the fix, `ce-debug` ran `ce-simplify-code` on its own. Five reviewers checked the change in parallel for duplicated code, quality, efficiency, test value and comments. All of them ran on Sonnet 5.5.

The duplicated-code reviewer suggested a shorter string form. It also pointed out a problem: `new Date(y, m, d)` adds 1900 to years 0 through 99. The date `0050-01-01` became 1950, while the old parser still gave year 50.

```js
// ce-debug's first version: 0050-01-01 becomes 1950
new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]));

// After simplify: a date-time string without an offset is parsed as local time
new Date(`${value}T00:00`);
```

The first version passed the tests in all five time zones, because the tests had no dates before year 100. Next, `ce-code-review` judged the change small and low-risk at 10 lines. It ran a single-pass lite review and found nothing.

Because `CLAUDE.md` now had the Ask first rule, `ce-debug` stopped before the commit and asked whether to record the lesson. It listed three beliefs that turned out wrong: a green test run in Taipei meant the dates were right, UTC getters would fix it, and the first fix was safe for years 0 to 99.

![Actual terminal output: the post-fix quality check. Simplify switched to the T00:00 string form, which also fixed the first version turning years 0000 to 0099 into 1900 to 1999, and the review found no issues. Then it asks whether to run ce-compound to record the lesson, recommending Capture it](term-compound-offer.webp){: w="973" h="800" }
_After the fix, ce-debug asks whether to record the lesson (actual output)._

## What does ce-compound write to docs/solutions?

I chose **Capture it**. Per [`form.md`](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/skills/ce-compound/references/form.md), `ce-compound` goes through these forms in order and takes the first one that would stop the same mistake.

1. **One way to do it**: the mistake came from two ways of doing the same thing. Fixing that changes product code, so it only reports it.
2. **A check**: add a test or a lint rule.
3. **A standard**: add a line to an existing `CODING_STANDARDS.md`. It never creates that file.
4. **A note**: write to `docs/solutions/`, for reasoning that code, tests and standards can't carry.

Against these four, the cross-zone test was already in place from the fix, and the repo had no `CODING_STANDARDS.md`. It ended up writing a note with what the test can't say: the fixes that failed and why.

```text
docs/solutions/logic-errors/
└── date-only-front-matter-dates-shift-a-day-west-of-utc.md
```

The note's YAML header records the module, problem type, root cause and tags, which help later searches. The body covers the problem, symptoms, what didn't work, the solution, why it works, prevention and related issues.

```markdown
## What Didn't Work

- **Trusting a green `npm test`.** The suite only ever ran in the developer's zone, UTC+8. ...
- **Switching `buildArchive` to UTC getters** ...
  - The bug moves to the other side of UTC instead of going away.
- **Building the date with `new Date(y, m - 1, d)`.**
  - But the multi-argument constructor maps years 0–99 to 1900–1999, so `0050-01-01` became 1950. ...
  - Review caught this before commit, and it was replaced with the string form below.
```

This run used full mode, which added two subagents. One looked for overlapping notes in the repo. The other checked each claim in the note against the code.

The checker found no errors and added one detail: west of UTC, year 50 also shifted back a day. `ce-compound` doesn't commit, so `ce-debug` put the fix, the test and the note in one commit. Run one took 15 minutes 46 seconds from command to commit.

## Run two: in a new session, ce-brainstorm found the note

I cleared the session with `/clear` and asked for a new feature: list only posts from a given day on.

```text
/compound-engineering:ce-brainstorm add a --since YYYY-MM-DD option that only lists posts dated on or after that day
```

Right at the start, `ce-brainstorm` read `README.md`, the tests and the note under `docs/solutions/logic-errors/`. Its own instructions don't tell it to read that folder. My guess is that the line `ce-setup` added to `CLAUDE.md` told it to look there for date work.

![Actual terminal output: ce-brainstorm judges the request clear and small and stays lightweight. It says it will write tests that run in several time zones, because the repo documents the same off-by-one-day issue, then recommends handing off to ce-plan](term-brainstorm.webp){: w="973" h="700" }
_ce-brainstorm mentions the same issue documented in the repo (actual output)._

It judged the request clear, skipped a requirements doc and handed its decisions straight to `ce-plan`. The handoff named the note's path and its two rules: build dates at local midnight and read them in local time, and test new date code across time zones.

`ce-plan` wrote a 219-line plan in `docs/plans/` that cites the note in four places. The key one is how to build the cutoff.

```markdown
- KTD3. **Build the cutoff at local midnight using the string form `parseDate` uses (`YYYY-MM-DDT00:00`), and keep posts whose date is on or after the cutoff (`date >= cutoff`).** Posts and cutoff then share one time frame, which is the rule the solutions doc sets. The alternatives each fail:
  1. `new Date('YYYY-MM-DD')` gives UTC midnight and drops the cutoff day east of UTC.
  2. Comparing the day strings `buildArchive` makes breaks for years below 1000 (`50-01-01` sorts after `2026-12-01`) and lets `NaN-NaN-NaN` through.
  3. `toISOString()` reads the date in UTC.
```

The plan's follow-up list also took one item from the note: run `npm test` once east of UTC and once west of it. The note recommended this in run one, but nobody did it then.

This result has two limits. The note's prevention section already named a date-filter flag as an example, and I picked a task in the same code on purpose. If the next task has nothing to do with dates, the note just sits in its folder.

Also, the code already had `parseDate` and a cross-zone test, so an agent that reads the code carefully might get it right anyway. What the note adds is the approaches that failed. The first wrong option in KTD3 is the run-one bug itself.

## Review and implementation took another 40-plus minutes

After writing the plan, `ce-plan` handed it to `ce-doc-review`, which started with one lite reviewer. That reviewer saw that the plan makes some calls that work today fail, such as passing an extra argument. That changes the CLI's contract, so the review escalated to four reviewers.

The four covered scope, coherence and feasibility, and the last one argued against the plan. The adversarial reviewer took longest, at 4 minutes 54 seconds. In the end only one phrase changed: "not earlier than the cutoff" became an explicit `date >= cutoff`.

I chose **Start ce-work**. `ce-work` wrote code and tests for the two implementation units, then ran the same five-reviewer simplify pass and a lite code review. The review caught a real problem: an empty string as the folder argument made the new code print a stack trace.

![Actual terminal output: ce-work reports that --since is done and committed on feat/since-date-filter. It describes the behavior and the rejected inputs, 23 tests passing in three time zones, the empty-argument crash the review found and fixed, and four commits. Finally it asks whether to run ce-compound on three beliefs that turned out wrong](term-work-done.webp){: w="971" h="1145" }
_ce-work's final report (actual output)._

In the end, 23 tests passed in the default zone, Los Angeles and Taipei, with four commits on the `feat/since-date-filter` branch. The repo had no remote, so it didn't push or open a PR.

## In run two, ce-compound wrote nothing

At the end, `ce-work` followed the `CLAUDE.md` rule again and asked whether to record lessons. This time it listed three beliefs that turned out wrong.

- The review caught the crash on an empty folder argument.
- The plan's first wording of the date comparison would have kept posts with unreadable dates.
- The first set of tests still passed after the date-format check was removed.

I said yes. `ce-compound` took 1 minute 8 seconds and decided to write nothing. A test already covered each lesson, and it confirmed that each test fails when its check is removed.

![Actual terminal output: ce-compound reports Nothing was written. A test already holds each of the three lessons, and a table lists each lesson, the test that holds it and how it confirmed the test works. It ends by saying the run-one date note is still accurate and needs no update](term-compound-nothing.webp){: w="1360" h="736" }
_In run two, ce-compound finds the tests already hold the lessons and writes no note (actual output)._

This is the second of the four forms above. A check already exists, so a note would only repeat what the tests say. It also reread the run-one note and found it still accurate.

The habit behind the third lesson is to break each check on its own and watch a test fail. It called that ordinary testing practice rather than something specific to this project, so it wrote nothing for it either.

Here's how long each step took, including the time I spent answering questions and approving prompts.

| Step | Time | Subagents |
| --- | --- | --- |
| `ce-setup` | about 5 min | 0 |
| Run one `ce-debug` | 15 min 46 s | 7 |
| Run two brainstorm | about 1.5 min | 0 |
| Run two plan | about 20 min | 6 |
| Run two work | about 23 min | 5 |
| Run two compound | 1 min 8 s | 0 |

For a flag with only 48 lines of executable code, planning took about as long as building. Of the 18 subagents, 14 ran on Sonnet 5.5, one on Haiku 5.5, and three used the main session's Opus 5.5.

## Compared with Superpowers and OpenSpec, what does the next run read?

All three tools plan before they build. They differ in what each change leaves behind for the next one.

| Tool | Leaves behind | Next time |
| --- | --- | --- |
| Compound Engineering | Plans and lesson notes | Reads notes first |
| OpenSpec | A synced main spec | Edits a requirement |
| Superpowers | Design docs and plans | Writes a new one |

OpenSpec's main spec records how the system should work now. Compound Engineering's notes record where you got burned and why. I think they answer different questions and can live side by side.

The strongest objection is: why not just put it in `CLAUDE.md`? Every session reads `CLAUDE.md`, so it suits rules you follow every time.

Put one bug's backstory there, and every session reads a paragraph it mostly doesn't need. `ce-setup` itself only adds one line to `CLAUDE.md` that points to `docs/solutions/`, and the content stays in the notes.

I'd use `ce-compound` on its own. When a bug surprises me, I'd run it once after the fix and let it pick a test, a standard or a note. I'd save the full brainstorm-to-work flow for features that touch several files and need thinking up front.

To try it, pick a repo where you keep hitting the same kind of bug and run `ce-compound` after your next fix. When you next add a feature in that area, check whether `ce-plan` cites the note.

## FAQ

**Does Compound Engineering cost anything?**

No. Compound Engineering is an MIT-licensed open-source plugin. You only pay for your coding agent's usage.

**Can I use ce-compound without the full workflow?**

Yes. After you fix a problem, run /ce-compound with a one-line note. It first decides whether the lesson is worth keeping, and writes nothing if it isn't.

**Should I commit docs/solutions/?**

Yes. The next session and your teammates read these notes from the repo. ce-compound writes files but doesn't commit them. In my test, ce-debug put the note and the fix in the same commit.

**Does the plugin add tokens to every session?**

Yes. claude plugin details estimates about 3,695 tokens for the 39 skill descriptions. A skill's full content loads only when it runs.

**Which tools besides Claude Code does it support?**

The README lists 14 supported tools, including Cursor and Codex. In Codex, you call a skill as $ce-plan.

## Further Reading

- [OpenSpec 2.0 Tutorial: From Propose to Archive, and How the Spec Grows](/posts/openspec-claude-code-tutorial/): another approach that merges each change's spec into a main spec.
- [Superpowers for Claude Code: v7 Install and Full Workflow](/posts/superpowers-claude-code-tutorial/): a planning and building flow that hooks start for you.
- [Addy Osmani's agent-skills Tutorial: From Spec to Ship](/posts/addyosmani-agent-skills-tutorial/): a workflow that starts from `SPEC.md`.
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/): which rules belong in a file every session reads.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): the permissions and files to check before installing a plugin.
- [Compound Engineering's ce-compound guide](https://github.com/EveryInc/compound-engineering-plugin/blob/6ac8fc35e542f97f803031191513d17d99ba4999/docs/guides/ce-compound.md): the official write-up of the write-back step.
