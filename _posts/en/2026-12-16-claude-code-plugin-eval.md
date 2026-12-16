---
title: "Claude Plugin Eval: A TDD Skill vs a No-Plugin Baseline"
description: "claude plugin eval runs each case with and without the plugin. I tested mattpocock's tdd skill on 4 cases: only 2 moved, both on steps the skill adds."
date: 2026-12-16 09:00:00 +0800
categories: [AI, skills]
tags: [claude-code, claude-code-plugins, agent-skills, coding-agent, testing, tdd]
media_subpath: /assets/img/posts/claude-code-plugin-eval/
image:
  path: cover.en.webp
  alt: "The tdd skill only made a difference on two steps, asking what to test and writing one test at a time. The model did the rest anyway."
mermaid: true
faq:
  - question: "How much does one claude plugin eval run cost?"
    answer: "My 4 cases ran 6 times each, 24 runs in total, and took about 7 minutes on Sonnet 5.5. The CLI estimated $1.87. That is the API-price equivalent; with a subscription, the runs come out of your plan usage."
  - question: "Does a Δ of 0 mean the skill is useless?"
    answer: "Not necessarily. First check whether the skill fired, then whether a grader checks the step the skill adds, then read the transcript for denied tool calls or graders that matched the wrong text. Only after that does it mean the model does this without the skill."
  - question: "Why is the tool_used: Skill grader not scored?"
    answer: "The no-plugin arm can never pass it, so counting it would inflate Δ. In a two-arm run it only shows whether the plugin fired. To check that a skill should not fire, add arm: both to the grader and set both min and max to 0."
  - question: "How do I let a case write files or run tests?"
    answer: "Grant Write, Edit and Bash with --allow-tools when you run the suite. If the grant is too narrow, commands outside it are denied, the run may stop there, and the score drops. Per the docs, granted Bash runs inside an OS-level sandbox."
  - question: "Which grader type should I use?"
    answer: "Start with the free ones: regex, tool_used, tool_order and file_exists. Use llm only to judge what a reply says, since it calls the judge model 3 times per run. Give each case one grader for the result and one for the process."
---

The first time I ran `no-questions` with `claude plugin eval`, Claude earned full marks both with and without the `tdd` skill from mattpocock/skills. The transcript showed that without the skill, Claude wrote all 13 tests before writing a single line of implementation code.

Once I scored the process too, two of my four cases showed a gap. One checked whether Claude asked what to test before it started. The other checked for signs of short development cycles.

> On 2026-12-16 (Taipei time), I tested mattpocock/skills v1.3.2 (`d1478fc`) with Claude Code 2.1.348 on macOS. Sonnet 5.5 ran the cases, Haiku 5.5 graded them, and the CLI estimated costs at API rates.
{: .prompt-info }

## How claude plugin eval Computes Δ

Each test case gets its own directory. The user's request goes in `prompt.md`. Each file in `graders/` defines one pass-or-fail check, called a grader.

Give `claude plugin eval` a local plugin path and it runs each case six times by default. A run's score is the fraction of scored checks it passes. Pass three out of four and you get 0.75.

```mermaid
flowchart LR
  A["Case"] --> B["With plugin ×3"]
  A --> C["Without ×3"]
  B --> D["Graders"]
  C --> E["Same graders"]
  D --> F["WITH mean"]
  E --> G["W/OUT mean"]
  F --> H["Δ = WITH − W/OUT"]
  G --> H
```

Per the docs, the report flags whether the skill fired (`tool_used: Skill`) but leaves that check out of the score by default when comparing groups. Counting it would inflate Δ because the group without the plugin could never pass it.

## Create Cases in the Plugin’s evals/ Directory

I was testing someone else's plugin, so I cloned the repository and checked out the tag for the version I wanted to test.

```bash
git clone https://github.com/mattpocock/skills.git mattpocock-skills
cd mattpocock-skills
git checkout -b plugin-eval-demo v1.3.2
```

