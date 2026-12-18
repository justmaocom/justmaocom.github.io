---
title: "herdr Series Guide: Five Posts and Where to Start"
description: "herdr runs many coding agents side by side in your terminal. This guide sums up five posts, from setup to plugins and the agent skill, and where to start."
date: 2026-12-18 09:00:00 +0800
categories: [AI, Software Development]
tags: [coding-agent, workflow, claude-code, codex, herdr]
media_subpath: /assets/img/posts/herdr-series-guide/
image:
  path: cover.en.webp
  alt: "No need to read the five posts in order: start with the terminal or desktop app, then pick the comparison, plugins, or the agent skill."
mermaid: true
faq:
  - question: "Is herdr free?"
    answer: "Yes. Herdr TUI and the desktop app are both free and open source under the Apache 2.0 license."
  - question: "Can I use Herdr TUI and the desktop app together?"
    answer: "You can install both on the same machine, but they don't share agents. An agent started in one doesn't show up in the other."
  - question: "Which coding agents does herdr support?"
    answer: "Per the official docs, it supports Claude Code, Codex, Cursor Agent CLI, GitHub Copilot CLI, OpenCode, and more. The full list is on the Agents page of the docs."
  - question: "If I close my terminal, do the agents in herdr stop?"
    answer: "No. The agents keep running in the background server, and running herdr again brings you back. When the server or the machine restarts, the original processes end. herdr restores the layout, and you need the integration to resume the original conversation."
  - question: "Do I need herdr's agent skill?"
    answer: "Not necessarily. Inside herdr, Claude Code drove panes without it after reading herdr --help. I still install it globally, because in one run outside herdr, Claude Code without the skill touched the session I was using."
---

Maybe you searched for herdr, landed on one post, and only then found four more here, one of them about a different program. I wrote these five posts over time and never numbered them. Each answers one question you run into with herdr, and this guide sums them up and suggests where to start.

