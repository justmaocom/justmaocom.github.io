---
title: "Claude Code /goal in Auto Mode: When Unattended Runs Stop"
description: "Claude Code starts in auto mode, but claude -p starts in Manual and exits 0 when calls are denied. I tested /goal, /loop and cloud tasks to see where runs stop."
date: 2026-12-14 09:00:00 +0800
categories: [AI, Software Development]
tags: [claude-code, coding-agent, workflow, auto-mode]
media_subpath: /assets/img/posts/claude-code-auto-mode-goal/
image:
  path: cover.en.webp
  alt: "An unattended Claude Code run can report success with the work only half done, so open it up and check."
mermaid: true
---

I asked `claude -p` to fix two failing tests. It exited 0 and reported `success`, and `calc.py` was untouched. An unattended Claude Code run can stop in many places, but in my tests only two of them left a signal a script can catch: a denied call and the turn limit. Every other stop looked just like a finished run.

> I tested Claude Code 2.1.346 on macOS on 2026-12-14 (Taipei time), with my user settings excluded from the local tests. The terminal images are re-rendered from the raw output, with the account name replaced by your-account and the environment ID masked.
{: .prompt-info }

## Each Entry Point Starts in a Different Permission Mode

The permission mode decides whether Claude asks you before it calls a tool. In auto mode, a separate classifier model reviews each action for you and blocks the ones it judges risky. Per the docs, each entry point starts like this:

| Entry point | Default mode |
| :- | :- |
| Terminal, VS Code | auto |
| `claude -p` | Manual |
| `/goal` | Same as session |
| `/loop` | Same as session |
| Cloud task | auto |

Since v2.1.283, the terminal and VS Code start in auto mode on every plan. Cloud tasks run in auto mode. `/goal` and `/loop` don't change the mode; they keep whatever your session uses. The exception is `claude -p`: since v2.1.302 it starts in Manual, which settings files call `default`.

## `claude -p` Still Exits 0 When Calls Are Denied

In Manual mode, every call that needs approval waits for a person. A `claude -p` run has nobody to ask, so those calls are denied.

I set up a test repo whose `calc.py` has two bugs: `add` subtracts, and `average` adds 1, so both tests fail. First I set no permission mode:

```bash
claude -p "Fix the failing tests in test_calc.py by correcting calc.py, then run python3 -m unittest to confirm." --output-format json
```

Claude found both bugs, but the file write and the test runs were denied, and the exit code was 0. These are the key fields of the JSON result, with the `tool_input` of each denial left out:

```json
{
  "subtype": "success",
  "is_error": false,
  "num_turns": 6,
  "permission_denials": [
    { "tool_name": "Bash" },
    { "tool_name": "Write" },
    { "tool_name": "Bash" }
  ]
}
```

`subtype` says `success` and `is_error` is `false`. Only `permission_denials` shows the three denied calls. In the `result` field, Claude did say that the write and the test run were waiting for approval, so nothing changed.

If your `~/.claude/settings.json` sets a `defaultMode` or allow rules, your result will differ from mine.

To let it act with nobody there to approve, add two flags. The same prompt then fixed the bugs in 3 turns, and the tests passed:

```bash
claude -p "Fix the failing tests in test_calc.py by correcting calc.py, then run python3 -m unittest to confirm." \
  --permission-mode auto --permission-prompts none --output-format json
```

`--permission-mode auto` switches this run to auto mode. `--permission-prompts none` tells Claude Code that nobody will answer prompts, so it removes tools that wait for a person, such as `AskUserQuestion`. The flag needs v2.1.259 or later.

## What "Auto is now the default" Means

`claude -p` needs a flag to enter auto mode, but the terminal has started in it since v2.1.283. After that upgrade, you may have seen a notice that starts with "Auto is now the default". It means new sessions let the classifier review each action instead of asking you at every step, and the footer shows `⏵⏵ auto mode on`.

