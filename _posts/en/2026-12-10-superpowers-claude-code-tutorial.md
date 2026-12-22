---
title: "Superpowers for Claude Code: v7 Install and Full Workflow"
description: "Superpowers makes Claude Code clarify, plan, then build with TDD. I ran v7.0.2 end to end on a small project and compared it with pstack and mattpocock/skills."
date: 2026-12-10 13:30:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, superpowers, claude-code, workflow, tdd]
media_subpath: /assets/img/posts/superpowers-claude-code-tutorial/
image:
  path: cover.en.webp
  alt: "Superpowers tutorial. A small change passes design approval, a plan, and build and review before it merges into the main line."
mermaid: true
---

I installed Superpowers in Claude Code and gave it a two-part request: add a monthly total to this expense tool, and discuss the design with me before you start. It read the repo, asked why I wanted the feature, and handed me a design to approve. Then it wrote a plan and sent subagents (separate AI instances that each take one subtask) to build and review the change.

I added the second part on purpose. Given only the first part, it sometimes proposes a design first, and other times decides the request is clear enough and finishes the change in 17 seconds.

The feature added 23 lines of code, and the run times Claude Code showed add up to about 5 minutes. Claude Code estimated the cost from token usage at API prices: about $1.65, not an actual bill. Of that, $1.33 went to the subagent mode I picked, even though Superpowers had recommended a cheaper mode.

Superpowers itself is a set of 15 skills by Jesse Vincent. Once installed, it makes a coding agent (an AI that edits files and runs commands on its own) follow a fixed workflow. The agent clarifies the request, writes a plan, builds with TDD (tests first, then code), reviews the work, and finishes the branch.


