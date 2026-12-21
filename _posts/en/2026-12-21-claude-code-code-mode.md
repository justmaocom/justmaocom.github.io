---
title: "Claude Code Code Mode Tested: Not Faster, 40–59% Fewer Input Tokens"
description: "Code Mode has Claude write JavaScript that calls several tools at once. Two tasks on hono, three runs each way: same answers, no speedup, 40–59% fewer input tokens, but only 6–42% less at API prices. Plus a deny-rule test."
date: 2026-12-21 09:00:00 +0800
categories: [AI, Software Development]
tags: [claude-code, coding-agent, code-mode]
media_subpath: /assets/img/posts/claude-code-code-mode/
image:
  path: cover.en.webp
  alt: "Code Mode folds many tool calls into one script, so Claude rereads the conversation fewer times, but it does not run any faster."
mermaid: true
faq:
  - question: "Does Code Mode make Claude Code faster?"
    answer: "Not in my two tasks. The read-only count averaged 33.1 seconds with Code Mode on and 27.9 with it off, and the cross-file edit took 62.6 and 61.5 seconds. What dropped was the number of main-conversation requests and the cumulative input tokens."
  - question: "How much does Code Mode save on cost?"
    answer: "It depends on the task. Weighted by API pricing, input dropped 28% to 42% for the read-only count but only 6% for the cross-file edit. Most of the savings came from cache reads, which were already cheap."
  - question: "Does Code Mode cost extra or require signing up?"
    answer: "No sign-up is needed. Per the docs, it works with a Claude subscription, a Console account, or a cloud provider such as Bedrock. It isn't available through a gateway, with apiKeyHelper set, or under an organization's HIPAA configuration."
  - question: "Can I use Code Mode in VS Code or the Desktop app?"
    answer: "No. The docs say it supports only interactive claude in a terminal. The VS Code panel, the Desktop app, and cloud sessions are not supported."
  - question: "Can I turn on Code Mode for just one project?"
    answer: "Not through project settings. Claude Code ignores this variable in project settings, so a cloned repo can't turn it on by itself. To turn it on for one session, put CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 before the launch command."
  - question: "How do I check whether the current session uses Code Mode?"
    answer: "The startup screen shows Code Mode (experimental) is on. When it isn't active, that line gives the reason, and /status shows the same reason."
---

With Code Mode on, counting tests across 27 directories in hono took two fewer model requests but five seconds longer on average. I ran the count and a batch edit three times each way: the counts and edits matched, and neither task got faster. Total input tokens fell by 59% and 40%, but at API prices the edit saved only 6%.

