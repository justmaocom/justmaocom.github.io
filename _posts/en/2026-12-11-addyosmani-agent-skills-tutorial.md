---
title: "Addy Osmani's agent-skills Tutorial: From Spec to Ship"
description: "I ran Addy Osmani's agent-skills 0.6.19 in Claude Code from spec to ship. Commands need a prefix (/agent-skills:spec); my plain requests triggered no skill."
date: 2026-12-11 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, addyosmani, claude-code, workflow, code-review]
media_subpath: /assets/img/posts/addyosmani-agent-skills-tutorial/
image:
  path: cover.en.webp
  alt: "agent-skills spreads 26 skills over six phases from Define to Ship; commands run only when typed, and the ship command said NO-GO twice."
mermaid: true
---

I typed `/spec` into Claude Code with agent-skills installed and got `Unknown command`: the command only works as `/agent-skills:spec`. With the full names, the pack ran its workflow from writing a spec all the way to `ship`, its pre-launch check.

`ship` ends with GO or NO-GO, and NO-GO means don't launch. It said NO-GO twice, the second time over a performance bug the previous round of fixes had introduced. But when I asked in plain language, Claude Code didn't call a single skill in two tries, so with this pack you drive each step yourself.

> This post covers agent-skills [0.6.19](https://github.com/addyosmani/agent-skills/tree/57d90c8b288b6d87787e6451f24af6e095ef4488) (released 2026-12-03), the commit Claude Code's marketplace installs. I tested it on 2026-12-11 with Claude Code 2.1.345 and Sonnet 5.5 at the default medium effort.
{: .prompt-info }

## agent-skills Splits Development Into Six Phases, Each With Its Own Skills

agent-skills is a set of skills by Addy Osmani meant to make a coding agent (an AI that edits files and runs commands on its own) work the way a senior engineer would. A skill is an instruction file for the AI: only its description stays loaded, and the full text loads when it's needed. The README says the content draws on Google's engineering culture.

The README splits development into six phases: Define, Plan, Build, Verify, Review, and Ship. Of the 26 skills, 25 are grouped by phase; for example, Define has `spec-driven-development` and Review has `code-review-and-quality`. The 26th, `using-agent-skills`, tells the agent which skill fits which phase.

The pack also ships two other parts:

- **10 commands**: for example `spec`, `plan`, `build`, `test`, `review`, and `ship`. Each one loads the matching skill. They all set `disable-model-invocation: true`, so they only run when you type them; the AI can't call them on its own.
- **5 personas**: role definitions for subagents (separate AI instances that take on a subtask), such as code-reviewer, security-auditor, and test-engineer. `ship` runs all three in parallel.

The skills share one pattern: 25 of the 26 include a "Common Rationalizations" table. It lists the excuses an AI uses to skip a step and rebuts each one. In [`test-driven-development`](https://github.com/addyosmani/agent-skills/blob/57d90c8b288b6d87787e6451f24af6e095ef4488/skills/test-driven-development/SKILL.md), the first row is "I'll write tests after the code works," and the rebuttal is "You won't."

## Install: A Claude Code Plugin That Runs Nothing in the Background

Inside Claude Code, run these two commands. The first registers the marketplace and the second installs the plugin:

```text
/plugin marketplace add addyosmani/agent-skills
/plugin install agent-skills@addy-agent-skills
```

I installed it from the terminal instead and limited it to my test repo:

```bash
claude plugin marketplace add addyosmani/agent-skills
claude plugin install agent-skills@addy-agent-skills --scope local
```

The plugin was installed for that repo only, but the marketplace entry went into the user-level `~/.claude/settings.json`. After installing, `/skills` listed 26 skills starting with `agent-skills:`.

The plugin registers no hooks (shell commands that run automatically at set moments). The repo's `hooks/` folder still has a few scripts, but they only run if you wire them into your settings yourself.

According to the [0.6.10 release notes](https://github.com/addyosmani/agent-skills/releases/tag/0.6.10), earlier versions injected `using-agent-skills` at the start of every session, and that was removed. The notes say Claude Code already picks skills from their descriptions. `using-agent-skills` is a guide that tells the AI which skill to pick, so injecting it meant two mechanisms picking skills, and it cost about 3.5k tokens per session.

"[Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/)" covers which files to read before installing and where each of the three install scopes writes. You can also install all 26 skills with the `npx skills add` command the README lists, covered in "[npx skills add Tutorial](/posts/npx-skills-add-install-review/)." For Codex, Gemini CLI, and other agents, the README gives separate install steps.

## Always Add the agent-skills: Prefix to Commands

The README warns only about `/review`, which shares its name with a Claude Code built-in, so you should type `/agent-skills:review`. But when I typed `/spec`, Claude Code replied `Unknown command`, and only the full name loaded the skill:

![Terminal output: typing /spec shows Unknown command; typing /agent-skills:spec loads the spec-driven-development skill](term-unknown.webp){: w="1117" h="286" }
_Plain /spec does nothing; /agent-skills:spec works (actual output)._

When I typed `/review`, the first autocomplete entry was the built-in `/code-review`, with the agent-skills version further down. `/plan` and `/ship` are taken by built-ins too, so typing them leads somewhere else:

| You type | You get |
| --- | --- |
| `/review` | Built-in `/code-review` |
| `/plan` | Built-in plan mode |
| `/ship` | Built-in PR flow |

So I typed the full name for every command below.

## One Full Run: Adding Chinese Support to readtime

I set up readtime, a small Node.js tool with two tests. It reads a Markdown file, counts English words by splitting on whitespace, divides by 200 words per minute, and prints the reading time. The catch is that Chinese has no spaces, so a whole paragraph of Chinese counts as one word.

I asked Claude Code to make readtime count Chinese characters separately and leave code blocks out of the reading time. I ran four commands in order (spec, build, review, ship); the flow below leaves out the `/agent-skills:` prefix:

```mermaid
flowchart TD
  A["spec"] --> B{Approve SPEC?}
  B -->|No| A
  B -->|Yes| C[Auto plan]
  C --> D["build auto"]
  D --> E["review"]
  E --> F["ship"]
  F --> G{Blocker?}
  G -->|Yes| N[NO-GO]
  N --> H[Fix, ship again]
  H --> F
  G -->|No| I[GO]
  class I pass
  class N fail
```

The terminal screenshots are rendered from captured terminal text: I only removed Claude Code's header and input box and marked skipped parts with `⋮`, and the rest is raw output. The session ran in Chinese, so the screenshots show Chinese text, the prompts below are translated, and each caption says what the screenshot shows. Claude Code asks for permission before running shell commands, and the times below include that wait.

## spec: Write SPEC.md First, Then Ask Three Questions

I ran:

```text
/agent-skills:spec Add Chinese support to readtime: count Chinese characters separately, and leave code blocks out of the reading time
```

It confirmed the project had no `SPEC.md`, read five files, and wrote a 90-line `SPEC.md`. The spec covered the objective, 7 assumptions, what's in and out of scope, 7 testable success criteria, and items left for a later version. Only then did it come back with three questions:

![Terminal output: the spec is saved as SPEC.md; the summary sets 300 characters per minute for Chinese and 200 words per minute for English and excludes code blocks entirely, then asks me to confirm the Chinese speed, whether inline code counts, and whether to add a --wpm option](term-spec.webp){: w="1117" h="430" }
_It wrote SPEC.md first, then asked me to confirm three points (actual output)._

The command's instructions say to ask clarifying questions first and then write the spec. But this time it filled in defaults, wrote the spec, and turned the undecided points into questions, each with its default answer attached.

I replied:

```text
300 characters per minute is fine, count inline code, no --wpm. I approve this spec.
```

It wrote my decisions back into `SPEC.md` and marked it `Status: approved`. Then it called `planning-and-task-breakdown` on its own and wrote `tasks/plan.md` and `tasks/todo.md`, though I never typed `/agent-skills:plan`. It carried on by itself because `spec-driven-development` defines four steps of its own (Specify, Plan, Tasks, Implement) and waits for your approval before moving from one to the next.

The plan it wrote had 3 phases and 4 tasks: every task started with a test, and each phase ended with a checkpoint.

## build auto: The Command Itself Counted as Approval, One Commit per Task

`/agent-skills:build` does one task at a time. With `auto`, it works through the whole plan without stopping:

```text
/agent-skills:build auto
```

According to the command's instructions, `auto` has a single gate: show the plan and wait for an explicit approve, go, or yes. I ran the command before approving the plan, yet it treated typing the command as approval and said so at both the start and the end.

It first committed the spec and plan, then worked through the 4 tasks in order. For the first 3, it wrote a test, confirmed it failed, and only then wrote code to make it pass; task 4 added a CLI test and README notes. After each task it ran the full test suite and committed:

![Terminal output: build auto explains it is treating the command as approval and commits the planning files, loads incremental-implementation and test-driven-development, and finally lists one commit for each of the 4 tasks, 12 passing tests, and a reminder that I never explicitly approved the plan](term-build.webp){: w="1117" h="808" }
_One commit per task, with a closing reminder that I never explicitly approved (actual output)._

This step took about 3 minutes. All 12 tests passed, and running it on `sample.md`, the sample file that came with readtime, printed `1 min read`.

But it missed a bug. I tried `wordCount('中文，測試。')` myself and got 2 words: the full-width punctuation was counted as English words at 200 per minute. Success criterion 5 says Chinese punctuation doesn't add to the count, but it had only tested the Chinese character count, not the English word count.

## review: It Caught the Spec Violation and Used Mutation Testing to Find Test Gaps

```text
/agent-skills:review
```

It loaded `code-review-and-quality`, confirmed the working tree was clean, and actually ran the code on suspicious inputs. The verdict was Request changes, and the first item was the punctuation bug, with actual vs. expected counts:

![Terminal output: the review verdict is Request changes; Required item 1 is Chinese punctuation counted as English words, violating spec success criterion 5, with a table of actual and expected counts and minutes and a suggestion to count only tokens that contain a letter or digit](term-review.webp){: w="1117" h="736" }
_The review caught a bug that breaks spec success criterion 5 (actual output)._

It also ran mutation testing on a scratch copy, which means breaking the code on purpose to see whether the tests fail. It tried three mutations and none of them made a test fail, so it listed the three as tests to add. The whole review took about a minute.

I replied "Fix items 1, 2, and 3, using TDD." Item 2 was a too-loose check for a code block's closing line, and item 3 was those three missing tests. It added failing tests before changing the code and brought the suite to 19; a rerun with five mutations, including the earlier three, made a test fail every time.

## ship: Three Personas in Parallel, NO-GO the First Time

```text
/agent-skills:ship
```

According to the command's instructions, it can skip the personas when a change touches 2 files or fewer, stays under 50 lines, and doesn't touch auth, payments, data access, or config. This change touched 6 files and about 300 lines, so it ran code-reviewer, security-auditor, and test-engineer in parallel in the background:

![Terminal output: ship notes the diff covers 6 files and about 300 lines, sends out three personas in parallel that finish in 41 seconds, 56 seconds, and 1 minute 51 seconds, and decides NO-GO, with a blocker: the CLI prints nothing when run through a symlink](term-ship.webp){: w="1117" h="772" }
_Three personas review in parallel, and the verdict is NO-GO (actual output)._

The report listed one blocker (an issue that must be fixed before shipping) and three recommended fixes:

- **Blocker**: after installing with `npm link`, the CLI runs through a symlink, prints nothing, and still exits with code 0. This bug was in readtime from the start; this change didn't touch it.
- **Fake code blocks**: a line like <code>&#96;&#96;&#96;x&#96;&#96;&#96; ok</code> was taken as the start of a block, so nothing after it was counted. Both code-reviewer and test-engineer found this on their own.
- **English word count changed**: the punctuation fix after review turned `a - b --- c` from 5 words into 3, which breaks the spec's "plain English behaves as before." It suggested keeping the new count and updating the spec.
- **Error messages**: with no file name, a missing file, or a directory as the path, it printed a full stack trace.

The security-auditor persona had one false positive: it said `.claude/settings.local.json` had been committed. The main session (the conversation that sent out the personas) didn't take that at face value and checked with `git ls-files`, `git log`, and `git check-ignore`. The file had never been under version control and was excluded by my global gitignore, so the main session dropped the item.

The NO-GO report also came with a rollback plan: which commits to `git revert` if something goes wrong, and how long recovery takes. Under the command's rules, there's no GO without a rollback plan.

I asked it to fix everything it recommended, which brought the suite to 26 tests. To stop fake code blocks, it added an extra check to the regex that detects a block's opening line. It then flipped its own verdict to GO without sending the three personas again; it only reran its earlier checks, and it said so.

## Without Commands, Neither Plain Request Triggered a Skill

The README says skills also activate automatically based on what you're doing, which is also why 0.6.10 dropped the session-start injection. At this point I cleared the conversation and asked for a new feature in plain language:

```text
Add a --json option to readtime that outputs the minutes, the Chinese character count, and the English word count
```

No `Skill(agent-skills:…)` line appeared. It read the files and went straight to editing the code, updated the tests afterward, and didn't commit:

![Terminal output: asked in plain language to add a --json option, it reads the files and edits the code with Bash right away, without loading any agent-skills skill](term-plain.webp){: w="1117" h="340" }
_Asked in plain language, it loaded no skill at all (actual output)._

The description of `test-driven-development` says to use it when implementing any logic, even when the request doesn't mention tests. Next I said:

```text
Review the --json change before I merge
```

The description of `code-review-and-quality` says to use it before merging, but it didn't trigger either. That review said the change could be merged and listed five suggestions, but didn't sort them by the skill's five review axes or actually run any inputs.

## Rerunning ship Caught a Bug the Fixes Had Introduced

After that test, I reverted the --json change, went back to the original conversation with `claude --resume`, and typed `/agent-skills:ship` again. When the main session sent out the personas this time, it told them to check whether the last round of fixes had introduced new problems, such as the speed of the regex it had changed earlier. The verdict was NO-GO again:

![Terminal output: the second ship run decides NO-GO; the blocker is that the regex for a fence's opening line has quadratic time complexity, with a table showing 25,000, 50,000, and 100,000 backticks taking 183, 731, and 2,944 ms, against 0 ms for the same input before the fix](term-ship2.webp){: w="1117" h="592" }
_Second ship run: the previous fix made the regex slow (actual output)._

The security-auditor persona found that as the number of backticks on a line grows, processing time grows with the square of that number, so 100,000 of them take 2.9 seconds. The main session also admitted that its previous checks had verified behavior but never timed anything.

I asked it once more to fix everything it recommended. It switched to a linear-time approach, added a performance test, and again declared GO on its own without sending the personas. On the third `/agent-skills:ship`, the three personas found nothing rated Medium or higher and nothing marked Required, and this time the verdict was GO:

![Terminal output: in the third ship run the three personas finish in 32 seconds, 1 minute 29 seconds, and 3 minutes 10 seconds, and the verdict is GO, with no Critical, High, Medium, or Required findings in any of the three reports and no blockers](term-ship3.webp){: w="1117" h="502" }
_Third ship run: GO only after all three personas checked the code (actual output)._

Even this GO came with four recommended fixes: one Low item about a few unescaped control characters in file names, and three about strengthening the tests. The two extra ship runs took about 4 minutes each.

Once it's installed, type the commands yourself in order: spec, build, review, ship. You don't need plan, since an approved spec carries on into it. After you fix a NO-GO, the session will declare GO on its own, so type `/agent-skills:ship` again to have the three personas look once more.

## Further Reading

- [Superpowers for Claude Code: v7 Install and Full Workflow](/posts/superpowers-claude-code-tutorial/): installing and testing another workflow skill pack.
- [OpenSpec 2.0 Tutorial: From Propose to Archive, and How the Spec Grows](/posts/openspec-claude-code-tutorial/): another spec-first workflow; archiving merges each change into the main spec.
- [Compound Engineering Plugin Tutorial: Install It and Write the Lesson Back](/posts/compound-engineering-claude-code-tutorial/): bug-fix lessons saved as notes that the next plan reads first.
- [mattpocock/skills vs pstack: Which Skill Pack to Install](/posts/mattpocock-skills-vs-pstack/): choosing between two other skill packs.
- [npx skills add Tutorial: Review Skills Before You Install](/posts/npx-skills-add-install-review/): installing skills in other agents.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): install scopes and the files to read first.
- [agent-skills release notes](https://github.com/addyosmani/agent-skills/releases): what changed in each version.
