---
title: "Codex CLI Tutorial: Sandbox, Approvals, Rules, codex exec"
description: "Tested on Codex CLI 0.174.0: what the sandbox blocks and misses, why hooks run outside it, the read-only codex exec default, and which file holds each setting."
date: 2026-12-08 10:00:00 +0800
categories: [AI, Software Development]
tags: [codex, coding-agent, workflow]
media_subpath: /assets/img/posts/codex-cli-complete-guide/
image:
  path: cover.en.webp
  alt: "Codex's sandbox blocks writes and network access but not reads or hooks, so deny your keys with a permission profile."
mermaid: true
---

I've written separate posts where Codex is the main tool: AGENTS.md, PR review, the trust prompt for unfamiliar repos, and Codex Security. In daily Codex CLI use, though, what trips me up most is permissions: what the sandbox blocks, when Codex stops to ask, and where rules and hooks fit. This post puts those layers side by side, tests what each one stops and misses, and maps which file each setting goes in.

It is for people who already have Codex CLI installed and have used it a few times. If you haven't, follow the official [Codex CLI guide](https://learn.chatgpt.com/docs/codex/cli) to install it and sign in; npm, Homebrew, and the official install script all work. Then check the version:

```bash
codex --version
```

```text
codex-cli 0.174.0
```

