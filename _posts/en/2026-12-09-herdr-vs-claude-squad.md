---
title: "herdr vs Claude Squad vs Agent of Empires: Hands-On Test"
description: "I tested herdr, Claude Squad, and Agent of Empires with Claude Code: which flags an agent awaiting approval, resumes after a restart, or deletes your branch."
date: 2026-12-09 10:00:00 +0800
categories: [AI, Software Development]
tags: [coding-agent, workflow, git, claude-code, herdr, comparison]
media_subpath: /assets/img/posts/herdr-vs-claude-squad/
image:
  path: cover.en.webp
  alt: "Running several AI agents? Pick a manager by three things: whether it shows who is waiting, resumes after a restart, and keeps your branch."
mermaid: true
---

When you run several coding agents (AI tools that edit files and run commands) at once, the one you're most likely to miss is the agent waiting for your approval. I stopped Claude Code at a file-write prompt: herdr showed a red dot and Agent of Empires (AoE) showed `Waiting`. Claude Squad showed a green dot, the same one it shows when a task is done.

I tested all three on the same Mac with Claude Code. As a baseline, I ran the same steps with plain tmux, which keeps terminal programs running in the background, and Git worktrees (extra working directories of the same repo).

> herdr Series
>
> - Previous: [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/)
> - Next: [herdr Plugins Tested: Read reviewr's Build Script First](/posts/herdr-plugins/)
> - Series guide: [Five Posts and Where to Start](/posts/herdr-series-guide/)
>
> I ran the tests on macOS on December 9, 2026, with Claude Code 2.1.340. I installed herdr TUI 0.9.5, Claude Squad 1.0.20, AoE 1.26.0 (1.27.0 was already out on GitHub), and tmux 3.8 through Homebrew.
>
> The screenshots are real; I only replaced the project folder path with `~/code`.
{: .prompt-info }

## Where they differ: status, resume, and delete

| | herdr | Claude<br>Squad | AoE |
| --- | --- | --- | --- |
| Worktree | Manual | Always | Opt-in |
| Approval | Red dot | Green dot | Waiting |
| Resume | With hook | No | Yes |
| Diff | No | Yes | Yes |
| Branch | Kept | Deleted | Kept |

Worktree says whether a new session creates one for you, and Resume says whether the conversation comes back after every background process stops. Diff means you can see the file changes without leaving the tool.

herdr resumes only if you install its Claude Code integration first. Claude Squad can't resume and starts a new conversation.

AoE resumed after I let it install its hooks. A hook is a command Claude Code runs when a particular event occurs.

## Install all three with Homebrew

```bash
brew install herdr
brew install claude-squad
brew install aoe
```

- **herdr** manages its own terminals and comes as a single binary.
- **Claude Squad** installs as `claude-squad`, and its README suggests making a symlink named `cs`. [Codex Security](/posts/codex-security-cs-scan-repo/) has a `cs` command of its own, so if you use both, I'd suggest sticking with `claude-squad`.
- **AoE** pulls in tmux, `libgit2`, and `openssl@4`. The first run has six setup steps, including a prompt for anonymous usage data that defaults to off. According to the README, `aoe serve` opens a dashboard where you can check on agents from a browser.

Unlike herdr, Claude Squad and AoE run each agent in a tmux session, so it keeps running in the background.

All three work with agents other than Claude Code: in Claude Squad, `-p` sets the program to launch, and `aoe agents` lists the ones AoE supports.

## Worktrees: always in Claude Squad, opt-in in AoE

I give each agent its own worktree so two agents won't edit the same copy of a file. The three tools differ in when they create one and where it goes.

- **herdr** leaves worktree creation to you. Run the command below or press `prefix+shift+g`. By default, the worktree goes under `~/.herdr/worktrees/<repo>/<branch>`.
- **Claude Squad** creates a worktree under `~/.claude-squad/worktrees/` when you press `n` and enter a name. The new branch starts with your system username, as in `alice/login-page`. To change that prefix, edit `branch_prefix` in `~/.claude-squad/config.json`.
- **AoE** leaves `Worktree` unchecked in the new session dialog that `n` opens. Check it, and AoE creates `<repo>-worktrees/<branch>` next to the repo.

![AoE's new session dialog with Worktree unchecked](aoe-new-session.webp){: w="819" h="592" }

In herdr, run this from the repo to create a worktree.

```bash
herdr worktree create --branch login-page
```

## At the approval prompt, Claude Squad looks done

I asked Claude Code to create a file. I noted what each tool showed at the write prompt and again after Claude Code wrote the file.

| Tool | At the prompt | After |
| --- | --- | --- |
| herdr | `blocked` | `done` |
| Claude Squad | `Ready` | `Ready` |
| AoE | `Waiting` | `Idle` |

- **herdr** caught the write prompt without its integration and showed a red dot in the sidebar.
- **Claude Squad** showed the same green dot at the prompt and after the task. I had to open `Preview` to see whether Claude Code wanted a reply.
- **AoE** showed `Waiting` above the preview after I installed its Claude Code hooks. The status sits in an info bar that disappears when the window is too narrow.

![herdr shows a red dot in the sidebar while Claude Code waits for permission to write a file](herdr-blocked.webp){: w="999" h="650" }

![Claude Squad shows green dots for login-page, which needs approval, and docs-update, which has finished](claude-squad-ready.webp){: w="999" h="670" }

![AoE shows Waiting above the preview while Claude Code waits for file-write approval](aoe-waiting.webp){: w="1143" h="670" }

herdr and AoE each missed a different prompt. When Claude Code asked to switch to auto mode, herdr showed `idle`. When it asked whether to enable the project's MCP server, AoE showed `Idle`.

The [herdr Agents docs](https://herdr.dev/tui/docs/0.9.5/agents/) say prompts herdr doesn't recognize can show up as `idle`. Whichever tool you use, check the terminal before you assume an idle agent is ready for a new task.

## All three leave the trust prompt to you

On first launch in the test repo, Claude Code asked whether to trust the folder and preselected `No, exit`. In my tests, none of the three tools answered for me.

- **herdr** lit up red and marked the session `blocked`.
- **Claude Squad** showed its usual green `Ready` dot, which looks the same as a finished task. I ran this one in a repo with a `.mcp.json` file (the project's MCP server settings).
- **AoE** first opened its own `Repository Trust` dialog in that same repo and listed the servers from `.mcp.json`. Whether I picked `Trust & Use` or `Skip`, Claude Code still asked whether to trust the folder, and AoE showed `Waiting`.

For what Claude Code loads after you trust a folder, see [Claude Code and Codex: What Runs in an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/).

## herdr and AoE add hooks to Claude Code's settings

In my tests, herdr used a hook to record the conversation ID, and AoE used hooks to report status. Both updated `~/.claude/settings.json` when I installed their hooks, while Claude Squad left that file alone.

You install herdr's Claude Code integration yourself.

```bash
herdr integration install claude
```

The installer puts `herdr-agent-state.sh` in `~/.claude/hooks/` and adds a `SessionStart` hook. When Claude Code starts in a herdr pane (a split in the terminal), the script gives herdr the conversation ID so it can reopen that conversation later.

AoE opens an `Agent Hooks` dialog the first time you create an agent session. It lists the file it will change and the events it will add hooks for. The dialog also says the hooks only run for sessions that AoE starts.

After I clicked `Accept`, AoE added hooks for eight events, including `PreToolUse`, `Notification`, and `Stop`. It writes the status reports under `/tmp/aoe-hooks-<uid>/`.

Claude Code runs hook commands on its own, so the same caution applies as with third-party plugins. That's why I'd suggest checking which settings a tool will change before you install its hooks. See [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/).

## After the background processes stop, AoE resumes and Claude Squad starts over

Closing the interface leaves the agents running in all three tools. To simulate a reboot, I asked Claude Code to remember a code word, then stopped each tool's background service or tmux session. I reopened the tool and asked Claude Code for the word.

| Tool | Knew the word |
| --- | --- |
| herdr without integration | No |
| herdr with integration | Yes |
| Claude Squad | No |
| AoE with hooks | Yes |

- **herdr** restored my workspaces and terminal layout after I ran `herdr server stop` and reopened it. With the integration installed, herdr ran `claude --resume <session ID>` in the pane and picked up the conversation, and without it the pane came back without Claude Code. The [herdr Session state docs](https://herdr.dev/tui/docs/0.9.5/session-state/) list what survives an actual reboot.
- **Claude Squad** showed `Paused` after I stopped its tmux session and reopened the tool. According to a [comment in its source](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/session/instance.go#L249-L251), that's because the tmux session is gone while the worktree and branch remain. Pressing `r` created a new tmux session, but Claude Code started a fresh conversation.
- **AoE** resumed even after I stopped its background service and tmux and cleared `/tmp/aoe-hooks-<uid>/`. When I reopened it, AoE rebuilt the session and Claude Code picked up where it left off.

## Claude Squad and AoE have built-in diffs

- **Claude Squad** shows file changes in the `Diff` tab and line counts in the session list. Pressing `c` commits the changes, pauses the session, and removes the worktree. It also copies the branch name to your clipboard, replacing whatever you had copied.
- **AoE** opens a diff view when you press `D`. Changed files are on the left, and the diff against the base branch is on the right.
- **herdr** has no built-in diff or commit action. I open another pane in the same workspace and use Git there. The third-party reviewr plugin adds a diff view; see [my herdr plugin test](/posts/herdr-plugins/) for what to check before you install it.

## Deleting a Claude Squad session also deletes the branch it created

| Tool | Worktree | Branch |
| --- | --- | --- |
| herdr | Deleted | Kept |
| Claude Squad | Deleted | Deleted |
| AoE | To trash | Kept |

- **herdr** refuses to remove a worktree with uncommitted changes unless you add `--force` to `herdr worktree remove`.
- **Claude Squad** only asks `Kill session '<name>'?` when you press `D`. Press `y`, and it force-removes the worktree and deletes the branch it created for the session. Its [cleanup code](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/session/git/worktree_ops.go#L115-L139) runs `git worktree remove -f` and `git branch -D`, and only branches that existed before the session survive.
- **AoE** moves the session to the trash when you press `d`, and locks its worktree in `<repo>-worktrees/.aoe-trash/`. The branch and any uncommitted files stay, and pressing `z` in the trash restores the session. When you delete permanently, `Delete worktree` starts checked and `Delete branch` doesn't.

![Claude Squad's confirmation after pressing D asks whether to kill login-page](claude-squad-kill.webp){: w="567" h="299" }

![AoE's permanent deletion dialog with Delete worktree checked and Delete branch unchecked](aoe-delete.webp){: w="594" h="377" }

I tried committing with `c` and then deleting the Claude Squad session with `D`. Afterward, no branch pointed to that commit.

A branch is just a name that points to a commit. Deleting it removes one way to find the commit, but the commit itself stays, so you can recover it until Git prunes it.

Run `git fsck --lost-found` in the repo and look for a `dangling commit`, which is a commit no branch points to. Then replace `<commit>` in `git branch rescue <commit>` with its SHA, and a new branch named `rescue` will point to it.

```bash
git fsck --lost-found
git branch rescue <commit>
```

If you press `D` before committing, the changes in the worktree were never in a commit, so this won't bring them back. Preventing the loss is easier: I'd suggest committing and then creating another branch at that commit before you press `D`. In my test, I made `keep` with the command below, and it still pointed to the same commit after `D` deleted Claude Squad's branch.

```bash
git branch keep <claude-squad-branch>
```

## Plain tmux resumes, but can't show who's waiting

You can get halfway without any of these tools. From the repo, create a worktree and launch Claude Code in a tmux session. Attach to the session when you want to see what the agent is doing.

```bash
git worktree add -b login-page ../demo-app-login-page
tmux new-session -d -s login-page -c ../demo-app-login-page claude
tmux attach -t login-page
```

Once the tmux session is gone, run the command below from the original worktree to pick up the latest conversation from that directory. Claude Code still knew the code word when I asked. The [Claude Code CLI reference](https://code.claude.com/docs/en/cli-reference) explains the flag.

```bash
claude --continue
```

What's missing is status. To find the agent that needs a reply, you check the sessions one at a time.

## How I'd choose

```mermaid
flowchart TD
  A{Manual management enough?} -->|Yes| T["tmux + worktree"]
  A -->|No| B{Which feature matters most?}
  B -->|Spot waiting agents| H[herdr]
  B -->|Resume conversations| R{Can you install hooks?}
  R -->|Yes| H
  R -->|No| T
  B -->|Restore deleted sessions| E[AoE]
  B -->|Built-in diff| C{Can you install hooks?}
  C -->|Yes| E
  C -->|No| S[Claude Squad]
```

I use herdr day to day because it flags the agent waiting on me without any hooks. When I'm running one or two agents and can keep up by switching sessions, I stick with tmux. With Claude Squad, I'd keep any commit I care about on a separate branch before pressing `D`.

## Further reading

- [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/)
- [Herdr Desktop App: Manage AI Agents With Spaces and Tabs](/posts/herdr-app-desktop-manage-ai-agents/)
- [git worktree for AI Agents: Run Two Agents in One Repo](/posts/git-worktree-parallel-ai-agents/)
- [Claude Code Agent Teams vs Subagents vs Dynamic Workflows](/posts/claude-code-subagents-agent-teams-workflows/)
- See the [herdr 0.9.5 docs](https://herdr.dev/tui/docs/0.9.5/), the [Claude Squad README (v1.0.20)](https://github.com/smtg-ai/claude-squad/blob/v1.0.20/README.md), and the [AoE README (v1.26.0)](https://github.com/agent-of-empires/agent-of-empires/blob/v1.26.0/README.md).