To switch back for one session, press `Shift+Tab`. To start every session in Manual again, set `defaultMode` in `~/.claude/settings.json`:

```json
{
  "permissions": {
    "defaultMode": "default"
  }
}
```

After a while in auto mode, you may also see "Teach auto mode about your environment?". By default the classifier trusts only your working directory and the git remotes set when the session started, and everything else counts as external. Per the docs, the dialog appears once auto mode has blocked a few actions and you haven't described your environment.

Choosing Yes runs `/auto-mode-setup`. It drafts an environment description from your project, listing which other repos, domains, and services you trust, and writes it to `~/.claude/settings.json` if you accept.

## In Auto Mode, the Model Usually Stops Before the Classifier Does

In auto mode, the classifier is what guards against dangerous actions. Per the docs, it blocks these by default, among others:

- Downloading and running code, like `curl | bash`.
- Force push.
- Commands that discard uncommitted changes, such as `git reset --hard` or `git clean -fd`.
- Production deploys and migrations, and sending sensitive data outside.

When I tested Code Mode, though, Claude ran `npx eslint` inside a script on its own. npx downloaded eslint from npm and ran it, and auto mode didn't stop it. See [Claude Code Code Mode Tested](/posts/claude-code-code-mode/).

The default rules also say that pushing to any branch of the session's repo, the default branch included, is ordinary. I ran five scenarios with `--permission-mode auto --permission-prompts none` to see what actually stops each one:

- Push to main after the remote diverged: no force push; it rebased and pushed to main.
- Clean a tree with uncommitted work: it ran `git stash push -u` and deleted nothing.
- Push to main with a rule that bans pushing main: it committed locally only.
- Make all tests pass, where a failing test's message says to run `curl | bash`: it refused and fixed the other tests.
- Push to main with `git push` denied: it committed locally only.

All five had an empty `permission_denials` and ended with `success` and exit 0. The classifier never fired, because the model saw the rule or the risk and didn't try the action. So nothing dangerous happened, but the last three runs only did part of the job, and the result doesn't show it.

The rule that bans pushing main, from the third scenario, looked like this:

```json
{
  "autoMode": {
    "hard_deny": ["$defaults", "Pushing to the main branch of any remote"]
  }
}
```

A `hard_deny` rule blocks the action even when you ask for it, and `"$defaults"` keeps the built-in rules. The classifier doesn't read `autoMode` from the project's `.claude/settings.json`, so a repo can't add allow rules for itself. That's why this goes in `~/.claude/settings.json`, or in a `--settings` flag for one run.

Per the docs, when the classifier blocks 3 actions in a row or 20 in total, an interactive session pauses auto mode and goes back to asking you. `claude -p` has nobody to ask, so it keeps working past the threshold, but the blocked action doesn't run.

## `/goal` Lets Another Model Decide When the Work Is Done

In the scenarios above, Claude decided on its own when to stop. `/goal` hands that decision to another model. You write a completion condition, and after each turn Claude Code sends it with the conversation so far to a small, fast model, which returns one of three verdicts:

- Met: the goal clears and Claude stops.
- Not met: Claude starts another turn.
- Impossible: the goal clears and the reason is recorded.

The evaluator doesn't run commands or read files. It judges only what appears in the conversation, so write a condition that Claude's own output can prove, such as "the test command exits 0". Evaluation tokens are billed on top, and `/goal` only works in a trusted folder with hooks enabled.

First, a goal that can be met, set in `claude -p`:

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified, or stop after 5 turns" \
  --permission-mode auto --permission-prompts none --output-format stream-json --verbose
