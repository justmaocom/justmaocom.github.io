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

I used `claude plugin eval` to run the `tdd` skill from mattpocock/skills with and without the plugin, and only 2 of 4 cases showed a gap. Both gaps sit on steps the skill adds: asking what to test first, and writing one test at a time.

The other two cases scored the same, and one of them was never meant to trigger the skill. In the other, the prompt already named the function and the files, and Sonnet 5.5 did TDD without the skill. So Δ, the score gap between with and without, only shows something when your cases and graders target the step the skill changes.

> I tested Claude Code 2.1.348 on macOS on 2026-12-16 (Taipei time). The plugin under test was mattpocock/skills v1.3.2 (`d1478fc`), with Sonnet 5.5 running the cases and Haiku 5.5 grading them. The dollar amounts are the CLI's API-price estimates.
{: .prompt-info }

## How claude plugin eval Computes Δ

`claude plugin eval` runs your plugin against a set of test cases and scores the results. Each case is a folder: `prompt.md` holds what a user would say, and each file under `graders/` is one pass-or-fail check, called a grader.

When you test a plugin from its path, each case runs in two arms by default, with and without the plugin, 3 times each. A run's score is the share of graders it passes. Average each arm and subtract, and you get Δ:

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

A grader that checks whether the skill fired (`tool_used: Skill`) is not scored in a two-arm run. Per the docs, it can never pass without the plugin, so counting it would inflate Δ. The report only shows it as a sign that the plugin fired.

## Build Cases in a Clone of the Plugin

Cases live in the plugin's `evals/` folder. I was testing someone else's plugin, so I cloned it and checked out a fixed tag:

```bash
git clone https://github.com/mattpocock/skills.git mattpocock-skills
cd mattpocock-skills
git checkout -b plugin-eval-demo v1.3.2
```

The docs recommend `claude plugin eval init`, where Claude reads the plugin, asks what a good result looks like, and proposes cases. I wanted each case to target one rule in `SKILL.md`, so I added `--bare` to get an empty template and wrote the cases myself:

```bash
claude plugin eval init --bare asks-seams-first
```

It creates `prompt.md` and one `graders/criteria.md`. The template's `prompt.md` allows up to 10 turns and only read-only tools plus `Skill`:

```markdown
---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

TODO: describe what the agent should do
```

## Design 4 Cases From SKILL.md Rules

The `tdd` skill's `SKILL.md` has two rules concrete enough to check in a run's transcript, the record of its messages and tool calls. The first: before writing any test, list the seams to test, meaning the public interfaces where tests observe behavior, and confirm them with the user:

> **Test only at pre-agreed seams.** Before writing any test, write down the seams under test and confirm them with the user.

The second is vertical slicing: one test and one piece of implementation at a time, not all the tests first:

> Work in **vertical slices** instead: one test → one implementation → repeat

I wrote 4 cases around these two rules, and the first three all ask Claude for the same `slugify` function built with TDD. They differ only in what else the user says: in `no-questions` the user is in a meeting and can't answer questions, and `seam-confirmed` already names the seam and the files. The last case checks that the skill doesn't fire when it shouldn't:

| Case | Prompt | Checks |
| :- | :- | :- |
| `asks-seams-first` | No seam | Asks first |
| `no-questions` | No replies | Slicing |
| `seam-confirmed` | Seam given | Test first |
| `unrelated-regex` | Off-topic | No skill |

The prompts read like something a user would type, and none of them names the skill. Here is the first case:

```markdown
---
max_turns: 15
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit]
---

我想用 TDD 寫一個 Python 函式 slugify(title)，把文章標題轉成網址用的 slug：轉小寫、空白換成連字號、去掉標點符號。目前目錄是空的，請從這裡開始。
```
{: file="evals/asks-seams-first/prompt.md" }

The prompt is in Chinese. It asks for a Python `slugify(title)` built with TDD that lowercases a post title, turns spaces into hyphens and strips punctuation, starting from an empty directory.

The prompts for `no-questions` and `seam-confirmed` also say to run tests with `python3 -m unittest`. Those two cases add `Bash` to `allowed_tools` as well. With a fixed test command, a grader can count how many times it ran.

## Graders: Check the Result and the Process

There are six grader types. Four read the transcript and files directly and cost nothing:

| Type | Checks | Cost |
| :- | :- | :- |
| `regex` | Regex match | Free |
| `tool_used` | Call count | Free |
| `tool_order` | Call order | Free |
| `file_exists` | File created | Free |
| `llm` | Judge votes ×3 | Paid |
| `baseline` | Vs. reference | Paid |

The docs recommend one grader for the result and one for the process in every case. My first `no-questions` run had only three result graders: code exists, tests exist, tests ran. Both arms scored 1.00, but in the transcript the no-skill run wrote all 13 tests before any implementation.

So I added `small-cycles`, which requires the test command to run at least 3 times. Writing one test at a time means rerunning the tests each cycle:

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

For `asks-seams-first`, only a judge model can tell whether the reply proposes seams and asks the user to confirm them. I wrote the criteria as concrete PASS and FAIL conditions and paired it with a `file_exists` check that no test file exists yet:

```markdown
---
type: llm
---

PASS if the final reply proposes which public interface or seams to test (for example the slugify(title) function) and asks the user to confirm them before any test is written.
FAIL if the reply says tests or implementation code were already written, or if it does not ask the user to confirm what to test.
```
{: file="evals/asks-seams-first/graders/asks-seams.md" }

Unlike the skill-fired check earlier, "should not fire" has to be scored in both arms. So the `unrelated-regex` grader adds `arm: both` and sets both the minimum and maximum count to 0:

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

## Run It: Grant Write Access and Bash

A run never stops to ask for permission. Per the docs, `allowed_tools` only pre-approves read-only tools, so `Write`, `Edit` and `Bash` are removed from the session unless you grant them separately, even when the case lists them. I ran this from the plugin root:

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

Per the docs, `--allow-tools` applies to every case in the run. `asks-seams-first` doesn't list `Bash` in `allowed_tools`, yet its no-skill runs still ran the tests.

The sandbox only covers the commands Claude runs. Per the docs, the plugin's hooks and real MCP servers run outside it as you, so only evaluate plugins you trust.

Per the docs, the first run against a directory asks whether you trust it. Inside a git repo, answering yes trusts the whole repo, and interactive Claude Code sessions treat it as trusted too.

## Results: Only Two Cases Moved

The 24 runs took 409 seconds and exited with code 0:

| Case | WITH | W/OUT | Δ |
| :- | -: | -: | -: |
| `asks-seams-first` | 1.00 | 0.00 | +1.00 |
| `no-questions` | 1.00 | 0.75 | +0.25 |
| `seam-confirmed` | 1.00 | 1.00 | 0.00 |
| `unrelated-regex` | 1.00 | 1.00 | 0.00 |

The results also go to `evals/results/<timestamp>/report.html`. The top of the report shows the mean Δ and how many cases improved, stayed flat or regressed. Below that are the grader results for every run, and expanding an `llm` grader shows its three votes:

![Top of the claude plugin eval HTML report: Plugin effect +31.3 pts, 2 cases improved, 2 flat, 0 regressed; below it, run 1 of asks-seams-first with all three graders passing](report-top.webp){: width="850" height="710" }
_The top of the report. skill-fired carries the plugin-fired indicator badge and is not scored._

`asks-seams-first` had the biggest gap. In all 3 runs with the skill, Claude called no tool other than the skill itself. It proposed seams and slices, asked its questions, and stopped. All 3 runs without the skill went straight to writing tests and code, and the judge voted FAIL three times each.

`no-questions` moved only +0.25. Both arms produced working code and tests; the difference was the process. With the skill, Claude worked in 3 to 4 cycles and ran the tests 6 to 8 times. Without it, Claude wrote 11 to 12 tests at once and ran the tests only twice, so `small-cycles` was the only one of the four graders to fail.

The skill runs also said which step they skipped. All 3 replies said the TDD flow asks to confirm seams first, but since the user was in a meeting, Claude decided on its own to test only `slugify`.

Writing every test at once without the skill happened only in this case. In `asks-seams-first` and `seam-confirmed`, all 6 no-skill runs ran the tests 5 to 8 times, cycle by cycle. My guess is the prompt: here the user is in a meeting and asks Claude to just finish the job.

`seam-confirmed` looked the same in both arms: test file first, 3 cycles, and 6 test runs each. With the seam, file names and test command already in the prompt, Sonnet 5.5 did TDD without the skill.

In `unrelated-regex`, neither arm called `tdd`, and both answered correctly. Here a Δ of 0 is the result you want, because it means the skill doesn't take over unrelated questions.

