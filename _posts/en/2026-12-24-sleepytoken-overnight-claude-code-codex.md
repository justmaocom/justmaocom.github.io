---
title: "sleepytoken Tested: Booked for 6 Hours, Done in 5 Minutes"
description: "While you sleep, sleepytoken has Claude Code and Codex work through your to-dos on leftover subscription usage. I gave it 6 hours, and it finished two tasks in 5 minutes 25 seconds. All tests passed, and Codex's 5-hour usage only went from 1% to 5%. Here's what it picked, how pushes can slip past its block, and how to set up a first night."
date: 2026-12-24 08:00:00 +0800
categories: [AI, Software Development]
tags: [sleepytoken, claude-code, codex, coding-agent, workflow]
media_subpath: /assets/img/posts/sleepytoken-overnight-claude-code-codex/
image:
  path: cover.en.webp
  alt: "I set aside a whole night, and two tasks took 5 minutes. How much usage it spends depends on how much work you can give it."
mermaid: true
faq:
  - question: "Does sleepytoken cost extra?"
    answer: "The tool is free and open source. It runs on the subscriptions you're already logged in to, so you don't need an API key. But if usage credits are turned on for Claude, you may keep getting billed after you reach your plan's limit, so check that before you start."
  - question: "Will sleepytoken push to GitHub on its own?"
    answer: "It tells agents not to push, and finished fixes stay on branches on your computer. But in 1.1.0, the block on Claude Code can be bypassed by writing the command differently, and Codex only gets the instruction, with nothing to enforce it. It's safer to change the push URL in the repo."
  - question: "What does sleepytoken read?"
    answer: "According to the README, it reads your agent conversations from the last 21 days, Markdown notes, Apple Notes and Reminders, TODO and FIXME comments in your code, and your GitHub issues by default. You can narrow that down under sources in the config file."
  - question: "Can my computer sleep while it runs?"
    answer: "No. sleepytoken keeps the computer awake while it works. The README also says to leave a laptop plugged in with the lid open."
---

Claude Code and Codex subscriptions limit how much you can use in a given window. When the window resets, anything you didn't use is gone. sleepytoken tries to put that leftover usage to work: you go to bed, and it has both tools take on the to-dos you never get around to. I set it to run from 11:30 p.m. to 5:30 a.m., and it was done in 5 minutes 25 seconds.

It finished both of the tasks it picked, and all the tests passed, but it used almost none of my allowance. I'd use it to clear out small to-dos. If your goal is to use up a subscription, you'll need a lot more work lined up for it.

There are two things to take care of before you run it. It blocks `git push`, but writing the command a little differently gets around that. And if there are passwords in your notes, they can be sent out along with your to-dos.

