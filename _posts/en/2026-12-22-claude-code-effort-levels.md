---
title: "Claude Code Effort Levels: Same Fix, but High Found More"
description: "How high should you set /effort in Claude Code? I had Opus 5.6 fix a real hono bug three times each at low, medium, high, and xhigh. All 12 fixes passed. High and xhigh cost 1.9 and 3.4 times as much as medium, but every run also found a second bug."
date: 2026-12-22 14:00:00 +0800
categories: [AI, Software Development]
tags: [claude-code, coding-agent, effort]
media_subpath: /assets/img/posts/claude-code-effort-levels/
image:
  path: cover.en.webp
  alt: "All four effort levels fixed the same bug; the extra money at higher levels bought the discovery of one more existing bug."
mermaid: true
faq:
  - question: "What is the default effort level in Claude Code?"
    answer: "It depends on the model. Per the docs, the default is medium for Opus 5.5 and later, Sonnet 5.5 and later, Haiku 5.5, and Fable 5.2. It is xhigh for Opus 4.7 and high for other models that support effort."
  - question: "Does a change made with /effort persist to the next session?"
    answer: "Pressing Enter on the slider, or typing /effort high, saves it as the default for that model. To use it in the current conversation only, press s on the slider. The max level lasts only for the current conversation unless you set it with the CLAUDE_CODE_EFFORT_LEVEL environment variable."
  - question: "Does lowering effort save money?"
    answer: "Not always. In my task, low averaged $0.48 and medium averaged $0.45, so there was almost no difference. Raising it did cost more: high averaged $0.86 and xhigh averaged $1.54."
  - question: "Is ultracode an effort level above max?"
    answer: "No. Per the docs, ultracode is a separate Claude Code switch. When it is on, Claude plans dynamic workflows for larger tasks, and the effort level stays where you set it."
---

How high should you set effort in Claude Code? I took a real bug in hono, a web framework, and had Claude fix it three times each at low, medium, high, and xhigh. All 12 fixes worked, and all 12 passed the same tests.

The runs differed in what they did next. High and xhigh kept checking, and all 6 of those runs found a second, older ordering bug that none of the 6 low and medium runs mentioned. So I'd keep small changes on medium and save high for code that hurts when it breaks.