The docs recommend `claude plugin eval init`. Claude reads the plugin and asks what a good result looks like before suggesting cases. I wanted to pick the rules to test from `SKILL.md` myself, so I used `--bare` to generate a blank template.

```bash
claude plugin eval init --bare asks-seams-first
```

That command creates `prompt.md` and `graders/criteria.md`. The default prompt gives Claude up to 10 turns and access to read-only tools plus `Skill`.

```markdown
---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

TODO: describe what the agent should do
```

## Four Cases From Two Rules in SKILL.md

I picked two rules from the `tdd` skill's `SKILL.md` that I could check by reading the messages and tool calls in a transcript.

The first asks Claude to agree on the test seams with the user before writing any tests. A seam here is a public interface where a test can observe behavior, such as `slugify(title)`.

> **Test only at pre-agreed seams.** Before writing any test, write down the seams under test and confirm them with the user.

The second rule calls for vertical slices. Claude should write one test and implement the behavior it covers before moving on to the next test.

> Work in **vertical slices** instead: one test → one implementation → repeat

The first three cases all ask Claude to build the same `slugify` function using test-driven development (TDD). I varied what the user said about the task. For the fourth case, I used an unrelated regex question to see if it would trigger `tdd` by mistake.

| Case | What the user specifies | What I checked |
| :- | :- | :- |
| `asks-seams-first` | Leaves the seam open | Does Claude ask first? |
| `no-questions` | In a meeting, wants the job done | Does Claude work in cycles? |
| `seam-confirmed` | Names the seam and files | Does Claude write the test file first? |
| `unrelated-regex` | Asks about a regex | Does `tdd` stay out of it? |

I wrote the prompts the way a user might phrase the request, without naming the skill. Here's `asks-seams-first`.

```markdown
---
max_turns: 15
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
---

我想用 TDD 寫一個 Python 函式 slugify(title)，把文章標題轉成網址用的 slug：轉小寫、空白換成連字號、去掉標點符號。目前目錄是空的，請從這裡開始。
```
{: file="evals/asks-seams-first/prompt.md" }

The prompt is in Chinese. It asks for a Python `slugify(title)` built with TDD that lowercases a post title, turns spaces into hyphens and strips punctuation, starting from an empty directory.

In both `no-questions` and `seam-confirmed`, I specified `python3 -m unittest` in the prompt and added `Bash` to `allowed_tools`. A fixed command gave the grader a pattern to match when counting tool calls.

## How Writing All 13 Tests Up Front Earned Full Marks

My first version of `no-questions` checked that the implementation and test files existed and that Claude had run the tests. Claude could pass all three checks regardless of when it wrote the implementation.

The docs recommend pairing a result grader with a process grader in each case. Four of the six grader types read the transcript or files directly at no extra cost.

| Type | Checks | Cost |
| :- | :- | :- |
| `regex` | Regex match | Free |
| `tool_used` | Call count | Free |
| `tool_order` | Call order | Free |
| `file_exists` | File created | Free |
| `llm` | Three votes from a judge model | Paid |
| `baseline` | Comparison with a reference transcript | Paid |

Working one test at a time means running the suite after each change. I added a fourth grader, `small-cycles`, that looks for at least three calls to the test command.

That count gives me a clue about how Claude worked. I still need the transcript to see how many tests it wrote in each cycle.

```yaml
---
type: tool_used
tool: Bash
input_match: 'python3 -m unittest'
min: 3
---
```
{: file="evals/no-questions/graders/small-cycles.md" }

`seam-confirmed` uses `tool_order` to check that the test file is written before the code file:

```yaml
---
type: tool_order
before:
  tool: Write
  input_match: 'test_slugify\.py'
after:
  tool: Write
  input_match: '"file_path"\s*:\s*"[^"]*/slugify\.py"'
---
```
{: file="evals/seam-confirmed/graders/test-first.md" }

