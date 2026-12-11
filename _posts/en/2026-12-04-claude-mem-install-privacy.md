---
title: "claude-mem Install Guide: Privacy, Telemetry, Uninstall"
description: "claude-mem stores prompts verbatim and enables telemetry by default. I tested 17.2.1: disable telemetry first, and what the uninstaller leaves behind."
date: 2026-12-04 10:00:00 +0800
categories: [AI, Software Development]
tags: [claude-mem, claude-code, claude-code-plugins, coding-agent, agent-memory, privacy, telemetry]
media_subpath: /assets/img/posts/claude-mem-install-privacy/
image:
  path: cover.en.webp
  alt: "Disable claude-mem telemetry before installing, enable auto-redaction before the worker starts, and delete ~/.claude-mem after uninstalling."
mermaid: true
---

[claude-mem](https://github.com/thedotmack/claude-mem) turns your Claude Code sessions into notes so you can pick up where you left off. By default, it saves your prompts as written in a local database and sends anonymous telemetry. I tested it in an empty home directory to see which settings to change up front and what the uninstaller leaves behind.

> I tested claude-mem 17.2.1 on December 4, 2026 (Taipei time), with Claude Code 2.1.336 on macOS 27.2. The project went from 15.x to 17.x in three weeks, so expect the commands, defaults, and output to vary by version.
{: .prompt-info }

## How Does claude-mem Carry Context Into the Next Session?

claude-mem is an open-source plugin maintained by Alex Newman (@thedotmack) under the Apache-2.0 license. It uses hooks to capture file reads, edits, and shell commands.

A hook is a command Claude Code runs when a specific event occurs. For examples, see [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/).

```mermaid
flowchart LR
  A[You send a prompt] --> B[Hooks get the event]
  B --> C[Local worker]
  C --> D[Observer writes notes]
  D --> E[("SQLite database")]
  E --> F[Next session gets summary]
```

The worker is a background service on your machine. A separate model, the observer, condenses tool inputs and outputs into notes. The plugin saves prompts separately. Per the docs, claude-mem starts adding saved context in the second session for a project.

I checked `hooks.json` in 17.2.1. These are the events that drive that process.

| Hook event | What claude-mem does |
| --- | --- |
| `SessionStart` | Starts the worker and adds saved context to the new session |
| `UserPromptSubmit` | Creates the session and saves the prompt |
| `PreToolUse` (Read, Bash, Grep, Glob) | Looks up relevant memories before the tool runs |
| `PostToolUse`, `PostToolUseFailure` | Passes tool inputs and outputs to the worker |
| `Stop`, `SubagentStop`, `SessionEnd` | Summarizes the work or closes out the session |

The `PostToolUse` matcher is `*`, so any tool can trigger the hook. Whether claude-mem keeps a record depends on filters such as the tool and project exclusions.

## Turn Off Telemetry Before Installing

By default, claude-mem sends anonymous usage data through PostHog. The interactive installer asks whether to enable telemetry. A non-interactive install skips the question and uses the saved choice, or the default if there is none, which is telemetry on. I ran the opt-out command before installing, then checked the status. See the [telemetry docs](https://docs.claude-mem.ai/telemetry).

```bash
npx claude-mem telemetry disable
npx claude-mem telemetry status
```

```text
Telemetry: DISABLED
Decided by: telemetry.json config file
Install ID: none recorded
Config file: ~/.claude-mem/telemetry.json
Docs: https://docs.claude-mem.ai/telemetry
```
{: .nolineno }

To see what a telemetry event contains, enable debug mode. Per the docs, it prints the telemetry payload to the terminal without sending it.

```bash
export CLAUDE_MEM_TELEMETRY_DEBUG=1
```

I tried two non-interactive installs in debug mode. With the defaults, the installer printed an `install_completed` event. When I turned telemetry off before installing, that event didn't appear.

I checked the `install_completed` payload and found these fields.

- claude-mem version, OS and version, and CPU architecture
- Locale (`zh-TW` on my machine)
- The agent receiving the plugin and the provider running the observer
- Node.js, Bun, uv, and Claude Code versions
- Install duration and whether it succeeded

The event contained no file paths, project names, or prompts. The docs list those three items and source code among the data claude-mem excludes from telemetry.

Per the docs, claude-mem checks the settings in the order below. The opt-out command above writes `enabled: false` to the file in the last row.

| Setting | What it does |
| --- | --- |
| `DO_NOT_TRACK=1` | Overrides the other settings and turns telemetry off |
| `CLAUDE_MEM_TELEMETRY` | Controls claude-mem telemetry only. `0` turns it off and `1` turns it on |
| `~/.claude-mem/telemetry.json` | The `enabled` field stores your choice |

I set `DO_NOT_TRACK=1` and checked again. The `Decided by` field changed to `DO_NOT_TRACK environment variable`.

With telemetry on, claude-mem also sends error messages and stack traces, which show the function calls leading up to an error. Per the docs, it redacts paths, email addresses, and keys before sending reports. You can't delete individual reports once they've been sent. To turn off error reporting alone, set `CLAUDE_MEM_TELEMETRY_ERRORS=0`.

## Install With `--provider claude` to Skip the cmem.ai Sign-In

In an interactive terminal, the installer first asks if you want to share your email address. Press Enter to skip. If you enter one, the installer sends it to cmem.ai, claude-mem's hosted service, along with the claude-mem version and your OS. See the [installation docs](https://docs.claude-mem.ai/installation).

The installer then opens a browser page. You can keep your memories on this machine or start a 30-day trial of Cloud Sync, the paid service that syncs memories across devices. I used command-line flags to do the setup in the terminal.

```bash
npx claude-mem install --ide claude-code --provider claude --no-auto-start
```

- `--ide claude-code` installs the plugin for Claude Code only.
- `--provider claude` uses your Claude login, so you can skip the cmem.ai sign-in. The observer uses Haiku by default and counts toward your Claude plan usage.
- `--no-auto-start` skips starting the worker during installation so you can edit the settings first.

My install summary showed Cloud Sync off and Claude Code's own auto memory still on.

```text
  Version:     17.2.1
  Agents:      claude-code
  Account:     Not required (local provider)
  Cloud sync:  OFF (local)
  Auto-memory: left enabled (native Claude Code memory preserved)
```
{: .nolineno }

Per the installation docs, use Node.js 20.19 or later on the 20.x line, or 22.12 or later. Claude Code must be at least 2.1.139. The installer adds Bun, a JavaScript runtime, and uv, a Python package tool, if they're missing. It installed Bun 1.4.5 on my machine.

`npm install -g claude-mem` installs only the SDK, which is the library for calling claude-mem from code. The installation docs point out that the global npm install leaves the Claude Code hooks unregistered.

You can also install from Claude Code's plugin marketplace through `/plugin`. For the files to check before installing, see [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/).

## What Files Does the Installer Change?

I compared the home directory before and after the install.

| Location | What changed |
| --- | --- |
| `~/.claude/settings.json` | The installer adds `claude-mem@thedotmack` to `enabledPlugins` |
| `~/.claude/plugins/` | The installer adds the plugin files and registers the marketplace with `autoUpdate: true` |
| `~/.local/bin/claude-mem` | The installer adds the launcher that the hooks call |
| `~/.zshrc` | Two new lines add `~/.local/bin` to `PATH` |
| `~/.claude-mem/` | Holds the database, settings, and logs in a directory accessible to your user only |
| `~/.bun/` | Contains the copy of Bun the installer added |

```bash
# Added by claude-mem installer for claude-mem
export PATH="$HOME/.local/bin:$PATH"
```
{: file="~/.zshrc" }

To keep the installer from editing your shell config, set `CLAUDE_MEM_SKIP_SHELL_RC=1` in your shell before running it. Per the configuration docs, the session-start check reads that variable too. Expose it to the hooks through your shell or Claude Code's `settings.json` under `env`.

You'll need to add `~/.local/bin` to your `PATH` yourself.

## Enable Auto-Redaction Before the Worker First Starts

Auto-redaction is off by default. Once you enable it, claude-mem replaces keys and passwords that match its rules with placeholders before saving them. Add both keys below to your existing `~/.claude-mem/settings.json`.

```json
{
  "CLAUDE_MEM_REDACT_ENABLED": "true",
  "CLAUDE_MEM_REDACT_GENERIC_ENABLED": "true"
}
```
{: file="~/.claude-mem/settings.json" }

`CLAUDE_MEM_REDACT_ENABLED` enables 42 rules for recognizable formats, including AWS, GitHub, and OpenAI keys. `CLAUDE_MEM_REDACT_GENERIC_ENABLED` adds four generic rules, such as matching values after `password=` or `Authorization: Bearer`.

Azure and GCP service-account JSON credentials need custom rules. Check the list of supported formats in the [auto-redaction docs](https://docs.claude-mem.ai/usage/auto-redaction).

## Exclude Projects or Turn Off Screenshot Capture

I'd put client projects and repos under an NDA on the exclusion list. If I used the whole machine for that work, I'd skip the install.

These defaults come from the [configuration docs](https://docs.claude-mem.ai/configuration) and the 17.2.1 source. Edit these options in `~/.claude-mem/settings.json`. If the worker is already running, restart it afterward.

| Option | Default | How to change it |
| --- | --- | --- |
| Project exclusions | None | Enter comma-separated path patterns in `CLAUDE_MEM_EXCLUDED_PROJECTS` |
| Screenshots from tool results | Saved locally | Set `CLAUDE_MEM_MEDIA_CAPTURE_ENABLED` to `"false"` |
| Shell commands to skip | None | Enter a regular expression in `CLAUDE_MEM_SKIP_BASH_PATTERNS` |
| Tools to skip | Five, including `Skill` and `TodoWrite` | Edit `CLAUDE_MEM_SKIP_TOOLS` |
| claude-mem's own updater | On, with daily checks and installs while idle | Set `CLAUDE_MEM_AUTO_UPDATE` to `"false"` |

claude-mem's updater installs only the release its author has approved for automatic updates. When I checked on the morning of December 4 (Taipei time), npm had 17.2.2 and the updater was set to install 17.2.2, one release newer than the 17.2.1 I tested. The two version numbers differ because a newer release was already out when I checked.

Claude Code can also update plugins through its marketplace. On my machine, `npx claude-mem doctor` showed that setting was on. If you want to update only by hand, disable the updater in the table and turn off auto-update for claude-mem's marketplace under **Marketplaces** in `/plugin`. See how the two settings interact in the [auto-update docs](https://docs.claude-mem.ai/auto-update).

Cloud Sync is off when you install with `--provider claude`. If you enable it later, claude-mem uploads observation notes and recorded prompts to your cmem.ai account. If screenshot capture is on, those images sync too. See the [Cloud Sync docs](https://docs.claude-mem.ai/cloud-sync).

Saved notes can carry bad information into future sessions. For that risk, see ASI06 in the [OWASP Agentic Top 10 Checklist: Audit Your AI Workflow](/posts/owasp-agentic-top-10-ai-workflow-checklist/).

## The Worker Listens Locally, and You Can Require an API Token

Once the plugin is installed, starting a new Claude Code session can also start the worker. Finish editing the settings before opening Claude Code. You can also start the worker yourself and check its status with these commands.

```bash
npx claude-mem start
npx claude-mem status
```

```text
Worker is running
  PID: 69733
  Port: 37701
  Version: 17.2.1
```
{: .nolineno }

I used `lsof` to confirm the worker listens on `127.0.0.1`. That keeps other machines on the network from connecting directly. Per the docs, the default port is `37700 + (uid % 100)`, where `uid` is your numeric user ID. On my machine it used port 37701.

Per the docs, the browser page at `http://127.0.0.1:37701/viewer` shows memories and settings. Replace 37701 with the port from `status`.

By default, any local program that can connect to that port can read the API. I used this command to read the stored prompts.

```bash
curl -s http://127.0.0.1:37701/api/prompts
```

On a shared machine, add a random token to `~/.claude-mem/settings.json` to require it on API requests. Restart the worker if it's already running.

```json
{
  "CLAUDE_MEM_LOCAL_API_TOKEN": "replace-with-a-long-random-string"
}
```
{: file="~/.claude-mem/settings.json" }

```bash
npx claude-mem restart
```

After I added the token and restarted the worker, the same `curl` command got a `401`. The hooks continued to save data. Per the docs, append `?token=<token>` to the viewer URL to open it.

## `<private>` Keeps Tagged Text Out of the Database

claude-mem saves prompts in the `user_prompts` table of `~/.claude-mem/claude-mem.db`. With auto-redaction still off, I passed the prompt below to the `UserPromptSubmit` hook and queried the database with SQLite.

```text
Help me read this connection error.
<private>
Host: internal-db.example.com
User: admin_user
</private>
Also, can I use this test key: sk-proj-FAKEFAKEFAKEFAKEFAKE1234?
```
{: .nolineno }

```bash
sqlite3 ~/.claude-mem/claude-mem.db "SELECT id, prompt_text FROM user_prompts ORDER BY id DESC LIMIT 1;"
```

```text
1|Help me read this connection error.

Also, can I use this test key: sk-proj-FAKEFAKEFAKEFAKEFAKE1234?
```
{: .nolineno }

The database row omitted the tagged host and username. It kept the fake key outside the tags as written. Claude still sees the full prompt in the current session. The plugin also strips tagged text found in tool inputs and outputs, per the [private tag docs](https://docs.claude-mem.ai/usage/private-tags).

A key in a `curl` response falls outside the tags in your prompt. Auto-redaction checks the response itself.

## What Did Auto-Redaction Catch in My Test?

I turned on `CLAUDE_MEM_REDACT_ENABLED`, restarted the worker, and sent the same fake key along with a test database password. claude-mem replaced the OpenAI-style key with the placeholder `<redacted type='openai_key'/>`. The password was still visible.

```text
2|Can I use this test key: <redacted type='openai_key'/>? The database password is DB_PASSWORD=hunter2hunter2
```
{: .nolineno }

After I also turned on `CLAUDE_MEM_REDACT_GENERIC_ENABLED`, the value of `DB_PASSWORD` became a placeholder too.

```text
3|The database password DB_PASSWORD=<redacted type='generic_password'/> is not working
```
{: .nolineno }

Redaction applies to new records. I checked the first prompt again and the fake key I'd entered before enabling redaction was still there in plain text.

## Uninstalling Leaves Your Data in `~/.claude-mem`

```bash
npx claude-mem uninstall
```

The uninstaller checks each supported agent and usually prints `nothing to uninstall` for agents where claude-mem isn't installed. The test home directory was empty, but the Codex CLI was still installed on the machine, so the uninstaller printed an extra error about Codex's `claude-mem-local` marketplace not being configured. I had installed the plugin only for Claude Code, so you can ignore that error: the Claude Code side was still removed.

```text
◇  Note ────────────────────────────────────────────────╮
│                                                       │
│  Your data directory at ~/.claude-mem was preserved.  │
│  To remove it manually: rm -rf ~/.claude-mem          │
│                                                       │
├───────────────────────────────────────────────────────╯
```
{: .nolineno }

I compared the home directory before and after uninstalling.

| Item | After uninstalling |
| --- | --- |
| Plugin files and the `enabledPlugins` entry | Removed |
| `~/.local/bin/claude-mem` launcher | Removed |
| Worker process | Stopped |
| Database, settings, and logs in `~/.claude-mem/` | Kept |
| Two lines added to `~/.zshrc` | Kept, with a reminder to remove them by hand |
| Bun installed by claude-mem | Kept |

Once you're sure you don't need the local memories, prompts, or settings, you can delete the data directory.

```bash
rm -rf ~/.claude-mem
```

If you used Cloud Sync, check your cmem.ai account for data you've already synced.

## Further Reading

- [What claude-mem collects and how to turn it off](https://docs.claude-mem.ai/telemetry)
- [Settings and defaults](https://docs.claude-mem.ai/configuration)
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/)
- [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/)
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/)
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/)
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/)