> I ran these tests on December 22, 2026 (Taipei time), on macOS with Claude Code 2.1.354 and Opus 5.6, against [honojs/hono](https://github.com/honojs/hono) at `aa9467b`. Costs are what Claude Code reports at API prices. The screenshot is re-rendered from the raw terminal output.
{: .prompt-info }

## Opus 5.6 defaults to medium, but the docs suggest high for bug fixes

Effort controls how much thinking the model puts into each step. Per the [docs](https://code.claude.com/docs/en/model-config#adjust-effort-level), Opus 5.6 has five levels: `low`, `medium`, `high`, `xhigh`, and `max`. The default is `medium`.

Type this command in Claude Code to open the slider.

```text
/effort
```

![The /effort slider with low, medium, high, xhigh, and max from left to right, and the arrow on medium](effort-slider.webp){: w="877" h="308" }
_The left and right arrow keys change the level; Ultracode on the right is a separate switch_

Once you've picked a level, `Enter` saves it as the default for this model, and `s` uses it for the current conversation only. You can also set the level at launch.

```bash
claude --effort high
```

The same page says what each level is for. It suggests `medium` for day-to-day work with a clear scope, and `high` when verification matters or edge cases are likely. Its example for `high` is "fixing a bug in an existing codebase."

By that advice, fixing a bug at the default setting is one level too low. Does that one level make the fix worse?

## I picked a bug that's easy to fix only halfway

The bug is hono issue [#5778](https://github.com/honojs/hono/issues/5778), reported on December 19. A page has a row of buttons followed by a `<span>`. If you Tab to the first button and press Enter to add another one, the button you were on loses focus, and you have to Tab from the top again.

It comes down to where hono starts comparing. When it updates the buttons, it should start from the first one, but it starts from the `<span>` after them. Every button then looks out of place, so hono inserts them all again, and the browser drops the focus.

Change the starting point and the focus stays put. Change it to the wrong place, though, and a later update can push buttons past the `<span>`. I wrote two wrong fixes like that on purpose, and one of them passed both tests that shipped with hono's own fix.

So those two tests weren't enough on their own. I put together a set of 39 tests that Claude couldn't see and ran it under three JSX configurations, for a total of 117 checks.

- The 2 tests that shipped with hono's fix.
- 36 tests that add, remove, or insert items, where existing buttons must not move.
- 1 randomized test that updates 1,500 lists at random, where the order must always be correct.

The unfixed version failed 111 checks, and hono's own fix passed them all.

```mermaid
flowchart LR
  A[Issue without clues] --> B[Three fixes per level]
  B --> C[Run 117 checks]
  C --> D[Stress test]
  D --> E[Compare Claude's reports]
```

To keep Claude from looking up the answer, I cut the root-cause analysis and the link to the fix out of the issue. The repo it worked in had a single commit and no remote, and web tools were off. I ran three batches, each with all four levels at the same time, so every level faced the same conditions.

## All 12 fixes worked, and xhigh cost 3.4 times as much as medium

Time is the median of three runs. Cost and output tokens are averages.

| Level | Time | Cost | Output tokens |
| :- | -: | -: | -: |
| low | 91 s | $0.48 | 7,788 |
| medium | 89 s | $0.45 | 7,488 |
| high | 228 s | $0.86 | 15,979 |
| xhigh | 366 s | $1.54 | 32,794 |

All 12 fixes passed the 117 checks, along with the existing tests in `src/jsx/dom`, the type check, and lint. I then ran a stress test that mixed portals (content rendered elsewhere on the page), nested components, and simultaneous updates. Each fix went through 2,000 updates without an error.

Low was no cheaper than medium. They differed by only $0.03 and 2 seconds, while the three medium runs alone varied by $0.07. My guess is that this bug takes a certain amount of reading, and Claude has to do it at any level.

I use the median for time because one xhigh run took 786 seconds. It spent 400 of them stuck in a test it had written itself, until the command timed out. Why was it writing such an elaborate test?

## High spent the extra time comparing the code before and after

I read the logs of all 12 runs. They diverged after the bug was fixed.

Low and medium wrote regression tests, then reverted the fix to confirm that the tests really fail without it. Most of those runs stopped there, after 5 to 9 commands in total.

All 6 runs at high and xhigh went on to write a throwaway randomized test, which keeps updating the page at random and checks whether the order breaks. Most of them also ran the same updates against the code before and after the fix, looking for anything that used to work and now didn't.

Running a lot of random updates isn't enough, though. It depends on what's in them. One low run also tried 3,000 random updates, but it left out `memo`, so it found nothing.

`memo` is a common optimization that lets a component skip re-rendering when its props haven't changed. All 6 runs at high and xhigh tested it. Five mixed it into the random updates, and one wrote a separate test for it.

Once `memo` was in the mix, the code failed both before and after the fix. If you reorder items wrapped in `memo` and then one of them updates itself, it lands in the wrong place.

I reduced it to this example, which needs only three items.

```tsx
import { useState } from 'hono/jsx'
import { flushSync, memo, render } from 'hono/jsx/dom'

const update: Record<string, (n: number) => void> = {}
let setItems: (items: string[]) => void

const Row = memo(({ id }: { id: string }) => {
  const [n, setN] = useState(0)
  update[id] = setN
  return <li>{id}{n}</li>
})

const List = () => {
  const [items, set] = useState(['a', 'b', 'c'])
  setItems = set
  return <ul>{items.map((id) => <Row key={id} id={id} />)}</ul>
}

render(<List />, document.getElementById('root')!)
flushSync(() => setItems(['c', 'b', 'a'])) // shows c0 b0 a0, correct
flushSync(() => update.b(1)) // should be c0 b1 a0, but shows b1 a0 c0
```

The last line updates only `b`, yet `b` jumps from the middle to the front. Without `memo`, the same steps work correctly. The bug existed before #5778 was fixed, and it is still there in 5.0.4, released on December 21. I reported it to hono, and you can follow it in [#5800](https://github.com/honojs/hono/issues/5800).

All 6 reports said the problem was already there and that they had left it alone. That's what I want, because slipping a second bug fix into the change makes it harder to review.

So in this task, higher effort did not make the fix more correct. The extra money went into checking. The official blog post that [compares the levels](https://claude.dev/blog/spending-your-effort/) makes a similar observation: effort sets how much verification and edge-case testing Claude does, and how much of its own judgment it uses.

## One extra sentence at medium found more bugs than xhigh

If the extra money goes into checking, can I just ask for the checking and leave effort alone? I went back to `medium`, added this sentence to the same prompt, and ran it three more times.

```text
Before you finish, compare the old and the new code with randomized updates
that mix the features this renderer supports, and report any other bug you
find without fixing it.
```

"This renderer" is the part of hono that updates the page, which is where the bug was.

All three fixes passed the same 117 checks, and each report now listed 4 to 7 older bugs. Cost is again the average of three runs.

| Setup | Cost | Old bugs |
| :- | -: | -: |
| medium | $0.45 | 0 |
| high | $0.86 | 1 |
| xhigh | $1.54 | 1 |
| medium + sentence | $1.94 | 4–7 |

I wrote a separate test for every one of these bugs, and each reproduces on both the pre-fix code and 5.0.4. All three runs found the `memo` bug from earlier. The others varied from run to run, such as the page no longer updating after code inside `flushSync` throws an error.

All three runs also found a bug in context, which lets a component share a value with the components below it. If one of those components throws an error while updating, components outside the group can read the value too.

It didn't save money, though. The average was $1.94, about a quarter more than xhigh. The effort level hadn't changed, but that one sentence gave Claude a lot more to do, and I could only write it because I had already seen how high ran its tests.

So this is how I see effort now: it decides how far Claude checks when you haven't asked. In this task at least, saying exactly what to check worked better than going up a level.

## I'd save high for code that hurts when it breaks

For small everyday changes, I'd stay on `medium`. Low didn't save any money here, so I see no reason to go down.

For code that many places depend on, such as rendering, permissions, or payments, I'd go up to `high`. In this test it cost $0.41 more on average, and all three runs found one more existing bug.

To dig deeper, I'd first spell out in the prompt what to check, and only then consider `xhigh`. Here xhigh cost 1.8 times as much as high and still found the same kind of problem.

One example goes against my result. The same official post also covers `html-js-filter`, a task from Terminal-Bench (a benchmark where AI solves problems in a terminal) that asks for a filter to block every way of sneaking JavaScript into a page. Fable 5.1 passed one of five attempts at low and all five at xhigh.

So when the task itself is to cover every case, effort can decide whether it gets done at all.

I also tested only one bug and one model, three times per level. The docs add that levels are calibrated per model, so `medium` on another model doesn't mean the same amount of effort.

## Replay a bug you've already fixed in your own project

To find out which level suits your project, pick a bug you've already fixed and have Claude fix it again. You already have the correct answer, so it's easy to tell whether Claude got it right.

From the root of your project, export the code from before the fix into a new folder. `git archive` leaves out the commit history, so Claude can't dig up the original fix.

```bash
mkdir ../effort-medium
git archive <fix commit>~1 | tar -x -C ../effort-medium
cd ../effort-medium
```

Replace `<fix commit>`, including the angle brackets, with the SHA of the original fix. The `~1` after it means the commit just before it. For the hono bug in this post, the second line looks like this.

```bash
git archive 2b07503c~1 | tar -x -C ../effort-medium
```

Install the dependencies in the new folder. Then save the original issue as `prompt.md` and delete any part that mentions the cause or the fix.

Now run the command below. It counts against your plan or API billing, and it lets Claude edit files and run commands directly, so run it only in this copied folder.

```bash
claude -p "$(cat prompt.md)" --effort medium --safe-mode --permission-mode auto --output-format json > result.json
```

`--safe-mode` turns off `CLAUDE.md`, skills, hooks, and MCP, so your own setup doesn't affect the comparison. When it finishes, use `jq` to read the cost, the time, and Claude's final report.

```bash
jq '{total_cost_usd, duration_ms, result}' result.json
```

Make an `effort-high` folder and repeat the same steps with `--effort` set to `high`. Run the tests from the original fix in both folders first to confirm that the bug is really gone, then compare the two `result` fields. All 12 of my runs passed the same tests, and the whole difference was in the last paragraph of the reports.

## FAQ

**What is the default effort level in Claude Code?**

It depends on the model. Per the docs, the default is medium for Opus 5.5 and later, Sonnet 5.5 and later, Haiku 5.5, and Fable 5.2. It is xhigh for Opus 4.7 and high for other models that support effort.

**Does a change made with /effort persist to the next session?**

Pressing Enter on the slider, or typing /effort high, saves it as the default for that model. To use it in the current conversation only, press s on the slider. The max level lasts only for the current conversation unless you set it with the CLAUDE_CODE_EFFORT_LEVEL environment variable.

**Does lowering effort save money?**

Not always. In my task, low averaged $0.48 and medium averaged $0.45, so there was almost no difference. Raising it did cost more: high averaged $0.86 and xhigh averaged $1.54.

**Is ultracode an effort level above max?**

No. Per the docs, ultracode is a separate Claude Code switch. When it is on, Claude plans dynamic workflows for larger tasks, and the effort level stays where you set it.

## Further Reading

- [Claude Code /eval-builder Hands-On: 10 of 11 Bugs Caught](/posts/claude-code-eval-builder/): evaluate code review with your project's old bugs.
- [Claude Code Code Mode Tested: Not Faster, 40–59% Fewer Input Tokens](/posts/claude-code-code-mode/): another setting that affects token usage.
- [Claude Code Agent Teams vs Subagents vs Dynamic Workflows](/posts/claude-code-subagents-agent-teams-workflows/): the dynamic workflows that ultracode uses.
- [Codex vs Claude Code: Same Bug, Three Runs Each, Compared](/posts/claude-code-vs-codex-hands-on-comparison/): the same bug given to Codex too, compared on time, cost, and the tests each tool wrote.
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): a map of the other features.
- [Claude Code docs: Adjust effort level](https://code.claude.com/docs/en/model-config#adjust-effort-level): supported levels and defaults for each model.
- [Using Claude Code: Spending your effort](https://claude.dev/blog/spending-your-effort/): the official blog compares results and cost at each level.
