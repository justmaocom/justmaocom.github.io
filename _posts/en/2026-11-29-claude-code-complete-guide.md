---
title: "Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees"
description: "AGENTS.md, hooks, the sandbox, plugins, and worktrees each cover one layer of Claude Code. Tested on 2.1.332: what each misses and where each setting goes."
date: 2026-11-29 14:00:00 +0800
categories: [AI, Software Development]
tags: [claude-code, coding-agent, workflow]
media_subpath: /assets/img/posts/claude-code-complete-guide/
image:
  path: cover.en.webp
  alt: "Set up Claude Code's rules, hooks, sandbox, plugins, and worktrees as layers, and know what each layer can stop."
mermaid: true
pin: true
---

In a new Git worktree, Claude couldn’t read my original CLAUDE.md. Yet when I asked Claude to create a file outside that working directory, the sandbox blocked the write. Neither CLAUDE.md nor the sandbox settings file, `settings.local.json`, had been copied because both were listed in `.gitignore`.

For installation and your first session, see the official [Quickstart](https://code.claude.com/docs/en/quickstart).

> Based on the official [Worktrees](https://code.claude.com/docs/en/worktrees), [Settings](https://code.claude.com/docs/en/settings), [Sandboxing](https://code.claude.com/docs/en/sandboxing), [Memory](https://code.claude.com/docs/en/memory), [Plugin components](https://code.claude.com/docs/en/plugins/components), and [CLI reference](https://code.claude.com/docs/en/cli-reference) docs as of 2026-11-29 (Taipei time). I tested with Claude Code 2.1.332 on macOS. Each linked post states the version it was checked against.
{: .prompt-info }

## What Each Feature Controls

Claude Code looked for CLAUDE.md in the new worktree but read `settings.local.json` from the main one. To find the right file to check, start with the feature that controls the behavior you expected.

I've written a guide to each of the five below. I'd suggest starting with the first three and adding plugins and worktrees as you need them.

| Feature | What it does | What it can't reach | Post |
| --- | --- | --- | --- |
| AGENTS.md | Gives Claude your project rules | Claude may read a rule and still skip it | [What Is AGENTS.md?](/posts/agents-md-project-rules-for-coding-agents/) |
| Hooks | Format code or run tests at specific points | A hook matching only Edit and Write misses changes made through Bash | [Claude Code Hooks](/posts/claude-code-hooks-automate-checks/) |
| Sandbox | The OS limits what Claude's commands can read, write, and reach | Built-in tools such as Read; hooks; MCP servers | [Claude Code Sandbox Setup](/posts/claude-code-sandbox-setup/) |
| Plugins | Install skills, hooks, MCP servers, and more in one go | The hooks and MCP servers they bring run outside the sandbox | [Claude Code Plugins](/posts/claude-code-plugin-safe-install/) |
| Worktrees | Give each session (one conversation) its own working directory | Gitignored files stay behind by default | [git worktree for AI Agents](/posts/git-worktree-parallel-ai-agents/) |

An MCP server is a program that connects Claude to an outside service. A gitignored file is one listed in `.gitignore`, so it stays out of version control.

With the sandbox enabled, follow a successful tool call through the diagram. PreToolUse hooks run before the tool starts and PostToolUse hooks run after it succeeds.

```mermaid
flowchart TD
  A[AGENTS.md rules] --> B[Claude picks next step]
  B --> C{"PreToolUse + permissions"}
  C -->|Block| X[Not run]
  C -->|Allow| D{Run a command?}
  D -->|Yes| E[Run in sandbox]
  D -->|No| F[Run per permissions]
  E --> G[PostToolUse hook]
  F --> G
  class X fail
```

A plugin can add hooks and MCP servers. Which copy of your code a test hook checks depends on how it finds the worktree.

## Put Rules in AGENTS.md and Must-Run Steps in Hooks

First check whether Claude can see AGENTS.md. By default, Claude Code skips it if the working directory or any parent directory contains CLAUDE.md or CLAUDE.local.md.

I put `@AGENTS.md` on the first line of CLAUDE.md to import it. See [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/).

Even if Claude reads “run the tests before you finish,” it can still skip that step. I keep naming and style preferences in AGENTS.md. I use hooks for formatting and tests that need to run every time.

![Claude may skip an AGENTS.md rule, while hooks run at set points such as PreToolUse, PostToolUse, and Stop, and failed tests go back to Claude](hook-timing.en.webp){: w="800" h="450" }

In [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/), I use a Stop hook (a hook that fires when Claude finishes a reply) to run the tests. If they fail, that hook sends the errors back to Claude so it can keep working.

## The Sandbox Wraps Commands, but Hooks and MCP Servers Run Outside It

Per the docs, the sandbox only covers commands run by the Bash, PowerShell, and Monitor tools, plus the programs those commands start. The tools and programs outside the sandbox fall into two groups.

| Outside the sandbox | What permissions apply? | What to check |
| --- | --- | --- |
| Built-in tools like Read, Edit, Write, and WebFetch | Claude Code’s permission rules | Add deny rules such as `Read(~/.ssh/**)` |
| Hooks, local MCP servers, plugin monitors and LSP servers | Your full user permissions | Read the commands before enabling them |

A monitor is a command that keeps running in the background. An LSP server is a background program that powers code navigation and error hints.

I treat every hook as a command I’m about to run in my own terminal, including hooks that come with plugins. I wouldn’t rely on a hook as a security boundary.

[Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/) shows how to enable the sandbox and restrict access to keys and tokens. It also shows what happened when I tested whether the Read tool could bypass the sandbox.

## Check What a Plugin Runs Before Installing It

Per the docs, a plugin can bundle several components into one extension. I group them by what they do.

- For Claude to read: skills, subagents (helpers Claude sends off on subtasks)
- Running their own programs: hooks, MCP servers, LSP servers, monitors

Everything in the second group runs outside the sandbox.

![A plugin brings two kinds of components: skills and subagents for Claude to read, and hooks, MCP servers, LSP servers, and monitors that run outside the sandbox with your full permissions](plugin-parts.en.webp){: w="800" h="450" }

Before installing a plugin, I always open `hooks/hooks.json` and `.mcp.json` to see which commands it runs and which services it starts. For the full checklist, see [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/).

claude-mem uses hooks to capture tool activity and saves your prompts as written in a local database by default. For the settings to change before you install or start it, see [claude-mem Install Guide: Privacy, Telemetry, Uninstall](/posts/claude-mem-install-privacy/).

When Claude starts acting oddly after I've added a few plugins and hooks, I first launch in safe mode:

```bash
claude --safe-mode
```

Per the docs, this mode skips customizations like CLAUDE.md, skills, plugins, hooks, and MCP servers, while organization-managed settings still apply.

I tried both modes in the same directory. Normal mode loaded my rules from `~/.claude/rules/` and my auto memory. Safe mode loaded neither.

If the problem disappears in safe mode, check your customizations. Switch back to normal mode and disable one plugin or hook at a time until you can tell which one caused it.

## Which Instructions and Sandbox Settings Does a Worktree Use?

The main worktree is the directory you originally cloned. When I created another worktree by hand, Git checked out the files committed at that revision. This site’s repo ignores CLAUDE.md, so the new directory had no copy.

```text
$ ls CLAUDE.md
ls: CLAUDE.md: No such file or directory
```

Claude Code can also open a worktree itself. From the repo root, run:

```bash
claude -w login-page
```

Per the docs, it creates the worktree in `.claude/worktrees/login-page/` on a new branch named `worktree-login-page`. The branch starts from the remote's default branch, usually `main`. To branch from where you are now instead, set `worktree.baseRef` to `"head"`.

To bring gitignored files along, put a `.worktreeinclude` in the repo root. It uses `.gitignore` syntax:

```text
.env
.env.local
```

If Git also ignores CLAUDE.md and you want Claude Code to copy it, add `CLAUDE.md` on its own line below `.env.local`. Per the docs, `.worktreeinclude` applies only to worktrees Claude Code creates, including those created with `claude -w` or for subagents.

### Testing Which Instructions Claude Read

I set up a few test repos, added all four files in the table to `.gitignore`, and enabled the sandbox in the main worktree’s `.claude/settings.local.json`.

CLAUDE.md and CLAUDE.local.md each held a different passphrase. I opened two kinds of worktree and asked `claude -p` for the passphrase in each; a correct answer means the file was read:

| Gitignored file in the main worktree | Worktree under `.claude/worktrees/` | Worktree opened by hand outside the repo |
| --- | --- | --- |
| `CLAUDE.md` | Not read; `claude -w` copies it only if `.worktreeinclude` lists it | Not read |
| `CLAUDE.local.md` | Not copied, but still read | Not read |
| `.claude/settings.local.json` | Not copied, sandbox still on | Not copied, sandbox still on |
| `.env` | `claude -w` copies it only if `.worktreeinclude` lists it | Missing |

In my tests, Claude read only the new worktree’s own CLAUDE.md. Even under `.claude/worktrees/`, it couldn’t give me the passphrase from the main worktree’s CLAUDE.md.

Once I listed CLAUDE.md in `.worktreeinclude` and opened a new worktree with `claude -w`, Claude got the passphrase right. I’d suggest committing a shared CLAUDE.md so each branch has its own copy. If you keep it out of Git as I do here, list it in `.worktreeinclude`.

The docs say a gitignored CLAUDE.local.md exists only in the worktree where you created it. In my tests, Claude could still give me its passphrase under `.claude/worktrees/` even though the file hadn’t been copied. Outside the repo, it couldn’t.

To have every worktree read your personal instructions reliably, I'd follow the docs: in CLAUDE.md, import a file from your home directory, such as `@~/.claude/my-project-instructions.md`. That only works if CLAUDE.md itself reaches the worktree: committed, or listed in `.worktreeinclude`.

### Testing Whether the Sandbox Blocked Writes

Per the docs, sessions in a worktree always use the main worktree's `settings.local.json`. So the sandbox you turned on in the `/sandbox` panel, and the commands you approved with "don't ask again", follow you into every worktree.

I tested only the sandbox. I asked Claude to create a file outside each working directory. Only the control repo, which had no sandbox settings, allowed the write.

```text
# Asked Claude to run: touch <file outside working dir> && echo created
# main worktree
touch: ../probe-main.txt: Operation not permitted
# worktree opened with claude -w
touch: ../../../probe-wt.txt: Operation not permitted
# worktree opened by hand outside the repo
touch: ../probe-sib.txt: Operation not permitted
# control: a repo with no sandbox settings
created
```

## Worktree Isolation Checks Paths, but the Sandbox Stops Writes

Per the docs, a session is isolated to its worktree in two cases: it started with `claude -w` without `--tmux`, or Claude entered a worktree mid-conversation. While isolated, Claude Code blocks these actions:

- Edit or Write on files in the main worktree
- Commands run in the main worktree
- Pointing git at the main worktree with `git -C`, `GIT_DIR`, and similar
- Commands where it can't tell which repo git will act on

These checks look only at paths and command text, not at which files a command actually writes. The docs give `cp` and shell redirection (using `>` to write output to a file) as examples. They can write straight into the main worktree without being blocked, so permission rules and the sandbox have to stop them.

Look at the second `touch` error. From `.claude/worktrees/<name>/`, the path `../../../probe-wt.txt` points three levels up, into the main worktree. The isolation check let `touch` run. The sandbox blocked the write.

![Running touch ../../../probe-wt.txt in a claude -w worktree: the isolation check only looks at paths and lets it through, the sandbox returns Operation not permitted, and the main worktree is not written](isolation-vs-sandbox.en.webp){: w="800" h="450" }

It works the other way too: the sandbox affects worktrees. As the sandbox post notes, `git worktree add` and `remove` fail inside the sandbox, so asking Claude to create a worktree with git doesn't work. In my tests, `claude -w` still created a worktree with the sandbox on in the main worktree.

So with the sandbox on, I start with `claude -w` or create worktrees myself in a terminal. Per the docs, `blockWritesOutsideWorkingDirectories` from the sandbox post also removes Claude's tools for entering and leaving worktrees, which leaves only those two ways.

### Which Code Does the Stop Hook Test After a Switch?

Per the docs, when Claude enters a worktree mid-conversation, `${CLAUDE_PROJECT_DIR}` in a hook still points to the main worktree.

That means the Stop hook in my hooks guide would test the main worktree’s code because it changes directories to `CLAUDE_PROJECT_DIR`. To test the code Claude just edited, have the hook change to the directory in its JSON input’s `cwd` field before running the tests.

## Which File Each Setting Goes In

I’d suggest keeping shared rules separate from personal settings. The last column shows which copy Claude Code uses in a worktree, based on the docs and my tests.

| File | What goes in it | Committed | In a worktree |
| --- | --- | --- | --- |
| `AGENTS.md` | Rules shared across tools | Yes | The worktree branch's copy |
| `CLAUDE.md` | `@AGENTS.md` on line one, then Claude-only rules | Yes | The worktree branch's copy |
| `CLAUDE.local.md` | Notes just for you | No | May not be read; import a home-directory file instead |
| `.claude/settings.json` | Team hooks and permission rules | Yes | The worktree branch's copy |
| `.claude/settings.local.json` | Your command approvals, `/sandbox` panel settings | No | Always the main worktree's copy |
| `.worktreeinclude` | Gitignored files to copy into worktrees | Yes | Used when Claude Code creates a worktree |
| `~/.claude/settings.json` | Defaults for all projects, such as the sandbox | Not in the repo | Applies as usual |

Which sandbox setting wins if you set it in several places? Per the docs, Claude Code gives these sources priority in descending order.

1. Managed settings
2. Files passed with `--settings`
3. `.claude/settings.local.json`
4. `.claude/settings.json`
5. `~/.claude/settings.json`

Project settings rank above user settings, so a repo's `.claude/settings.json` can override and loosen the sandbox you turned on at the user level. The sandbox post's fix is to save the sandbox settings to a separate file and pass it with `--settings`.

![Settings precedence from highest to lowest: managed settings, files passed with --settings, .claude/settings.local.json, .claude/settings.json, ~/.claude/settings.json; a repo's settings can loosen your user-level sandbox](settings-precedence.en.webp){: w="800" h="450" }

## Check the Hook’s Command and Working Directory

Before adding a hook or installing a plugin, read the commands it will run outside the sandbox with your permissions. For a Stop hook that runs tests, check the working directory too. After a mid-session switch, every test could pass on the wrong copy of your code.

## Which Guide Should You Read Next?

Each of the five features has its own post with the full setup:

- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/): Claude ignores your project rules, or you also use Codex.
- [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/): you keep reminding it to format and run tests.
- [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/): you worry it can read SSH keys or tokens.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): you want to install someone else's plugin.
- [git worktree for AI Agents: Run Two Agents in One Repo](/posts/git-worktree-parallel-ai-agents/): you want two AIs working separately in one repo.

If you haven't decided between Codex and Claude Code, start with the test results in [Codex vs Claude Code: Same Bug, Three Runs Each, Compared](/posts/claude-code-vs-codex-hands-on-comparison/).

To run several AIs at once, let one run unattended, or connect AI to the rest of your workflow, read these eight:

- [Claude Code Agent Teams vs Subagents vs Dynamic Workflows](/posts/claude-code-subagents-agent-teams-workflows/): you want Claude Code itself to split work across several agents.
- [Claude Code /goal in Auto Mode: When Unattended Runs Stop](/posts/claude-code-auto-mode-goal/): you want Claude Code to run on its own, then check that it really finished.
- [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/): you run several AIs in a terminal and want to see which one is waiting.
- [Herdr Desktop App: Manage AI Agents With Spaces and Tabs](/posts/herdr-app-desktop-manage-ai-agents/): you want a desktop app to manage AIs across repos.
- [agent-browser Tutorial: Let AI Test Its Own Web Pages](/posts/agent-browser-ai-test-web-pages/): you want AI to open a browser and check its own web changes.
- [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/): you want AI review on your PRs.
- [Claude Code /eval-builder Hands-On: 10 of 11 Bugs Caught](/posts/claude-code-eval-builder/): you want to know whether `/code-review` catches the bugs in your own repo.
- [Anthropic's AI-Native SDLC Playbook, With a Worked Example](/posts/ai-native-sdlc-playbook/): you want the whole AI development flow before choosing what to set up.

## Further Reading

- [Codex CLI Tutorial: Sandbox, Approvals, Rules, codex exec](/posts/codex-cli-complete-guide/): if you also use Codex, compare the two tools' sandboxes, approvals, and hooks.
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/): supply chain risks from plugins, skills, and MCP.
- [OWASP Agentic Top 10 Checklist: Audit Your AI Workflow](/posts/owasp-agentic-top-10-ai-workflow-checklist/): check your whole setup against ten risks.