> This post covers Superpowers [v7.0.2](https://github.com/obra/superpowers/tree/22f0b463e7a5e579904dd6211a520321035526f7), released on 2026-11-03. The official Claude Code marketplace is pinned to this commit. I tested it on 2026-12-10 with Claude Code 2.1.341 and Sonnet 5.5.
{: .prompt-info }

## Superpowers Has No Entry Command: A Hook Triggers the Skills

Among similar skill packs, pstack has you call `/poteto-mode`, and mattpocock/skills has you call `/ask-matt`. Superpowers has no entry point like that. Instead, once installed, it takes over at the start of every conversation.

It does this with a SessionStart hook (a shell command that runs automatically at a set moment). Per [`hooks.json`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/hooks/hooks.json), the hook runs at three moments: when Claude Code starts, after `/clear`, and after a conversation is compacted. Each time, it puts the full text of the `using-superpowers` skill into the conversation.

That skill is strict. [`using-superpowers`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/using-superpowers/SKILL.md) says that if there is even a 1% chance a skill applies, the AI must call it first, before asking you anything or reading a file. Say "build a feature" and it calls `brainstorming` first. Say "fix this bug" and it calls `systematic-debugging` first.

So if you install it in the user scope, which covers every repo on this machine, every conversation follows this workflow. The skill makes one exception: instructions in your `CLAUDE.md` or `AGENTS.md`, or what you tell it directly, win over the skills.

## Install: Start With a Single Repo

Superpowers is in the official Claude Code marketplace. In Claude Code, enter:

```text
/plugin install superpowers@claude-plugins-official
```

This opens the details panel, where you pick an install scope. The hook from the previous section changes how every conversation works, so the first time, I'd suggest the local scope, which applies only to the current repo. To install it that way from the terminal:

```bash
claude plugin install superpowers@claude-plugins-official --scope local
```

[Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/) shows which settings file each of the three scopes (user, project, local) writes to. The Superpowers hook runs outside the sandbox with your permissions, and that post also covers which files to read before you install.

After installing, open a new conversation and ask for a small feature. If the first tool it calls is `superpowers:brainstorming`, the install worked.

Superpowers also supports Codex, Cursor, Gemini CLI, GitHub Copilot CLI, and other tools. The [README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#installation) lists 16, and each one needs its own install.

One more thing concerns network traffic: the brainstorming skill has an optional visual companion that opens a browser tab with sketches.

Per the [README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#visual-companion-telemetry), that page loads its logo from the author's company website, and the URL includes your Superpowers version. To stop sending it, set this environment variable:

```bash
export SUPERPOWERS_DISABLE_TELEMETRY=1
```

Claude Code's `DISABLE_TELEMETRY` and `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` have the same effect.

## One Full Run: From Design to Finish

The README describes the main workflow as seven steps, each owned by one skill. The diagram below shows the backbone, where each skill calls the next when it's done:

```mermaid
flowchart TD
  A[brainstorming] --> B{Design approved?}
  B -->|Yes| C[writing-plans]
  B -->|No| A
  C --> D{Execution mode?}
  D -->|Review each task| E[Subagents build]
  D -->|Review at end| F[Session builds]
  E --> G[finishing]
  F --> G
```

The other three steps fire along the backbone and are left out of the diagram:

- `using-git-worktrees`: before building, asks whether to open a Git worktree (a second working directory for the same repo), so the change doesn't touch your current branch.
- `test-driven-development`: for every task, writes a test first, watches it fail, then writes code to make it pass.
- `requesting-code-review`: reviews the whole branch once more after everything is built.

The workflow writes its outputs to files in fixed places:

| Output | Location |
| --- | --- |
| Design | `docs/superpowers/specs/` |
| Plan | `docs/superpowers/plans/` |
| Run log | `.superpowers/sdd/` |

The first two get committed to the repo. Git ignores the run log, which gets deleted once the whole-branch review passes.

My test project was a small Node.js tool with two tests. It reads an expense CSV and prints the total.

The terminal screenshots are images rendered from the recorded screen text. Apart from the changes below, they show the raw output:

- I removed Claude Code's startup header and the input box at the bottom.
- I shortened one plan file's full path to its path inside the repo.
- I marked skipped parts with `⋮` and added the yellow highlights.

The conversation was in Chinese, so the caption under each screenshot and the text around it say what it shows.

## brainstorming: Read the Project, Then Propose a Design

The brainstorming skill was rewritten from scratch in v7.0.0, and both v7.0.1 and v7.0.2 tuned how it asks questions. Since most top-ranking tutorials were written before v7, here are its rules as the v7.0.2 [`SKILL.md`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/brainstorming/SKILL.md) describes them:

- It reads your project and any files you point to, and doesn't ask what they already answer.
- If the request already says everything that matters, it just does the work and tells you what it did.
- If you haven't said why you want something, it asks why first.
- It only asks questions whose answers would change what gets built. Everything else becomes a proposal you can correct.
- It lays out two or three approaches and recommends one. Then it writes a short or full design doc, depending on the size of the work.
- It writes no code until you approve the design doc.

The second rule means the same request can go two ways. When I said only "add a monthly total to this expense tool," one time it proposed a design and waited for my approval. Another time it decided the request was clear enough and finished the change in 17 seconds, with no design doc and no commit:

![Terminal output: asked only to add monthly totals, brainstorming reads the project, states in one sentence that it will add totalByMonth, then writes a test, watches it fail, and adds the code. After 17 seconds it reports 4 passing tests, with monthly subtotals now printed before the total](term-direct.webp){: w="1123" h="1180" }
_Asked only to add the feature, it finished the change in 17 seconds (actual output)._

It also chose the output format on its own, printing monthly subtotals before the existing total. If you want it to discuss first, say so in the request, as I did with my two-part request.

With that request, it ran `git ls-files`, read all five files, and replied 9 seconds later. It restated my request in its own words, then listed what it found in the code. For example, dates are `YYYY-MM-DD`, so the month is the first 7 characters, and `sample.csv` happens to span November and December, which makes it usable as a check. Finally, following the third rule, it asked why I wanted the feature:

![Terminal output: brainstorming restates the request, lists how the code works today and three open questions, and ends by asking why I want the feature](term-why.webp){: w="1123" h="1013" }
_It restates the request, describes the code as it is, and asks why I want the feature (actual output)._

I replied:

> I need to see each month's spending when I reconcile at month end. Keep the current total-only output, and print by month only with `--by-month`. No need to split by category, and skip data validation for now.

It laid out two approaches and recommended A, a `byMonth` function, over B, a generic `groupBy`. Since I'd said I didn't need categories, it argued that an extra layer of abstraction for unneeded features wasn't worth it. In a separate block, it listed the details it had decided for me, which I could still change:

![Terminal output: approach A, a byMonth function, marked as recommended; approach B, a generic groupBy, not recommended; a separate list of details it decided without asking; and a closing question about going with A](term-approaches.webp){: w="1123" h="1069" }
_Two approaches, its pick, and the details it settled for me (actual output)._

I picked A and asked for no total under the monthly lines. It wrote this up as a 34-line design doc covering purpose, goals, non-goals, approach, behavior, and tests, and asked me to confirm. Only after I said "OK, go with this design" did it call `writing-plans`.

Because this was a short design doc, it skipped the "builder check," which only runs for a full one. In that check, a separate subagent reads the doc as the person who will build it, then lists the questions they would still need to ask.

## writing-plans: Plans Record Decisions, Not Full Code

The README says each task in a plan is 2 to 5 minutes of work with complete code, but that part of the README is out of date. v6.4.2 changed [`writing-plans`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/writing-plans/SKILL.md) so that a plan records only what the implementer can't decide alone: which file to change, function signatures, test assertions, and the values from the spec.

Per the [RELEASE-NOTES](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/RELEASE-NOTES.md#v642-2026-09-25), the change came because some models started building the whole project halfway through writing the plan. When the author reproduced the same case with the new approach, planning took a quarter of the time.

My plan was 78 lines with a single task: add `byMonth`, teach the CLI `--by-month`, and update the tests and README. The tests were spelled out as concrete assertions, while the implementation step was a single sentence:

```markdown
- [ ] **Step 3: Implement `byMonth(rows)` in `expenses.mjs`**

  Group and sum by `slice(0, 7)` first, then sort by month and return a new object.
```

The plan opens with a Review Focus section listing five inputs the spec implies, such as unsorted months, several rows in the same month, and `--by-month` placed before the file name. The skill's rules say each one must become a test in the task that owns that code.

Finally, it asked me to pick an execution mode and recommended Native, which builds in the current conversation. With one task and about 30 changed lines, a subagent per task wasn't worth it.

![Terminal output: writing-plans saves a 78-line plan, explains there is only one task, lists the Subagent-driven and Native execution modes, and recommends Native](term-plan.webp){: w="1123" h="901" }
_The plan has one task, and it recommends running it with Native (actual output)._

## Execution: Subagent Mode Reviews Every Task

The two execution modes differ in whether each task gets reviewed when it's done:

| | Subagent | Native |
| --- | --- | --- |
| Builds | New per task | Session |
| Reviews | Each task + end | End only |
| Usage | Higher | Lower |

Subagent mode is the `subagent-driven-development` skill, and Native is `executing-plans`. Both log progress to a file in `.superpowers/sdd/`, so if the conversation gets compacted, the AI picks up from that log.

Neither mode stops between tasks to ask you anything. Per [`subagent-driven-development`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/subagent-driven-development/SKILL.md), only four things make it stop:

- An operation that can't be undone or deletes data.
- A security-sensitive action.
- An action outside the worktree, such as a merge, a push to a shared branch, or a publish.
- A plan so broken that every way forward is a guess.

For any other conflict or ambiguity, it decides on its own and writes a `Ruling:` line in the log that records what it decided, why, and what it costs if wrong.

I wanted to see the per-task reviews, so I ignored its recommendation and picked subagent mode. It first called `using-git-worktrees`, which asked in a menu whether to open a worktree:

![Terminal output: using-git-worktrees shows a menu asking whether to build in a separate git worktree or directly on main, noting that the design and plan must be committed to main before creating the worktree](term-worktree.webp){: w="1123" h="846" }
_Before opening a worktree, it asks me in a menu (actual output)._

I took the recommended Worktree option. It committed the design doc and plan to main, then used Claude Code's built-in worktree feature to create a `worktree-by-month` branch. There it ran the existing tests first, both of which passed, and then sent out 5 subagents:

| Subagent | Model | Time |
| --- | --- | --- |
| Task 1 build | Sonnet | 25 s |
| Task 1 review | Sonnet | 9 s |
| Branch review | Opus | 49 s |
| Fix 3 minors | Sonnet | 19 s |
| Re-review fix | Sonnet | 8 s |

![Terminal output: it sends out five subagents in turn, for building, task review, a whole-branch review labeled Opus 5.5, fixes, and a re-review, and each one reports when it finished and how many seconds it took](term-subagents.webp){: w="1123" h="1208" }
_Five subagents in turn, with Opus only for the whole-branch review (actual output)._

The branch review used Opus because the skill requires the most capable model for the final review. The review judged the branch ready to merge, with no Critical or Important issues and 6 Minor ones.

Instead of asking me which of the 6 to fix, it decided to fix 3 and leave 3. It wrote four `Ruling:` lines in the log: one for the 3 it fixed, and one for each of the 3 it left. Here is one of them:

```text
Ruling: defer Minor 3 (missing filename → raw stack trace) — pre-existing behavior, outside the spec's scope — costs an ugly error for a bare `--by-month` with no file.
```

It said all 3 it left had been there before the change. I checked the original code, and two of them were indeed already there: the wall of errors when no file name is given, and printing nothing when run through a symlinked path. For the third, floating-point noise on decimal amounts, it pointed at the original `total()`, but the new `byMonth` adds numbers the same way, so it has the same problem.

Once the whole-branch review passed, the skill told it to delete the run log. Claude Code treated that `rm -rf` as a dangerous operation and stopped to ask me first, and I allowed it.

Claude Code showed 4 minutes 20 seconds for this step, about 50 seconds of it spent waiting for my answers to the worktree menu and the deletion prompt. Usage came to about $1.33, including about $0.34 for the Opus review.

## Finishing: Merge, Open a PR, or Keep the Branch

Once every task is done, `finishing-a-development-branch` runs the full test suite. In my run, all 8 tests passed, so it reported the results and showed the options. The four `Ruling:` lines reappear in that report in plain language, under a heading that translates as "decisions I made, and what they cost if wrong":

![Terminal output: it reports the two commits on the branch, lists four points under "decisions I made, and what they cost if wrong", and asks whether to merge locally, push and create a PR, or keep the branch](term-finish.webp){: w="1123" h="957" }
_The four Ruling lines in plain language, then the question of what to do with the branch (actual output)._

The README lists four options, with "discard" as the fourth, but the v7.0.2 [`SKILL.md`](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/skills/finishing-a-development-branch/SKILL.md) lists only three. The skill deletes the changes only if you explicitly ask it to discard them.

I replied "1" to merge locally. It left the worktree and went back to the original directory, where the branch could fast-forward. After the merge it reran the tests on main, and all 8 passed. Then it removed the worktree and the branch without pushing to any remote. This step took 11 seconds.

In the end, `expenses.mjs` had 23 lines added and 3 removed, the tests 47 added and 1 removed, and the README 11 added. The design doc and plan were committed too, so you can look back later and see why it was built this way. Then I ran it myself in the terminal:

![Terminal output: --by-month prints 2026-11 180 and 2026-12 200, running without the flag still prints the total of 380, all 8 tests pass in npm test, and git log lists four commits from newest to oldest: the fixes, the feature, design and plan, and init](term-results.webp){: w="1123" h="1097" }
_The result when I ran it myself in the terminal (actual output)._

## When Something Goes Wrong, Call diagnosing-superpowers

If a skill didn't fire when it should have, the AI went off plan, or usage ran higher than expected, just tell it:

```text
figure out what went wrong with superpowers in this session
```

This calls `diagnosing-superpowers`. Per the [README](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/README.md#when-something-goes-wrong), it reads the conversation transcript and points out what happened, line by line. If you agree, it scrubs sensitive details from the transcript and packages it for a bug report.

## Compared With pstack and mattpocock/skills: Who Decides to Run the Workflow

All three split development into fixed steps, but they differ in where the workflow starts and who moves it forward:

| | Entry | Next step | Model |
| --- | --- | --- | --- |
| Superpowers | Auto | Auto | By task |
| pstack | You | Playbook | By role |
| mattpocock | You | You | None |

In the table, mattpocock means mattpocock/skills. Details for the other two packs come from [mattpocock/skills vs pstack: Which Skill Pack to Install](/posts/mattpocock-skills-vs-pstack/), which covered pstack `0.15.48` and mattpocock/skills `1.3.2`.

- **Entry**: with Superpowers, there's no command to remember, but it decides whether to run the full workflow. Per the brainstorming `SKILL.md`, if you say to skip the discussion and just do it, it does. If you want a discussion first, say so in the request.
- **Next step**: each Superpowers skill calls the next one when it's done. It stops to ask you while clarifying the request, when you approve the design, when you pick an execution mode, and at the finish. In my run, it also asked whether to open a worktree. pstack likewise keeps going on its own, but first picks a playbook (a fixed set of steps for one kind of task). With mattpocock/skills, you call every step.
- **Model**: Superpowers' subagent mode picks a model by task difficulty, with cheaper models for simple tasks and the most capable one for the final review. pstack assigns models per role in a config file, and mattpocock/skills leaves the model alone.
- **Outputs**: Superpowers writes its design and plan to files in the repo, so as with mattpocock/skills, the work can be handed off. Unlike mattpocock/skills, though, it has no glossary or decision records.
- **Size**: Superpowers has 15 skills, pstack has 59 plus 22 playbooks, and mattpocock/skills has 27.

All three can live in the same Claude Code. But with Superpowers in the user scope, the hook calls a skill at the start of every conversation in every repo, including repos where you use the other two. To see whether you want that, install it with the local scope in one repo first. Run a small feature like the one in this post, see whether the time and usage are worth it, and then decide whether to move it to the user scope.

## Further Reading

- [mattpocock/skills vs pstack: Which Skill Pack to Install](/posts/mattpocock-skills-vs-pstack/): a comparison of the other two packs.
- [Addy Osmani's agent-skills Tutorial: From Spec to Ship](/posts/addyosmani-agent-skills-tutorial/): another workflow skill pack, with no hooks, driven by commands you type.
- [OpenSpec 2.0 Tutorial: From Propose to Archive, and How the Spec Grows](/posts/openspec-claude-code-tutorial/): archiving merges each change's spec into the main spec, with a comparison to Superpowers.
- [Compound Engineering Plugin Tutorial: Install It and Write the Lesson Back](/posts/compound-engineering-claude-code-tutorial/): lessons from a bug fix go into `docs/solutions/`, and the next plan reads them first.
- [pstack Series Guide: What It Is and Where to Start](/posts/pstack-series-guide/): four parts in workflow order.
- [mattpocock/skills Series Guide: What It Is, How to Start](/posts/mattpocock-skills-series-guide/): six parts in development order.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): hooks run outside the sandbox.
- [Superpowers RELEASE-NOTES](https://github.com/obra/superpowers/blob/22f0b463e7a5e579904dd6211a520321035526f7/RELEASE-NOTES.md): what changed in each version.
