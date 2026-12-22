---
title: "OpenSpec 2.0 Tutorial: From Propose to Archive, and How the Spec Grows"
description: "OpenSpec 2.0 turned the /opsx: commands into skills. I ran two changes with 2.4.1 in Claude Code to see how archive merges each change's spec into the main spec, then compared it with Superpowers and mattpocock/skills."
date: 2026-12-20 12:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, coding-agent, openspec, claude-code, workflow, requirements]
media_subpath: /assets/img/posts/openspec-claude-code-tutorial/
image:
  path: cover.en.webp
  alt: "OpenSpec's archive step merges each change's spec into one main spec, and the next change edits that same spec."
mermaid: true
faq:
  - question: "Where did /opsx:propose go in OpenSpec 2.0?"
    answer: "2.0 removed the command files, and skills now do the same work. Type /openspec-propose in Claude Code, or $openspec-propose in Codex. In a 1.x project, openspec update deletes the old command files."
  - question: "Do I need to write specs for my whole existing project first?"
    answer: "No. The docs say to write specs only for the behavior you are about to change. My first change wrote 7 requirements for the new feature and left the existing filename rules unspecified."
  - question: "Does OpenSpec cost money?"
    answer: "No. OpenSpec is open source under the MIT license. The only cost is your coding agent's own usage."
  - question: "Does OpenSpec send data anywhere?"
    answer: "The CLI sends anonymous usage stats by default: command names and the version only. It turns itself off in CI. Set OPENSPEC_TELEMETRY=0 or DO_NOT_TRACK=1 to turn it off."
  - question: "Should I install the skills in the project or globally?"
    answer: "Since 2.1, openspec init installs globally by default. Add --scope project if you want the skill version to follow the repo, so teammates get the skills when they clone it."
---

When I asked Claude Code to fix a bug in my filename generator's `--max-length` option, it pointed me to a rule it had written when we added the option. The rule already said what to do with an invalid value. All we needed to do was define an upper limit and spell out what the user should see if they exceeded it.

I ran both changes with OpenSpec 2.4.1. The first added a length limit to a filename generator. The second fixed a bug in that new option. My test suite grew from 21 tests to 24, but the spec still had seven requirements. We'd revised one of them.

When I chose to sync during the first `archive` step, OpenSpec merged the requirements into a main spec under `openspec/specs/`. That's where Claude Code found the rule on the second run.

Superpowers and mattpocock/skills also write specs before the AI starts coding, but each change gets its own document. Whether I'd spend the extra time maintaining a main spec depends on how often I expect to revisit the same rules.

OpenSpec is an open source tool from Fission AI. It combines a command-line interface (CLI) called `openspec` with a set of skills. The skills guide your coding agent (an AI that edits files and runs commands on its own) through writing a proposal, a spec, a design and a task list. The agent then works through that list.