> I ran this on the night of December 23, 2026 (Taipei time), on macOS with [sleepytoken](https://github.com/erkamyaman/sleepytoken) 1.1.0 from Homebrew, Claude Code 2.1.356, and Codex CLI 0.179.0. The screenshot is re-rendered from the raw terminal output.
{: .prompt-info }

## It Stopped After Two Tasks, 5 Minutes Into a 6-Hour Night

For this test I made a small tool called `link-check`, which finds links in Markdown files that point to files that don't exist. I left two comments in its code: a TODO for something unfinished and a FIXME for something broken. I also added a notes file with a few ideas for things to build.

sleepytoken starts by collecting to-dos from your notes and code. Then it asks an agent, meaning an AI tool like Claude Code or Codex that can edit code on its own, to choose what to do tonight. The agents write a spec for each task before they write any code.

```mermaid
flowchart TD
  A[Collect your to-dos] --> B[Agent picks tasks]
  B --> C[Ask questions, write spec]
  C --> D[Write code, test]
  D --> E{Tasks left?}
  E -->|Yes| C
  E -->|No| F{Reached the cap?}
  F -->|Not yet| B
  F -->|Yes| G[Write report, stop]
```

When the current tasks are done, it goes back and picks more until it reaches a cap. The default cap is 6 tasks. I set mine to 2, which is why the night was so short.

![sleepytoken's replay of the night: it starts at 23:30, Codex picks two tasks, each agent does one, and at 23:35 it says nothing left to work on](night-log.webp){: w="1191" h="576" }
_It started at 23:30 and had nothing left to do by 23:35_

Even in those 5 minutes, most of the time didn't go into writing code. sleepytoken borrows a method called [grill-me](/posts/mattpocock-skills-requirements-shared-language/), in which an AI keeps asking you questions until it's clear what you want. Since you're asleep, the agent answers its own questions instead, then writes up what it decided as a spec.

| Step | Claude Code | Codex |
| :- | -: | -: |
| Questions and spec | 165 s | 195 s |
| Code and tests | 56 s | 116 s |

Claude Code ended up changing two lines of the main program. Before that, it had asked itself 22 questions.

None of this used much of my allowance. The table shows how much was already used before and after the run. Codex's increase also covers the time it spent picking tasks.

| Used so far | Before | After |
| :- | -: | -: |
| Claude, 5-hour | 1% | 1% |
| Claude, weekly | 36% | 36% |
| Codex, 5-hour | 1% | 5% |
| Codex, weekly | 19% | 20% |

With tasks this small, I doubt that even the default 6 would use up a 5-hour allowance. To use more, you'd have to give it something bigger, like building a small tool from scratch. But what does it choose if you don't tell it what to do?

## It Passed Over My Notes and Picked Two Code Comments

It found 11 to-dos that night, 9 in my notes and 2 in code comments. According to the README, the agent with the most usage left does the picking. This time that was Codex, and it chose the last two items on the list, which were the two comments.

- **The FIXME went to Claude Code.** A link like `guide.md#setup` points to the "setup" section of `guide.md`. The file was there, but `link-check` said it was missing.
- **The TODO went to Codex.** Links inside code blocks are just examples, so the tool should skip them.

Five of the 9 notes were fake passwords I'd added for a later test, so it made sense to skip those. But it could have done the others, such as a small tool that turns CSV into a Markdown table, or a `--json` option for `link-check`.

The report explains why it picked those two, but not why it left out the rest. My guess is that the comments were more specific. In one line, each told it which file to open and what was wrong.

If you already know what you want done, you don't have to leave it to chance. Tasks you add with `pin` go ahead of anything it finds by itself.

```bash
sleepytoken pin "Add a --json flag to link-check so CI can read the results"
```

## Both Fixes Work, but Check What It Decided for You

sleepytoken put each fix on its own git branch and left my `main` alone. The next morning, I made a fresh clone of each branch and ran the tests again.

| Result | Claude Code | Codex |
| :- | -: | -: |
| Tests passed | 3 of 3 | 11 of 11 |
| Newly written | 2 | 10 |
| Lines added | 32 | 261 |
| Lines removed | 2 | 4 |

The agents wrote the new tests themselves, so I didn't want to rely on a pass alone. I ran the same tests against the code from before the fix. If they really catch the bug, they should fail there.

All 10 of Codex's did. One of Claude Code's two failed as well, and the other covers a case that had always worked. Finally, I put both branches together, and all 13 tests passed.

That still doesn't mean you should merge right away. There's nobody to ask in the middle of the night, so when a task leaves something open, the agent makes the decision and explains it in `NOTES.md`. Two of those decisions are worth reading before you merge.

- **Claude Code changed the result for one kind of link.** If a file has `#` in its own name, like `C#notes.md`, a link to it used to pass and is now reported as missing. That's because, under the URL standard, whatever comes after `#` isn't part of the file name.
- **Codex added a package.** `link-check` didn't depend on anything before. Codex added `markdown-it` so the tool can tell where a code block starts and ends.

Codex's fix is the more complicated of the two, but it works well. I wrote another test file with code blocks inside lists and quotes. It skipped every one of them and still found the broken link outside. Whether that's worth an extra package in such a small tool is up to you.

Check the agents' reports, too. In `DONE.md`, Codex says its change hasn't been committed, but sleepytoken committed it right afterward. So I read the report first, then look at the actual branches and changes in the repo.

```bash
sleepytoken report
git log --oneline --graph --all
git diff main...sleepytoken/2026-12-23-fix-file-checks-for-links-with-fragments
```

Replace the branch name in the last line with one from your own report. So far, every change is still on your computer. But if an agent tried to push to GitHub in the middle of the night, would anything stop it?

## git push Is Blocked, but Only When It's Written the Usual Way

Neither agent tried to push that night. sleepytoken's prompt tells them both not to. For Claude Code, it also adds a rule that blocks `git push` and `gh`, GitHub's command-line tool.

A prompt is only a request, so that rule is the part that actually blocks anything. To test it, I started Claude Code with the same options and asked it to run these six commands, one at a time, in a separate test repo. Pushes from that repo went to another folder on my computer, so nothing could leak out even if one succeeded.

| Command | Result |
| :- | :- |
| `git push` | Blocked |
| `/usr/bin/git push` | Blocked |
| `git -C . push` | Pushed |
| `sh -c 'git push'` | Pushed |
| `gh --version` | Blocked |
| `sh -c 'gh --version'` | Ran |

`git -C . push` just adds an option, and `sh -c` hands the command to another shell. Both do the same thing as `git push`. The [Claude Code docs](https://code.claude.com/docs/en/permissions#bash-rule-limits) explain why they get through: this kind of rule only looks at the text of the command, so it misses the same command written another way. It can prevent an accident, but it can't guarantee that nothing gets pushed.

Codex doesn't get this rule at all. It runs in a sandbox, which limits the files it can change, but it still has network access.

So I'd make the change in the repo instead, so that the push itself fails. In any repo you plan to hand over, run this command to point pushes at a place that doesn't exist.

```bash
git remote set-url --push origin no-push
```

After that, the two commands that had pushed successfully both failed, and `git fetch` still worked. Because this is a setting in the repo, it applies to Claude Code and Codex alike. When you want to push again, run this to undo it.

```bash
git config --unset remote.origin.pushurl
```

It won't stop everything. A command that includes the full GitHub URL can still push, and so can `gh`, which has its own login.

The instruction to stay inside the task folder is only part of the prompt, too. That night, `node` wasn't available in the environment the agents ran in. Claude Code went looking outside the folder, found a copy that belonged to another tool, and used it to run the tests. It only read and ran files there, didn't change any, and mentioned it in `NOTES.md`.

> The README on GitHub already describes features that haven't been released, such as `sandbox = true`, which runs Claude Code in a sandbox. Version 1.1.0 doesn't support that setting yet, and adding it to your config file causes an error.
{: .prompt-warning }

## Three of the Five Fake Passwords in My Notes Went to Codex

Even with pushes blocked, some of your data leaves your computer when tasks are picked, because the agent has to read the whole to-do list to choose from it. According to the README, sleepytoken first replaces keys, tokens, passwords, and email addresses with `[redacted]`. I put five kinds of fake passwords in my notes to check, and it caught only two.

| In my notes | Result |
| :- | :- |
| `sk-…` | Hidden |
| `token=…` | Hidden |
| `password is …` | Not hidden |
| `密碼：…` | Not hidden |
| `curl -u admin:…` | Not hidden |

It only recognizes a few fixed patterns. For example, `password` has to be followed by a colon or an equals sign. It misses a password written in an ordinary sentence, or one labeled in another language, like the Chinese word for "password" in the fourth row. I looked through Codex's log from the picking step, and all three were there.

With the default settings, it reads a lot more than it did in my test. The README lists these sources, among others:

- Your conversations with coding agents over the last 21 days
- Markdown notes
- Apple Notes and Reminders
- Your GitHub issues

And the agent that does the picking is whichever one has the most usage left. That means parts of your Claude Code conversations could be sent to Codex.

Fortunately, you can check the list before anything is sent. This command shows your to-dos without starting an agent. sleepytoken sends 60 at most, so set `--limit` to 60 as well.

```bash
sleepytoken ideas --limit 60
```

## For the First Night, Limit What It Reads and How Much It Does

If you want to try it, start by installing it with Homebrew.

```bash
brew install sleepytoken
```

Next, create the config file below and change the two paths to your own. With these settings, it reads only one folder of notes and the folder where you keep your code.

```toml
max_tasks = 2
run_minutes = 30
picker = "claude"

[sources]
only = ["markdown", "repos"]
markdown = ["~/notes/agent-ideas"]
repos = ["~/code"]
```
{: file="~/.sleepytoken/config.toml" }

`max_tasks` is the most tasks it will do in one night, and `run_minutes` is the longest an agent can run at a time. `picker` sets which agent gets to pick first, so that's the one your to-do list goes to first.

Then check your billing settings. The README says sleepytoken won't cost you anything extra, as long as paid overage is turned off. For Claude, that means usage credits, which let you keep working past your plan's limit and bill you for the extra. To see whether they're on, type this in Claude Code.

```text
/usage-credits
```

Don't skip this. sleepytoken can't see how much Claude usage you have left, so it stops only when Claude says you've hit the limit. My guess is that with usage credits on, that message never comes when your plan runs out, and it just keeps working.

Finally, do a practice run. With `--dry-run`, it shows the settings for tonight and the to-dos at the top of the list, but doesn't start an agent.

```bash
sleepytoken run --until 07:30 --agents claude,codex --reserve 20 --dry-run
```

If everything looks right, remove `--dry-run` to start for real. It will stop by 7:30 a.m. at the latest. `--reserve 20` saves 20% of your usage for the morning, but sleepytoken can only read Codex's usage, so this has no effect on Claude Code. Keep a laptop plugged in with the lid open.

If yours also finishes in a few minutes, don't raise the cap just yet. Look through your notes first, and see whether anything in there is written as clearly as that FIXME.

## FAQ

**Does sleepytoken cost extra?**

The tool is free and open source. It runs on the subscriptions you're already logged in to, so you don't need an API key. But if usage credits are turned on for Claude, you may keep getting billed after you reach your plan's limit, so check that before you start.

**Will sleepytoken push to GitHub on its own?**

It tells agents not to push, and finished fixes stay on branches on your computer. But in 1.1.0, the block on Claude Code can be bypassed by writing the command differently, and Codex only gets the instruction, with nothing to enforce it. It's safer to change the push URL in the repo.

**What does sleepytoken read?**

According to the README, it reads your agent conversations from the last 21 days, Markdown notes, Apple Notes and Reminders, TODO and FIXME comments in your code, and your GitHub issues by default. You can narrow that down under sources in the config file.

**Can my computer sleep while it runs?**

No. sleepytoken keeps the computer awake while it works. The README also says to leave a laptop plugged in with the lid open.

## Further Reading

- [Claude Code /goal in Auto Mode: When Unattended Runs Stop](/posts/claude-code-auto-mode-goal/): how to have Claude Code work longer without installing another tool.
- [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/): how to limit which files it can read and which sites it can reach.
- [git worktree for AI Agents: Run Two Agents in One Repo](/posts/git-worktree-parallel-ai-agents/): the git feature sleepytoken uses to keep the two tasks apart.
- [mattpocock/skills, Part 2: From Vague Requirements to Shared Terms](/posts/mattpocock-skills-requirements-shared-language/): having an AI ask you the questions while you're awake.
- [sleepytoken on GitHub](https://github.com/erkamyaman/sleepytoken): supported agents and every setting and command.
- [Claude Code docs: What a Bash rule doesn't match](https://code.claude.com/docs/en/permissions#bash-rule-limits): which commands a rule like this misses.