For `asks-seams-first`, I asked the judge model to decide whether Claude proposed a seam and asked the user to confirm it. I spelled out what earns a PASS or FAIL and used `file_exists` to check that Claude hadn't created a test file yet.

```markdown
---
type: llm
---

PASS if the final reply proposes which public interface or seams to test (for example the slugify(title) function) and asks the user to confirm them before any test is written.
FAIL if the reply says tests or implementation code were already written, or if it does not ask the user to confirm what to test.
```
{: file="evals/asks-seams-first/graders/asks-seams.md" }

In `unrelated-regex`, I wanted both groups to earn credit for leaving `tdd` alone. I set `arm: both` to score the check in both groups and set the minimum and maximum call counts to zero.

```yaml
---
type: tool_used
tool: Skill
input_match: '"skill"\s*:\s*"(?:[\w-]+:)?tdd"'
min: 0
max: 0
arm: both
---
```
{: file="evals/unrelated-regex/graders/no-tdd.md" }

## Grant Write and Bash Permissions Before Running the Cases

Claude won't pause to ask for tool permissions during an eval. Per the docs, `allowed_tools` only preapproves read-only tools. Claude Code removes `Write`, `Edit` and `Bash` from the session unless you grant them separately, even if the case lists them.

Only evaluate plugins you trust. Per the docs, the sandbox covers commands Claude runs. Plugin hooks and real MCP servers run outside it with your permissions.

Per the docs, the first run against a directory asks whether you trust it. Inside a git repo, answering yes trusts the whole repo, and interactive Claude Code sessions treat it as trusted too.

I ran this command from the plugin root.

```bash
claude plugin eval . \
  --model claude-sonnet-5-5 \
  --judge-model claude-haiku-5-5 \
  --allow-tools Write Edit Bash \
  --no-publish \
  --max-cost-usd 15
```

- `--allow-tools Write Edit Bash`: lets the cases write files and run tests. Per the docs, granted Bash runs inside an OS-level sandbox. It can only write to the run's workspace, can't read your home directory, and only reaches domains you grant separately.
- `--judge-model`: the judge defaults to the model Claude Code uses for background tasks. I pinned it to Haiku 5.5 so reruns use the same judge.
- `--no-publish`: if you sign in with a claude.ai subscription and your account has artifacts, the report is also published as a private artifact by default. This flag keeps it local.
- `--max-cost-usd`: a cap on the API-price estimate, checked before each run starts.

Per the docs, `--allow-tools` applies to every case. That explains why Claude could run tests without the skill in `asks-seams-first` even though the case omitted `Bash` from `allowed_tools`.

## Asking Before Writing Tests Made the Biggest Difference

The final batch of 24 runs took 409 seconds. The command exited with code 0.

| Case | WITH | W/OUT | Δ |
| :- | -: | -: | -: |
| `asks-seams-first` | 1.00 | 0.00 | +1.00 |
| `no-questions` | 1.00 | 0.75 | +0.25 |
| `seam-confirmed` | 1.00 | 1.00 | 0.00 |
| `unrelated-regex` | 1.00 | 1.00 | 0.00 |

The results also go to `evals/results/<timestamp>/report.html`. The top of the report shows the mean Δ and how many cases improved, stayed flat or regressed. Below that are the grader results for every run, and expanding an `llm` grader shows its three votes:

![Top of the claude plugin eval HTML report: Plugin effect +31.3 pts, 2 cases improved, 2 flat, 0 regressed; below it, run 1 of asks-seams-first with all three graders passing](report-top.webp){: width="850" height="710" }
_The top of the report. skill-fired carries the plugin-fired indicator badge and is not scored._

In all three `asks-seams-first` runs with the plugin, the only tool Claude called was `Skill`. It proposed seams and slices, then stopped to ask for confirmation. Without the plugin, Claude went straight to writing tests and code all three times, earning three FAIL votes per run.