> This post covers OpenSpec [v2.4.1](https://github.com/Fission-AI/OpenSpec/releases/tag/v2.4.1), released on 2026-12-12. I tested it on 2026-12-20 with Claude Code 2.1.353 and Opus 5.5.
{: .prompt-info }

## What replaced `/opsx:propose` in OpenSpec 2.0?

If you're following an older tutorial that tells you to run `/opsx:propose`, type `/openspec-propose` in Claude Code or `$openspec-propose` in Codex.

You'll still see the old commands in the OpenSpec repo's `docs/` folder. Version 2.0, released on 2026-11-11, removed the command files. The [upgrade guide](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md) lists the skill that took over each command's job.

- `/opsx:propose` → `openspec-propose`
- `/opsx:apply` → `openspec-apply-change`
- `/opsx:archive` → `openspec-archive-change`
- `/opsx:explore` → `openspec-explore`
- `/opsx:update` → `openspec-update-change`
- `/opsx:sync` → `openspec-sync-specs`

The default core profile includes those six workflows and a seventh skill, `openspec`, that routes requests.

As of 2.0, OpenSpec keeps a single copy of each skill in `.agents/skills/`. Tools like Claude Code link to that copy.

If you're upgrading a 1.x project, **back up any changes you've made to the built-in skills** before running `openspec update`. The update removes the old command files and replaces each built-in skill directory as it switches to the new layout.

## Install the CLI and choose where to keep the skills

You'll need Node.js 22.20 or later. I installed the OpenSpec CLI with npm.

```bash
npm install -g @fission-ai/openspec@latest
```

Next, switch to the root of your project. Since 2.1, `openspec init` has installed skills globally by default, under `~/.agents/skills/`. All projects on the machine can share them.

I wanted my teammates to get the same version of the skills when they cloned the repo, so I added `--scope project`.

```bash
openspec init --scope project --tools claude
```

![The terminal shows openspec init installing seven skills in .agents/skills/ (also in .claude/skills/) and saving skillsScope: project in openspec/config.yaml. It prompts me to commit the configuration for my team.](term-init.webp){: w="885" h="596" }
_The seven skills and the configuration file created by `openspec init` (actual output)._

OpenSpec saves that choice in `openspec/config.yaml`. Commit the file so your teammates won't have to choose a scope when they run `openspec update`. Here's what initialization added to my project.

```text
post-filename/
├── .agents/skills/       the 7 skills
├── .claude/skills/       links to the folder above
└── openspec/
    ├── config.yaml
    ├── specs/            the main spec, empty at first
    └── changes/
        └── archive/      finished changes
```

By default, the OpenSpec CLI sends anonymous usage statistics. According to the [README](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/README.md#other), these include only command names and the version. To turn reporting off, set this environment variable in your shell.

```bash
export OPENSPEC_TELEMETRY=0
```

## The first change limits the length of a filename

I tried OpenSpec on `post-filename`, a little tool I wrote to generate Jekyll filenames. Give it the title `Hello World!` and the date `2026-12-20` and you get `2026-12-20-hello-world.md`. It has a CLI, five tests and no dependencies.

Long titles make for long filenames. I wanted a `maxLength` option so callers could set a limit. In OpenSpec terms, adding that option is one *change*. Here's how I took it from a proposal through review, implementation and archiving.

```mermaid
flowchart LR
  P["propose"] --> R{"Human review"}
  R -->|Revise| P
  R -->|Approved| A["apply (new session)"]
  A --> V["archive"]
  V -->|Merge delta| S["openspec/specs/"]
  V -->|Move| H["changes/archive/"]
  S -.->|Next propose reads| P
```

The *delta* in the diagram is the set of additions, edits and deletions you're proposing to the spec. It lives in the folder for that change. If you choose to sync when you archive the change, OpenSpec merges the delta into the main spec. That's the file the agent can consult next time.

I rendered the terminal screenshots from recorded screen text. I asked Claude Code to reply in English and removed its header, input box and status line. The rest is the original output.

## Propose the change and decide what counts toward the limit

I started with this request in Claude Code.

```text
/openspec-propose add a maxLength option so long titles give shorter filenames
```

Claude Code read six files, ran two commands and asked me two questions. I took its recommendation both times.

1. **Should the limit apply to the whole filename or just the slug?** I chose the slug (the part of the filename made from the title). In this example that's `hello-world`. The date prefix and `.md` add another 14 characters.
2. **Should the CLI support the option too?** Yes. That gave me `maxLength` in the function call and `--max-length` on the command line.

![Actual terminal output: propose asks what maxLength should count. Option one, marked recommended, counts only the slug, so the full filename is at most maxLength plus 14 characters. Option two counts the whole filename and rejects values of 15 or less](term-propose-question.webp){: w="973" h="497" }
_Claude Code shows how the two limits would affect the same filename._

The proposal took 2 minutes 38 seconds. Claude Code wrote four documents in `openspec/changes/add-max-length-option/`. The spec is in the subdirectory `specs/post-filename/`.

| File | Lines | Contents |
| --- | --- | --- |
| `proposal.md` | 30 | What to change and why |
| `spec.md` | 104 | 7 requirements with example scenarios |
| `design.md` | 65 | 5 technical decisions |
| `tasks.md` | 28 | 8 implementation and verification tasks |

The report separated my two choices from the decisions Claude Code made on its own. One of those concerned titles like `"-5 Tips"`. Node's built-in `util.parseArgs` would interpret the leading dash as the start of a flag, so Claude Code planned to write a small parser to keep those titles working.

![Claude Code lists my two choices, then its own decisions. The limit defaults to off. The tool keeps whole words unless the first word alone is too long. The library throws a TypeError for invalid values. A custom parser preserves titles like -5 Tips and slugify stays unchanged. The report ends with a summary of the four files.](term-proposed.webp){: w="971" h="820" }
_I could review Claude Code's decisions before it wrote any code._

All seven requirements were new, so they went under `## ADDED Requirements` in `spec.md`. Each uses `SHALL` to state a rule, then `WHEN` and `THEN` to give an input and the expected result.

Take `hello-world`. Counting the hyphen, that's 11 characters. With a limit of 10, the last word won't fit. The example below tells us to drop `world` entirely, leaving `hello`.

```markdown
### Requirement: Shortening keeps whole words
When the slug is longer than the limit, the builder SHALL keep the longest run of whole leading words that fits within the limit. A word SHALL NOT be split, and the shortened slug SHALL NOT end with a dash.

#### Scenario: Partial trailing word is dropped
- **WHEN** a filename is built from the title "Hello World!", the date "2026-12-20" and a maximum slug length of 10
- **THEN** the result is `2026-12-20-hello.md`
```

The project had no spec when I started. The approach in `proposal.md` matches the [official advice for existing projects](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs/existing-projects.md). The proposal covered only the new length limit. It left the existing slug and date rules alone. The docs explain that specs written in advance can quickly go stale if nobody revisits them.

### Review the spec before the task list

I followed the [quickstart](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/start/quickstart.md#step-4-apply) and read the change's `specs/` directory first. Would I accept the feature if it did exactly what these scenarios described? For instance, was `2026-12-20-hello.md` really the filename I wanted at a limit of 10?

Then I checked `tasks.md` for missing work and anything outside the spec. You can edit the files directly or tell the agent what to revise. This time I left them as they were.

## Apply the change in a fresh session

The quickstart recommends starting a new session so the agent can work from the reviewed files with a clean context. I ran `/clear`, then gave the apply skill the name of the change folder.

```text
/openspec-apply-change add-max-length-option
```

Claude Code ran the five existing tests to establish a baseline, then worked through `tasks.md` in order, checking off each task as it went. It finished all eight in 2 minutes 48 seconds. All 21 tests passed under `npm test`, and `openspec validate --strict` passed too.

![The implementation report lists all eight completed tasks, from 1.1 to 3.1. All 21 tests passed and openspec validate --strict found the change valid.](term-applied.webp){: w="972" h="638" }
_The report shows what changed for each of the eight tasks._

I used Claude Code's `acceptEdits` mode, so file edits went through automatically. I still had to approve every `npm test` and `node` invocation, about a dozen prompts in all. Choosing `Yes, and don’t ask again for: npm test *` cuts down on those prompts.

Even with all 21 tests passing, Claude Code flagged three issues under “Things to know when reviewing”. One of them gave me my second change.

Pass a large enough number to `--max-length` and it converts to `Infinity`. The CLI then prints a stack trace (the call log a program prints when it crashes). The design had left that case out of scope, so Claude Code left it unfixed.

The apply skill doesn't commit changes. I reviewed the diff and committed the code myself.

## Archive the change and choose whether to sync

With all eight tasks checked off, I ran the archive skill.

```text
/openspec-archive-change add-max-length-option
```

Claude Code checked that all four documents and eight tasks were complete. Then it asked how to archive the change. The first two choices have different consequences for the next proposal.

- **Sync now** merges the seven requirements into the main spec before moving the change folder.
- **Archive without syncing** moves the folder only. Since this project started without a spec, `openspec/specs/` would still be empty.

![Actual terminal output: archive confirms the 4 artifacts and 8 tasks are complete, compares the delta with the main spec, then asks how to archive: sync now (recommended), archive without syncing, or cancel](term-archive-sync.webp){: w="972" h="761" }
_This is where I chose to make the requirements available to the next proposal._

I chose to sync. Claude Code asked me to approve one more skill, `openspec-sync-specs`. After syncing, it ran `openspec validate --specs` and moved the change folder into the archive. The whole step took 49 seconds.

I now had two files named `spec.md`. The one under `specs/` was the main spec, with seven requirements and 19 scenarios. The archived copy preserved the original delta. On this first sync, only the file title and one heading changed. In the main spec, `## ADDED Requirements` became `## Requirements`.

```text
openspec/
├── specs/
│   └── post-filename/spec.md
└── changes/archive/
    └── 2026-12-20-add-max-length-option/
        ├── proposal.md
        ├── design.md
        ├── tasks.md
        └── specs/post-filename/spec.md
```

The [official review guide](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/guides/review-the-plan.md#review-the-results) points out that a check mark on a task tells you nothing about whether its tests passed. The archive skill doesn't check test results or commit changes. If passing tests are a release requirement, enforce that in CI or your release process.

## The second change revises one of the seven requirements

I went back to the stack trace from the first run. I wanted the CLI to handle an oversized number the same way it handled any other invalid value for `--max-length`.

```text
/openspec-propose --max-length with a huge number like 1e400 digits crashes with a stack trace. It should fail with the same clean flag error as other bad values.
```

Claude Code reproduced the crash. An integer can overflow to `Infinity` once it reaches 309 digits. Should the CLI reject only values that overflow, or set the cap at 2⁵³ − 1, JavaScript's largest safe integer?

Claude Code also found that a malformed date (`2026-1-1`) and a title with no letters or digits (`!!!`) both triggered a stack trace. It asked if I wanted to fix those too.

![Actual terminal output: propose reports two other inputs that also crash with a stack trace, a malformed date and a title with no letters or digits, and asks whether to fix them too, recommending only --max-length](term-second-question.webp){: w="973" h="428" }
_Claude Code recommended keeping this fix to `--max-length`._

I took both recommendations. The fix covered only `--max-length`, which would accept integers from 1 through 9007199254740991. The new `proposal.md` recorded the other two problems as out of scope.

Under “Modified Capabilities,” the proposal named the existing requirement “CLI rejects an invalid flag value.” The first version called for a positive integer. Now the rule also needed an upper bound and an explicit ban on printing a stack trace for a bad flag value.

Under `## MODIFIED Requirements`, Claude Code wrote out the full revised requirement. It kept the three original scenarios and added three more to cover the largest accepted value, one above it, and a 1 followed by 400 zeros.

Applying the change took 54 seconds and brought the test count to 24. Archiving it took 46 seconds. Here's the entire diff for the main spec.

```diff
@@ -89,7 +89,7 @@ The command-line tool SHALL accept a `--max-length <n>` flag, also written `--ma
 - **THEN** it prints `2026-12-20-5-tips.md` and exits with status 0
 
 ### Requirement: CLI rejects an invalid flag value
-When `--max-length` has no value, or its value is not a positive whole number, the command-line tool SHALL print an error that names `--max-length` to standard error, print no filename, and exit with a non-zero status.
+When `--max-length` has no value, or its value is not a whole number from 1 to 9007199254740991, the command-line tool SHALL print an error that names `--max-length` to standard error, print no filename, and exit with a non-zero status. It SHALL NOT print a stack trace for any value of the flag.
 
 #### Scenario: Non-numeric value
@@ -102,3 +102,15 @@ When `--max-length` has no value, or its value is not a positive whole number, t
 #### Scenario: Zero
 - **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 0`
 - **THEN** it prints an error naming `--max-length` to standard error, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Huge value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length <n>`, where `<n>` is `1` followed by 400 zeros
+- **THEN** it prints an error naming `--max-length` to standard error and no stack trace, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Just above the largest accepted value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 9007199254740992`
+- **THEN** it prints an error naming `--max-length` to standard error, prints nothing to standard output, and exits with a non-zero status
+
+#### Scenario: Largest accepted value
+- **WHEN** the tool is run with the arguments `"Hello World!" 2026-12-20 --max-length 9007199254740991`
+- **THEN** it prints `2026-12-20-hello-world.md` and exits with status 0
```

All three new scenarios belong to the same existing requirement. That's why `openspec list --specs` still reports seven.

```text
$ openspec list --specs
Specs:
  post-filename     requirements 7
```

To check what values `--max-length` accepts today, I can open `openspec/specs/post-filename/spec.md`. To find out why the first change left overflow unhandled, I can go back to `openspec/changes/archive/`. Both proposals and their designs are still there.

## When is a main spec worth maintaining?

OpenSpec, Superpowers and mattpocock/skills all start by reading the repo, asking questions and writing a plan. Like Superpowers, OpenSpec also calls out decisions the agent made on its own. Where the three differ is what you have to work with the next time a rule changes.

| Tool | Where the spec lives | When the same rule changes again |
| --- | --- | --- |
| OpenSpec | Main spec after sync | Revise the existing requirement |
| Superpowers | Dated design document | Write a new design document |
| mattpocock/skills | Issue or Markdown file | Write a new spec |

Superpowers keeps a dated file for each change under `docs/superpowers/specs/`. The `to-spec` skill in mattpocock/skills publishes to your issue tracker or writes a Markdown file in the project, depending on your configuration.

With either of those, I'd have to read the code or work through several documents to reconstruct the current rules. With OpenSpec, Claude Code found the rule for invalid values in the main spec as soon as I proposed the second change.

If the tests already describe the behavior, isn't a main spec just one more file to keep in sync? I think that's half right.

On the first run, Claude Code wrote 16 new tests based on the scenarios in the spec. What I get from the main spec is a plain-language account of the rules. The archive tells me why they changed. The catch is that anyone can change the code outside OpenSpec and leave the spec out of date. The archive step won't catch that.

I'd use OpenSpec for rules I expect to revisit, like the values a CLI flag accepts. For a small feature I'll touch once, I'd just ask the AI to build it. Proposing, applying and archiving that first change took over six minutes on their own.

To try it yourself, pick a small feature you expect to change again. Sync the spec when you archive the first change. Then propose the next one and see if the agent can point to the exact requirement it needs to revise.

## FAQ

**Where did /opsx:propose go in OpenSpec 2.0?**

2.0 removed the command files, and skills now do the same work. Type /openspec-propose in Claude Code, or $openspec-propose in Codex. In a 1.x project, openspec update deletes the old command files.

**Do I need to write specs for my whole existing project first?**

No. The docs say to write specs only for the behavior you are about to change. My first change wrote 7 requirements for the new feature and left the existing filename rules unspecified.

**Does OpenSpec cost money?**

No. OpenSpec is open source under the MIT license. The only cost is your coding agent's own usage.

**Does OpenSpec send data anywhere?**

The CLI sends anonymous usage stats by default: command names and the version only. It turns itself off in CI. Set OPENSPEC_TELEMETRY=0 or DO_NOT_TRACK=1 to turn it off.

**Should I install the skills in the project or globally?**

Since 2.1, openspec init installs globally by default. Add --scope project if you want the skill version to follow the repo, so teammates get the skills when they clone it.

## Further Reading

- [Superpowers for Claude Code: v7 Install and Full Workflow](/posts/superpowers-claude-code-tutorial/): another pack, where a hook takes over planning and building.
- [Compound Engineering Plugin Tutorial: Install It and Write the Lesson Back](/posts/compound-engineering-claude-code-tutorial/): bug-fix lessons kept as notes, which can sit alongside the main spec.
- [mattpocock/skills, Part 3: Spec, Tickets, or More Questions?](/posts/mattpocock-skills-specs-work-breakdown/): how `to-spec` publishes a spec to the issue tracker.
- [mattpocock/skills vs pstack: Which Skill Pack to Install](/posts/mattpocock-skills-vs-pstack/): a comparison of two other skill packs.
- [Addy Osmani's agent-skills Tutorial: From Spec to Ship](/posts/addyosmani-agent-skills-tutorial/): a workflow that starts from `SPEC.md`.
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/): where project rules for coding agents go.
- [OpenSpec's Upgrade to 2.0](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md): how to upgrade a 1.x project.