> Based on the official [Sandbox](https://learn.chatgpt.com/docs/sandboxing), [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security), [Permissions](https://learn.chatgpt.com/docs/permissions), [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules), [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic), [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode), and [Hooks](https://learn.chatgpt.com/docs/hooks) docs as of 2026-12-08 (Taipei time). I tested with Codex CLI 0.174.0 on macOS. Each linked post states the version it was checked against.
{: .prompt-info }

## Five Layers, Five Jobs

Here is what each layer is responsible for:

- AGENTS.md: project rules written for Codex to read. Reading a rule doesn't mean following it.
- Sandbox: the OS limits where commands can write and whether they can reach the network.
- Approvals: when a command needs to leave the sandbox, decide whether to ask you first.
- Rules: name commands that may leave the sandbox directly, must ask first, or are always blocked.
- Hooks and MCP servers: run their own programs, outside the sandbox.

A hook is a command that runs automatically at a fixed point. An MCP server is a program that connects Codex to an outside service. The sandbox, approvals, and rules work together every time Codex wants to run a command. According to the official docs, the flow looks like this:

```mermaid
flowchart TD
  A[Codex wants to run a command] --> B{Match rules}
  B -->|forbidden| X[Blocked]
  B -->|allow| E[Run outside the sandbox]
  B -->|prompt| P{Approval}
  B -->|no match| S[Run in the sandbox]
  S -->|needs to leave| P
  P -->|approve| E
  P -->|decline| X
  class X fail
```

## The Sandbox Blocks Writes and Network, Not Reads

According to the official docs, when you start `codex` in a version-controlled folder, the default sandbox is `workspace-write`: the workspace is writable and everything else is read-only. The other common mode is `read-only`, which can only read.

A newer format, called a permission profile, comes up in the next section. In profile terms, these two sandboxes map to the built-in `:workspace` and `:read-only`.

`codex sandbox` runs a single command inside Codex's sandbox without calling the model. In a test repo, I tried several actions under each profile, for example:

```bash
codex sandbox -P :workspace -C . -- touch ~/probe.txt
```

`-P` picks the profile, `-C` sets the working directory, and everything after `--` is the command to run in the sandbox. Results:

| Action | workspace | read-only |
| --- | --- | --- |
| Write in repo | Allowed | Blocked |
| Write `/tmp` | Allowed | Blocked |
| Write `~` | Blocked | Blocked |
| Write `.git/` | Blocked | Blocked |
| Network | Blocked | Blocked |
| Read `~/.ssh` | Allowed | Allowed |
| Read `auth.json` | Allowed | Allowed |

For every blocked action, I first ran it outside the sandbox to confirm it works on its own. `auth.json` is where Codex stores your sign-in credentials, at `~/.codex/auth.json`. For the network test I used `curl` against example.com.

The write limits match the official docs. The workspace includes the current directory plus temp directories such as `/tmp` and `$TMPDIR`. Inside the workspace, `.git`, `.codex`, `.agents`, and `.aws` stay read-only, so Codex can't write to `.git/` from the sandbox; committing needs approval first.

Reads are barely limited. Both sandboxes can read `~/.ssh`, where your SSH keys live, and Codex's own sign-in credentials. The next section shows how to close that gap.

## Block Keys and Credentials With a Permission Profile

A permission profile bundles file and network permissions into a named set. The docs currently label it beta. Add this to `~/.codex/config.toml`:

```toml
default_permissions = "guarded"

[permissions.guarded]
extends = ":workspace"

[permissions.guarded.filesystem]
"~/.ssh" = "deny"
"~/.codex/auth.json" = "deny"
```
{: file="~/.codex/config.toml" }

`extends = ":workspace"` keeps the built-in profile's protections, such as a read-only `.git`. The two lines below it set the key folder and the credentials file to `deny`, which blocks both reads and writes. I reran the read tests from the previous section with this profile:

```text
$ codex sandbox -P guarded -C . -- ls ~/.ssh
ls: /Users/me/.ssh: Operation not permitted
$ codex sandbox -P guarded -C . -- head -c 1 ~/.codex/auth.json
head: /Users/me/.codex/auth.json: Operation not permitted
```

Under the same profile, writes inside the repo still work, and `~/.codex/config.toml` is still readable. I also ran a real session with `codex exec`, and `ls ~/.ssh` was blocked there too.

Two caveats apply. According to the docs, permission profiles don't mix with the older `sandbox_mode`. If any config layer sets `sandbox_mode`, or you start with `--sandbox`, Codex falls back to the old settings, and the profile's `deny` entries no longer apply.

Also, once `default_permissions` is set, `codex exec` uses that profile too. In my test it could create files in the repo instead of running in its default read-only sandbox.

## Approvals Decide Whether Codex Asks First

In 0.174.0, the approval policy flag accepts only two values: `on-request` asks you before leaving the sandbox, and `never` never asks, so requests to leave simply fail.

According to the docs, the old `untrusted` value is retired, and Codex may fail to start if a config file still has it. The `--full-auto` flag that older tutorials use is gone too: 0.174.0 reports `unexpected argument`. Swap in one of the forms below before copying those commands.

The two combinations I use most:

```bash
# Daily work: writable workspace, ask before leaving it (the default in a version-controlled folder)
codex --sandbox workspace-write --ask-for-approval on-request

# Read code and discuss approaches without letting it edit files
codex --sandbox read-only --ask-for-approval on-request
```

Both use the older `--sandbox` flag. If you set `default_permissions` in the previous section, start Codex without `--sandbox`, or the profile's `deny` entries stop applying.

You can switch mid-conversation with `/permissions`. According to the docs, setting `approvals_reviewer` to `auto_review` sends requests that would otherwise come to you to another agent for review first. It doesn't loosen the sandbox, but it uses more of your plan's usage.

`--dangerously-bypass-approvals-and-sandbox` (alias `--yolo`) removes both the sandbox and approvals. The docs recommend it only in environments that are already isolated, such as containers or isolated CI machines.

## Rules Decide Which Commands Leave the Sandbox

The sandbox has no network by default, so commands like `gh` and `git push` fail inside it. Rules let you decide, command by command: `allow` runs it outside the sandbox, `prompt` asks every time, and `forbidden` blocks it. The docs still mark rules as experimental.

Rules are written in Starlark, which looks a lot like Python, and live under `rules/` in the config folder:

```python
# Ask me before pushing
prefix_rule(
    pattern = ["git", "push"],
    decision = "prompt",
    justification = "Let me confirm the branch before pushing",
    match = ["git push origin main"],
)

# Viewing PRs doesn't need a prompt
prefix_rule(
    pattern = ["gh", "pr", ["view", "list"]],
    decision = "allow",
)

# No direct rm -rf
prefix_rule(
    pattern = ["rm", "-rf"],
    decision = "forbidden",
    justification = "Run git clean -n first to list the files it would delete",
)
```
{: file="~/.codex/rules/default.rules" }

`pattern` matches the start of a command, and `["view", "list"]` means either word counts in that position. `match` holds test examples for yourself, which Codex checks when it loads the file. Restart Codex after editing.

Once the file is ready, `codex execpolicy check` shows what a command would get:

```bash
codex execpolicy check --rules ~/.codex/rules/default.rules -- git push origin main
```

```text
{"matchedRules":[{"prefixRuleMatch":{"matchedPrefix":["git","push"],"decision":"prompt","justification":"Let me confirm the branch before pushing"}}],"decision":"prompt"}
```

I also tested `gh pr view 12`, which got `allow`, and `rm -rf build`, which got `forbidden`. `gh pr merge 12` matched no rule. According to the docs, it then goes into the sandbox as usual and follows your approval setting.

According to the docs, Codex splits a chained command such as `bash -lc "git add . && rm -rf /"` and checks each part, keeping the strictest result. `execpolicy check` doesn't split it for you, though. When I gave it the whole chain, nothing matched, so test each part separately.

When you approve a command in interactive mode and choose to always allow it, the docs say Codex writes a rule to `~/.codex/rules/default.rules`. Codex may also propose a rule when it asks for approval. So check the prefix it matches before accepting, and open that file now and then to delete rules that are too broad.

## Hooks and MCP Servers Run Outside the Sandbox

Codex starts hooks and MCP servers itself. They aren't commands Codex runs on your behalf, so the sandbox doesn't cover them. I used `-c` to add a temporary SessionStart hook (it fires at the start of each session) that creates a file in my home directory. The same `touch` is blocked in the read-only sandbox:

```text
$ codex sandbox -P :read-only -C . -- touch ~/codex-hook-probe.txt
touch: /Users/me/codex-hook-probe.txt: Operation not permitted
```

Then I ran `codex exec` with `--sandbox read-only` to pin it to the read-only sandbox. My hook wasn't in a config file, so there was no way to review it first. I also added `--dangerously-bypass-hook-trust` to let it run this once:

```bash
codex exec --sandbox read-only \
  -c 'hooks.SessionStart=[{hooks=[{type="command",command="touch /Users/me/codex-hook-probe.txt"}]}]' \
  --dangerously-bypass-hook-trust "Reply with the single word ok."
```

```text
sandbox: read-only
hook: SessionStart
hook: SessionStart Completed
```

Afterward, `~/codex-hook-probe.txt` existed. The sandbox was read-only, yet the hook still wrote to my home directory. According to the docs, a permission profile also covers only the commands Codex runs for you; MCP servers have their own settings.

Codex guards these two with trust and review. Project hooks load only after you trust the project, and new or changed hooks run only after you review them in `/hooks`. Project MCP servers start as soon as the project is trusted; my tests are in [What Claude Code and Codex Run When You Open an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/).

So I treat every hook and every MCP server as a command I'd type in my own terminal, and read it before adding it. For an example of adding an MCP server with `codex mcp add`, see [Chrome DevTools MCP: AI Performance Traces, Telemetry Off](/posts/chrome-devtools-mcp-performance-trace/).

## codex exec Is Read-Only by Default and Exits 0 on Denial

`codex exec` runs one task to completion without the interactive UI, which suits scripts and CI (checks that run automatically on every push). In a test repo, I asked it to create hello.txt with a shell command and then list the files. I added `--ignore-user-config` so it wouldn't read my own config and I'd see the defaults:

```bash
codex exec --ignore-user-config "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
approval: on-request
sandbox: read-only
...
The approval request failed, so I couldn’t create `hello.txt` in the read-only workspace.
```

The file wasn't created, yet the exit code was 0. According to the docs, `codex exec` runs in a read-only sandbox by default and declines approval requests on its own. So in CI, don't rely on the exit code alone. Check the files it produced, or use `-o` to write the final message to a file and check that.

To let it edit files, add `--sandbox workspace-write`:

```bash
codex exec --ignore-user-config --sandbox workspace-write "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
sandbox: workspace-write [workdir, /tmp, $TMPDIR]
```

This time hello.txt was created, and the writable area was the working directory plus two temp directories. If a script still uses `--full-auto`, replace it with this flag.

In a folder you've never trusted, `codex exec` skips the project config. Adding `--trust` remembers that trust decision; details are in the untrusted repo post.

For GitHub Actions, the docs recommend the Codex GitHub Action instead. Also, don't set `OPENAI_API_KEY` or `CODEX_API_KEY` as job-wide environment variables, because build scripts and dependencies in the same job can read them.

For how this site uses Codex to review PRs, see [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/).

## Review With codex review Before You Commit

`codex review` reviews changes and lists issues without editing any files. In a test repo, I changed a discount function by adding a docstring and a cap check, then reviewed the uncommitted changes:

```bash
codex review --uncommitted
```

```text
- [P2] Return zero when the discount is capped at 100% — discount.py:3-4
  For discounts above 100%, the new cap sets `percent` to 100, but the return
  expression then gives back the full original price. The function now promises
  to return the price after the discount, so a capped discount should make the
  item free.
```

The original formula returned the discount amount, not the discounted price. My docstring said it returns the discounted price, and the review caught the mismatch; `P2` is the priority it assigned. This review ran in the read-only sandbox.

You can also review a whole branch with `--base main`, or a single commit with `--commit <SHA>`. For PR review on GitHub, see the post linked in the previous section.

## Which File Each Setting Goes In

User-level settings, shared by all projects:

- `~/.codex/config.toml`: model, sandbox, approvals, and permission profiles.
- `~/.codex/<name>.config.toml`: a config set layered on with `-p <name>`.
- `~/.codex/rules/`: your personal rules.
- `~/.codex/hooks.json`: your personal hooks.
- `~/.codex/AGENTS.md`: your own preferences, such as reply style.

Project-level settings, read only after you trust the project:

- `.codex/config.toml`: this repo's config, including MCP servers.
- `.codex/rules/`: this repo's rules.
- `.codex/hooks.json`: this repo's hooks.

Project rules go in the repo's `AGENTS.md`. For the order Codex reads them in, see [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/).

When the same value is set in several places, the docs give this precedence, highest first:

1. Command-line flags and `-c`
2. The project's `.codex/config.toml`, closest to the current directory first
3. The config set picked with `-p`
4. `~/.codex/config.toml`
5. Workspace-managed defaults
6. The system-wide `/etc/codex/config.toml`
7. Built-in defaults

Project config ranks above user config. By that order, a trusted repo can override the sandbox you set in `~/.codex/config.toml` with its own config. That's why you shouldn't press Enter on the trust prompt without thinking.

## Pick a Post by Where You're Stuck

Each Codex feature has its own post with the full steps:

- [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/): Codex ignores your project rules, or you also use Claude Code.
- [What Claude Code and Codex Run When You Open an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/): you're about to open someone else's repo and aren't sure whether to trust it.
- [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/): you want Codex to review PRs.
- [Codex Security Tutorial: Scan Your Own Repo With cs scan](/posts/codex-security-cs-scan-repo/): you want to find vulnerabilities in your own code.
- [Chrome DevTools MCP: AI Performance Traces, Telemetry Off](/posts/chrome-devtools-mcp-performance-trace/): you want to connect an MCP server to Codex.
- [npx skills add Tutorial: Review Skills Before You Install](/posts/npx-skills-add-install-review/): you want to install a skill someone else wrote.
- [How to Write an Agent Skill: SKILL.md, Triggers, Tests](/posts/agent-skill-authoring-guide/): you want to write your own skill.

## Conclusion

If you remember one thing: Codex's sandbox blocks writes and network access, but not reads, and it doesn't cover hooks or MCP servers. I start with a permission profile that sets `~/.ssh` and `auth.json` to `deny`, then read every hook and MCP command before adding it.

## Further Reading

- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): if you also use Claude Code, compare the two tools' sandboxes and hooks.
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/): the supply-chain risks that skills, plugins, and MCP bring.
- [OWASP Agentic Top 10 Checklist: Audit Your AI Workflow](/posts/owasp-agentic-top-10-ai-workflow-checklist/): check your whole setup against ten risks.
