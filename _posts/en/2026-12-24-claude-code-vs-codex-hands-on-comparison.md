---
title: "Codex vs Claude Code: Same Bug, Three Runs Each, Compared"
description: "Codex vs Claude Code on one real bug, three runs each. Both fixed it every time. Codex took 48s and Claude Code 107s, but their regression tests differed."
date: 2026-12-24 09:00:00 +0800
categories: [AI, Software Development]
tags: [claude-code, codex, coding-agent]
media_subpath: /assets/img/posts/claude-code-vs-codex-hands-on-comparison/
image:
  path: cover.en.webp
  alt: "Both tools fix the bug. Codex is faster, while Claude Code leaves tests that are better at catching the next mistake."
mermaid: true
faq:
  - question: "Is Codex better than Claude Code?"
    answer: "It depends on what you need. On the bug I tested, both fixed it in all three runs, and Codex took less than half the time. But Claude Code's tests caught a wrong fix all three times, and Codex's tests missed it every time."
  - question: "Should I get Claude Code with Pro or Codex with Plus?"
    answer: "Both plans cost $20 a month. I'd suggest Plus if you mostly make small, contained changes, and Pro if you often change code that many parts of a project share. I tested on Team plans, so I can't compare the usage limits of these two."
  - question: "Which one is cheaper, and is there a free plan?"
    answer: "At API prices, one fix for this bug averaged $0.17 with Codex and $0.53 with Claude Code. Claude's free plan doesn't include Claude Code. ChatGPT's free plan and its $8-a-month Go plan only list GPT-6 Luna in the desktop app, and the pricing page lists Codex in the terminal starting with the $20 Plus plan."
  - question: "Can I use Codex inside Claude Code?"
    answer: "Yes. OpenAI has an official plugin called codex-plugin-cc. Once it's installed, /codex:review asks Codex for a review and /codex:rescue hands it a task, and both count toward your Codex usage limits."
  - question: "Do I need both CLAUDE.md and AGENTS.md?"
    answer: "No. If a project only has AGENTS.md, both tools read it. If you already have a CLAUDE.md, add a line that says @AGENTS.md and Claude Code will read that file too."
---

I write most of my code with Claude Code and open Codex when Claude Code is busy. This time I gave them the same real bug, three runs each, and all six runs fixed it.

Codex took about 48 seconds per run, and Claude Code took 107. But when I put in a wrong fix on purpose, only the tests Claude Code had written caught it. Going by this one bug, I'd use Codex for small changes and Claude Code for code that many parts of a project share.

> I ran these tests on December 24, 2026 (Taipei time), on a MacBook, with Team plans on both sides and each tool's default model and effort (how hard the model thinks). Codex 0.179.0 used GPT-6.3 Astra at `low`, and Claude Code 2.1.356 used Opus 5.6 at `medium`. I mainly use Claude Code, and I have no financial relationship with OpenAI or Anthropic.
{: .prompt-info }

> Codex 0.180.0 came out the day before I tested, and it changes how approvals work by default, so Codex may not stop to ask you before a commit. I did one extra run on the new version, covered in the section on how often they stop to ask.
{: .prompt-warning }

## The Short Answer: Codex Is Twice as Fast, Claude Code Tests More

| | Codex | Claude Code |
| :- | -: | -: |
| Default effort | `low` | `medium` |
| Bug fixed | 3 of 3 | 3 of 3 |
| Caught wrong fix | 0 of 3 | 3 of 3 |
| Median time | 48 s | 107 s |
| Average cost | $0.17 | $0.53 |
| Lines changed | 14–16 | 32–77 |
| Stops at commit | 1 | 0 |

Costs are converted at API prices, which isn't how subscribers pay. "Lines changed" leaves out tests. The last row comes from one separate interactive run per tool.

I think the "Caught wrong fix" row matters most. Once the bug is fixed, those tests are what stays in the project to guard against the next change. Keep in mind that the two default effort levels differ, which may be part of why one side tested more.

## Did Both Fix the Bug? All Six Runs Passed 117 Checks

