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
---

I have written a tutorial each for AGENTS.md, hooks, the sandbox, plugins, and worktrees. Put them in one project, though, and the problems show up between them: Claude may skip a rule, the sandbox doesn't cover hooks, and a plugin brings in new hooks. This post puts the five side by side: what each one does, what it can't reach, and which file each setting belongs in.

It is for people who already have Claude Code installed and have used it a few times. For installing and first launch, see the official [Quickstart](https://code.claude.com/docs/en/quickstart).

> Based on the official [Worktrees](https://code.claude.com/docs/en/worktrees), [Settings](https://code.claude.com/docs/en/settings), [Sandboxing](https://code.claude.com/docs/en/sandboxing), [Memory](https://code.claude.com/docs/en/memory), [Plugin components](https://code.claude.com/docs/en/plugins/components), and [CLI reference](https://code.claude.com/docs/en/cli-reference) docs as of 2026-11-29 (Taipei time). I tested with Claude Code 2.1.332 on macOS. Each linked post states the version it was checked against.
{: .prompt-info }

## Five features, five layers

Start with one table of who does what. I'd suggest setting them up in this order: daily-use layers first, add-when-needed layers last.

| Feature | What it does | What it can't reach | Post |
| --- | --- | --- | --- |
| AGENTS.md | Gives Claude your project rules | Claude may read a rule and still skip it | [What Is AGENTS.md?](/posts/agents-md-project-rules-for-coding-agents/) |
| hooks | Runs commands at fixed points, such as formatting or tests | Matches tool names only, so edits made through Bash don't trigger it | [Claude Code Hooks](/posts/claude-code-hooks-automate-checks/) |
| Sandbox | The OS limits what Claude's commands can read, write, and reach | Built-in tools like Read, hooks, MCP servers | [Claude Code Sandbox Setup](/posts/claude-code-sandbox-setup/) |
| Plugins | Install skills, hooks, MCP servers, and more in one go | The hooks and MCP servers they bring run outside the sandbox | [Claude Code Plugins](/posts/claude-code-plugin-safe-install/) |
| Worktrees | Give each session (one conversation) its own working directory | Gitignored files don't come along | [git worktree for AI Agents](/posts/git-worktree-parallel-ai-agents/) |

An MCP server is a program that connects Claude to an outside service. A gitignored file is one listed in `.gitignore`, so it stays out of version control.

Each time Claude acts, the first three layers apply in order:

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
```

Plugins add hooks and MCP servers to this picture. Worktrees decide which folder all of it happens in. The sections below cover the seams between the features.

## Put rules in AGENTS.md, and must-run steps in hooks

AGENTS.md is guidance Claude reads. A hook is a command that runs when its moment comes. So I split them like this: things Claude can occasionally forget, like naming and style, go in AGENTS.md; things that must happen every time, like formatting and tests, become hooks.

Even if AGENTS.md says "run the tests before you finish," Claude can still skip it. As a Stop hook, the tests run every time Claude ends a reply, and failures go back to Claude to keep fixing. See [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/).

There is one trap when wiring up AGENTS.md: by default, Claude Code skips AGENTS.md if any CLAUDE file exists. I put `@AGENTS.md` on the first line of CLAUDE.md to pull it in. Details are in [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/).

## The sandbox wraps commands; hooks and MCP servers run outside it

Per the docs, the sandbox only covers commands run by the Bash, PowerShell, and Monitor tools, plus the programs those commands start. Everything else falls into two groups, each with its own fix:

| Outside the sandbox | Governed by | Fix |
| --- | --- | --- |
| Built-in tools like Read, Edit, Write, and WebFetch | Permission rules | Add deny rules such as `Read(~/.ssh/**)` |
| Hooks, local MCP servers, plugin monitors and LSP servers | Nothing; they run with your full permissions | Read the command before you add it to settings |

A monitor is a command that keeps running in the background. An LSP server is a background program that powers code navigation and error hints.

The hooks post says hooks are not a security boundary. The sandbox post says the sandbox doesn't cover hooks. My takeaway: treat every hook, whether you wrote it or a plugin brought it, as a command you typed into your own terminal.

For turning on the sandbox, blocking keys and tokens, and my test of the Read tool bypassing it, see [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/).

## Plugins bring in hooks and MCP servers all at once

A plugin is a packaged extension. Per the docs on plugin components, one plugin can bring several kinds of components. I sort them into two groups:

- For Claude to read: skills, subagents (helpers Claude sends off on subtasks)
- Running their own programs: hooks, MCP servers, LSP servers, monitors

The second group all runs outside the sandbox.

So installing a plugin adds unread code to the second row of the table in the previous section. Before I install one, I always open `hooks/hooks.json` and `.mcp.json`. For a full checklist, see [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/).

When Claude starts acting oddly after a few plugins and hooks, I first launch in safe mode:

```bash
claude --safe-mode
```

Per the docs, this mode skips customizations like CLAUDE.md, skills, plugins, hooks, and MCP servers, while admin-managed settings still apply. I ran both modes in the same folder: normal mode loaded my `~/.claude/rules/` files and auto memory, and safe mode loaded neither. If the problem goes away in safe mode, it is in your customizations, so turn them back on one at a time to find it.

## Worktrees split the files, but personal settings may not follow

A worktree is another working directory for the same repo, holding only committed files. The folder you cloned originally is the main worktree. This site lists CLAUDE.md in `.gitignore`, so a worktree I open by hand doesn't have it:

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

The docs say it applies to worktrees Claude Code creates itself, such as `claude -w` and subagent worktrees.

I made a few test repos that gitignore CLAUDE.md, CLAUDE.local.md, `.env`, and `.claude/settings.local.json`. The sandbox was on in `settings.local.json`.

The two instructions files each held a different passphrase. I opened two kinds of worktree and asked `claude -p` for the passphrase in each; a correct answer means the file was read:

| Gitignored file in the main worktree | Worktree under `.claude/worktrees/` | Worktree opened by hand outside the repo |
| --- | --- | --- |
| `CLAUDE.md` | Not read; `claude -w` copies it only if `.worktreeinclude` lists it | Not read |
| `CLAUDE.local.md` | Not copied, but still read | Not read |
| `.claude/settings.local.json` | Not copied, sandbox still on | Not copied, sandbox still on |
| `.env` | `claude -w` copies it only if `.worktreeinclude` lists it | Missing |

The CLAUDE.md row matters most. What I saw: even a worktree under `.claude/worktrees/` doesn't read the main worktree's CLAUDE.md, only its own copy.

If CLAUDE.md is committed, both copies match and nothing changes. If you gitignore it like this site does, sessions in a worktree don't see your project rules. I tested listing CLAUDE.md in `.worktreeinclude`, and `claude -w` worktrees then read it; I'd suggest doing that, or just committing it.

The CLAUDE.local.md result differs a bit from the docs. The docs say a gitignored CLAUDE.local.md only exists in the worktree where you created it. I found it was read under `.claude/worktrees/` but not outside the repo.

For every worktree to read it reliably, I'd follow the docs and import a file from your home directory in CLAUDE.md, such as `@~/.claude/my-project-instructions.md`. That only works if CLAUDE.md itself reaches the worktree: committed, or listed in `.worktreeinclude`.

Per the docs, sessions in a worktree always use the main worktree's `settings.local.json`. So the sandbox you turned on in the `/sandbox` panel, and the commands you approved with "don't ask again", follow you into every worktree. I tested the sandbox part:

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

## Worktree isolation checks paths; the sandbox stops writes

Per the docs, a session is isolated to its worktree in two cases: it started with `claude -w` without `--tmux`, or Claude entered a worktree mid-conversation. While isolated, Claude Code blocks these actions:

- Edit or Write on files in the main worktree
- Commands run in the main worktree
- Pointing git at the main worktree with `git -C`, `GIT_DIR`, and similar
- Commands where it can't tell which repo git will act on

These checks look only at paths and command text, not at which files a command actually writes. The docs give `cp` and shell redirection (using `>` to write output to a file) as examples. They can write straight into the main worktree without being blocked, so permission rules and the sandbox have to stop them.

The test in the previous section shows this. A `claude -w` worktree lives in `.claude/worktrees/<name>/`, so `../../../probe-wt.txt` is the main worktree. The isolation check let that `touch` run, and the sandbox is what blocked it.

It works the other way too: the sandbox affects worktrees. As the sandbox post notes, `git worktree add` and `remove` fail inside the sandbox. In my tests, `claude -w` still created a worktree with the sandbox on in the main worktree.

So with the sandbox on, I start with `claude -w` or create worktrees myself in a terminal. Per the docs, `blockWritesOutsideWorkingDirectories` from the sandbox post also removes Claude's tools for entering and leaving worktrees, which leaves only those two ways.

Hooks need care with paths, too. Per the docs, after Claude enters a worktree mid-conversation, `${CLAUDE_PROJECT_DIR}` in hooks still points to the main worktree, and the worktree path comes from the `cwd` field in the hook's input JSON. Going by that, the Stop hook in the hooks post, which uses `CLAUDE_PROJECT_DIR` to run tests, would test the main worktree's code in that case.

## Which file each setting goes in

Putting the sections together, here is where I'd suggest each thing goes. A committed file in a worktree is that branch's copy. For uncommitted files, the results come from the tests and docs in the last two sections:

| File | What goes in it | Committed | In a worktree |
| --- | --- | --- | --- |
| `AGENTS.md` | Rules shared across tools | Yes | The worktree branch's copy |
| `CLAUDE.md` | `@AGENTS.md` on line one, then Claude-only rules | Yes | The worktree branch's copy |
| `CLAUDE.local.md` | Notes just for you | No | May not be read; import a home-directory file instead |
| `.claude/settings.json` | Team hooks and permission rules | Yes | The worktree branch's copy |
| `.claude/settings.local.json` | Your command approvals, `/sandbox` panel settings | No | Always the main worktree's copy |
| `.worktreeinclude` | Gitignored files to copy into worktrees | Yes | Used when Claude Code creates a worktree |
| `~/.claude/settings.json` | Defaults for all projects, such as the sandbox | Not in the repo | Applies the same |

These settings files have a precedence order. Per the docs, from highest to lowest:

1. Managed settings
2. Files passed with `--settings`
3. `.claude/settings.local.json`
4. `.claude/settings.json`
5. `~/.claude/settings.json`

So repo settings can loosen the sandbox you turned on at the user level. The sandbox post's fix is to save the sandbox settings to a separate file and pass it with `--settings`.

## Pick a post by where you're stuck

| Your situation | Read first |
| --- | --- |
| Claude ignores your project rules, or you also use Codex | [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/) |
| You keep reminding it to format and run tests | [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/) |
| You worry it can read SSH keys or tokens | [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/) |
| You want to install someone else's plugin | [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/) |
| You want two AIs working separately in one repo | [git worktree for AI Agents: Run Two Agents in One Repo](/posts/git-worktree-parallel-ai-agents/) |
| You run several AIs in a terminal and want to see which one is waiting | [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/) |
| You want a desktop app to manage AIs across repos | [Herdr Desktop App: Manage AI Agents With Spaces and Tabs](/posts/herdr-app-desktop-manage-ai-agents/) |
| You want AI to open a browser and check its own web changes | [agent-browser Tutorial: Let AI Test Its Own Web Pages](/posts/agent-browser-ai-test-web-pages/) |
| You want AI review on your PRs | [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/) |
| You want the whole AI development flow before choosing what to set up | [Anthropic's AI-Native SDLC Playbook, With a Worked Example](/posts/ai-native-sdlc-playbook/) |

## Conclusion

If you remember one thing: hooks, MCP servers, and plugin code all run outside the sandbox with your full permissions. Before you add a hook or install a plugin, read the commands it runs.

## Further reading

- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/): supply chain risks from plugins, skills, and MCP.
- [OWASP Agentic Top 10 Checklist: Audit Your AI Workflow](/posts/owasp-agentic-top-10-ai-workflow-checklist/): check your whole setup against ten risks.
