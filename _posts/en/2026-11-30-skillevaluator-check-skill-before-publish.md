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

A skill I tested in Claude Code worked in my setup, but Codex can silently skip the same skill. Before sharing yours, run NVIDIA SkillEvaluator's Tier 1 checks for loading compatibility, formatting, quality, and common security issues.

An Agent Skill is a folder with a `SKILL.md` that tells the agent when to use it and what to do. For help writing one, see [How to Write an Agent Skill: SKILL.md, Triggers, Tests](/posts/agent-skill-authoring-guide/).

> The examples use skillevaluator 1.2.1, released in November 2026. The commands and output may differ in other versions, and NVIDIA labels the tool experimental, with best-effort community support and no service-level agreement (SLA).
{: .prompt-info }

## What SkillEvaluator checks and when to use it

NVIDIA releases SkillEvaluator under the Apache-2.0 license. According to the [official documentation](https://docs.nvidia.com/skills/skillevaluator/), the NVIDIA Verified Skills program uses it to evaluate skills for the [NVIDIA/skills](https://github.com/NVIDIA/skills) catalog.

Here's when I run it.

- Before I publish or share a skill.
- After I change the frontmatter. That's the block between the two `---` lines at the top of `SKILL.md` that contains fields such as `name` and `description`.
- When I want to scan someone else's skill for common security issues.
- When I want CI (checks that run on every push to the repo) to block a broken skill.

Before installing a skill from someone else, review its instructions and scripts as well as scanning it. The [Claude Code plugin installation guide](/posts/claude-code-plugin-safe-install/) shows which files to inspect.

If you wrote a skill for your own use in Claude Code, start with `harness-check` when you need to troubleshoot loading.

## Three tiers cover static checks, overlap, and performance

You can run each tier on its own. A harness is the agent program that loads the skill, such as Claude Code, Codex, or Copilot CLI.

The checks below follow the [official documentation](https://docs.nvidia.com/skills/skillevaluator/). The last two columns show whether each check needs an API key to call a model provider or Docker to isolate execution.

| What you want to know | Check | API key? | Docker? |
| --- | --- | --- | --- |
| Is the skill well formed, and do the scans flag any security issues? | Tier 1: Validation (`tier1`) | No (`--no-llm`) | No |
| Will each agent load it? | Tier 1: Harness Check (`harness-check`) | No | No |
| Does the skill repeat instructions or overlap with other skills? | Tier 2: Deduplication (`tier2`, `similarity-check`) | Yes (model provider) | No |
| Does the agent actually do better with it? | Tier 3: Live Agent Evaluation (`tier3 evaluate`) | Yes | Yes (default), plus a reviewed `evals/evals.json` |

![SkillEvaluator's three tiers: Tier 1 Validation and Harness Check need no key and no Docker, Tier 2 Deduplication needs an embedding key, and Tier 3 compares runs with and without the skill using a model key, Docker and evals.json](three-tiers.en.webp){: w="800" h="450" }
_Start with static Tier 1 checks, which require no API key, GPU, or Docker._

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

## Install SkillEvaluator with uv or pip

SkillEvaluator supports Python 3.12 through 3.14. Both examples below use 3.13. The uv option can install Python for you, while the pip option assumes Python 3.13 is already installed.

If you choose uv, use either installation command below and then open a new terminal.

```bash
# macOS / Linux
curl -LsSf https://astral.sh/uv/install.sh | sh

# Or with Homebrew
brew install uv
```

Use option A or B to install SkillEvaluator, then check the version. Option B creates an isolated Python environment for the project.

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

If you installed with uv and your shell can't find `skillevaluator`, run the following command and open a new terminal.

```bash
uv tool update-shell
```

The basic install covers `harness-check` and `quality-check`. According to the CLI reference, `tier1` also audits dependencies by default using pip-audit. I suggest installing the `[security]` extra, the optional dependency group that includes pip-audit.

```bash
# Option A: reinstall with the security extra
uv tool install --python 3.13 --reinstall "skillevaluator[security]"

# Option B: run source .venv/bin/activate first, then
python -m pip install --upgrade "skillevaluator[security]"
```

If the skill includes a dependency list such as `requirements.txt`, the dependency check reports Incomplete when pip-audit is missing. Install the extra and rerun the check to get a verdict.

## Step 1. Check loading compatibility with `harness-check`

`harness-check` reads the skill files and uses version-specific rules to predict how each agent will load them. According to [NVIDIA's harness documentation](https://docs.nvidia.com/skills/skillevaluator/harness-check), it takes about a second and runs without starting an agent or calling a model.

Replace `./my-skill` here and in the examples below with the path to the folder containing your `SKILL.md`.

```bash
skillevaluator harness-check ./my-skill
skillevaluator harness-check ./my-skill -v                           # see each rule's details and fix
skillevaluator harness-check ./my-skill --harness claude-code,codex  # only the agents you support
```

Per the docs, the results panel uses these symbols for each agent.

| Symbol | Verdict | Meaning |
| --- | --- | --- |
| ✓ | loads | Loads normally |
| ! | degraded | The agent loads the skill but truncates, hides, or ignores some content |
| ✗ | not loaded | The agent skips the skill entirely |

The panel also counts how many agents are predicted to skip the skill. The exit code is the number a command returns to report its status. On its own, `harness-check` exits with code 0 whenever it produces a result, even if the panel shows ✗.

The examples in the docs use the rules from the GitHub source, which add one more agent, pi. Version 1.2.1 checks claude-code, codex, copilot-cli, hermes, openclaw and opencode, so your agent count may differ from the docs.

The docs also list the problems you're most likely to hit:

| Problem | Cause | Fix |
| --- | --- | --- |
| Duplicate frontmatter key | Codex, Copilot CLI, OpenClaw and OpenCode parse strictly and drop the whole skill | Use each key only once |
| `$ARGUMENTS` not substituted | Claude Code inserts the user's input. Most other agents leave the placeholder as written. OpenCode substitutes it only when run via `/command` | Describe what input the user should provide |
| Description exceeds the length limit | Codex truncates it at 1,024 characters and Claude Code at 1,536. Copilot CLI drops the skill if the description exceeds 1,024 UTF-16 code units | Put the trigger first and check the length against your target agents' limits |
| `SKILL.md` is a symbolic link | Codex, Hermes, and OpenClaw skip a symlinked `SKILL.md` | Copy the actual file into the skill folder |
| `disable-model-invocation` ignored | Codex, Hermes and OpenCode don't honor this setting | For Codex, use `agents/openai.yaml` instead |
| Skill not found | It sits in a folder this agent doesn't read | Use `.claude/skills` for Claude Code and `.agents/skills` for Codex |

Fix the ✗ results for the agents you support first. Once they can load the skill, review the ! results for content that might be truncated or ignored.

## Step 2. Run full static validation with `tier1 --no-llm`

The full Tier 1 run includes the loading check and the following checks.

- Schema checks the frontmatter fields and format.
- Quality scores how well the skill is written on a scale from 0 to 100.
- SkillSpector and Bandit look for unsafe patterns in instructions and code.
- Gitleaks looks for passwords and keys left in files.
- The PII scan looks for personal data and local identifiers, such as email addresses and home directory paths.
- The dependency audit uses pip-audit to check declared dependencies for known vulnerabilities.
- Script linting flags issues in bundled scripts.
- Other checks look at the version format, license, and special Unicode characters hidden in the text.

```bash
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

According to the CLI reference, `tier1` calls models by default when a provider is configured, which can incur charges. Use `--no-llm` to run only static checks. Point `-o` outside the skill folder so future scans skip the generated reports.

The first run may need network access to download SkillSpector and Gitleaks. Later runs reuse the downloads, and the docs list automatic Gitleaks downloads for Linux and macOS. Install Semgrep separately if you want to use it.

When the check finishes, SkillEvaluator prints its findings and suggested fixes and saves two reports.

- Open `reports/tier1/skillevaluator-tier1.html` in a browser.
- Read `reports/tier1/skillevaluator-tier1.json` from scripts and automation.

### How to read the result

NVIDIA's [Tier 1 documentation](https://docs.nvidia.com/skills/skillevaluator/tier1-validation) describes three outcomes.

| Result | Meaning | What to do |
| --- | --- | --- |
| Passed | The selected static checks met the pass criteria | Review loading compatibility for your target agents, then run trigger tests |
| Failed | A check failed | Apply the listed fixes, then run the same command again |
| Incomplete | The run is missing required scan results | Fix the issue listed in the report and rerun |

![Reading a Tier 1 report: Passed means the selected static checks passed, Failed means apply the fixes and rerun, Incomplete means restore the missing scanners first; exit code 0 is a pass, 1 is a failure or missing evidence, and 2 is a command or configuration error](read-tier1-report.en.webp){: w="800" h="450" }
_CI reads the exit code to determine whether Tier 1 passed._

Exit code 0 means Tier 1 passed. Code 1 means a check failed or the run is missing required scan results. Usage errors return 2.

The default quality threshold is 70 out of 100. A serious finding can still fail the run even when the quality score clears that threshold. Per the docs, loading findings are advisory by default, so check for ✗ or ! even when Tier 1 reports Passed.

The example in the docs shows `Publication eligibility: Incomplete` after a Tier 1 run because Tiers 2 and 3 haven't run. Read the Tier 1 status to see how your static checks went.

If Tier 1 itself reports Incomplete, check the report to see what's missing. You can also run `doctor` to check scanner readiness.

```bash
skillevaluator doctor --tier 1 --checks security,code-integrity,dependency
```

Per the docs, `doctor` reports a failure if Semgrep is missing. A `tier1` run skips an unavailable Semgrep installation by default.

## How do you check only format and quality?

Use the first command for a quality score or the second to check the frontmatter against the schema as well. Both commands run without external scanners.

```bash
skillevaluator quality-check ./my-skill -r cli -r json -o reports/my-skill-quality
skillevaluator tier1 ./my-skill --no-llm --checks schema,quality -o reports/tier1-focused
```

According to the [quickstart](https://docs.nvidia.com/skills/skillevaluator/quickstart), `quality-check` gives a score, a letter grade from A to F, and suggested fixes. The JSON report goes to `reports/my-skill-quality/skillevaluator-quality.json`. Run full Tier 1 before you publish.

Per the docs, the Discoverability score describes how easy the skill is to find. It checks the description, the folder name, and the presence of a `## Purpose` heading in `SKILL.md`. To see whether the agent actually selects the skill, use the [trigger tests](/posts/agent-skill-authoring-guide/) from my previous post.

## Run checks from Claude Code or Codex

SkillEvaluator includes a skill that lets you ask your agent to run checks in plain language. The agent runs the command-line tool (CLI) and explains its scores and findings.

First install the CLI using the steps above. Then use npx, which comes with Node.js, to add the skill to your project. See [NVIDIA's agent installation guide](https://docs.nvidia.com/skills/skillevaluator/agent-skill).

```bash
npx skills add NVIDIA/SkillEvaluator                    # pick your agents interactively
npx skills add NVIDIA/SkillEvaluator -a claude-code -y  # installs to .claude/skills/skillevaluator
npx skills add NVIDIA/SkillEvaluator -a codex -y        # installs to .agents/skills/skillevaluator
npx skills list                                         # confirm it is installed
```

You can also copy the skill by hand. The example below uses Claude Code's directory. For Codex, the destination is `.agents/skills`.

```bash
git clone --depth 1 https://github.com/NVIDIA/SkillEvaluator.git
mkdir -p .claude/skills && cp -r SkillEvaluator/skills/skillevaluator .claude/skills/
```

After installing, **start a new agent session**, or the skill won't load.

Ask for a quality review using only checks that don't need an API key.

```text
Is my skill any good? It's in ./my-skill. Run only checks that need no API key, don't modify any files, and tell me which commands you ran and what I should change.
```

If you have several skills installed, name SkillEvaluator in your request. In Claude Code, you can also type `/skillevaluator`.

```text
Use the skillevaluator skill to check ./my-skill
```

For a compatibility check, name the agents you want to support.

```text
Will this skill load in Codex and Copilot CLI? Check with harness-check and tell me how to fix it.
```

If you want the agent to edit the skill, I suggest committing your current version first so you can roll back.

```text
Edit the frontmatter of ./my-skill until harness-check shows loads for every agent, then run it again to confirm.
```

Per the docs, the skill handles permission and evaluation as follows.

- It runs checks that need no key when the tools are already installed. If the CLI, an extra, or a scanner is missing, it asks before installing it unless you've already approved the installation.
- It asks before using credentials, spending model tokens, or starting an agent on your machine.
- For Tier 3, it asks which tasks matter and what a good result looks like before running the evaluation.

If you prohibit installations, checks that need a missing scanner can't run. For a full Tier 1, let the agent download the scanners or run the Tier 1 command yourself first.

## Fix loading problems across agents

I simplified `meeting-notes-to-todos`, example B from my previous post, and introduced two common mistakes.

1. The frontmatter declares `license` twice. This can happen when you copy a template and add a field that's already there.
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

Save the example as `meeting-notes-to-todos/SKILL.md`. The docs require the folder name to match `name`. Substitute that folder's path for `./my-skill` in the command below.

```bash
skillevaluator harness-check ./my-skill -v
```

The official example shows these same two issues. Here's how they affect the agents supported in 1.2.1.

- Claude Code shows ✓ and loads the skill.
- Codex, Copilot CLI, OpenClaw and OpenCode show ✗. The duplicate key breaks their YAML parsing, so they drop the whole skill.
- Hermes shows !. It doesn't substitute `$ARGUMENTS`, so the model sees the literal text.
- A line under the panel adds that the duplicate key also fails the Tier 1 schema check.

I changed four things. The first two address the loading findings. The last two improve the description and structure that Tier 1 scores.

1. Delete one `license` line and keep `MIT`.
2. Replace `$ARGUMENTS` with an instruction to use the meeting notes the user pastes.
3. Add examples of how a user would ask for help, such as asking who owns each task. Explain that a request for a plain summary is outside the skill's scope.
4. Add `## Purpose`, `## Steps`, `## Limitations`, and `## Troubleshooting`. Per the docs, the Discoverability score checks for `## Purpose`, and the Reliability score looks for headings such as Limitations and Troubleshooting.

Per the docs, the default quality settings also look for `## Prerequisites` or `## Requirements`. I left that section out because this example has no prerequisites to document.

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

![Before and after views of the frontmatter and skill instructions showing how to fix the duplicate license and $ARGUMENTS](harness-fix.en.webp){: w="800" h="450" }
_The illustration shows the loading fixes and the additions to the skill's instructions._

After the edits, rerun the loading check and full Tier 1.

```bash
skillevaluator harness-check ./my-skill
skillevaluator tier1 ./my-skill --no-llm -o reports/tier1
```

Look for ✓ beside each agent you support and exit code 0 from `tier1`. If either check still flags a problem, follow the suggested fix and rerun it.

## Use Tier 2 to check overlap and Tier 3 to measure performance

Tier 2 can find repeated instructions within one skill or overlapping content across a collection. Install `skillevaluator[tier2]` and configure a provider such as NVIDIA Build or OpenAI. An embedding model converts text into vectors to compare similarity, and checks within one skill also use a chat model.

According to the [Tier 2 documentation](https://docs.nvidia.com/skills/skillevaluator/tier2-deduplication), NVIDIA Build retired the default embedding endpoint that version 1.2.1 uses. Set `SKILL_EVAL_EMBEDDING_MODEL` to a supported model when using that version with NVIDIA Build.

Tier 3 measures how the skill affects the agent's performance on real tasks. To run it, prepare the following.

- `skillevaluator[all]` installed.
- Credentials for the grading model and the agent under test.
- Docker. Switch to `--env-mode local`, which runs on your own machine, only for skills you trust.
- A reviewed set of test cases in `evals/evals.json`.

According to the [Tier 3 documentation](https://docs.nvidia.com/skills/skillevaluator/tier3-live-evaluation), the agent runs the same tasks with and without the skill. A separate grading model scores both sets of results, and the difference is the Skill Lift. If a trial errors or times out, check the report for incomplete results before interpreting the scores.

When you use a hosted model for either tier, the provider receives skill content and may charge for the requests. NVIDIA Build also requires an account. I suggest passing Tier 1 first and running the other tiers when you need to check overlap or measure performance.

## Add automatic checks to CI

To check every change automatically, run `ci init` in your GitHub repository. I suggest starting with the preview command, which needs no sign-in and writes no files.

```bash
skillevaluator ci init --mode preview --no-input  # preview only, writes nothing
skillevaluator ci init                            # guided setup for GitHub Tier 1 checks
```

Per the docs, sign in to the GitHub CLI if you want SkillEvaluator to open a PR that adds the workflow. NVIDIA's [repository integration guide](https://docs.nvidia.com/skills/skillevaluator/repository-integration) has templates for GitLab and for manual GitHub setup.

## Pick a command for the check you need

Prefix each CLI command in the table with `skillevaluator`.

| Situation | Use this | Key? |
| --- | --- | --- |
| You only want to know whether Codex, Copilot and others load it | `harness-check ./my-skill` | No |
| You're about to publish and want the full static and security check | `tier1 ./my-skill --no-llm -o reports/tier1` | No |
| You want to start with Tier 1 and add other tiers later | `validate ./my-skill --tiers 1 -o reports/v1` (skips the dependency audit by default and timestamps the report names) | No |
| You want the quality score and writing tips first | `quality-check ./my-skill -r cli` | No |
| You don't want to remember commands | Install the SkillEvaluator skill and ask your agent | No (Tier 1) |
| You want a model's feedback on the writing | `rubric-eval` or `tier1 --llm` | Yes, may cost money |
| You suspect overlap with other skills | `tier2` / `similarity-check` | Yes |
| You want to compare performance with and without the skill | `tier3 evaluate` | Yes, plus test cases and an execution environment (Docker by default) |
| You want a check on every skill change | `ci init`, or the official GitHub / GitLab templates | Depends on the checks |

## Test when your target agents select the skill

Once Tier 1 passes and the loading panel shows ✓ for your target agents, run the [trigger tests](/posts/agent-skill-authoring-guide/) from my previous post. Use the agents you plan to support so you can see when they actually select the skill.

## Further reading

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