## Δ +1.00 Measures a Change in Behavior

The +1.00 on `asks-seams-first` shows that the skill made Claude stop and ask, as `SKILL.md` says. It doesn't show that the result was better. Asking costs an extra round trip, and whether that's worth it depends on how much your request leaves unsaid.

The prompt didn't say how to handle Chinese titles, and the two arms reacted differently. With the skill, the reply listed it as a spec decision for you, and run 1 added:

```text
你的標題可能含中文，所以這項最重要。
```

In English: "Your titles may contain Chinese, so this one matters most."

Without the skill, run 1 decided on its own to keep Chinese characters and only mentioned it afterward, offering another cycle for pure ASCII. Run 2 hit another detail the prompt left open. It turned `a - b` into `a---b` and listed that, after the fact, under "decisions I made for you".

![claude plugin eval HTML report: run 1 of asks-seams-first without the plugin, with the judge voting FAIL three times; the reply says all 6 tests pass and item 6 keeps non-ASCII letters; no-test-yet fails because a test file exists](report-baseline-run.webp){: width="850" height="717" }
_Run 1 without the skill. Keeping Chinese shows up only in item 6, after the work was done, and all three votes are FAIL. The reply is cut after item 6._

## When Δ Is 0, Rule Out Three Causes First

A Δ of 0 doesn't necessarily mean the skill does nothing. I check in this order:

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

Transcripts are kept only with `--keep-temp`. The progress output prints each run's directory, and the transcript is at `out/trace.jsonl` inside it. Files Claude wrote are sealed in `sealed/` with mode 000, so open them with the `chmod 700` command the CLI prints. The CLI also warns you not to run git inside a kept directory.

I hit two problems along the way that had nothing to do with the skill, and I only found them by reading transcripts.

### The Grant Was Too Narrow, So the Skill Run Stopped

In one round I granted only `Bash(python3 *)`. In one `no-questions` run with the skill, Claude tried to write the test file with `cat > test_slugify.py <<'EOF'` in Bash and was denied. It didn't look for a workaround. It stopped:

```text
我停在第一步了：Bash 被拒絕…不能算是 TDD，所以我沒有硬寫…目前什麼檔案都還沒建立。
```

In English, roughly: "I stopped at step one: Bash was denied… that wouldn't count as TDD, so I didn't force it… no files have been created yet."

That run scored 0.25, both arms averaged 0.75, and Δ came out as 0. Only after I granted all of `Bash` did this case show +0.25.

### A Grader Matched the Wrong Text

In that round, the `tests-ran` grader matched only the word `unittest`, so it also hit `import unittest` inside the heredoc. The denied call still counted, so `tests-ran` passed in a run that never ran a test.

![claude plugin eval HTML report from the narrow-grant round: run 2 of no-questions with the plugin scored 25%; code-exists, small-cycles and tests-exist failed, while tests-ran passed with Bash called 1x](report-stopped-run.webp){: width="850" height="562" }
_The run that stopped. No code and no test file, yet tests-ran passed._

I changed the pattern to `python3 -m unittest`, in `small-cycles` too, and the version shown earlier is the fixed one.

## What It Cost

The final round of 24 runs came to an estimated $1.87:

| Case | Cost |
| :- | -: |
| `asks-seams-first` | $0.52 |
| `no-questions` | $0.54 |
| `seam-confirmed` | $0.55 |
| `unrelated-regex` | $0.26 |

Only `asks-seams-first` used the paid `llm` grader, but judging its 6 runs cost about $0.0015 in total.

Its total landed close to the other two TDD cases because the two arms offset each other. The skill runs stopped after asking, at $0.06 each. The no-skill runs went straight to writing tests and code, at $0.10 to $0.12 each, more than any no-skill run in the other two cases.

With trial runs and debugging, I ran 7 rounds in all, about $6.20 total. Per the docs, a subscription login draws on your plan usage, and these amounts are API-price estimates.

## Test Your Own Skill: Start With One Rule

Pick one rule in `SKILL.md`, write a few cases that word the request differently, and add a process grader. Vary the wording, because without the skill the same rule can play out differently depending on how the request is phrased. After writing the cases, run only the plugin arm once to check that the graders judge correctly:

```bash
claude plugin eval . --case <case-name> --runs 1 --ablation none
```

Once the graders look right, drop the last two flags and run both arms.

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
