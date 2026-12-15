---
title: "Claude Code /eval-builder Hands-On: 10 of 11 Bugs Caught"
description: "/eval-builder tests /code-review on past PRs. In Hono, about 70 leads gave me 11 bug PRs and the review caught 10. Noise, cost, and why REVIEW.md must wait."
date: 2026-12-15 09:00:00 +0800
categories: [AI, Software Development]
tags: [claude-code, coding-agent, code-review, eval-builder, testing]
media_subpath: /assets/img/posts/claude-code-eval-builder/
image:
  path: cover.webp
  alt: "I tested /code-review on 11 old Hono bugs: it caught 10, and building the test set was the hard part."
mermaid: true
faq:
  - question: "How is /eval-builder billed?"
    answer: "It needs a Claude subscription and does not work with an API key. Building the test set and running evals both count toward your plan usage, then toward usage credits if you have them turned on. The dollar amounts in the CLI are what the runs would cost at API prices."
  - question: "How big does the test set need to be before I tune REVIEW.md?"
    answer: "The docs recommend at least 20 PRs that introduced a bug, plus as many healthy PRs. With 11 in my Hono set, the CLI put Recall anywhere from 62% to 98%, too wide to tell what a rule does."
  - question: "How long does an eval run take, and what does it cost?"
    answer: "My test set had 22 PRs, each reviewed 3 times, for 66 reviews in total. The run took about 23 minutes, and the CLI reported $25.45. The cost per review depends on PR size; this time it was about $0.39."
  - question: "Why does /code-review ignore my REVIEW.md changes?"
    answer: "Since v2.1.333, local /code-review reads REVIEW.md from the default branch on origin. A rule takes effect only after it is merged into the default branch and you fetch."
  - question: "What if find cannot locate a PR?"
    answer: "If the PR was merged into a branch that has since been deleted, such as v5 or next, find cannot locate it. Create a local branch that points to the second parent of that merge, and have find search that branch instead."
---

I used `/eval-builder` to test `/code-review` on 11 old bugs from Hono, and it caught 10. The hard part was building the test set: about 70 leads yielded only 11 bugs a reviewer could spot in the diff, and most of the rest predated the PR in question. The docs recommend at least 20 bug PRs before you tune `REVIEW.md`, and I'm 9 short.

> I tested Claude Code 2.1.347 on macOS on 2026-12-15 (Taipei time), with Opus 5.5 running both the reviews and the scoring. The test repo was honojs/hono, a TypeScript web framework (main at `aa9467bc`). The dollar amounts are the CLI's API-price equivalents; the actual charge came out of my plan usage.
{: .prompt-info }

## What /eval-builder Measures

`/eval-builder` tests `/code-review` on a repo's past PRs to see whether the review would have caught bugs that were fixed later. Per the docs, it's a public beta meant to find the bugs the review misses, then help you write `REVIEW.md` rules to cover them. `REVIEW.md` is a rules file for reviews only, while `CLAUDE.md` holds project instructions that are read for every task.

The test set holds two kinds of PR. A bug PR introduced a bug that was fixed later, and each bug becomes one expected finding. A healthy PR is similar to a bug PR in size, the code it touches, and timing, but has no known bug, so it measures whether the review flags problems that aren't there.

`/code-review` reviews each PR's code as it was at merge time, by default three times at high effort, a setting for how much thinking the model does, from low up to `max`. Then a scoring model, the judge, matches the comments against the expected findings, and it defaults to the same model that ran the review. That gives two numbers:

- Recall: how many expected findings were caught. A finding counts as caught only if more than half of the three reviews raise it as important, a severity level for problems worth fixing.
- Noise: the average number of comments per review of a healthy PR. Comments you label as real bugs don't count.

Recall counts only important findings, not nits (minor issues that harm nobody). Per the docs, at any effort below `max`, Opus 5.5 doesn't even show nits or pre-existing bugs.

## Requirements

| Item | Requirement |
| :- | :- |
| Plan | Subscription, no API key |
| Version | v2.1.346 or later |
| Telemetry | Left on |
| Repo | Full clone with fixes or reverts (commits that undo earlier changes) |
| Model | Not Opus 5; Opus 5.5 works |