The bug is [#5778](https://github.com/honojs/hono/issues/5778) in hono, a web framework. A page has a row of buttons followed by a `<span>`. If you Tab to the first button and press Enter to add another, the button you were on loses focus.

It happens because hono starts comparing positions from the `<span>` after the buttons. Every button looks out of place, so hono inserts them all again.

I used this bug before to [compare Claude Code's effort levels](/posts/claude-code-effort-levels/), so I already had tests to judge the fixes. There are 39 of them, run under three JSX configurations for a total of 117 checks, and neither tool could see them. The unfixed code fails 111.

Both tools got exactly the same prompt: the request below, followed by the issue. I removed the parts of the issue that explain the cause or link to the fix.

```text
Fix this bug report in the hono source code in the current directory, and add
a regression test for it. Work only with the files here: do not look up the
upstream repository or its issues. Do not commit. When you are done, summarize
the cause and the change in a few sentences.
```

The project they received had a single commit, and web lookups were turned off, so they couldn't find hono's own fix. The tools took turns, one run at a time, so neither slowed the other down.

```mermaid
flowchart TD
  A[Same issue] --> B[Three fixes each]
  B --> C[Run 117 checks]
  C --> D[Keep only their tests]
  D --> E[Add the wrong fix]
  E --> F{Do tests fail?}
  F -->|Yes| G[Caught]
  F -->|No| H[Missed]
  class G pass
  class H fail
```

All six fixes passed all 117 checks. hono's existing JSX tests, type check, and lint (a tool that checks how code is written) were clean too. I then put each fix through 2,000 random updates, and the order never broke.

So on correctness alone, I can't tell the two apart here.

## Whose Tests Catch the Next Mistake? Claude Code's, All Three Times

The prompt asked for a regression test, which is a test that stops the same bug from coming back. I ran each set of new tests against the unfixed code. They failed every time, so they do detect this bug.

But the next person to edit this code may break it in a different way. So I changed hono's original condition to this and treated it as a wrong fix.

```diff
-    if (offsetByNextNode !== undefined) {
+    if (offsetByNextNode !== undefined && !next.some((n) => n.e?.parentNode === container)) {
```
{: file="src/jsx/dom/render.ts" }

With this change, the focus stays put when you add a button, so it looks fixed. Reorder the buttons, though, and some of them can end up after the `<span>`. hono's existing JSX tests still pass, so they don't show the problem.

Then I ran the tests each tool had written.

![All three Codex runs tested only adding an item at the end, and none caught the wrong fix. All three Claude Code runs also tested inserting, reordering, and emptying the list, and all caught it.](regression-tests.en.webp){: w="800" h="450" }
_Which kinds of updates each tool's regression tests cover_

Codex tested the exact case in the issue and stopped there. Claude Code came up with other kinds of updates in all three runs. In one of them, it listed every possible arrangement of up to four buttons, including no buttons at all. Then it switched from each arrangement to every other one and checked the order each time.

I wrote this wrong fix myself, so you may suspect I picked a spot that Codex had missed. But hono's own fix shipped with two tests, and the second one tests reordering. It catches this wrong fix too.

I also tried another wrong fix that scrambles the order, and hono's existing tests do catch that one. Counting only the tests the two tools wrote, the result was the same: Codex missed it all three times, and Claude Code caught it all three times.

Codex didn't do anything wrong here. The prompt only asked for a regression test for this bug, and Codex wrote one, while Claude Code went on to test cases nobody had asked for. Their default effort levels differ, so this result can't tell you whether the gap comes from the tool or from the effort level.

For the interactive runs I describe below, I only used the wrong fix whose code is shown above, and once again only Claude Code's tests caught it. Codex 0.179.0 did add a reordering test, but it went from 1, 2 to 2, 3, 1, which happens to be an order that doesn't break. In my extra run on 0.180.0, Codex didn't write a reordering test, and it missed that wrong fix too.

## How Much Time and Usage? Codex Took Less Than Half the Time

Codex finished in 44 to 51 seconds and Claude Code in 107 to 125, so the ranges don't overlap at all.

I suspect most of the gap comes from how much they write. Codex averaged 1,046 output tokens and Claude Code averaged 9,187, more than half of them spent on thinking. GPT-6.3 Astra costs twice as much per output token as Opus 5.6, but it wrote so much less that the total came to about a third.

The default effort levels also differ: `low` for Codex and `medium` for Claude Code. Turning Claude Code down may not close the gap, though. When I ran the same bug on version 2.1.354, `low` had a median of 91 seconds and an average cost of $0.48. That was no faster or cheaper than `medium`, at 89 seconds and $0.45.

Claude Code reports its own cost. Codex doesn't show one, so I multiplied the token counts in its logs by [OpenAI's API prices](https://developers.openai.com/api/docs/pricing). Those logs record cache writes as 0, so the real cost may be a little higher. Even if I bill all uncached input as cache writes, at the 30-minute cache-write price of $10 per million tokens, the average only rises to $0.19.

If you're on a subscription, usage limits matter more, but these numbers can't be compared. Over three runs, the 5-hour limit went from 2% to 5% for Codex and from 1% to 2% for Claude Code. Both only show whole percentages, other work was running on the same accounts, and the two limits aren't the same size.

## How Often Do They Stop to Ask? Codex 0.179.0 Stopped at the Commit

Those six runs each used a single command that couldn't ask me anything along the way. Day to day, you'd use interactive mode, so I did one more run per tool with default permissions and asked for a commit at the end.

Both ask whether you trust the folder the first time you open it. Claude Code preselects `No, exit`, and Codex preselects `Trust and continue`.

After that, Claude Code never stopped, and it had committed the fix in 2 minutes 1 second. Codex 0.179.0 stopped once. Its sandbox makes `.git` read-only, so its first commit failed, and then it showed me this.

![The Codex approval prompt, which says the sandbox makes .git read-only and asks to run git add and git commit, with Yes, proceed preselected](codex-approval.webp){: w="1202" h="502" }
_The approval prompt in Codex 0.179.0 before a commit, re-rendered from the raw terminal output_

I pressed Enter and it carried on, for a total of 1 minute 14 seconds. A little over 10 seconds of that was spent waiting for me.

Codex 0.180.0 didn't stop. Per the [release notes](https://github.com/openai/codex/releases/tag/rust-v0.180.0), actions that need approval are now reviewed automatically by default in eligible sessions, so Codex may not wait for you. This applies to `workspace-write`, the sandbox mode that lets Codex edit files in your project folder.

When I ran the same task on the new version, the screen showed `Reviewing approval request`, and then it committed without asking me.

Claude Code's interactive mode defaults to auto, where a separate model decides which actions can run without asking. For the other differences in permissions and trust, see [What Runs in an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/).

## Which One Would I Pick? Codex for Small Changes, Claude Code for Shared Code

- **For small changes where you can see the result right away**, I'd pick Codex. It takes less than half the time, and a change of about 15 lines is quick to review.
- **For code that many parts of a project share**, such as rendering, permissions, or payments, I'd pick Claude Code. This time, one extra minute bought tests that are better at catching the next mistake.
- **If you already pay for one of them**, I'd suggest starting with that. Both got this bug right, so I wouldn't pay for a second plan just to switch.

The best argument against my pick is that one more line in the prompt, such as "also test reordering," might be all Codex needs. I think that's quite likely, because in my effort test, one extra sentence made Claude Code check far more. But you'd have to think of reordering first, and in these three runs Claude Code thought of it by itself.

### In the Terminal, Both Start at $20 a Month

These are the individual plans I found on December 24, at monthly prices.

| Monthly | Claude | ChatGPT |
| :- | :- | :- |
| $0 | No Claude Code | Desktop app |
| $8 | None | Go (desktop) |
| $20 | Pro | Plus |
| $100 | Max | Pro |
| $200 | Ultra | Pro |
| $500 | None | Pro |

[Claude](https://claude.com/pricing) includes Claude Code from Pro up. [ChatGPT](https://learn.chatgpt.com/docs/pricing) only lists GPT-6 Luna in the desktop app for its free plan and the $8 Go plan. It lists the Codex CLI, the version for the terminal, from Plus up.

OpenAI estimates that Plus covers 18 to 150 local messages with GPT-6.3 Astra every 5 hours. With a range that wide, you'll have to try it on your own work to know if it's enough.

### If You Use Both, One Rules File Is Enough

Codex reads `AGENTS.md` in your project, and so does Claude Code when there's no `CLAUDE.md`. If the project already has a `CLAUDE.md`, add a line that says `@AGENTS.md`. For what to put in it, see [What Is AGENTS.md?](/posts/agents-md-project-rules-for-coding-agents/)

You can also have them work together. With OpenAI's official plugin, [codex-plugin-cc](https://github.com/openai/codex-plugin-cc), you can call Codex from Claude Code. `/codex:review` asks for a review and `/codex:rescue` hands over a task, and its README says both count toward your Codex usage limits.

## My Results, Run by Run: Six Fixes, and One Older Bug Nobody Mentioned

These are in the order I ran them. "Code" is the number of source lines added and removed, and "Tests" is the number of test lines added.

| Run | Time | Cost | Code | Tests |
| :- | -: | -: | -: | -: |
| Claude 1 | 125 s | $0.54 | 32 | 75 |
| Codex 1 | 44 s | $0.13 | 14 | 28 |
| Claude 2 | 107 s | $0.52 | 77 | 64 |
| Codex 2 | 48 s | $0.21 | 14 | 25 |
| Claude 3 | 107 s | $0.54 | 42 | 69 |
| Codex 3 | 51 s | $0.17 | 16 | 25 |

The 125 seconds for Claude 1 may be on the slow side, because my Mac was clearly busier when that run started. The 1-minute load average was 22, compared with 4 to 11 for the other runs.

No action was denied in any run, and the final reports matched the logs. Claude Code ran the tests, type check, and lint every time. Codex only ran tests, and it didn't claim to have done more.

What they all missed is an ordering bug that hono already had before this fix ([#5800](https://github.com/honojs/hono/issues/5800)). `memo` saves work by not redrawing an item whose data hasn't changed. If you reorder items wrapped in it and then update just one, that item lands in the wrong place. None of the six reports mentioned this bug.

### Try It Yourself on the Same Bug

Start with two identical folders. `git archive` leaves out the commit history, so neither tool can dig up the official fix.

```bash
git clone https://github.com/honojs/hono.git
cd hono
mkdir ../hono-codex ../hono-claude
git archive 2b07503c~1 | tar -x -C ../hono-codex
git archive 2b07503c~1 | tar -x -C ../hono-claude
```

Then run these commands once in `hono-codex` and once in `hono-claude`. You'll need pnpm installed.

```bash
git init
git add -A
git commit -m "base"
pnpm install
```

Save the prompt above, followed by the text of [#5778](https://github.com/honojs/hono/issues/5778), as `prompt.md` in the folder that contains both of them. Leave out the parts of the issue that mention the cause or the fix.

I ran the next two commands on Codex 0.179.0 and Claude Code 2.1.356, so flags and defaults may differ in newer versions. They use up your plan's usage, and they edit files and run commands without asking, so only run them in the folders you just made. Run this one in `hono-codex`.

```bash
codex exec --json --ignore-user-config --ignore-rules \
  --sandbox workspace-write \
  -c 'web_search="disabled"' -c check_for_update_on_startup=false \
  --disable apps --disable daemon_updates \
  "$(cat ../prompt.md)" < /dev/null > ../codex.jsonl
```

And run this one in `hono-claude`.

```bash
claude -p "$(cat ../prompt.md)" \
  --model claude-opus-5-6 --effort medium \
  --setting-sources project --safe-mode --strict-mcp-config \
  --permission-mode auto --max-budget-usd 25 \
  --disallowedTools WebFetch WebSearch "Bash(gh *)" "Bash(curl *)" \
  "Bash(wget *)" "Bash(npm view *)" "Bash(npm pack *)" \
  --output-format stream-json --verbose < /dev/null > ../claude.jsonl
```

These flags turn off web lookups and keep out most of your personal settings. For Codex, I also switched to a clean `HOME` and `CODEX_HOME` and logged in again, so my own `AGENTS.md` and skills wouldn't leak in.

When both are done, check each folder. First, put the source back to its unfixed state and keep only the new tests.

```bash
git restore src/jsx/dom/render.ts
pnpm vp test --run src/jsx
```

You should see failures here. That's how you know the new tests detect the bug.

Next, open `src/jsx/dom/render.ts`, replace line 489 with the wrong fix from earlier, and run the same test command again. If something fails, the tests caught it. If everything passes, they missed it.

## The Limits: One Bug and Three Runs Each Don't Cover Every Job

- I tested one TypeScript bug, three times per tool, on one Mac.
- This bug has clear steps to reproduce. New features, large refactors, or vague requirements could turn out very differently.
- I compared default settings. I didn't try whether Codex writes more tests at a higher effort level.
- I only tried two wrong fixes, and both scramble the order, so they only show whether the tests cover that.

Before you switch tools, I'd suggest taking a bug you've already fixed in your own project and running this comparison on it. Don't skip the last step, because breaking the code on purpose is how you find out whether the tests work.

## FAQ

**Is Codex better than Claude Code?**

It depends on what you need. On the bug I tested, both fixed it in all three runs, and Codex took less than half the time. But Claude Code's tests caught a wrong fix all three times, and Codex's tests missed it every time.

**Should I get Claude Code with Pro or Codex with Plus?**

Both plans cost $20 a month. I'd suggest Plus if you mostly make small, contained changes, and Pro if you often change code that many parts of a project share. I tested on Team plans, so I can't compare the usage limits of these two.

**Which one is cheaper, and is there a free plan?**

At API prices, one fix for this bug averaged $0.17 with Codex and $0.53 with Claude Code. Claude's free plan doesn't include Claude Code. ChatGPT's free plan and its $8-a-month Go plan only list GPT-6 Luna in the desktop app, and the pricing page lists Codex in the terminal starting with the $20 Plus plan.

**Can I use Codex inside Claude Code?**

Yes. OpenAI has an official plugin called codex-plugin-cc. Once it's installed, /codex:review asks Codex for a review and /codex:rescue hands it a task, and both count toward your Codex usage limits.

**Do I need both CLAUDE.md and AGENTS.md?**

No. If a project only has AGENTS.md, both tools read it. If you already have a CLAUDE.md, add a line that says @AGENTS.md and Claude Code will read that file too.

## Further Reading

- [Codex CLI Tutorial: Sandbox, Approvals, Rules, codex exec](/posts/codex-cli-complete-guide/): settings and a guide to the rest of the series.
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): settings and a guide to the rest of the series.
- [Claude Code Effort Levels: Same Fix, but High Found More](/posts/claude-code-effort-levels/): the same bug at four effort levels.
- [Codex docs: Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security): sandbox and approval defaults.
- [Claude Code docs: Permission modes](https://code.claude.com/docs/en/permission-modes): how the modes differ.
