---
title: "claude-mem Install Guide: Privacy, Telemetry, Uninstall"
description: "claude-mem gives Claude Code memory across sessions, but it stores prompts verbatim and telemetry is on by default. I tested 17.2.1: what to change first."
date: 2026-12-04 10:00:00 +0800
categories: [AI, Software Development]
tags: [claude-mem, claude-code, claude-code-plugins, coding-agent, agent-memory, privacy, telemetry]
media_subpath: /assets/img/posts/claude-mem-install-privacy/
image:
  path: cover.en.webp
  alt: "Disable claude-mem telemetry before installing, enable auto-redaction before the worker starts, and delete ~/.claude-mem after uninstalling."
mermaid: true
---

Claude Code forgets where you left off in every new conversation, and [claude-mem](https://github.com/thedotmack/claude-mem) fixes that by recording the agent's work and handing the next session a summary. The cost: your prompts are stored verbatim in a local database, and anonymous telemetry is on by default. I installed it in an empty home directory and noted which settings to change first and what stays behind after you uninstall.

> I tested claude-mem 17.2.1 on December 4, 2026, within a day of its release, with Claude Code 2.1.336 on macOS 27.2. The project moves fast, going from 15.x to 17.x in three weeks, so commands, defaults, and output may differ in other versions.
{: .prompt-info }

## claude-mem Records Every Tool Call Through Hooks

claude-mem is an open-source project maintained by Alex Newman (@thedotmack) under the Apache-2.0 license. Inside Claude Code it runs as a plugin and uses hooks to record the agent reading files, editing files, and running commands.

Hooks are commands Claude Code runs automatically at fixed points. See [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/) for how to write them.

```mermaid
flowchart LR
  A[You send a prompt] --> B[Hooks get the event]
  B --> C[Local worker]
  C --> D[Observer writes notes]
  D --> E[("SQLite database")]
  E --> F[Next session gets summary]
```

The worker is a background service that stays running on your machine. The observer is a separate model that condenses tool inputs and outputs into short notes. According to the docs, memory injection for a project starts in its second session.

I read `hooks.json` in 17.2.1. It registers these events.

| Hook event | What claude-mem does |
| --- | --- |
| `SessionStart` | Starts the worker and puts earlier memories into the new conversation |
| `UserPromptSubmit` | Creates the session and stores your prompt |
| `PreToolUse` (Read, Bash, Grep, Glob) | Looks up related memories before the tool runs |
| `PostToolUse`, `PostToolUseFailure` | Hands the tool's input and output to the worker |
| `Stop`, `SubagentStop`, `SessionEnd` | Generates a summary and ends the session |

The `PostToolUse` matcher is `*`, so every tool call passes through it.

According to the docs, when you install with `--provider claude`, the observer runs on your own Claude plan usage. The default model is Haiku. Claude Code has its own auto memory too, and the installer leaves it enabled by default.

## Turn Telemetry Off First and the Install Event Is Never Sent

According to the [telemetry docs](https://docs.claude-mem.ai/telemetry), claude-mem's anonymous usage analytics are on by default and go through PostHog. The interactive installer asks you once. A non-interactive install, such as one an agent runs for you, never asks, so telemetry stays on.

The disable command works before claude-mem is installed, so I turned telemetry off first.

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

To see what it sends, set this environment variable first. According to the docs, debug mode only prints each payload to the terminal and sends nothing.

```bash
export CLAUDE_MEM_TELEMETRY_DEBUG=1
```

I tried both orders in this mode. When I installed non-interactively without disabling first, the output ended with one `install_completed` event. When I disabled first and then installed, that event never appeared.

The `install_completed` event carried mainly these fields.

- The claude-mem version, the operating system and its version, and the CPU architecture
- The locale, which was `zh-TW` for me
- Which agent it was installed for and which provider supplies the observer model
- The versions of Node.js, Bun, uv, and Claude Code
- How long the install took and whether it succeeded

It contained no paths, project names, or prompts. The docs also list what is never collected, including prompts, file paths, source code, and project names.

There are four ways to turn telemetry off.

| Method | Notes |
| --- | --- |
| `DO_NOT_TRACK=1` | A cross-tool environment variable that takes priority over the other settings |
| `CLAUDE_MEM_TELEMETRY=0` | An environment variable specific to claude-mem |
| `~/.claude-mem/telemetry.json` | `enabled` is `false`; this is the file `telemetry disable` writes |
| `npx claude-mem telemetry disable` | The command used above |

The docs say these are checked in order and the first match wins. With `DO_NOT_TRACK=1` set, `Decided by` in the status output changed to `DO_NOT_TRACK environment variable`.

While telemetry is on, error messages and stack traces are sent too. According to the docs, paths, emails, and keys are redacted before sending, but you can't delete individual reports afterward. To turn off only this part, set `CLAUDE_MEM_TELEMETRY_ERRORS=0`.

## Install With `--provider claude` and Skip the cmem.ai Login

According to the [installation docs](https://docs.claude-mem.ai/installation), a plain `npx claude-mem install` first asks for your email in the terminal. Press Enter to skip it. If you enter one, it goes to cmem.ai, claude-mem's hosted service, along with the version and operating system.

The installer then opens a setup page in your browser, where you pick local memory or a 30-day trial of Cloud Sync, the paid cross-device sync.

I passed flags instead, which keeps the whole flow in the terminal.

```bash
npx claude-mem install --ide claude-code --provider claude --no-auto-start
```

`--ide claude-code` sets up Claude Code only. `--provider claude` runs the observer on the Claude plan you're already signed in to, with no claude-mem account. `--no-auto-start` holds off starting the worker, which gave me time to change settings.

Here are a few lines from the install summary.

```text
  Version:     17.2.1
  Agents:      claude-code
  Account:     Not required (local provider)
  Cloud sync:  OFF (local)
  Auto-memory: left enabled (native Claude Code memory preserved)
```
{: .nolineno }

According to the docs, you need Node.js 20.19 or later (or 22.12 or later) and Claude Code 2.1.139 or later. If Bun (a JavaScript runtime) or uv (a Python package tool) is missing, the installer adds it. On my run it installed Bun 1.4.5.

`npm install -g claude-mem` installs only the SDK, a library for calling claude-mem from code, and doesn't register the hooks. The docs specifically warn against it.

You can also install from the marketplace, Claude Code's plugin catalog, with `/plugin` inside Claude Code. See [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/) for which files to read before installing a plugin.

## The Installer Edits `~/.claude`, `~/.zshrc`, and `~/.local/bin`

After the install, I went through what had been added to the home directory.

| Location | What's there |
| --- | --- |
| `~/.claude/settings.json` | `enabledPlugins` gains `claude-mem@thedotmack` |
| `~/.claude/plugins/` | The plugin files; the marketplace is registered with `autoUpdate: true` |
| `~/.local/bin/claude-mem` | A launcher that every hook runs through |
| `~/.zshrc` | Two new lines that add `~/.local/bin` to `PATH` |
| `~/.claude-mem/` | The database, settings, and logs, readable and writable only by you |
| `~/.bun/` | The Bun the installer added |

```bash
# Added by claude-mem installer for claude-mem
export PATH="$HOME/.local/bin:$PATH"
```
{: file="~/.zshrc" }

If you don't want it touching your shell config, set the environment variable `CLAUDE_MEM_SKIP_SHELL_RC=1`. According to the configuration docs, both the installer and a check at session start read it, so set it in your shell or in the `env` block of Claude Code's `settings.json`.

You then need to put `~/.local/bin` on your `PATH` yourself.

## The Worker Listens Only on `127.0.0.1`, but Any Local Program Can Read Its API

With the settings in place, start the worker and check its status.

```bash
npx claude-mem start
npx claude-mem status
```

These are the first lines of the `status` output.

```text
Worker is running
  PID: 69733
  Port: 37701
  Version: 17.2.1
```
{: .nolineno }

I confirmed with `lsof` that it listens only on `127.0.0.1`, so other machines on the network can't reach it. According to the docs, the default port is `37700 + (uid % 100)`, where uid is your numeric user ID on the machine. Mine came out to 37701.

According to the docs, opening `http://127.0.0.1:37701/viewer` in a browser shows your memories and settings. Use your own port number.

Any program on the same machine can call this API with no password. A plain curl returned the prompts it had stored.

```bash
curl -s http://127.0.0.1:37701/api/prompts
```

On a shared host, or if you don't want other local programs reading it, add a token to the settings file and restart the worker.

```json
{
  "CLAUDE_MEM_LOCAL_API_TOKEN": "replace-with-a-long-random-string"
}
```
{: file="~/.claude-mem/settings.json" }

```bash
npx claude-mem restart
```

After I set it and restarted, the same curl returned `401`, while data from the hooks was still stored as before. According to the docs, the viewer URL then needs `?token=<token>` appended.

## Prompts Are Stored Verbatim Unless You Wrap Them in `<private>`

Every prompt you send is stored in the `user_prompts` table of `~/.claude-mem/claude-mem.db`. I fed the prompt below straight into the `UserPromptSubmit` hook, then queried the database.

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

The host and user inside `<private>` were not stored, and the fake key outside the tags was stored verbatim. According to the [private tags docs](https://docs.claude-mem.ai/usage/private-tags), the same tag applies to tool inputs and outputs. Claude still sees the tagged content in the current conversation.

You have to remember to add the tag yourself. According to the docs, content you didn't type, such as a key printed in a `curl` response, is a job for the auto-redaction in the next section.

## Auto-Redaction Is Off by Default and Catches Common Keys Once Enabled

Auto-redaction matches common key formats with rules and replaces them with placeholders before anything reaches the database. It's off by default, and you turn it on in the settings file.

```json
{
  "CLAUDE_MEM_REDACT_ENABLED": "true",
  "CLAUDE_MEM_REDACT_GENERIC_ENABLED": "true"
}
```
{: file="~/.claude-mem/settings.json" }

I first enabled only the first key, restarted, and sent the same fake key plus a database password.

```text
2|Can I use this test key: <redacted type='openai_key'/>? The database password is DB_PASSWORD=hunter2hunter2
```
{: .nolineno }

The key starting with `sk-` was replaced, but the password was still there. Only after I enabled the second key was the password masked.

```text
3|The database password DB_PASSWORD=<redacted type='generic_password'/> is not working
```
{: .nolineno }

According to the [auto-redaction docs](https://docs.claude-mem.ai/usage/auto-redaction), the first key turns on 42 rules for keys with a fixed format, such as AWS, GitHub, and OpenAI. The second adds 4 generic rules, such as `password=` and `Authorization: Bearer`. The built-in rules don't cover Azure or GCP service-account JSON, so you'd add custom rules for those.

Redaction applies only to content stored after you enable it. The first prompt I had stored earlier still had the key in plain text.

## Auto-Update and Screenshot Capture Are Also On by Default

The defaults in this table come from the [configuration docs](https://docs.claude-mem.ai/configuration) and the 17.2.1 source. All of these keys go in `~/.claude-mem/settings.json`, and the worker needs a restart after you change them.

| Item | Default | How to change it |
| --- | --- | --- |
| Auto-update | On; checks daily and installs while idle | Set `CLAUDE_MEM_AUTO_UPDATE` to `"false"` |
| Keeping screenshots from tool results | On; stored locally | Set `CLAUDE_MEM_MEDIA_CAPTURE_ENABLED` to `"false"` |
| Excluding whole projects | None excluded | Put comma-separated path patterns in `CLAUDE_MEM_EXCLUDED_PROJECTS` |
| Skipping specific commands | None skipped | Put a regular expression in `CLAUDE_MEM_SKIP_BASH_PATTERNS` |
| Tools that aren't recorded | Five, including `Skill` and `TodoWrite` | Edit `CLAUDE_MEM_SKIP_TOOLS` |
| Cloud Sync | Off when installed with `--provider claude` | Leave it off |

Auto-update has two paths. claude-mem's own updater checks once a day and installs only the version the author has promoted. When I checked, the latest on npm was 17.2.1 and the promoted version was 17.2.0.

The other is Claude Code's marketplace auto-update, which `npx claude-mem doctor` reported as on. According to the [auto-update docs](https://docs.claude-mem.ai/auto-update), the toggle is under Marketplaces in `/plugin`. To decide for yourself when to update, turn off both.

The [Cloud Sync docs](https://docs.claude-mem.ai/cloud-sync) warn that once Cloud Sync is on, observation notes and full prompt text are uploaded to your cmem.ai account. With screenshot capture on, screenshots are uploaded too.

I'd put client projects and repos under an NDA on the exclusion list, or simply not install it on that machine. Memory itself can also end up holding the wrong content. See ASI06 in [OWASP Agentic Top 10 Checklist: Audit Your AI Workflow](/posts/owasp-agentic-top-10-ai-workflow-checklist/) for that risk.

## Uninstalling Keeps Your Data Until You Delete `~/.claude-mem`

Uninstalling takes one command.

```bash
npx claude-mem uninstall
```

The uninstall command walks through every supported agent and prints nothing to uninstall for the ones you never set up. I have the Codex CLI on this machine but only installed the Claude Code integration. So the output had one extra error saying the Codex marketplace `claude-mem-local` is not configured.

The output ends with this note.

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

| Item | After uninstall |
| --- | --- |
| Plugin files and the `enabledPlugins` entry | Removed |
| The `~/.local/bin/claude-mem` launcher | Removed |
| The worker process | Stopped |
| `~/.claude-mem/` (database, settings, logs) | Kept |
| The two `PATH` lines in `~/.zshrc` | Kept; the output reminds you to delete them |
| The Bun the installer added | Kept |

The database holds the verbatim text of every prompt you sent. Once you're sure you no longer need those memories, delete the whole data directory.

```bash
rm -rf ~/.claude-mem
```

## Change the Settings Before You Start the Worker

I follow the order below. That way everything that should be blocked is blocked before the first memory is stored.

1. Turn off telemetry
2. Install with `--no-auto-start`
3. Enable auto-redaction and set the exclusion list
4. Start the worker

## Further Reading

- What telemetry claude-mem collects and how to opt out: [Telemetry](https://docs.claude-mem.ai/telemetry)
- Every settings key and its default: [Configuration](https://docs.claude-mem.ai/configuration)
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/)
- [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/)
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/)
- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/)
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/)
