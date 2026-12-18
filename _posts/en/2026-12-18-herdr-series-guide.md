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
    answer: "No. The agents keep running on the herdr server, and running herdr again reconnects you. A server or computer restart ends those processes, so herdr restores the layout but can only resume conversations if you installed the integration beforehand."
  - question: "Do I need herdr's agent skill?"
    answer: "Not necessarily. Inside herdr, Claude Code opened panes without the skill after reading herdr --help. I still install it globally because in one test without it, Claude Code ran outside herdr and split a pane in my active session."
---

A search for herdr can turn up two tutorials because Herdr TUI and the desktop app are separate programs. According to the official FAQ, an agent you start in one won’t appear in the other. One post covers desktop and phone access, and the other four cover the TUI.

> herdr Series | Guide
>
> - Start from the beginning: [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/)
>
> The four posts on the terminal version use herdr [`0.9.5`](https://github.com/herdrdev/herdr/releases/tag/v0.9.5). On 2026-12-18 I confirmed it is still the latest release on GitHub. The desktop app post follows the official docs for herdr-app `v0.1.15`. The app has been updated since, so check the [official README](https://github.com/herdrdev/herdr-app) for current steps.
{: .prompt-info }

## What herdr Is

herdr lets you run several coding agents (AI tools that edit files and run commands on their own) in one place, and it shows which one has stopped to wait for you. The [herdrdev](https://github.com/herdrdev) organization on GitHub builds it. It is free and open source under the Apache 2.0 license.

According to the README, herdr manages the terminals where your agents run. It doesn’t wrap or replace the agents, so you can start Claude Code, Codex, or OpenCode as usual.

herdr.dev has two programs with similar names:

- **Herdr TUI**: the command is `herdr`, and the whole interface lives in your terminal. The source is at [herdrdev/herdr](https://github.com/herdrdev/herdr), and four posts here cover it.
- **Herdr desktop app**: the program is herdr-app. It has its own window, and herdr-core runs the agents in the background. The source is at [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app), and one post here covers it.

I suggest picking one so you only have one place to check for agents waiting on you. I use the TUI day to day.

## Who It's For, and Who It Isn't

I'd suggest Herdr TUI if you:

- Run several agents at once and often miss a request for permission to write a file.
- Want agents to keep running when you close your terminal or disconnect from SSH.
- Want Claude Code to open a terminal pane to run tests or ask another agent to review your changes.

I don't think you need it if:

- **You can switch easily between one or two agents.** I just use tmux with git worktree in that case.
- **You mainly want a built-in diff viewer.** Herdr TUI needs a third-party plugin, reviewr, to show code changes. I recommend reading its build script before installing it.

## What Each Post Covers

Pick the tutorial for the interface you want. If you’re still choosing a terminal tool, skip to the comparison.

![Five posts in four stages: get started, compare, add features, hand it to an agent](series-map.en.webp){: w="800" h="450" }

### herdr Tutorial: Run Multiple AI Agents in One Terminal

The terminal tutorial takes you from installation to reconnecting to a running session.

- Install with brew or mise.
- Give each Git worktree its own workspace and start an agent in a pane.
- Find the stuck agent from the sidebar.
- Detach and reconnect to the same session.

Watch for two things as you read. Notifications are off by default, so you won't get an alert when an agent stops. A prompt herdr hasn't seen before may also show as idle, so idle doesn't mean you can approve without looking.

→ [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/)

### Herdr Desktop App: Manage AI Agents With Spaces and Tabs

For phone access, start here. The mobile app connects to herdr-core over SSH and can’t see agents running in Herdr TUI.

Drawing on the official docs, I explain how spaces, tabs, and panes fit together and why agents keep running after you close the window. The app sends usage data by default. The post covers three ways to turn that off.

→ [Herdr Desktop App: Manage AI Agents With Spaces and Tabs](/posts/herdr-app-desktop-manage-ai-agents/)

### herdr vs Claude Squad vs Agent of Empires: Hands-On Test

I ran Claude Code in each tool to answer three questions.

- Can I tell when an agent needs permission to write a file?
- Can I resume the conversation after the background processes stop?
- If I delete a session, does my branch survive?

When Claude Code asked to write a file, herdr showed a red dot. Claude Squad showed the same green dot I saw when the task was done. After I installed its hook, Agent of Empires showed `Waiting`, but the status bar disappeared in narrow windows.

When I deleted a Claude Squad session, it also deleted the branch it had created. To resume a conversation after restarting the herdr server, I had to install the Claude Code integration beforehand.

→ [herdr vs Claude Squad vs Agent of Empires: Hands-On Test](/posts/herdr-vs-claude-squad/)

### herdr Plugins Tested: Read reviewr's Build Script First

When I created a worktree in herdr, reviewr opened next to the agent. I commented on the diff and pressed `s` to paste the comment into Claude Code’s input box. I still had to press `Enter` to submit it.

The install preview showed a single build command, `bash herdr/install.sh`. Once I agreed, the script downloaded an 11.8 MB binary and created a link in `~/.local/bin` that survived uninstallation. The post ends with what I check before installing a third-party plugin.

→ [herdr Plugins Tested: Read reviewr's Build Script First](/posts/herdr-plugins/)

### herdr Agent Skill Tested: Did It Stop Outside herdr?

Does Claude Code need the official skill to open panes, run tests, and wait for Codex to finish a review? Inside herdr, it did all three without the skill after reading `herdr --help`.

Outside herdr, I ran each setup once. Without the skill, Claude Code split a pane in my everyday session. With the skill, it stopped and told me it was outside herdr.

That’s why I install the skill globally.

→ [herdr Agent Skill Tested: Did It Stop Outside herdr?](/posts/herdr-agent-skill/)

## Where to Start

```mermaid
flowchart LR
  A{Which interface?} -->|Desktop or phone| D[Desktop app tutorial]
  A -->|Still deciding| C[Tool comparison]
  A -->|Terminal| B{What’s your goal?}
  B -->|Setup or recovery| T[herdr tutorial]
  B -->|Review changes| P[Plugin test]
  B -->|Automate panes| S[Agent skill test]
```

Jump straight to the section you need.

- [Can I approve a request when the sidebar says idle?](/posts/herdr-run-multiple-ai-agents/#idle-is-not-approval)
- [How do I reconnect after closing my terminal or losing SSH?](/posts/herdr-run-multiple-ai-agents/#step-6-detach-then-come-back)
- [What should I install before a restart to resume my Claude Code conversation?](/posts/herdr-run-multiple-ai-agents/#step-4-start-an-agent-in-each-pane)
- [How do I check on agents from my phone?](/posts/herdr-app-desktop-manage-ai-agents/#check-in-from-your-phone)
- [How do I turn off telemetry in the desktop app?](/posts/herdr-app-desktop-manage-ai-agents/#telemetry-is-on-by-default-three-ways-to-turn-it-off)
- [What stays on disk after I uninstall reviewr?](/posts/herdr-plugins/#after-uninstall-the-links-and-the-install-folder-remain)

If you still can’t decide, start with the herdr tutorial. Run two agents, leave Claude Code waiting for permission to write a file, and look for the red dot in the sidebar.

## FAQ

**Is herdr free?**

Yes. Herdr TUI and the desktop app are both free and open source under the Apache 2.0 license.

**Can I use Herdr TUI and the desktop app together?**

You can install both on the same machine, but they don't share agents. An agent started in one doesn't show up in the other.

**Which coding agents does herdr support?**

Per the official docs, it supports Claude Code, Codex, Cursor Agent CLI, GitHub Copilot CLI, OpenCode, and more. The full list is on the Agents page of the docs.

**If I close my terminal, do the agents in herdr stop?**

No. The agents keep running on the herdr server, and running `herdr` again reconnects you. A server or computer restart ends those processes, so herdr restores the layout but can only resume conversations if you installed the integration beforehand.

**Do I need herdr's agent skill?**

Not necessarily. Inside herdr, Claude Code opened panes without the skill after reading `herdr --help`. I still install it globally because in one test without it, Claude Code ran outside herdr and split a pane in my active session.

## Further Reading

- [git worktree for AI Agents: Run Two Agents in One Repo](/posts/git-worktree-parallel-ai-agents/): give each agent its own working directory.
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): how to set up the Claude Code you run in each pane.
- [Claude Code Agent Teams vs Subagents vs Dynamic Workflows](/posts/claude-code-subagents-agent-teams-workflows/): four ways to let Claude Code split work without extra panes.
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/): what to check before you install a plugin, skill, or hook.
- Official sources: [herdr.dev](https://herdr.dev/), [herdr 0.9.5 docs](https://herdr.dev/tui/docs/0.9.5/), [herdrdev/herdr](https://github.com/herdrdev/herdr), [herdrdev/herdr-app](https://github.com/herdrdev/herdr-app).
