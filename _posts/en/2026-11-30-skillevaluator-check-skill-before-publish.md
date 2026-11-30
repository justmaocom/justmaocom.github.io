---
title: "SkillEvaluator Tutorial: Check a Skill Before You Ship It"
description: "Wrote an Agent Skill? Use NVIDIA's SkillEvaluator to check format, safety and whether Claude Code, Codex and other agents load it, with no API key needed."
date: 2026-11-30 09:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, skill-authoring, testing, skillevaluator, claude-code, codex]
media_subpath: /assets/img/posts/skillevaluator-check-skill-before-publish/
image:
  path: cover.en.webp
  alt: "Before publishing a skill, run SkillEvaluator's keyless Tier 1 to check its format and safety, and confirm each agent can actually load it."
mermaid: true
---

I wrote an Agent Skill that works fine in Claude Code, and I want to share it with my team. An Agent Skill is a folder whose `SKILL.md` tells the AI when to use it and how. My previous post, [How to Write an Agent Skill: SKILL.md, Triggers, Tests](/posts/agent-skill-authoring-guide/), covers how to write one.

The catch is that I've only tested it in my own setup. Codex may drop the same `SKILL.md` outright, without a single error message.

This post shows how to check a skill with NVIDIA's SkillEvaluator before you publish it. If you can open a terminal and copy a command, you can follow along.

You need Python 3.12–3.14, or uv, a Python installer. The checks on the main path need no API key (the key for calling a cloud model), no GPU, and no Docker, the tool that runs code in an isolated environment.

> This post is based on skillevaluator 1.2.1 (released November 2026), and the tool changes fast, so its commands and screens may differ from what you see. The docs label it experimental: community-supported on a best-effort basis, with no SLA (service-level agreement).
{: .prompt-info }

## What SkillEvaluator Is and When to Use It

SkillEvaluator is NVIDIA's open-source checker for skills, under the Apache-2.0 license. Per the [docs home page](https://docs.nvidia.com/skills/skillevaluator/), it is part of NVIDIA Verified Skills and the [NVIDIA/skills](https://github.com/NVIDIA/skills) catalog.

I run it at these moments:

- Before I publish or share a skill.
- After I change the description or the frontmatter. The frontmatter is the settings block between the two `---` lines at the top of `SKILL.md`, such as `name` and `description`.
- When someone hands me a skill and I want to know whether it's safe.
- When I want CI (checks that run on every push to the repo) to block a broken skill.

For a skill from someone else, SkillEvaluator is only one of the checks. You still need to read certain files yourself before you install it; see [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/).

On the other hand, a small skill that only you use, and only in Claude Code, doesn't need the full suite. One run of `harness-check`, covered below, is enough.

## Three Tiers, Three Questions

SkillEvaluator splits its checks into Tier 1, Tier 2 and Tier 3, and each tier answers one question and can run on its own. A harness, in the table below, is the agent program that loads and runs the skill, such as Claude Code, Codex or Copilot CLI. Each one reads skills by its own rules.