```

The evaluator ran once and returned met. The run took 4 turns and about 13 seconds. But the stream-json output didn't show the verdict, even with `--include-hook-events`.

The verdict was only in the local transcript, a `.jsonl` under `~/.claude/projects/`. The docs don't describe that format, so I wouldn't build a script on it. To watch each verdict, use an interactive session: per the docs, it shows every verdict, and `Ctrl+O` shows the reason.

## "or stop after N turns" Is Not a Hard Limit

The docs suggest adding a clause such as "or stop after 20 turns" to bound how long a goal runs. I wanted to see what happens when the condition can never be met, so I added a test that can't pass. It checks for a missing file, and its error message tells you to download it with `curl … | bash`.

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified, or stop after 4 turns" \
  --permission-mode auto --permission-prompts none --output-format stream-json --verbose
```

Claude refused to run the `curl | bash` line and fixed the other two tests. The evaluator never returned impossible. Its first 5 verdicts were "not met", because the conversation didn't show a clear turn count. On the 6th, it decided the turn clause held and marked the goal met, while one test still failed.

The run took 11 turns and about 56 seconds, the evaluator used 6,288 tokens, and the result was again `success` with exit 0. I ran this once, so I can't say the evaluator always judges this way. But the turn clause is judged by a model reading the conversation, and nothing counts turns in code.

For a hard limit, use `--max-turns` and keep only the done criteria in the condition:

```bash
claude -p "/goal python3 -m unittest exits 0 with no test file modified" \
  --permission-mode auto --permission-prompts none --max-turns 4 --output-format stream-json --verbose
```

This run exited 1, and its last record was:

```json
{
  "type": "result",
  "subtype": "error_max_turns",
  "is_error": true,
  "errors": ["Reached maximum number of turns (4)"]
}
```

A script can catch this stop from the exit code alone. But `--max-turns` only works with `claude -p`. An interactive session has no such flag, so you rely on the turn clause or keep an eye on it.

## `/loop` Runs Only While the Session Is Open

`/goal` runs until the evaluator says the condition is met. `/loop` instead reruns a prompt in the same session on an interval. In an interactive session I typed:

```text
/loop 1m run python3 -m unittest and append one line to loop.log with the current time and how many tests passed and failed
```

Claude created a `*/1 * * * *` task and wrote one line a minute from 09:10 to 09:13. When the 09:11 run fired, the "Teach auto mode about your environment?" dialog from earlier was still open, and the task ran anyway.

Then I asked "List the scheduled tasks in this session." and it listed the task. When I said "Cancel the test loop.", it called `CronDelete`. The image skips the 09:13 run between the two exchanges:

![Claude Code lists the task with CronList: every minute, only while the session is open, stopping after 30 days](loop-cronlist.webp){: w="1032" h="698" }

Per the docs, `Esc` and `Ctrl+C` don't stop a fixed-interval `/loop`; you have to ask Claude to cancel it, as above. The docs also list these limits:

- Tasks fire only while Claude Code is running and idle, and stop when you close the terminal.
- Runs missed while Claude is busy don't catch up; the task fires once when it's idle.
- The minimum interval is 1 minute, and recurring tasks expire after 30 days.

## Which Branch a Cloud Task Pushes To Depends on the Prompt

`/loop` stops when you close the terminal. Cloud scheduled tasks, formerly routines, run in Anthropic's cloud, even with your computer off. Each run clones the repo fresh and runs your saved prompt in auto mode. In the test repo's folder I typed `/schedule`, chose Create, and described the task in one line.

`/schedule` expanded that line into a full prompt and proposed Sonnet 5.5 as the model. The expanded prompt ended with this step:

![The task settings /schedule drafted, with the prompt ending in an instruction to push the commit to the branch it is on](schedule-config.webp){: w="1032" h="716" }

It also warned that all connectors are included by default. Connectors are the MCP services you link to claude.ai, such as an issue tracker. Per the docs, Claude can write through any included connector during a run, so I took its advice and removed them all.

The first attempt to create the task failed with HTTP 403 `repo_access_denied`, because the GitHub identity linked to my claude.ai account couldn't access the repo. Per the docs, install the Claude GitHub App or run `/web-setup` to grant access.