> I tested [honojs/hono](https://github.com/honojs/hono) at commit `d21b2d8` (version 5.0.3) on December 21, 2026 (Taipei time), using Claude Code 2.1.353 on macOS with Opus 5.5 at xhigh effort and my default permission setting, auto mode. I re-rendered the terminal screenshots from the original output.
{: .prompt-info }

## How One Script Can Make Hundreds of Tool Calls

Suppose you want to rank directories by the number of tests per 100 lines of code. Claude could use `Bash` to list the directories, read the list, then decide which command to run next. Each time the model needs to make a decision, Claude Code sends it the conversation so far.

With Code Mode on, Claude can write the whole procedure in JavaScript. As the [official docs](https://code.claude.com/docs/en/code-mode) explain, Claude Code runs that script in your session using a tool called `REPL`.

The script can call familiar tools like `Bash`, `Read`, and `Edit`. It can run commands in parallel or use the directory list from one call to decide what to count next. Only the ranking needs to go back to the model.

```mermaid
sequenceDiagram
    participant M as Claude
    participant R as Claude Code
    participant T as Tools
    participant H as Transcript
    Note over M,H: Normal mode
    M->>R: Call Bash
    R->>T: Run
    T-->>H: Full output written
    H-->>M: Reread next request
    Note over M,H: Code Mode
    M->>R: Send JavaScript
    R->>T: Dozens of calls
    T-->>R: Results to script
    R-->>H: Return value only
    H-->>M: Reread next request
```

Keep two counts apart when you read the tables below. A **tool call** runs an operation, such as reading a file. A **model request** asks Claude what to do next, and the answer can be a script that makes hundreds of tool calls.

## Try Code Mode in One Terminal Session

Code Mode is experimental, off by default, and requires Claude Code 2.1.323 or later. The docs list one way to enable it, through the `CLAUDE_CODE_EXPERIMENTAL_CODE_MODE` environment variable. There’s no dedicated command-line flag or `/config` switch.

To follow along, check out the hono commit I tested. Six files under `src/middleware` changed after v5.0.3, so use `d21b2d8` if you want your counts to match mine.

```bash
git clone https://github.com/honojs/hono.git
cd hono
git checkout d21b2d8
```

From the root of the repo, this sets the variable for a single launch.

```bash
CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude
```

To enable it on every launch, add the variable to `env` in `~/.claude/settings.json`. If you already have an `env` object, keep the other entries and add just the line inside it.

```json
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_CODE_MODE": "1"
  }
}
```
{: file="~/.claude/settings.json" }

Claude Code ignores this variable in a project’s `.claude/settings.json`. That keeps a repo you clone from turning Code Mode on by itself.

Read the last paragraph of the first-launch prompt before you choose **Yes, turn on Code Mode**. In auto mode, the classifier that checks for risky actions reviews the script once before it runs. It won’t review each tool call the script makes.

![The confirmation screen on Code Mode's first launch, with Yes, turn on Code Mode selected](confirm.webp){: w="1107" h="567" }
_The confirmation screen on first launch_

Look for `Code Mode (experimental) is on` at startup. If Claude Code says the feature is unavailable, the same line tells you why. You can also check `/status` against these requirements and limits from the docs.

- Run `claude` interactively in a terminal. The VS Code panel, Desktop app, and cloud sessions don’t support Code Mode.
- Use Opus 5.5, Sonnet 5.5, Haiku 5.5, or Fable 5.2. With `--model`, spell out the model name, such as `claude-opus-5-5`.
- Code Mode is unavailable through a gateway, with `apiKeyHelper` set, or under an organization’s HIPAA configuration.
- Code Mode disables computer use.

To turn it off, remove the variable or set it to `0` and start a new session. A `0` overrides any `1` set elsewhere. Administrators can set it to `0` under `env` in managed settings to disable it organization-wide.

## Counting Tests Took Two Fewer Requests and Five More Seconds

Each of the 27 directories under `src/middleware` in hono contains a middleware component. I asked Claude to find the five with the lowest test density, measured in tests per 100 lines of source. Here’s the prompt in English.

```text
Do not modify any files. Each folder under src/middleware is one middleware. For each middleware, count: tests (lines in *.test.ts and *.test.tsx that match the regex ^\s*(it|test)(\.\w+)*\( ), source lines (total lines of the other .ts and .tsx files, as counted by wc -l), and tests per 100 source lines. List the 5 middleware with the lowest test density in a table, rounded to two decimal places.
```

All six tables matched the results of a separate script I wrote. The lowest density was in `ip-restriction`, with 9 tests in 279 lines of source. That works out to 9 ÷ 279 × 100 ≈ 3.23 tests per 100 lines.

I started a fresh session for each run. The tables in this post come from the transcripts under `~/.claude/projects/`, and each On or Off column averages three runs.

| Metric | On | Off |
| :- | -: | -: |
| Time (s) | 33.1 | 27.9 |
| Main requests | 3 | 5 |
| Total input tokens | 109K | 269K |
| Output tokens | 2,926 | 2,441 |
| Final context | 39K | 56K |

Read the two input figures as running totals. With Code Mode on, the three requests together sent about 109,000 input tokens, down 59% from 269,000. That total includes cache reads and writes, and text sent three times counts three times, so the percentage alone tells you little about the bill.

**Final context** counts only the input and output of the last exchange, about 39,000 tokens with Code Mode on.

Two things account for the difference in total input.

- **Fewer trips to the model.** With Code Mode off, Claude called `Bash` four times and gave the answer on the fifth request. With it on, Claude wrote a script on each of the first two requests and answered on the third.
- **A smaller first request.** The count started at 34,068 input tokens with Code Mode on and 51,330 with it off. For the edit, the figures were 34,027 and 51,289. Across all 12 runs, the starting points differed by task, but the gap was always 17,262 tokens.

I suspect tool descriptions explain much of that gap. Ordinary requests carry descriptions of the built-in tools, while Code Mode mainly needs the description of `REPL`. My global rules and plugins also count toward those totals, so your numbers may differ.

Why did the count still take 33.1 seconds instead of 27.9? Most of the time wasn't spent in tools. With Code Mode off, the four `Bash` calls took only 2.4 to 3.0 seconds in total, and the other twenty-odd seconds went to waiting on the model.

With Code Mode on, the model had more to write. JavaScript is longer than a one-line shell command, and output averaged nearly 500 more tokens. The scripts made 89 to 220 tool calls per run in a `for` loop, but those calls were fast.

And why did Claude need a second script for a simple count? The first one failed.

## Expand the Code Row to See What Failed

The usual view gives you a summary like `Searched for 57 patterns, read 29 files`. You can’t tell from that line which command failed.

Press `Ctrl+O` to open the full transcript. Look for a collapsed `Code(...)` row with a line count and `click to show`. Click it to see the script, followed by each tool call and its result.

![An expanded Code row in the Ctrl+O transcript, showing JavaScript that counts test density with find, rg, and wc](code-expanded.webp){: w="1352" h="802" }
_The first script from a separate run of the counting task_

Inside a script, `` $`...` `` runs a shell command, `file()` reads a file, and `edit()` edits one. Within a session, variables from one script carry over to the next.

Look at the unquoted `*.ts` in the `find` command. My shell, zsh, tried to expand the pattern before running `find` and reported `no matches found`.

The script didn't stop there: it treated that error message as a filename and passed it to `cat` and `wc` to count lines. In one run, it did this for all 27 directories. Claude saw the error only after the whole script finished, then passed the arguments as an array in a second script, which worked.

With Code Mode off, Claude reads each command's result before deciding what to do next. Inside a script, nothing checks the results between steps, so an early failure carries through the rest. A bad count just means a rerun, but in a batch edit the same mistake could hit every file.

All three timed runs with Code Mode on hit the same error. The table includes the time and tokens spent on that retry.

## Six Runs Produced the Same Seven `@see` Tags Across Five Files

For the second task I wanted Claude to edit files. Most middleware functions in hono have a JSDoc comment with an `@see` tag linking to the official docs. I asked Claude to fill in the missing links using `cors/index.ts` as a pattern.

```text
Some middleware under src/middleware have a main function whose JSDoc lacks an @see link to the official docs. Find these functions and, following the format in cors/index.ts, add @see {@link https://hono.dev/docs/middleware/builtin/<folder name>} to the JSDoc. Change only the JSDoc and leave the rest of the code alone. When you're done, list the files and functions you changed.
```

In both modes Claude checked the links before editing. The URLs for `powered-by` and `serve-static` returned 404 when checked with `curl`, so Claude skipped both.

All six runs produced a byte-for-byte identical `git diff`, adding links to seven functions across five files, three of them in `combine`.

| Metric | On | Off |
| :- | -: | -: |
| Time (s) | 62.6 | 61.5 |
| Main requests | 7.0 | 9.7 |
| Total input tokens | 352K | 586K |
| Output tokens | 5,745 | 6,344 |
| Final context | 63K | 70K |

Total input fell by 40%, a smaller drop than the 59% for the count. A script can return just a ranking, but Claude needed to see the comments it was about to edit. On the first Code Mode run, the third script put text from nine files back into the conversation, some in full and some in excerpts.

With Code Mode on, the three runs took 6, 6, and 9 requests. With it off, they took 10, 8, and 11. Compare just the 9 and the 8 and you’d think Code Mode took an extra request.

Claude also found a way to batch edits with Code Mode off. On the first run it called `Edit` file by file. On the other two it wrote a Python script in `Bash` to edit all five files at once.

In all three Code Mode runs, a single JavaScript snippet called `edit()` five times to make the changes. Two runs also used `Promise.all` to check nine URLs in parallel.

## At API Prices, the Edit Saved Only 6%

Most of the total input came from the cache. With Code Mode off, cache reads made up 86% of the input for the count and 93% for the edit. Per the [prompt caching pricing](https://platform.claude.com/docs/en/build-with-claude/prompt-caching), Opus 5.5 bills cache reads at 0.05 times the base input price and 1-hour cache writes at 2 times.

All the cache writes in my 12 runs used the 1-hour cache. I weighted cache reads, cache writes, and uncached input by those multipliers to get base-input equivalents. The table shows averages of three runs and leaves out output tokens.

| Task | On | Off | Change |
| :- | -: | -: | -: |
| Count | 52K | 88K | −42% |
| Edit | 107K | 114K | −6% |

The edit saved little for two reasons. Nearly all of Code Mode’s savings were cache reads, which already cost only 0.05 times the base price. It also wrote slightly more to the cache, 46K versus 43K tokens on average.

I suspect the extra writes come from how each mode read the files. With Code Mode off, all three runs read only the lines to change, using `Read` with line ranges or `sed -n`. In the first Code Mode run, the third script returned about 20,000 characters at once, and all of that new text had to be cached.

The −42% for the count needs a caveat too. The first run with Code Mode off wrote 56K tokens to the cache while the other two wrote about 30K each, probably because it had no cache to reuse yet. Leave it out and the drop is 28%.

## What Auto Mode Reviews and What Hooks Can See

What if a script searches for files and uses the results to decide which paths to edit? According to the docs, auto mode’s classifier can block a risky script, but it can’t see a path the script hasn’t computed yet.

The `deny` and `ask` rules are unaffected and match each call by the tool’s usual name. In permission modes that prompt you, Claude Code also asks about each call that needs approval.

I used a `PreToolUse` hook to see which calls actually ran. The hook runs just before a tool executes. To try this simplified version, make sure `jq` is installed and save the following as `hook.json` in the root of the hono repo.

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash|Read|Edit|REPL",
        "hooks": [
          { "type": "command", "command": "jq -r '.tool_name' >> /tmp/tool-calls.log" }
        ]
      }
    ]
  }
}
```
{: file="hook.json" }

From the same directory, load the hook for this test with `--settings`. Each time a tool matches `matcher`, the hook appends its name to `/tmp/tool-calls.log`.

```bash
CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 claude --settings hook.json
```

Run the counting task again and compare `/tmp/tool-calls.log` with the transcript. In my separate logging run, the hook recorded three `REPL` calls. Those three scripts made 111 `Bash` calls and 29 `Read` calls in total, exactly matching the transcript.

This example only logs calls. To block a specific command, add a `deny` rule or write a hook that rejects it. Per the docs, a command from a script can reach your hook with a prefix such as `cd 'app' &&`, so match against the whole command, not just its start.

To inspect each script before it runs, add `REPL` to the `permissions.ask` list in your user settings. That gives you an approval prompt even in auto mode.

```json
{
  "permissions": {
    "ask": ["REPL"]
  }
}
```
{: file="~/.claude/settings.json" }

The prompt shows Claude’s one-line summary and notes that nothing checks it against the script. Press `Ctrl+O`, expand the `Code` row, then press `Ctrl+O` again to return. The docs say that if you approve a script in auto mode, it runs even if the classifier would have blocked it.

The docs also spell out what the sandbox covers. It applies to shell commands the script runs. The JavaScript itself and its file, network, and MCP tool calls run outside the sandbox.

Pressing `Esc` can stop a running script, but completed edits stay in place, so commit your work before a batch edit.

## Scripts Ran npx Unprompted, and Deny Rules Can Block It

I didn’t ask for any formatting checks in the edit task. Yet all three Code Mode runs ran `npx eslint` inside a script, and two also ran `npx prettier`. Of the three runs without Code Mode, only one ran `npx prettier`.

The test clone had no dependencies installed, so npx downloaded eslint 10.17.0 and prettier 3.10.3 from npm. Auto mode didn’t stop it, and the downloaded packages ran.

To keep scripts from downloading and running packages, add npx to `deny`. `npm exec` does the same thing, but rules match command text, so it needs its own entry.

```json
{
  "permissions": {
    "deny": ["Bash(npx *)", "Bash(npm exec *)"]
  }
}
```
{: file="~/.claude/settings.json" }

I loaded these two rules with `--settings` and asked Claude to run these three commands in order inside one script.

```bash
npx prettier --version
cd src && npx prettier --version
npm exec -- prettier --version
```

All three were blocked with `Permission denied for Bash`, including the one that starts with `cd src &&`.

A blocked call doesn’t stop the script. The script used `.nothrow()`, so each blocked command returned exit code 1 with that error message, and the next line ran. As with the `find` failure earlier, the script has to check its own results.

With only the npx rule in place, Claude steered clear on its own. The first time, I didn’t say it was a test, and Claude refused to run any of the three commands. After I explained, it still judged `npm exec` a way around the rule and skipped it.

That was the model’s choice, not the rule. List equivalent commands in `deny` yourself.

## Why You Can’t Switch Back After Resuming With Code Mode Off

If you want to keep using Code Mode in a session, leave it on when you resume. The docs say Claude Code refuses to resume if you turn it off, but the changelog records a change in 2.1.339. I tried resuming my hook test session twice in 2.1.353.

**First resume.** I exited, set the variable to `0`, and resumed with `claude --continue`. Claude Code told me the session would switch to ordinary tools before the next reply and keep using them.

I asked another question. That request wrote 56,695 tokens to the cache, up from one or two thousand on the preceding requests. The tool descriptions had changed, so Claude Code had to cache much of the conversation again.

**Second resume.** I set the variable back to `1` and resumed the same session. This time, the startup message said it would keep using ordinary tools. To use Code Mode again, I had to start a new session.

## When I’d Turn On Code Mode

For a repo-wide count, I’d start a fresh session with the environment variable set. That kind of task only needs results sent back, and it saved 28% to 42% even at API prices. For a batch edit, Claude has to read the original text first, and the saving drops to 6%, so I wouldn’t bother.

These numbers have limits. I ran each case only three times, only with Opus 5.5, and only with built-in tools. I didn’t test MCP tools with large outputs, subagents, or background runs.

I’d leave it out of my user settings. The feature is experimental and could change or disappear, and the docs already lag behind the change to session resumption. Since auto mode reviews the script as a whole, I’d also use `deny` rules to block commands like npx that download packages.

Try the read-only count first. Check that `ip-restriction` comes out to 3.23 tests per 100 lines, then press `Ctrl+O` to see how Claude got there.

## FAQ

**Does Code Mode make Claude Code faster?**

Not in my two tasks. The read-only count averaged 33.1 seconds with Code Mode on and 27.9 with it off, and the cross-file edit took 62.6 and 61.5 seconds. What dropped was the number of main-conversation requests and the cumulative input tokens.

**How much does Code Mode save on cost?**

It depends on the task. Weighted by API pricing, input dropped 28% to 42% for the read-only count but only 6% for the cross-file edit. Most of the savings came from cache reads, which were already cheap.

**Does Code Mode cost extra or require signing up?**

No sign-up is needed. Per the docs, it works with a Claude subscription, a Console account, or a cloud provider such as Bedrock. It isn't available through a gateway, with apiKeyHelper set, or under an organization's HIPAA configuration.

**Can I use Code Mode in VS Code or the Desktop app?**

No. The docs say it supports only interactive claude in a terminal. The VS Code panel, the Desktop app, and cloud sessions are not supported.

**Can I turn on Code Mode for just one project?**

Not through project settings. Claude Code ignores this variable in project settings, so a cloned repo can't turn it on by itself. To turn it on for one session, put CLAUDE_CODE_EXPERIMENTAL_CODE_MODE=1 before the launch command.

**How do I check whether the current session uses Code Mode?**

The startup screen shows Code Mode (experimental) is on. When it isn't active, that line gives the reason, and /status shows the same reason.

## Further Reading

- [Claude Code /goal in Auto Mode: When Unattended Runs Stop](/posts/claude-code-auto-mode-goal/): what the classifier blocks and when it pauses.
- [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/): how to write a `PreToolUse` hook.
- [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/): which commands the sandbox covers.
- [Claude Code Agent Teams vs Subagents vs Dynamic Workflows](/posts/claude-code-subagents-agent-teams-workflows/): a subagent uses Code Mode only if its `tools` include `REPL`.
- [Claude Code docs: Code Mode](https://code.claude.com/docs/en/code-mode): the full requirements, limits, and permission details.