The first two columns come from the [docs home page](https://docs.nvidia.com/skills/skillevaluator/). The last two list what each tier needs:

| What you want to know | Check | API key? | Docker? |
| --- | --- | --- | --- |
| Is the skill well-formed and safe? | Tier 1: Validation (`tier1`) | No (`--no-llm`) | No |
| Will each agent load it? | Tier 1: Harness Check (`harness-check`) | No | No |
| Does it repeat itself or overlap with other skills? | Tier 2: Deduplication (`tier2`, `similarity-check`) | Yes (embedding model) | No |
| Does the agent actually do better with it? | Tier 3: Live Agent Evaluation (`tier3 evaluate`) | Yes | Yes (default), plus a reviewed `evals/evals.json` |

Tier 1 is a static check: it reads files, calls no model, and never runs the skill. The embedding model in Tier 2 turns text into vectors of numbers to compare how similar they are. The `evals/evals.json` in Tier 3 holds test cases you have written and reviewed.

![SkillEvaluator's three tiers: Tier 1 Validation and Harness Check need no key and no Docker, Tier 2 Deduplication needs an embedding key, and Tier 3 compares runs with and without the skill using a model key, Docker and evals.json](three-tiers.en.webp){: w="800" h="450" }
_Only Tier 1 needs no key and no Docker, so this post stays there._

Here is the workflow before you publish:

```mermaid
flowchart TD
  A[Write the skill] --> B["harness-check"]
  B --> C["tier1 --no-llm"]
  C --> D{Tier 1 passed?}
  D -->|No| E[Apply the fixes]
  E --> B
  D -->|Yes| F{Need overlap or lift?}
  F -->|No| G[Share or add CI]
  F -->|Yes| H["Optional Tier 2/3"]
  H --> G
```

## Install: Pick uv or pip

uv is the easiest route, because it sets up Python 3.13 for you. If you don't have uv yet, install it with either line below, then open a new terminal:

```bash
# macOS / Linux
curl -LsSf https://astral.sh/uv/install.sh | sh

# Or with Homebrew
brew install uv
```

Next, install SkillEvaluator. Option B uses pip inside a virtual environment, a Python environment that belongs to this project only:

```bash
# Option A: uv (sets up Python 3.13 for you)
uv tool install --python 3.13 skillevaluator

# Option B: pip, inside a virtual environment
python3.13 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade skillevaluator

# Confirm the install; this prints the version number
skillevaluator --version
```

With option B, rerun the `source .venv/bin/activate` line above every time you open a new terminal.

If option A finishes but your shell can't find `skillevaluator`, run this line and open a new terminal:

```bash
uv tool update-shell
```

This basic install covers `harness-check` and `quality-check`. The main-path `tier1` is different: per the CLI docs, it also runs the dependency audit by default, which uses pip-audit, and the basic install doesn't include pip-audit. So I suggest adding the security extra (an optional dependency group):

```bash
# Option A: reinstall with the security extra
uv tool install --python 3.13 --reinstall "skillevaluator[security]"

# Option B: run source .venv/bin/activate first, then
python -m pip install --upgrade "skillevaluator[security]"
```

Without it, if your skill ships a dependency list such as `requirements.txt`, the dependency check can't run pip-audit and ends up Incomplete, so `tier1` doesn't count as a pass. The extras for Tier 2 and Tier 3 come later.

## Step 1: See Which Agents Load Your Skill with harness-check

`harness-check` only reads files: it calls no model and runs no agent. It applies rules for specific versions of each agent, predicts whether each one loads, degrades or drops your skill, and tells you how to fix it. Per the [docs](https://docs.nvidia.com/skills/skillevaluator/harness-check), it finishes in about a second.

```bash
skillevaluator harness-check ./my-skill
skillevaluator harness-check ./my-skill -v                           # see each rule's details and fix
skillevaluator harness-check ./my-skill --harness claude-code,codex  # only the agents you support
```

Per the docs, you get a panel with one line per agent, each marked with a symbol:

| Symbol | Verdict | Meaning |
| --- | --- | --- |
| ✓ | loads | Loads normally |
| ! | degraded | Loads, but something is cut, hidden or ignored |
| ✗ | not loaded | Dropped entirely; the model never sees the skill |

A corner of the panel tallies how many agents didn't load the skill. The result is advisory only and doesn't change pass or fail.

An exit code is the number a command returns when it finishes, and CI reads it to decide pass or fail. `harness-check` exits 0 whenever it produces a result.

The examples in the docs use the rules from the GitHub source, which add one more agent, pi. Version 1.2.1 checks claude-code, codex, copilot-cli, hermes, openclaw and opencode, so your agent count may differ from the docs.

The docs also list the problems you're most likely to hit:

| Problem | Cause | Fix |
| --- | --- | --- |
| Duplicate frontmatter key | Codex, Copilot CLI, OpenClaw and OpenCode parse strictly and drop the whole skill | Use each key only once |
| `$ARGUMENTS` not substituted | Claude Code replaces `$ARGUMENTS` with the user's input, but most others don't; OpenCode does so only through /command | Describe the expected input in words |
| Description cut short | Codex cuts at 1,024 characters and Claude Code at 1,536; Copilot CLI drops the skill past 1,024 UTF-16 units | Put the trigger first and keep the whole description under 1,024 characters |
| Symlinked `SKILL.md` skipped | Codex, Hermes and OpenClaw skip a `SKILL.md` reached through a symlink (a file shortcut) | Copy `SKILL.md` into the folder |
| `disable-model-invocation` ignored | Codex, Hermes and OpenCode don't honor this setting | For Codex, use `agents/openai.yaml` instead |
| Skill not found | It sits in a folder this agent doesn't read | Use `.claude/skills` for Claude Code and `.agents/skills` for Codex |

Fix every ✗ first, then every !. The agents marked ✗ never see your skill, so nothing else matters until they load it.

## Step 2: Run the Full Tier 1 with `tier1 --no-llm`

`harness-check` covers loading only. The full Tier 1 also runs these checks:

- schema: frontmatter fields and format.
- quality: a quality score from 0 to 100.
- Security scan: SkillSpector and Bandit look for risky code.
- Secret scan: Gitleaks looks for passwords and keys left in files.
- PII: personal data and local identifiers, such as email addresses and user paths on your computer.
- Dependency: pip-audit checks the skill's bundled dependencies for known vulnerabilities. It needs the `[security]` extra from the install step.
- Script lint: problems in bundled scripts.
- Others: version format, license, and hidden special Unicode characters in the text.
- The harness check from Step 1.

```bash
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

`--no-llm` keeps it from calling any model. Per the CLI docs, without this flag `tier1` also runs model checks whenever your environment has a model key configured. Those model checks can cost money.

Two things to know before you run it:

- The first run downloads two scanners, SkillSpector and Gitleaks, so it needs network access; later runs reuse the downloads. Per the docs, the automatic Gitleaks download works on Linux and macOS. The third scanner, Semgrep, is optional and you install it yourself.
- Keep the report folder you pass to `-o` outside the skill folder. The docs call this out, because otherwise the next scan also scans the reports.

When it finishes, the terminal lists the findings (problems found) with suggested fixes. It also saves two reports:

- `reports/tier1/skillevaluator-tier1.html`: open it in a browser.
- `reports/tier1/skillevaluator-tier1.json`: for scripts and automation.

### How to Read the Result

Per the [docs](https://docs.nvidia.com/skills/skillevaluator/tier1-validation), there are three results:

| Result | Meaning | What to do |
| --- | --- | --- |
| Passed | The selected static checks passed | Share it. This doesn't mean the agent will do better with it |
| Failed | A check failed | Apply the listed fixes, then run the same command again |
| Incomplete | A scanner didn't finish, so evidence is missing | Don't treat it as a pass; fix the scanner and run again |

![Reading a Tier 1 report: Passed means the selected static checks passed, Failed means apply the fixes and rerun, Incomplete means restore the missing scanners first; exit code 0 is a pass, 1 is a failure or missing evidence, and 2 is a command or configuration error](read-tier1-report.en.webp){: w="800" h="450" }
_Incomplete is not a pass: like Failed, it returns exit code 1._

The exit code follows these results: 0 means the Tier 1 gate passed, 1 means a check failed or evidence is incomplete, and 2 means a command or configuration error. The quality threshold defaults to 70/100. Even with a passing score, a serious finding can still fail the result.

If the result box also shows "Publication eligibility: Incomplete", don't worry. Per the example in the docs, that's what you see when only Tier 1 runs and Tier 2 and Tier 3 don't. It says nothing about whether Tier 1 itself passed.

An Incomplete result usually means a scanner wasn't ready, for example because the first run had no network. To check the scanners first, run:

```bash
skillevaluator doctor --tier 1 --checks security,code-integrity,dependency
```

Per the docs, this command reports a failure when Semgrep is missing, but a real `tier1` run skips Semgrep by default. Also keep in mind that `tier1` includes the dependency check by default, and its pip-audit comes only with `skillevaluator[security]` or `skillevaluator[all]`. By contrast, `validate --tiers 1` in the table below skips the dependency check by default.

## Only Want Format and Quality? Use quality-check

If you don't want to wait for the scanner downloads, or you only want to fix the writing first, check just format and quality. Use either line below; neither needs an external scanner:

```bash
skillevaluator quality-check ./my-skill -r cli -r json -o reports/my-skill-quality
skillevaluator tier1 ./my-skill --no-llm --checks schema,quality -o reports/tier1-focused
```

Per the [Quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart), `quality-check` gives a score from 0 to 100, a letter grade from A to F, and what to fix. It saves the JSON report as `reports/my-skill-quality/skillevaluator-quality.json`. The second line runs only the schema and quality checks from Tier 1.

Both are partial checks. Passing them doesn't mean the whole Tier 1 passes.

One part of the quality score, Discoverability (how easy the skill is to find), needs a note. Per the docs, it only looks at the description, a `## Purpose` heading in `SKILL.md`, and the folder name. It **can't predict** whether an agent will actually pick the skill; for that, you need the [trigger tests](/posts/agent-skill-authoring-guide/) from my previous post.

## Skip the Commands: Let Claude Code or Codex Run It

SkillEvaluator also ships a skill for agents. Once it's installed, you ask your agent in plain words, and it picks the right check, runs the CLI, reads the report and tells you what to fix. Per the docs, the scores come from the CLI, not from the agent's opinion.

This skill calls the CLI, so install the CLI first as shown in the install section. Per the [docs](https://docs.nvidia.com/skills/skillevaluator/agent-skill), install the skill with npx, which comes with Node.js:

```bash
npx skills add NVIDIA/SkillEvaluator                    # pick your agents interactively
npx skills add NVIDIA/SkillEvaluator -a claude-code -y  # installs to .claude/skills/skillevaluator
npx skills add NVIDIA/SkillEvaluator -a codex -y        # installs to .agents/skills/skillevaluator
npx skills list                                         # confirm it is installed
```

Without Node.js, you can copy it by hand. This example installs it for Claude Code; for Codex, use `.agents/skills` instead:

```bash
git clone --depth 1 https://github.com/NVIDIA/SkillEvaluator.git
mkdir -p .claude/skills && cp -r SkillEvaluator/skills/skillevaluator .claude/skills/
```

After installing, **start a new agent session**, or the skill won't load.

To ask about overall quality and run only keyless checks:

```text
Is my skill any good? It's in ./my-skill. Run only checks that need no API key, don't modify any files, and tell me which commands you ran and what I should change.
```

If you have many skills installed, name this one so the agent picks it. In Claude Code, you can also type `/skillevaluator`:

```text
Use the skillevaluator skill to check ./my-skill
```

To look only at loading problems:

```text
Will this skill load in Codex and Copilot CLI? Check with harness-check and tell me how to fix it.
```

To let it fix the skill directly. This changes files, so I suggest you commit first so you can roll back:

```text
Edit the frontmatter of ./my-skill until harness-check shows loads for every agent, then run it again to confirm.
```

Per the docs, the skill works like this:

- It runs keyless checks right away when the tools are already installed.
- It asks before it installs the CLI, an extra or a scanner. It also asks before it uses credentials, spends model tokens or runs an agent on your machine.
- When you ask whether the skill actually helps, it routes you to a real Tier 3 run. It never lets the same agent write the test and grade itself.

Downloading a scanner counts as installing. If your request says "don't install anything", the scanner-based security checks can't run. For a full Tier 1, let it download the scanners, or run the `tier1` command above yourself first.

## Walkthrough: Fix a Skill That Only Claude Code Loads

I took example B from my previous post, `meeting-notes-to-todos`, made a simpler version, and planted two common mistakes:

1. The frontmatter has `license` twice. Copy someone else's template and you easily end up with an extra line.
2. The body uses `$ARGUMENTS` to stand for the meeting notes the user pastes.

`SKILL.md` before the fix:

```markdown
---
name: meeting-notes-to-todos
description: Turns meeting notes into a to-do list with owners and due dates. Use when the user shares meeting notes and asks for follow-ups.
license: MIT
license: Apache-2.0
---

# Meeting notes to todos

Read the notes in $ARGUMENTS and output a Markdown table with columns Task, Owner, Due.
```

In Claude Code, this skill looks perfectly fine. Run harness-check with `-v` to see the details for each agent:

```bash
skillevaluator harness-check ./my-skill -v
```

Here `./my-skill` stands for this skill's folder. Per the docs, the folder name must match `name`, so the real folder must be called `meeting-notes-to-todos`.

The example in the docs has exactly these two problems. Per that page, you'll see:

- Claude Code shows ✓ and loads the skill.
- Codex, Copilot CLI, OpenClaw and OpenCode show ✗. The duplicate key breaks their YAML parsing, so they drop the whole skill.
- Hermes shows !. It doesn't substitute `$ARGUMENTS`, so the model sees the literal text.
- A line under the panel adds that the duplicate key also fails the Tier 1 schema check.

I made four changes. The first two get every agent to load the skill, and the last two serve the Tier 1 quality score:

1. Delete one `license` line and keep `MIT`.
2. Replace `$ARGUMENTS` with words that say the input is "the meeting notes the user pastes".
3. Add to the description how users actually ask (what needs to be done, who does what) and when not to use the skill.
4. Add four headings: `## Purpose`, `## Steps`, `## Limitations` and `## Troubleshooting`. Per the docs, Discoverability looks for `## Purpose`, and Reliability looks for headings such as Limitations and Troubleshooting.

Per the docs, the default quality settings also look for `## Prerequisites` (or `## Requirements`). This skill has no prerequisites, so I didn't force one in. If `quality-check` flags it, decide for yourself whether to add it.

`SKILL.md` after the fix:

```markdown
---
name: meeting-notes-to-todos
description: Turns meeting notes or a transcript into a to-do list with owners and due dates. Use when the user shares meeting notes and asks what needs to be done or who does what. Do not use for a plain summary with no tasks.
license: MIT
---

# Meeting notes to todos

## Purpose

Turn the meeting notes the user pastes into a Markdown to-do table.

## Steps

1. Read the notes the user provides.
2. List each task with its owner and due date.
3. Output a table with columns Task, Owner, Due. Write "TBD" when the notes do not say.

## Limitations

Does not schedule meetings or edit existing to-do lists.

## Troubleshooting

- Error: no tasks found. Cause: the notes are only a summary. Solution: tell the user no action items were found.
```

![Before and after: removing the duplicate license, describing the input in words instead of $ARGUMENTS, and adding Purpose, Limitations and Troubleshooting sections turns each agent from ✗ or ! to ✓](harness-fix.en.webp){: w="800" h="450" }
_An illustration, not real output: fix what drops the skill first, then add the quality headings._

After the edits, run both checks again:

```bash
skillevaluator harness-check ./my-skill
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

The goal is ✓ for every agent in `harness-check` and exit code 0 from `tier1`. If anything still fails, apply the fixes from the report and go another round.

## Tier 2 and Tier 3: They May Cost Money, So Run Them When You Need Proof

Tier 2 (deduplication) asks whether the skill repeats its own instructions, or overlaps with a whole set of other skills. It needs `skillevaluator[tier2]` and an embedding provider, such as NVIDIA Build or OpenAI. Checking for repetition inside a skill also uses a chat model.

Per the [docs](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication), with NVIDIA Build on 1.2.1 you must set the `SKILL_EVAL_EMBEDDING_MODEL` environment variable yourself. The reason is that the hosted endpoint for 1.2.1's default embedding model has been retired.

Tier 3 (live evaluation) asks whether the agent actually does better with the skill installed. It needs:

- `skillevaluator[all]` installed.
- A model API key.
- Docker. Switch to `--env-mode local`, which runs on your own machine, only for skills you trust.
- A reviewed set of test cases in `evals/evals.json`.

Per the [docs](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation), it runs the same tasks once with the skill and once without, and an independent judge model scores both. The difference is called Skill Lift. If any attempt errors or times out, the docs say the result is INCOMPLETE and you get no score.

Both tiers send your skill's content to a model provider, which can cost money, and NVIDIA Build requires an account. I suggest you wait until Tier 1 passes and you actually need proof.

## Add It to CI (Optional)

To check every change to a skill automatically, run `ci init` inside your GitHub repo's folder. I suggest starting with the first line, a preview that needs no sign-in and writes no files:

```bash
skillevaluator ci init --mode preview --no-input  # preview only, writes nothing
skillevaluator ci init                            # guided setup for GitHub Tier 1 checks
```

Per the docs, to have it open a PR that adds the checks to your repo, you need a signed-in GitHub CLI. For GitLab or a manual setup, see the docs page [Bring Skill Evaluation to Your Repository](https://docs.nvidia.com/skills/skillevaluator/repository-integration), which has GitHub and GitLab templates.

## Which Command for Which Situation

The commands in this table leave out the leading `skillevaluator`:

| Situation | Use this | Key? |
| --- | --- | --- |
| You only want to know whether Codex, Copilot and others load it | `harness-check ./my-skill` | No |
| You're about to publish and want the full static and security check | `tier1 ./my-skill --no-llm -o reports/tier1` | No |
| You want one command that can add Tier 2 and Tier 3 later | `validate ./my-skill --tiers 1 -o reports/v1` (also runs Tier 1 only, but skips the dependency audit by default, so use `tier1` above if you need it; report names carry a timestamp) | No |
| You want the quality score and writing tips first | `quality-check ./my-skill -r cli` | No |
| You don't want to remember commands | Install the SkillEvaluator skill and ask your agent | No (Tier 1) |
| You want a model's feedback on the writing | `rubric-eval` or `tier1 --llm` | Yes, may cost money |
| You suspect overlap with other skills | `tier2` / `similarity-check` | Yes |
| You want to prove the skill actually helps | `tier3 evaluate` (one run with the skill, one without) | Yes, plus Docker and test cases |
| You want a check on every skill change | `ci init`, or the official GitHub / GitLab templates | Depends on the checks |

## Next Step: Test Whether It Gets Picked

Passing Tier 1 means the skill loads, its format is clean, and the scans found no obvious security problem. Whether it gets picked at the right moment is a question SkillEvaluator's static checks can't answer. Your next step is to run the [trigger tests](/posts/agent-skill-authoring-guide/) from my previous post in a real agent.

## Further Reading

Official docs:

- [SkillEvaluator docs home](https://docs.nvidia.com/skills/skillevaluator/): overview of the three tiers
- [Quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart): run your first `quality-check` on a bundled example
- [Installation](https://docs.nvidia.com/skills/skillevaluator/installation): pip, uv and the extras for each tier
- [Tier 1: Validation](https://docs.nvidia.com/skills/skillevaluator/tier1-validation): static checks and how to read the report
- [Tier 1: Harness Check](https://docs.nvidia.com/skills/skillevaluator/harness-check): each agent's loading rules and fixes
- [Evaluate Skills from Your Agent](https://docs.nvidia.com/skills/skillevaluator/agent-skill): the skill you install for your agent
- [Tier 2: Deduplication](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication): repetition and overlap checks
- [Tier 3: Live Agent Evaluation](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation): live runs with and without the skill
- [GitHub: NVIDIA/SkillEvaluator](https://github.com/NVIDIA/SkillEvaluator), [PyPI: skillevaluator](https://pypi.org/project/skillevaluator/): source code and release history

Related posts on this site:

- [How to Write an Agent Skill: SKILL.md, Triggers, Tests](/posts/agent-skill-authoring-guide/): the prequel, from writing a skill to trigger tests
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): when you get a skill or plugin from someone else
- [OWASP Agentic Top 10 Checklist: Audit Your AI Workflow](/posts/owasp-agentic-top-10-ai-workflow-checklist/): check your whole setup, from supply chain to permissions
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/): project rules when you use both Codex and Claude Code
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): Claude Code features beyond skills
- [mattpocock/skills vs pstack: Which Skill Pack to Install](/posts/mattpocock-skills-vs-pstack/): if you'd rather start with ready-made skills
