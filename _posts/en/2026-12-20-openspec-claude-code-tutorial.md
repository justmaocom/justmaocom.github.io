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

Superpowers and mattpocock/skills both write a spec before the AI builds anything, so what does OpenSpec add? I ran two changes with OpenSpec 2.4.1 on a small project, and the difference is in the last step, archive. It merges the change's spec into a main spec under `openspec/specs/`, and the next change edits entries in that spec.

The other two packs write a spec for one change, and it stays with that change. They never merge into a single spec. So before you decide whether OpenSpec's extra step is worth it, ask whether your project keeps changing the same behavior.

OpenSpec is an open source spec workflow from Fission AI. It has an `openspec` CLI and a set of skills. Once installed, your coding agent (an AI that edits files and runs commands on its own) first writes each change as four documents, then builds from the task list in them.

> This post covers OpenSpec [v2.4.1](https://github.com/Fission-AI/OpenSpec/releases/tag/v2.4.1), released on 2026-12-12. I tested it on 2026-12-20 with Claude Code 2.1.353 and Opus 5.5.
{: .prompt-info }

## Since 2.0, the `/opsx:` Commands Are Skills With New Names

Tutorials written before 2.0 use `/opsx:propose`, and so does the old `docs/` folder in the OpenSpec repo. Version 2.0, released on 2026-11-11, removed those command files. Skills now do the same work. The [upgrade guide](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md) maps them like this:

- `/opsx:propose` → `openspec-propose`
- `/opsx:apply` → `openspec-apply-change`
- `/opsx:archive` → `openspec-archive-change`
- `/opsx:explore` → `openspec-explore`
- `/opsx:update` → `openspec-update-change`
- `/opsx:sync` → `openspec-sync-specs`

Type `/openspec-propose` in Claude Code to call a skill. In Codex, write `$openspec-propose`.

The skills also moved. 2.0 keeps one copy in `.agents/skills/`, and tools like Claude Code get links to it. Running `openspec update` in a 1.x project switches it to the new layout. It replaces each built-in skill folder whole, so save any edits you made first.

The default core profile installs 6 workflows: explore, propose, apply, update, sync and archive. Add the `openspec` skill that routes requests, and you get 7.

## Install With `--scope project` to Keep the Skills in the Repo

The npm package needs Node.js 22.20 or newer. I installed it with npm:

```bash
npm install -g @fission-ai/openspec@latest
```

Next, initialize the project root. Since 2.1, `openspec init` installs the skills globally in `~/.agents/skills/` by default, so every project on the machine uses them. I wanted the skill version to follow the repo, so teammates get the skills when they clone it. So I added `--scope project`:

```bash
openspec init --scope project --tools claude
```

![Actual terminal output: openspec init creates the structure, writes 7 skills to .agents/skills/ (also in .claude/skills/), uses openspec/config.yaml as the config, and ends by saying it saved skillsScope: project and that you should commit it for your team](term-init.webp){: w="885" h="596" }
_init writes 7 skills and a config file (actual output)._

The choice is saved in `openspec/config.yaml`. Commit it, and teammates aren't asked again when they run `openspec update`. After init, the layout looks like this:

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

The CLI sends anonymous usage stats by default. Per the [README](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/README.md#other), it sends only command names and the version. To turn it off, set this environment variable in your shell:

```bash
export OPENSPEC_TELEMETRY=0
```

## One Change Takes Four Steps, and the Spec Ends Up in `openspec/specs/`

I tested with `post-filename`, a small tool I wrote that turns a post title and date into a Jekyll post filename. For example, `Hello World!` and `2026-12-20` become `2026-12-20-hello-world.md`. It has a CLI and 5 tests, and no dependencies.

The feature to add was `maxLength`, so long titles give shorter filenames. OpenSpec calls each unit of work a change, and each change goes through these steps:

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

The delta in the diagram is what this change adds, removes or modifies in the spec. It lives in the change folder. Archive merges the delta into the main spec, so the main spec always describes what the code does now.

The terminal screenshots are images rendered from the recorded screen text. I removed Claude Code's header, input box and status line, and had it reply in English. The rest is raw output.

## propose: Two Questions, Then Four Documents

In Claude Code, type:

```text
/openspec-propose add a maxLength option so long titles give shorter filenames
```

It read 6 files and ran 2 commands. Then it asked me two things: should the limit count only the slug (the part of the filename made from the title) or the whole filename, and should the CLI get a flag too.

![Actual terminal output: propose asks what maxLength should count. Option one, marked recommended, counts only the slug, so the full filename is at most maxLength plus 14 characters. Option two counts the whole filename and rejects values of 15 or less](term-propose-question.webp){: w="973" h="497" }
_propose first asks which part the limit counts (actual output)._

I picked the recommended answer for both. After 2 minutes 38 seconds, it wrote four documents in `openspec/changes/add-max-length-option/`, with the spec under `specs/post-filename/`:

| File | Lines | Contents |
| --- | --- | --- |
| `proposal.md` | 30 | Why and what |
| `spec.md` | 104 | 7 requirements |
| `design.md` | 65 | 5 decisions |
| `tasks.md` | 28 | 8 tasks |

Its report lists my two choices apart from the details it decided on its own. For example, it chose to write its own argument parser instead of Node's built-in `util.parseArgs`. The built-in one would treat a title that starts with a dash, like `"-5 Tips"`, as a flag.

![Actual terminal output: the report lists my two choices, then the behavior it chose itself: off by default, words aren't split, bad values throw a TypeError, its own parser keeps -5 Tips working as a title, slugify stays the same. It ends by describing each of the four files](term-proposed.webp){: w="971" h="820" }
_It lists the behavior it chose itself, for me to review (actual output)._

Each requirement in `spec.md` states a rule with SHALL, followed by testable scenarios written as WHEN and THEN. Everything in this delta is new, so it sits under `## ADDED Requirements`. Here is one requirement:

```markdown
### Requirement: Shortening keeps whole words
When the slug is longer than the limit, the builder SHALL keep the longest run of whole leading words that fits within the limit. A word SHALL NOT be split, and the shortened slug SHALL NOT end with a dash.

#### Scenario: Partial trailing word is dropped
- **WHEN** a filename is built from the title "Hello World!", the date "2026-12-20" and a maximum slug length of 10
- **THEN** the result is `2026-12-20-hello.md`
```

The project had no specs at all. Even so, `proposal.md` says this change specifies only the new length limit, and it didn't also write down the existing slug and date rules. That matches the [official advice for existing projects](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs/existing-projects.md): write specs only for the behavior you are changing, and don't back-fill the whole system. The docs' reason is that back-filled specs go stale, because no change pushes them to stay current.

I reviewed in the order the [quickstart](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/start/quickstart.md#step-4-apply) gives. First read `specs/` and ask whether you'd accept these requirements as done. Then check that `tasks.md` covers the spec and nothing more. To change something, edit the files or tell the AI what's wrong, and it revises them. This time I read them and changed nothing.

## apply: Start a New Session and Check Off `tasks.md`

The quickstart suggests running apply in a new session, so implementation starts from a clean context. I ran `/clear` first, then typed:

```text
/openspec-apply-change add-max-length-option
```

It ran the existing tests first as a baseline. Then it wrote code in the order of `tasks.md` and checked off each task as it finished. After 2 minutes 48 seconds, all 8 tasks were done, the tests went from 5 to 21, and `openspec validate --strict` passed.

![Actual terminal output: Implementation complete, 8/8 tasks done, a line for each task from 1.1 to 3.1, ending with all 21 npm test tests passing and openspec validate --strict reporting the change as valid](term-applied.webp){: w="972" h="638" }
_apply reports on all 8 tasks (actual output)._

I used Claude Code's acceptEdits mode, so file edits needed no confirmation. But every `npm test` or `node` run asked for approval, about a dozen times during apply. Picking `Yes, and don’t ask again for: npm test *` in the prompt cuts that down.

The report ended with a "Things to know when reviewing" section listing three points. One was a gap: a `--max-length` value hundreds of digits long becomes `Infinity` and ends in a stack trace (the call log a program prints when it crashes). The design listed that kind of error as out of scope, so it didn't fix it.

apply doesn't commit. I read the diff and committed it myself.

## archive: Merge the Delta Into the Main Spec, Then File the Change

Once every task is checked off, type:

```text
/openspec-archive-change add-max-length-option
```

It first confirms that all 4 documents and 8 tasks are complete. Then it asks whether to sync the delta into the main spec. The second option only moves the folder and leaves `openspec/specs/` empty.

![Actual terminal output: archive confirms the 4 artifacts and 8 tasks are complete, compares the delta with the main spec, then asks how to archive: sync now (recommended), archive without syncing, or cancel](term-archive-sync.webp){: w="972" h="761" }
_archive first asks whether to sync the main spec (actual output)._

I chose to sync. It then called another skill, `openspec-sync-specs`, so Claude Code asked once whether to allow that skill. After the sync, it checked the result with `openspec validate --specs` and moved the change folder into the archive. That took 49 seconds.

The main spec is the delta itself. Only the title at the top changed, and `## ADDED Requirements` became `## Requirements`. It has 7 requirements and 19 scenarios, and `openspec/` now looks like this:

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

Per the [official review guide](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/guides/review-the-plan.md#review-the-results), archive doesn't check whether tests passed, and a checked task doesn't prove a test passed. If test results must gate a release, enforce that in CI or your release process. archive doesn't commit either.

## The Second Change: MODIFIED Rewrites One Requirement in the Main Spec

With a main spec in place, the next change can show how specs accumulate. I took the gap from apply's report and proposed a new change:

```text
/openspec-propose --max-length with a huge number like 1e400 digits crashes with a stack trace. It should fail with the same clean flag error as other bad values.
```

It reproduced the problem first: a value of 309 or more digits becomes `Infinity`. Then it asked two questions. The first was whether the upper bound should be 2^53−1, or whether to reject only values that overflow. The second said it had found two other inputs that also print a stack trace, and asked whether to fix them too.

![Actual terminal output: propose reports two other inputs that also crash with a stack trace, a malformed date and a title with no letters or digits, and asks whether to fix them too, recommending only --max-length](term-second-question.webp){: w="973" h="428" }
_It found problems outside the scope and recommended leaving them for later (actual output)._

I picked the recommended answer for both, so the new `proposal.md` lists the other two problems as out of scope.

The proposal's "Modified Capabilities" names the existing requirement to change: "CLI rejects an invalid flag value". It could point to that requirement because the main spec now exists.

This delta sits under `## MODIFIED Requirements`. It rewrites the whole requirement, copies the 3 old scenarios, and adds 3 new ones. apply took 54 seconds, and the tests grew to 24. archive took 46 seconds and changed only that one requirement in the main spec:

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

There are still 7 requirements:

```text
$ openspec list --specs
Specs:
  post-filename     requirements 7
```

The proposals and designs of both changes stay in `changes/archive/`, each recording why the change was made. To know what the code does now, you only read `openspec/specs/`.

## Compared With Superpowers and mattpocock/skills: What Happens After the Spec Is Written

The planning step looks alike in all three. Each reads the repo, asks questions, then writes a plan. Like Superpowers, OpenSpec's propose also lists the details it decided on its own. The difference is where the spec lives once it's written:

| | Spec | Next time |
| --- | --- | --- |
| OpenSpec | Main spec | Edits it |
| Superpowers | Per change | Adds one |
| mattpocock | Issue/file | Adds one |

In the table, mattpocock means mattpocock/skills. Superpowers writes each design as a dated file under `docs/superpowers/specs/`, one per change. mattpocock/skills' `to-spec` publishes the spec to your issue tracker, or writes it as a Markdown file in the project folder, depending on your setup.

With those two, to learn what the code does now, you read the code or flip through several dated documents. With OpenSpec, the main spec is the answer, and the second propose used it to find which requirement to change.

The strongest objection is that tests already describe the behavior, so the main spec is one more document to keep in sync. I think that's half right.

This time, apply wrote 16 tests from the scenarios in the spec. What the spec adds is the rules in plain language, plus the reason for each change in the archive. But if anyone changes the code without going through OpenSpec, the main spec falls behind, and archive won't notice.

I'd use OpenSpec on a project that keeps changing the same behavior, such as the flag rules of a CLI tool. For a small feature you'll change once and never touch again, just ask the AI to build it. The three steps of my first change alone took over 6 minutes.

To try it, pick a small feature you'll change again, and propose a second change after the first archive. If propose names the requirement in the main spec that it will change, the spec is accumulating.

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
- [mattpocock/skills, Part 3: Spec, Tickets, or More Questions?](/posts/mattpocock-skills-specs-work-breakdown/): how `to-spec` publishes a spec to the issue tracker.
- [mattpocock/skills vs pstack: Which Skill Pack to Install](/posts/mattpocock-skills-vs-pstack/): a comparison of two other skill packs.
- [Addy Osmani's agent-skills Tutorial: From Spec to Ship](/posts/addyosmani-agent-skills-tutorial/): a workflow that starts from `SPEC.md`.
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/): where project rules for coding agents go.
- [OpenSpec's Upgrade to 2.0](https://github.com/Fission-AI/OpenSpec/blob/288182470c89874d098609396b98ce129ff4d4ab/docs-lab/help/upgrade-to-2.md): how to upgrade a 1.x project.