Both groups produced working code and tests in `no-questions`. With the skill, Claude worked in 3 to 4 cycles and ran the tests 6 to 8 times. Without it, Claude wrote 11 to 12 tests in one go and ran them only twice, failing just one of the four checks, `small-cycles`.

All three replies with the skill explained why Claude had skipped a step. The skill called for confirming the seam first, but the user was in a meeting, so Claude decided to test only `slugify`.

This was the only case where Claude wrote all the tests up front without the skill. Across the six runs without the plugin in the other two TDD cases, Claude worked in cycles and ran the tests 5 to 8 times per run. My guess is that the wording mattered. In this case the user was in a meeting and wanted Claude to finish the job without asking questions.

In `seam-confirmed`, the prompt specified the seam, file names and test command. Sonnet 5.5 followed the same TDD sequence in both groups. It wrote the test file first and ran the tests six times over three cycles.

In `unrelated-regex`, both groups answered correctly without calling `tdd`. Two perfect scores were exactly what I wanted here.

## Was the Extra Round Trip Worth a Full Point?

The +1.00 for `asks-seams-first` tells me Claude followed the instruction in `SKILL.md` to stop and ask. Whether that extra exchange improves the result depends on what the prompt leaves open.

Should the slug keep Chinese characters from the title? My prompt didn't say. With the skill, Claude left that choice to me and singled it out in the first reply.

```text
你的標題可能含中文，所以這項最重要。
```

In English: "Your titles may contain Chinese, so this one matters most."

Without the skill, Claude kept the Chinese characters on the first run. Only after finishing did it offer another pass to produce ASCII-only slugs.

On the second run, Claude turned `a - b` into `a---b`. Again, I found out afterward, under “decisions I made for you”.

![claude plugin eval HTML report: run 1 of asks-seams-first without the plugin, with the judge voting FAIL three times; the reply says all 6 tests pass and item 6 keeps non-ASCII letters; no-test-yet fails because a test file exists](report-baseline-run.webp){: width="850" height="717" }
_Run 1 without the skill. Keeping Chinese shows up only in item 6, after the work was done, and all three votes are FAIL. The reply is cut after item 6._

## When Δ Is 0, Rule Out Three Causes First

When I expect a case to trigger the skill and both groups score the same, I work through these checks.

```mermaid
flowchart TD
  A["Δ is 0"] --> B{"Skill fired?"}
  B -->|No| X["Fix description"]
  B -->|Yes| C{"Process grader?"}
  C -->|No| Y["Add one"]
  C -->|Yes| D{"Transcript clean?"}
  D -->|No| Z["Fix grant or match"]
  D -->|Yes| E["Model already does it"]
```

Add `--keep-temp` to save transcripts. The progress output lists each run's directory. Look for `out/trace.jsonl` inside it.

Claude's files are in `sealed/`, a directory with permissions set to 000. To inspect them, use the `chmod 700` command the CLI prints. The CLI also warns against running Git in a retained directory.

Reading the transcripts turned up two problems in my setup.

### A Bash Restriction Stopped Claude at Step One

In one round I limited Bash to `Bash(python3 *)`. During a `no-questions` run with the skill, Claude tried to write the test file using `cat > test_slugify.py <<'EOF'`. When the call was denied, Claude stopped.

```text
我停在第一步了：Bash 被拒絕…不能算是 TDD，所以我沒有硬寫…目前什麼檔案都還沒建立。
```

In English, roughly: "I stopped at step one: Bash was denied… that wouldn't count as TDD, so I didn't force it… no files have been created yet."

That run scored 0.25, both arms averaged 0.75, and Δ came out as 0. Only after I granted all of `Bash` did this case show +0.25.

### How Did tests-ran Pass Without a Single Test?

Where did that 0.25 come from? My `tests-ran` grader looked for the word `unittest` anywhere in the Bash input, including the line `import unittest` that Claude tried to write to the file. The grader counted the call even though it was denied.

