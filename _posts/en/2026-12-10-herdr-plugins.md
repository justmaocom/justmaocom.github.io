---
title: "herdr Plugins Tested: Read reviewr's Build Script First"
description: "I tested herdr plugins with reviewr, a diff pane for Claude Code. Its one-line build links an 11.8 MB binary into ~/.local/bin. Here is what to check first."
date: 2026-12-10 14:00:00 +0800
categories: [AI, Software Development]
tags: [coding-agent, workflow, claude-code, herdr, code-review, supply-chain-security]
media_subpath: /assets/img/posts/herdr-plugins/
image:
  path: cover.en.webp
  alt: "herdr's install preview shows a plugin's build as one line, so read the script first and delete leftover links after uninstall."
mermaid: true
---

herdr's install preview for reviewr, a plugin that shows an agent's file changes in a side pane, lists the build as one line: `bash herdr/install.sh`. After I answered `y`, that line downloaded an 11.8 MB binary and linked it into `~/.local/bin`. The terminal printed two lines and said nothing about the download or the link. After I uninstalled the plugin, the link was still there.

reviewr adds the diff view that my [earlier comparison](/posts/herdr-vs-claude-squad/) said herdr lacks: a view of what changed in each file, without leaving the tool. The agent edits a file, you comment on the diff, and `s` sends your comments to the agent's input box. Before you install it, though, read the build script the preview doesn't expand.

> herdr Series
>
> - Previous: [herdr vs Claude Squad vs Agent of Empires: Hands-On Test](/posts/herdr-vs-claude-squad/)
> - Next: [herdr Agent Skill Tested: Did It Stop Outside herdr?](/posts/herdr-agent-skill/)
> - Series guide: [Five Posts and Where to Start](/posts/herdr-series-guide/)
>
> I tested on macOS on December 10, 2026, with herdr 0.9.5, reviewr 0.52.2 (commit `bb71050`), and Claude Code 2.1.341. For herdr-auto-title 0.26.1, I ran the install up to the preview and answered `n`.
>
> The screenshots are rendered from captured terminal text and colors, so fonts and colors may differ from your terminal. I removed the subscription plan name from the Claude Code header. Pasted output shows the home folder as `~`.
{: .prompt-info }

## Plugins run as you, and herdr neither reviews nor sandboxes them