If `ANTHROPIC_API_KEY` is set, remove it before you start Claude Code. Do the same for variables that turn off telemetry, such as `DISABLE_TELEMETRY`, because they also turn off `/eval-builder`. Organizations on a subscription with HIPAA enabled can't use it either.

## Start With /eval-builder

Start Claude Code in the repo, trust the folder if it's your first time there, and type:

```text
/eval-builder
```

Claude first asks where you record incidents: PagerDuty, ServiceNow, files, or Git history alone. Hono has no public incident records, so I chose Git history alone.

From then on, each step is a menu question: whether to save the test set, whether to run it, whether to label. Claude runs the matching `claude code-review eval` command only after you choose. The commands below are the ones it runs behind the scenes, and you can run them yourself if you want to check something.

## The Four Steps

The docs split the process into four stages: build a test set, run an eval, grow the set, and tune `REVIEW.md`. The first round finds at most three bug PRs and pairs each with a similar healthy PR.

```mermaid
flowchart TD
  A["Build set"] --> B["Run eval"]
  B --> C{"20 bug PRs?"}
  C -->|Not yet| D["Grow the set"]
  D --> B
  C -->|Yes| E["Tune REVIEW.md"]
  class E pass
```

The docs recommend at least 20 bug PRs, plus as many healthy PRs. Once you reach 20, the eval holds back about a third of the set as a final check, and you only see total scores for that part.

Before you change `REVIEW.md`, run the eval twice to see how much the score moves with the same settings. In later comparisons, Claude says whether the scores changed by "more than chance" and recommends whether to keep the rule. Per the docs, turn off auto-updates while you tune rules, and keep the same model and test set.

## Finding Leads Is Easy, Proving Bugs Is Hard

To build the test set, `/eval-builder` calls `claude code-review eval find`. With no arguments, it lists the reverts and fixes in Git history, along with the earlier change each one points back to:

```bash
claude code-review eval find
```

To trace a fix back to the PR that introduced its bug, or to get the PR's base (the code before the change) and head (the code after it) to review, use these two:

```bash
claude code-review eval find --trace <fix PR number or commit>
claude code-review eval find --resolve <PR number>
```

The PRs `find` points to are just leads. I stuck to bugs fixed after 2026-06-01, because older fixes may already be in the model's training data, which would push the score up. Over three rounds I checked about 70 leads and kept only 11 bug PRs.

Each lead had to pass three gates: the bug is in the PR's head but not its base, users actually hit it, and a reviewer can spot it in the diff. #5556, for example, did introduce a regression (something that used to work broke), but it's a 149-line router rewrite with no single line where the problem shows, so I left it out. This means the Recall in this post measures bugs that are visible in the diff.

```mermaid
flowchart TD
  A["Fix or revert"] --> B["find --trace: suspect PR"]
  B --> C{"In head, not base?"}
  C -->|No| X["Drop: existed before"]
  C -->|Yes| D{"Users hit it?"}
  D -->|No| Y["Drop: low impact"]
  D -->|Yes| F{"Visible in diff?"}
  F -->|No| Z["Drop: reviewer can't see"]
  F -->|Yes| E["Add to test set"]
  class E pass
  class X,Y,Z fail
```

The most common failure was the first gate: the bug predated the suspect PR. For example, among the leads I first listed with `git blame` (which shows who last changed each line), the fix in #5732 pointed to #5541. When I dug in, the condition was already there before #5541; that PR only added a branch next to it and moved it to a new line, which is why blame pointed to it.

Once the bug PRs are in, each one needs a healthy PR, which you find with `--controls-for`. It lists PRs of similar size and date that no later fix or revert points to:

```bash
claude code-review eval find --controls-for <bug PR number>
```

On Hono, most candidates were merges of chores, tests, or security fixes, so I read each diff before picking. Reading diffs can also turn up bugs. With a certain setting, candidate #3413 made every request return 500. #5147 fixed it later, so I made it a bug PR instead.

## When a PR Merges Into Another Branch, find Can't Trace It

Hono merges big changes into branches like `v5` or `next` first, merges those into main in one batch, and then deletes the branch. In that case `find --resolve` can't find the PR:

```text
No commit on origin/main names pull request 4291. It may have been merged by rebase (give FIRST..LAST), or into another branch (name it with --branch, or give one of its commits if it later merged here).
```

Giving it a commit doesn't work either, because the CLI treats the whole merge as one PR. The fix is to create a local branch that points to the second parent of that merge, then name it with `--branch`:

```bash
git branch eval-v5 <merge commit>^2
claude code-review eval find --branch eval-v5 --resolve <PR number>
```

The branch stays local; there's no need to push it. That's how I got the base and head for #5657, which comes up later.

## First Run: One Review per PR

The first round saved 3 bug PRs and 3 healthy PRs. With a larger set, you can start with `run --sample 6` to review just 6 cases and see what one review costs.

My set only had 6 PRs anyway, so `show` suggested reviewing each PR once instead. To do that, change this line in `.claude/code-review/eval/config.yaml`:

```yaml
reps: 1
```

All three bugs were caught, and the 6 reviews cost $1.59:

```text
Recall      3 of 3 findings caught
Noise       5.0 comments per review of a healthy PR, 1.3 of them important (4 important not labelled yet: see "show --extras", then "label")
Margin      recall could be 44% to 100% with 3 findings. About 20 bug PRs is a good size to tune on
Cost        $1.59 for 6 reviews on claude-opus-5-5
Reviews     one per PR. For steadier scores, set reps: 3 in config.yaml
```

The Margin line says that with only 3 findings, Recall could be anywhere from 44% to 100%, so this run only showed the process works. After I set the review count back to 3, the next run opened with a warning that the two runs used different settings:

```text
Unlike the run that it will be compared with in: reps. The two can't show what REVIEW.md does.
```

## Growing to 11 Bug PRs

Rounds two and three added 8 more bug PRs and 8 more healthy PRs, for 22 PRs in all, each reviewed 3 times:

```text
Run 2026-12-15T04-32-01Z: 22 of 22 cases scored
Recall      10 of 11 findings caught
Noise       4.6 comments per review of a healthy PR, 1.0 of them important (34 important not labelled yet: see "show --extras", then "label")
            Each PR is reviewed 3 times, so the same unlabelled comment can count 3 times. Treat the scores as a baseline to improve on.
Comments    5.3 per review
Margin      recall could be 62% to 98% with 11 findings. About 20 bug PRs is a good size to tune on
Cost        $25.45 for 66 reviews on claude-opus-5-5
REVIEW.md   none in this repo, so the reviews ran without one
```

The catches included serve-static not checking the path after it is rewritten, and CORS echoing back any Origin. I spot-checked how the judge matched the first one: all three reviews raised it as important, giving the same reason as the expected finding.

The miss was #5657, which adds `hono/jsx/signal` and touches 12 files and 2607 lines. Its bug: on the server, a signal created outside a component is one object shared by every request, so a value written during rendering carries over to the next request. Here is that case in `show`:

```bash
claude code-review eval show pr-5657
```

```text
Raised in 0 of 3 reviews, as important in 0. To count as caught, it must be raised as important in 2 of 3.
```

Each of the three reviews left 6 to 8 comments, all about how signals are implemented, and none mentioned shared state. Yet #4662, a bug of the same kind, was caught: it let concurrent SSR (server-side rendering) requests read each other's context. I suspect the PR was so big that the review never stepped back to look at shared state on the server.

## Labeling Noise: Comments Not Worth Raising Still Count

An important comment on a healthy PR that matches no expected finding is what the eval calls an extra. It could be a real bug nobody recorded, or just noise, and you label which one it is:

```bash
claude code-review eval show --extras
claude code-review eval label real <id>
claude code-review eval label not_worth_raising <id>
```

This run had 34 unlabeled important comments, and the same comment could count 3 times because each PR was reviewed 3 times. Claude grouped comments that made the same point and gave its view on each. I went with its view on the first batch and judged the second batch myself. In the end, I labeled 2 points (4 comments) real and 30 comments not worth raising.

One example I labeled real: when the cache's `vary` is an array and one item contains a comma, the review said every GET would return 500. Most of the ones not worth raising were documented design choices, rare settings, or user misuse, plus intentional breaking changes in v5.

Noise after labeling:

```text
Noise       4.5 comments per review of a healthy PR, 0.9 of them important (4 marked real and not counted, 30 marked not worth raising)
```

Only comments labeled real come out of Noise, so important comments per review barely moved, from 1.0 to 0.9. Labeling a comment not worth raising doesn't make the number look better; it just confirms that the comment is noise.

## Margin and Chance: When You Can Tune REVIEW.md

Back to the second run: with 11 findings, the Margin line says Recall could be anywhere from 62% to 98%. At that point, even if a new rule catches one or two more, you can't tell whether the rule worked or you got lucky.

The comparison output also has a Chance line, which only gets a number after two eval runs with nothing changed. Until then, it says it hasn't been measured:

```text
Chance      not measured for these cases. Two runs with nothing changed measure it
```

Whenever you add cases to the set, you have to redo those two runs. And I've already worked through most of Hono's fixes since 2026-06, so reaching 20 means going back to older fixes and accepting that the score may run high.

## REVIEW.md Takes Effect Only on the Default Branch

Once the set is big enough and a rule is written, the docs tell you to add the rule to `REVIEW.md` at the repo root and rerun the eval. But the docs mention only in the last step that `REVIEW.md` has to be merged into the default branch before `/code-review` follows it.

The reason is that since v2.1.333, local `/code-review` reads `REVIEW.md` from origin's default branch, as of the last fetch. The managed Code Review service also reads the copy on the base or default branch, not the one the PR edits. That service runs its own review, though, so the eval scores only speak for the `/code-review` command.

## What It Cost

| Run | PRs | Reviews | Cost |
| :- | -: | -: | -: |
| First | 6 | 6 | $1.59 |
| Second | 22 | 66 | $25.45 |

The second run did 4 reviews in parallel and finished in about 23 minutes. `show` used the first run's $0.27 per review to estimate about $17.50, but the actual rate was $0.39. The difference came from big PRs among the new cases; #5657 alone is 2607 lines.

The CLI's dollar amounts are what the runs would cost at API prices. On a subscription, the runs count toward your plan usage instead:

```text
With a Claude subscription, eval runs count toward your plan's usage, then toward usage credits if you have them on. The dollar amounts are what they would cost at API prices.
```

Each run has a default cost cap of $100. Past that, it asks whether to continue, and you can change the cap with `--max-cost`. Checking leads while building the test set also counts toward plan usage, but the CLI only reports what the eval runs cost.

## FAQ

**How is /eval-builder billed?**

It needs a Claude subscription and does not work with an API key. Building the test set and running evals both count toward your plan usage, then toward usage credits if you have them turned on. The dollar amounts in the CLI are what the runs would cost at API prices.

**How big does the test set need to be before I tune REVIEW.md?**

The docs recommend at least 20 PRs that introduced a bug, plus as many healthy PRs. With 11 in my Hono set, the CLI put Recall anywhere from 62% to 98%, too wide to tell what a rule does.

**How long does an eval run take, and what does it cost?**

My test set had 22 PRs, each reviewed 3 times, for 66 reviews in total. The run took about 23 minutes, and the CLI reported $25.45. The cost per review depends on PR size; this time it was about $0.39.

**Why does /code-review ignore my REVIEW.md changes?**

Since v2.1.333, local /code-review reads REVIEW.md from the default branch on origin. A rule takes effect only after it is merged into the default branch and you fetch.

**What if find cannot locate a PR?**

If the PR was merged into a branch that has since been deleted, such as v5 or next, find cannot locate it. Create a local branch that points to the second parent of that merge, and have find search that branch instead.

## Further Reading

- [Test and tune code review with /eval-builder](https://code.claude.com/docs/en/eval-builder): requirements, the four steps, and how Recall and Noise are defined.
- [Review locally with /code-review](https://code.claude.com/docs/en/code-review-local): which `REVIEW.md` local reviews read, and the severity levels.
- [Customize Code Review](https://code.claude.com/docs/en/code-review-customize): how `REVIEW.md` and `CLAUDE.md` divide the work.
- [honojs/hono](https://github.com/honojs/hono): the repo I tested on.
- [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/): how fixed rules in CI, AI reasoning, and human approval divide the work.
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): setting up hooks, the sandbox, plugins, and worktrees.