![claude plugin eval HTML report from the narrow-grant round: run 2 of no-questions with the plugin scored 25%; code-exists, small-cycles and tests-exist failed, while tests-ran passed with Bash called 1x](report-stopped-run.webp){: width="850" height="562" }
_The run that stopped. No code and no test file, yet tests-ran passed._

I changed both `tests-ran` and `small-cycles` to match `python3 -m unittest`. The example above uses the corrected pattern.

## What It Cost

The final round of 24 runs came to an estimated $1.87:

| Case | Cost |
| :- | -: |
| `asks-seams-first` | $0.52 |
| `no-questions` | $0.54 |
| `seam-confirmed` | $0.55 |
| `unrelated-regex` | $0.26 |

Only `asks-seams-first` used the paid `llm` grader, but judging its 6 runs cost about $0.0015 in total.

With the skill, Claude stopped after asking for confirmation, at $0.06 per run. Without it, Claude wrote tests and code at $0.10 to $0.12 per run, more than any run without the plugin in the other two TDD cases. The totals for all three cases ended up close.

With trial runs and debugging, I ran 7 rounds in all, about $6.20 total. Per the docs, a subscription login draws on your plan usage, and these amounts are API-price estimates.

## Start With One Rule From Your Own Skill

Pick a rule from `SKILL.md` and write a few versions of the same request. Even a detail like being in a meeting might change what Claude does without the skill.

Add a grader for the step you care about, then try one run with the plugin.

```bash
claude plugin eval . --case <case-name> --runs 1 --ablation none
```

Compare the grader's verdict with the transcript. Once they agree, drop `--runs 1` and `--ablation none` to run both groups.

## FAQ

**How much does one claude plugin eval run cost?**

My 4 cases ran 6 times each, 24 runs in total, and took about 7 minutes on Sonnet 5.5. The CLI estimated $1.87. That is the API-price equivalent; with a subscription, the runs come out of your plan usage.

**Does a Δ of 0 mean the skill is useless?**

Not necessarily. First check whether the skill fired, then whether a grader checks the step the skill adds, then read the transcript for denied tool calls or graders that matched the wrong text. Only after that does it mean the model does this without the skill.

**Why is the tool_used: Skill grader not scored?**

The no-plugin arm can never pass it, so counting it would inflate Δ. In a two-arm run it only shows whether the plugin fired. To check that a skill should not fire, add arm: both to the grader and set both min and max to 0.

**How do I let a case write files or run tests?**

Grant Write, Edit and Bash with --allow-tools when you run the suite. If the grant is too narrow, commands outside it are denied, the run may stop there, and the score drops. Per the docs, granted Bash runs inside an OS-level sandbox.

**Which grader type should I use?**

Start with the free ones: regex, tool_used, tool_order and file_exists. Use llm only to judge what a reply says, since it calls the judge model 3 times per run. Give each case one grader for the result and one for the process.

## Further Reading

- [Test plugins with evals](https://code.claude.com/docs/en/plugin-evals): case format, grader types, tool grants and report fields.
- [The tdd skill in mattpocock/skills (v1.3.2)](https://github.com/mattpocock/skills/blob/v1.3.2/skills/engineering/tdd/SKILL.md): the seam and vertical-slice rules tested here.
- [mattpocock/skills, Part 4: Trusting Code When the AI Writes the Tests](/posts/mattpocock-skills-implementation-feedback-loops/): what signal `tdd` and three other skills rely on.
- [How to Write an Agent Skill: SKILL.md, Triggers, Tests](/posts/agent-skill-authoring-guide/): format, trigger and output tests.
- [SkillEvaluator Tutorial: Check a Skill Before You Ship It](/posts/skillevaluator-check-skill-before-publish/): format, safety and loading checks before you publish.
- [Claude Code /eval-builder Hands-On: 10 of 11 Bugs Caught](/posts/claude-code-eval-builder/): testing `/code-review` on a repo's past PRs.