A herdr plugin is a folder with a `herdr-plugin.toml` file, usually a GitHub repo. That manifest (the plugin's config file) declares which commands run and when. In the table below, the server is the herdr program that runs in the background.

| Block | Runs when |
| --- | --- |
| `build` | You install |
| `startup` | A server starts |
| `events` | An event fires |
| `actions` | You trigger one |
| `panes` | A pane opens |
| `link_handlers` | You Ctrl-click a link |

Per the [official docs](https://herdr.dev/tui/docs/0.9.5/plugins/), these commands run as your user, inherit your environment, and can call the full herdr CLI. herdr validates the manifest, but it doesn't review plugin code or run it in a sandbox (an isolated environment that limits which files a program can touch). One install applies to every herdr session you run.

## Nobody reviews herdr's plugin marketplace

[herdr.dev/plugins](https://herdr.dev/plugins/) lists public repos tagged with the `herdr-plugin` GitHub topic, if their default branch has a manifest herdr can parse. Per the [Marketplace docs](https://herdr.dev/tui/docs/0.9.5/marketplace/), the index refreshes every 30 minutes and nobody reviews it. Forks and archived repos are excluded.

The stars, language, and last-push time on each card come from GitHub. None of them tell you which commands the plugin runs. For that, you need the install preview.

## The install preview lists every command but doesn't expand scripts

`herdr plugin install` accepts GitHub `owner/repo` shorthand only. I pinned the install to one commit with `--ref`:

```bash
herdr plugin install persiyanov/herdr-reviewr --ref bb71050caa5d3a0b1a414527783eb7a772447f9f
```

In an interactive terminal, herdr fetches the repo, reads the manifest, and shows a preview before it asks you to confirm.

![reviewr's install preview lists 3 actions, 2 events, 1 pane, and the build commands](install-preview.webp){: w="962" h="552" }

The top half of the preview counts each block, and the bottom half lists each command. `startup commands: 0` means reviewr won't run on its own when a server starts.

I answered `n` first to see what a refusal leaves behind. `herdr plugin list` still printed `No plugins installed.`, and nothing new appeared in `~/.local/bin`. herdr left only an empty lock file in `~/.config/herdr/plugins/.locks/`.

The problem is the build line. It says only `bash herdr/install.sh`, so you have to read the script in the repo to see what it does.

## reviewr's build downloads an 11.8 MB binary and links it into ~/.local/bin

I read [install.sh](https://github.com/persiyanov/herdr-reviewr/blob/bb71050caa5d3a0b1a414527783eb7a772447f9f/herdr/install.sh) at that commit. It reads the version from the manifest, then downloads a prebuilt binary and its `.sha256` checksum (a hash for verifying the file) from the GitHub Release with the same version. After checking the hash, it puts the binary in the plugin's `bin/` and links `herdr-reviewr` into two places:

- `~/.local/state/herdr/plugins/persiyanov.reviewr/bin/`
- `~/.local/bin/`, only if that folder already exists

The README's Layouts section mentions both paths, so you can start `herdr-reviewr` from a herdr layout.

After I answered `y`, the terminal printed only this:

```text
Installed persiyanov.reviewr from persiyanov/herdr-reviewr.
Config: ~/.config/herdr/plugins/config/persiyanov.reviewr
```

I downloaded the v0.52.2 macOS arm64 archive myself, and its binary has the same SHA-256 as the installed one. To compare them yourself:

```bash
gh release download v0.52.2 -R persiyanov/herdr-reviewr -p 'herdr-reviewr-aarch64-apple-darwin.tar.gz'
tar -xzf herdr-reviewr-aarch64-apple-darwin.tar.gz
shasum -a 256 herdr-reviewr ~/.local/state/herdr/plugins/persiyanov.reviewr/bin/herdr-reviewr
```

The `v0.52.2` tag points at `bb71050`, the commit I pinned. But the binary is a prebuilt download, not something compiled from source on your machine.

So I think that after you read the script, you are still trusting the file on the release. `--ref` pins the manifest and the script, while the binary is whatever the release holds when you download it.

The checksum only proves the download wasn't corrupted. It can't prove the release itself wasn't changed: the checksum sits in the same release as the binary, so whoever replaces the binary can replace the checksum too.

After the install, `herdr plugin list` shows `@bb71050…` after the source. Per the docs, `herdr plugin update` refetches the ref recorded at install, so with a commit pin, the manifest and script stay on that commit. reviewr's README suggests updating by uninstalling and installing again.

## reviewr opens beside the agent when you create a worktree

Next, I created a worktree (a second working folder for the same repo) in a test repo:

```bash
herdr worktree create --branch try-reviewr
```

herdr opened a new workspace, and reviewr appeared on the right by itself. The manifest's `worktree.created` event triggered it, and it showed `no diff` because nothing had changed yet.

![After the worktree is created, reviewr opens on the right of the new workspace](auto-open.webp){: w="1370" h="372" }

Per the README, reviewr's config file is `~/.config/herdr/plugins/config/persiyanov.reviewr/config.toml`. Set `auto_open = false` there to stop it from opening by itself. To open or close it yourself, trigger an action from the CLI:

```bash
herdr plugin action invoke toggle --plugin persiyanov.reviewr
```

With reviewr open, this command closed it. When I ran it again with `open` in place of `toggle`, reviewr came back.

## Comment on the diff, and s sends it to Claude Code

I asked Claude Code in the left pane to add `sub(a, b)` to `calc.py`. When it finished, reviewr's `Changes` tab listed the 4 new lines. Then I left a comment:

1. Press `Tab` to move to the diff.
2. Press `v`, then `j` to select the lines.
3. Press `c`, type the comment, and press `Enter` to save it.
4. Press `s` to send.

![reviewr holds a saved, unsent comment on lines 5 to 6 of calc.py](comment.webp){: w="1370" h="527" }

After `s`, the comment was pasted into Claude Code's input box as `[Pasted text #1 +5 lines]`. Claude Code didn't submit it on its own. I pressed `Enter`, and Claude Code received this:

```text
Worktree: ~/.herdr/worktrees/plugin-demo/try-reviewr

calc.py:5-6
+def sub(a, b):
+    return a - b
Add a docstring and a test for sub.
```

Claude Code added the docstring and a new `test_calc.py`. I then pressed `t` for the `last turn` scope. reviewr listed only this turn's changes, without the `sub` from the first turn.

![The last turn scope lists only this turn's docstring and test_calc.py](last-turn.webp){: w="615" h="331" }

## The log records events and actions, not the build

To see which commands a plugin ran:

```bash
herdr plugin log list --plugin persiyanov.reviewr
```

Right after the install, this log was empty, so it can't tell you what the build did. After my test it had three entries: `auto-open` from the event, and the `toggle` and `open` I triggered. Each entry records the command, exit code, start and finish times, stdout, and stderr.

## After uninstall, the links and the install folder remain

```bash
herdr plugin uninstall persiyanov.reviewr
```

It printed `Uninstalled persiyanov.reviewr.`, and `herdr plugin list` went back to `No plugins installed.` But these were all still there:

- The `~/.local/bin/herdr-reviewr` link, still pointing at the binary in the install folder.
- The link in `~/.local/state/herdr/plugins/persiyanov.reviewr/`.
- The install folder under `~/.config/herdr/plugins/github-installations/`.
- The config folder `~/.config/herdr/plugins/config/persiyanov.reviewr/`.

Per the docs, uninstall keeps the install folder so running plugins can finish. herdr removes it at a later install, update, or server start, once every herdr server that used it has exited. The herdr server I use every day still held a lock on the folder, so it was still there when I finished.

herdr keeps config and state folders on purpose, so a reinstall reuses them.

reviewr's script created the two links, and herdr's uninstall doesn't touch them. So once the install folder is removed, `~/.local/bin/herdr-reviewr` will point at a missing file. To remove everything, delete these three yourself:

```bash
rm ~/.local/bin/herdr-reviewr
rm -r ~/.local/state/herdr/plugins/persiyanov.reviewr
rm -r ~/.config/herdr/plugins/config/persiyanov.reviewr
```

## Plugins with startup commands run every time a server starts

reviewr runs only when an event fires or you trigger it. herdr-auto-title is different. Its preview has two startup lines, one for macOS and Linux and one for Windows.

![herdr-auto-title's install preview lists 2 startup commands](auto-title-preview.webp){: w="962" h="482" }

Per the docs, startup commands run on every server start, after the session is restored, and they should be one-shot setup commands that exit. auto-title's [manifest comment](https://github.com/kryptamine/herdr-auto-title/blob/32bd1b8c571b97e73287eb3c341823cfc6a826df/herdr-plugin.toml) says the process it starts keeps itself running.

Its build also differs from reviewr's. Per its [install.sh](https://github.com/kryptamine/herdr-auto-title/blob/32bd1b8c571b97e73287eb3c341823cfc6a826df/scripts/install.sh), it downloads the prebuilt binary only when the checkout is the release commit. So if you pin `--ref` to any other commit, it builds that commit's source with Go 1.27 or newer.

The id on the first line, `herdr.auto-title`, comes from the manifest, and it doesn't have to start with the repo owner's name. The real origin is on the `source` line: this plugin lives at `kryptamine/herdr-auto-title` on GitHub, yet its id starts with `herdr`. So to see where a plugin comes from, read `source`, not the id.

## What I check before installing a third-party herdr plugin

```mermaid
flowchart TD
  P[Answer n at preview] --> S{Startup or events?}
  S -->|Yes| R[Check what auto-runs]
  S -->|No| B[Read build script]
  R --> B
  B --> Q{Understand it?}
  Q -->|Yes| I["Install with --ref"]
  Q -->|No| N[Skip it]
  class I pass
  class N fail
```

Startup commands and events run without you pressing a key, yet the build is a single line in the preview. Those are the places worth a few extra minutes. If you already installed reviewr, check `~/.local/bin` for `herdr-reviewr`, and delete it when you uninstall.

## Further reading

- [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/)
- [herdr vs Claude Squad vs Agent of Empires: Hands-On Test](/posts/herdr-vs-claude-squad/)
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/)
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/)
- [git worktree for AI Agents: Run Two Agents in One Repo](/posts/git-worktree-parallel-ai-agents/)
- Official docs: herdr 0.9.5 [Plugins](https://herdr.dev/tui/docs/0.9.5/plugins/) and [Marketplace](https://herdr.dev/tui/docs/0.9.5/marketplace/), plus the [reviewr README (commit bb71050)](https://github.com/persiyanov/herdr-reviewr/blob/bb71050caa5d3a0b1a414527783eb7a772447f9f/README.md).