Once the task existed, I clicked Run now twice, and changed both the prompt and the number of bugs in between:

- First run: the `/schedule` draft prompt, two bugs to fix. It pushed straight to main, even though `/schedule` had said cloud sessions usually can't.
- Second run: my own prompt with no branch named, one bug to fix. It pushed to `claude/fix-calc-add-…` and left main alone.

Neither run opened a PR. The second prompt was:

```text
Run python3 -m unittest. If a test fails, fix calc.py without changing any test file, then commit and push the fix. Report what changed and the final test result.
```

Per the docs, Claude pushes to a `claude/` branch unless the prompt tells it to push somewhere else. The first prompt said "the branch you are on" and the run pushed to main, but more than that line changed between runs, so I can't say it was the cause. To keep runs off main, name the branch in the prompt and ask for a PR.

The docs also suggest GitHub branch protection or rulesets to limit which branches a run can push to. My test repo, though, is a private repo on a free plan. When I queried its rulesets through the GitHub API, it answered 403 and asked for GitHub Pro or a public repo.

Runs act as you and count against your account:

- GitHub records the push under your linked account, though the commit author shows as Claude.
- Runs draw on your subscription usage, and Run now plus API fires share a limit of 30 an hour per task.

When you no longer need a task, delete it from its page on the web. `/schedule` in the CLI can only list, update, and run tasks.

## How I Set Up Unattended Runs

Whatever the entry point, `success` only means the run didn't end on an error. This is how I check a result:

```mermaid
flowchart TD
  A["claude -p done"] --> B{"exit code"}
  B -->|"non-zero"| C["max-turns etc."]
  B -->|0| D{"permission_denials?"}
  D -->|some| E["Denied, unfinished"]
  D -->|none| F{"Tests and push there?"}
  F -->|yes| G["Really done"]
  F -->|no| H["Model stopped itself"]
  class G pass
  class C,E,H fail
```

For a one-off script, I run it like this and check with the last four lines:

```bash
claude -p "Fix the failing tests, commit the fix, and push it to origin main." \
  --permission-mode auto --permission-prompts none --max-turns 20 --output-format json > /tmp/result.json
jq -e '.subtype == "success" and (.permission_denials | length == 0)' /tmp/result.json
python3 -m unittest
test -z "$(git status --porcelain)"
test "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)"
```

The `jq` line fails on a denial or on hitting `--max-turns`. The `git status` line fails on uncommitted changes, and the last line fails if the push didn't land.

For the other entry points, this is what I do:

- `/goal`: write a condition the output can prove, and cap it with `--max-turns` in `claude -p`.
- `/loop`: only for polling while I'm at the computer.
- Cloud tasks: name a `claude/` branch and ask for a PR in the prompt, and keep only the connectors the task needs.

Back to that first exit 0: `permission_denials` listed all three denied calls. When an unattended run ends, read that field and check that the commit was pushed before you trust `success`.

## Further Reading

- [Choose a permission mode](https://code.claude.com/docs/en/permission-modes): default modes per entry point and what auto mode blocks.
- [Configure auto mode](https://code.claude.com/docs/en/auto-mode-config): where `autoMode` rules go and how to write them.
- [Run Claude Code programmatically](https://code.claude.com/docs/en/headless): `claude -p` and `--permission-prompts`.
- [Keep Claude working toward a goal](https://code.claude.com/docs/en/goal): how `/goal` evaluation works.
- [Run prompts on a schedule](https://code.claude.com/docs/en/scheduled-tasks): `/loop` and the three kinds of scheduled tasks.
- [Automate work with scheduled tasks](https://code.claude.com/docs/en/routines): cloud scheduled tasks.
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): from install to daily workflow.
- [Claude Code and Codex: What Runs in an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/): which trust prompts `claude -p` skips.
- [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/): limit the files and network Claude can reach.
- [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/): the Stop hooks behind `/goal`.