> herdr Series | Guide
>
> - Start from the beginning: [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/)
>
> The four posts on the terminal version use herdr [`0.9.5`](https://github.com/herdrdev/herdr/releases/tag/v0.9.5). On 2026-12-18 I confirmed it is still the latest release on GitHub. The desktop app post follows the official docs for herdr-app `v0.1.15`. The app has been updated since, so check the [official README](https://github.com/herdrdev/herdr-app) for current steps.
{: .prompt-info }

## What herdr Is

herdr lets you run several coding agents (AI tools that edit files and run commands on their own) in one place, and it shows which one has stopped to wait for you. The [herdrdev](https://github.com/herdrdev) organization on GitHub builds it. It is free and open source under the Apache 2.0 license.

Per the README, herdr doesn't wrap or replace your agents; it owns the terminals they run in. So Claude Code, Codex, OpenCode, or whatever agent you already use goes straight in.

herdr.dev has two programs with similar names:

- **Herdr TUI**: the command is `herdr`, and the whole interface lives in your terminal. The source is at [herdrdev/herdr](https://github.com/herdrdev/herdr), and four posts here cover it.
- **Herdr desktop app**: the program is herdr-app. It has its own window, and herdr-core runs the agents in the background. The source is at [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app), and one post here covers it.

Per the official FAQ, an agent started in one doesn't show up in the other. So I suggest you pick one as your main tool. I use the TUI day to day.

## Who It's For, and Who It Isn't

Based on the tests and views in the five posts, I'd suggest herdr if:

- You run two or more agents at once and keep missing the one waiting for your approval. In the comparison post, when Claude Code stopped at a permission prompt, herdr showed a red dot and Claude Squad showed a green one.
- You often step away or work over SSH, and you want agents to keep running after you close the screen.
- You want Claude Code to open its own panes for tests, or to hand a review to another agent.

I don't think you need it if:

- **You run one or two agents and switching is easy**: I just use tmux with git worktree then.
- **You mostly want a diff view inside the tool**: herdr has no diff of its own. The third-party plugin reviewr adds one, but you should read its build script before you install it.

## The Five Posts in Order of Use: Start, Then Compare and Extend

Read one of the two getting-started posts, depending on whether you want the terminal or a desktop window. The other three posts all test the terminal version.

![Five posts in four stages: get started, compare, add features, hand it to an agent](series-map.en.webp){: w="800" h="450" }
_Pick one of the two getting-started posts. The other three all build on the terminal version._

### herdr Tutorial: Run Multiple AI Agents in One Terminal

Start here if you're new to the terminal version. It walks you through one full round:

- Install with brew or mise.
- Open a workspace for each worktree and start an agent in a pane.
- Find the stuck agent from the sidebar.
- Detach, then come back.

Watch for two things as you read. Notifications are off by default, so you won't get an alert when an agent stops. A prompt herdr hasn't seen before may also show as idle, so idle doesn't mean you can approve without looking.

→ [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/)

### Herdr Desktop App: Manage AI Agents With Spaces and Tabs

Read this one if you want a desktop window for your agents, or want to check them from your phone. It explains how spaces, tabs, and panes nest, and why agents keep running in herdr-core after you close the window.

This post is based on the official docs. One thing to know first: the app's usage telemetry is on by default, and the post lists three ways to turn it off.

→ [Herdr Desktop App: Manage AI Agents With Spaces and Tabs](/posts/herdr-app-desktop-manage-ai-agents/)

### herdr vs Claude Squad vs Agent of Empires: Hands-On Test

Read this one if you're still choosing a tool, or want to know what herdr lacks. I tested three tools with Claude Code on three questions:

- Does it flag the agent waiting for your approval?
- After the background processes stop, can you resume the original conversation?
- When you delete a session, does your branch survive?

Claude Squad showed a green dot while the agent waited for approval, so it looked finished. Deleting a session also deleted the branch it had created. herdr flagged the waiting agent, but it has no built-in diff, and resuming a conversation needs its integration first.

→ [herdr vs Claude Squad vs Agent of Empires: Hands-On Test](/posts/herdr-vs-claude-squad/)

### herdr Plugins Tested: Read reviewr's Build Script First

Read this one if you want to review an agent's changes inside herdr. When you create a worktree, reviewr opens next to the agent on its own. You comment on the diff and press `s` to send it back to Claude Code.

But the install preview shows the build as one line, and that line downloaded an 11.8 MB binary and linked it into `~/.local/bin`. The link was still there after uninstall. The post ends with what I check before installing a third-party plugin.

→ [herdr Plugins Tested: Read reviewr's Build Script First](/posts/herdr-plugins/)

### herdr Agent Skill Tested: Did It Stop Outside herdr?

Read this one if you want Claude Code to open panes, run tests, and wait for another agent on its own. I compared runs with and without the official skill. Inside herdr, Claude Code without the skill managed it all after reading `herdr --help`.

The difference showed up outside herdr. Without the skill, Claude Code split a pane in the session I use every day. With the skill, it stopped and said it wasn't inside herdr. That's why I install the skill globally.

→ [herdr Agent Skill Tested: Did It Stop Outside herdr?](/posts/herdr-agent-skill/)

## Where to Start for Your Situation

You don't have to read all five in order. If you haven't used herdr, first decide between the terminal and a desktop window. If you already use it, pick by what you want to add.

```mermaid
flowchart LR
  A{Used herdr yet?} -->|No| B{How to use it?}
  B -->|In the terminal| T[herdr tutorial]
  B -->|Desktop window| D[Desktop app post]
  B -->|Still choosing| C[Comparison post]
  A -->|Yes| E{What to add?}
  E -->|Review agent diffs| P[Plugin test]
  E -->|Agent opens panes| S[Agent skill test]
```

If you're stuck on one detail, go straight to these sections:

- The sidebar says idle and you're not sure you can approve: "Idle is not approval" in the [herdr tutorial](/posts/herdr-run-multiple-ai-agents/).
- You want agents to keep running after you close the terminal or lose SSH: "Step 6: Detach, then come back" in the [herdr tutorial](/posts/herdr-run-multiple-ai-agents/).
- You want to resume a Claude Code conversation after a restart: install the integration in "Step 4" of the [herdr tutorial](/posts/herdr-run-multiple-ai-agents/).
- You don't want the desktop app to send usage data: "Telemetry is on by default: three ways to turn it off" in the [desktop app post](/posts/herdr-app-desktop-manage-ai-agents/).
- You already installed reviewr: "After uninstall, the links and the install folder remain" in the [plugin test](/posts/herdr-plugins/).

If you still can't decide, start with the herdr tutorial. Once it's installed, open two agents, leave one at a permission prompt, and check whether the sidebar shows a red dot.

## FAQ

**Is herdr free?**

Yes. Herdr TUI and the desktop app are both free and open source under the Apache 2.0 license.

**Can I use Herdr TUI and the desktop app together?**

You can install both on the same machine, but they don't share agents. An agent started in one doesn't show up in the other.

**Which coding agents does herdr support?**

Per the official docs, it supports Claude Code, Codex, Cursor Agent CLI, GitHub Copilot CLI, OpenCode, and more. The full list is on the Agents page of the docs.

**If I close my terminal, do the agents in herdr stop?**

No. The agents keep running in the background server, and running `herdr` again brings you back. When the server or the machine restarts, the original processes end. herdr restores the layout, and you need the integration to resume the original conversation.

**Do I need herdr's agent skill?**

Not necessarily. Inside herdr, Claude Code drove panes without it after reading `herdr --help`. I still install it globally, because in one run outside herdr, Claude Code without the skill touched the session I was using.

## Further Reading

- [git worktree for AI Agents: Run Two Agents in One Repo](/posts/git-worktree-parallel-ai-agents/): give each agent its own working directory.
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): how to set up the Claude Code you run in each pane.
- [Claude Code Agent Teams vs Subagents vs Dynamic Workflows](/posts/claude-code-subagents-agent-teams-workflows/): four ways to let Claude Code split work without extra panes.
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/): what to check before you install a plugin, skill, or hook.
- Official sources: [herdr.dev](https://herdr.dev/), [herdr 0.9.5 docs](https://herdr.dev/tui/docs/0.9.5/), [herdrdev/herdr](https://github.com/herdrdev/herdr), [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app).
