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

When I let Codex CLI change code, permissions are what trip me up most often. Codex can edit a file in my repo and still need approval before committing it. I ran a few tests to see when the sandbox, approvals, and rules come into play and which files control them.

If you still need to install Codex, the [Codex CLI docs](https://learn.chatgpt.com/docs/codex/cli) cover npm, Homebrew, the official install script, and how to sign in. Once it's installed, check the version in your terminal.

```bash
codex --version
```

```text
codex-cli 0.174.0
```

> I tested Codex CLI 0.174.0 on macOS and checked the official docs on December 8, 2026 (Taipei time). I added the tests marked 0.180.0 on December 31, 2026, also on macOS. The related posts list their own test versions.
>
> [Sandbox](https://learn.chatgpt.com/docs/sandboxing) · [Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security) · [Permissions](https://learn.chatgpt.com/docs/permissions) · [Rules](https://learn.chatgpt.com/docs/agent-configuration/rules) · [Config basics](https://learn.chatgpt.com/docs/config-file/config-basic) · [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) · [Hooks](https://learn.chatgpt.com/docs/hooks)
{: .prompt-info }

## When does Codex ask for approval?

To answer that, start with the five settings that affect permissions.

- **AGENTS.md** gives Codex project instructions, such as how to run tests. Codex can still miss an instruction while carrying out a task.
- **The sandbox** lets the operating system limit which files a command can read or write and whether it can reach the network.
- **The approval policy** controls whether Codex can request approval to run a command outside the sandbox.
- **Rules** can allow, prompt for, or block specific commands.
- **Hooks** are programs Codex runs automatically at specific points, and **MCP servers** expose tools Codex can call. Both run their own code outside the command sandbox, so the sandbox can't stop them.

The sandbox, approvals, and rules work together to decide how a command runs. According to the docs, Codex checks rules before running a shell command. This diagram shows the flow in a session that allows interactive approvals and doesn't block any files with `deny`, a setting covered below.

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

## The default sandbox limits writes and network access

According to the docs, Codex starts in `workspace-write` mode by default in a version-controlled directory. Commands can write inside the workspace and read files outside it. The other common mode, `read-only`, only allows reads, and the [Agent approvals & security docs](https://learn.chatgpt.com/docs/agent-approvals-security) (checked 2026-12-31) say Codex may start in it if you haven't trusted the directory yet.

You can also configure the sandbox with permission profiles, where the built-in `:workspace` and `:read-only` profiles match those two modes.

`codex sandbox` runs a single command in the sandbox without calling the model. I used it to compare the two profiles in a test repo.

```bash
codex sandbox -P :workspace -C . -- touch ~/probe.txt
```

`-P` selects the profile, `-C` sets the working directory, and everything after `--` is the command to test. Here are the results.

| Action | workspace | read-only |
| --- | --- | --- |
| Write in repo | Allowed | Blocked |
| Write `/tmp` | Allowed | Blocked |
| Write `~` | Blocked | Blocked |
| Write `.git/` | Blocked | Blocked |
| Network | Blocked | Blocked |
| Read `~/.ssh` | Allowed | Allowed |
| Read `auth.json` | Allowed | Allowed |

`~/.ssh` holds SSH keys, `~/.codex/auth.json` holds Codex's sign-in credentials, and the network test used `curl` against example.com. For every action the sandbox blocked, I ran it outside the sandbox first to make sure it worked.

According to the docs, `:workspace` allows writes to the working directory, `/tmp`, and `$TMPDIR` by default. It keeps `.git`, `.codex`, `.agents`, and `.aws` read-only within the workspace. That's why Codex can edit the code but, under the default settings, needs permission to run `git commit` outside the sandbox.

Since 0.180.0, that permission may not come from you. According to the [0.180.0 release notes](https://github.com/openai/codex/releases/tag/rust-v0.180.0), eligible `workspace-write` sessions now use auto-review by default. That's a second AI that allows or denies approval requests in your place. The approval policy section further down gives examples of what makes a session eligible.

## Protect keys and credentials with a permission profile

Both built-in profiles could read `~/.ssh` and `auth.json` in my tests. To block those reads, define your own permission profile, a named set of file and network permissions. The docs still mark profiles as beta.

Add the following to `~/.codex/config.toml`.

```toml
default_permissions = "guarded"

[permissions.guarded]
extends = ":workspace"

[permissions.guarded.filesystem]
"~/.ssh" = "deny"
"~/.codex/auth.json" = "deny"
```
{: file="~/.codex/config.toml" }

`guarded` inherits `:workspace`, so protections such as a read-only `.git` still apply. The two `deny` entries block reads and writes to the SSH directory and the credentials file. When I reran the read tests with this profile, both were blocked.

```text
$ codex sandbox -P guarded -C . -- ls ~/.ssh
ls: /Users/me/.ssh: Operation not permitted
$ codex sandbox -P guarded -C . -- head -c 1 ~/.codex/auth.json
head: /Users/me/.codex/auth.json: Operation not permitted
```

With `guarded` active, I could still write inside the repo and read `~/.codex/config.toml`. I also tried `ls ~/.ssh` in a `codex exec` session, and the sandbox blocked it there too.

On 0.180.0, even an approved command doesn't fully leave the sandbox once `deny` is set. According to the [source code](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/orchestrator.rs#L211-L244), approval only widens where the command can write, and the `deny` entries and the network setting stay as they are.

My own tests on that version cover only the network part: approved commands still couldn't reach a server on my machine (see the rules section below). I didn't test whether they can read a file marked `deny`.

According to the docs, if a loaded config file sets the older `sandbox_mode` or you pass `--sandbox` at launch, Codex falls back to the older sandbox settings. The `deny` entries in `guarded` then stop applying.

To check whether this applies to you, run the command below from the repo root. It searches your personal and project config files for `sandbox_mode`.

```bash
grep -sn sandbox_mode ~/.codex/config.toml .codex/config.toml
```

If it prints nothing and you don't launch Codex with `--sandbox`, the `deny` entries in `guarded` take effect.

`codex exec` is read-only by default, but `default_permissions` in your config applies to it too. After I set `default_permissions = "guarded"`, `codex exec` could create files in the repo. If a script relies on `codex exec` being read-only, recheck it after you set this profile.

## The approval policy decides whether Codex asks first

In 0.174.0, the approval policy flag `--ask-for-approval` accepts only two values. With `on-request`, Codex can request approval to run a command outside the sandbox, but you aren't always the one who reviews it. With `never`, it never prompts, and anything that needs approval fails.

According to the docs, the old `untrusted` approval policy is retired and can keep Codex from starting if it's still in a config file. Version 0.174.0 also rejects the old `--full-auto` flag with `unexpected argument`.

Without a permission profile, I usually start Codex one of these two ways.

```bash
# Daily work: writable workspace, ask before leaving it (the default in a version-controlled folder)
codex --sandbox workspace-write --ask-for-approval on-request

# Read code and discuss approaches without letting it edit files
codex --sandbox read-only --ask-for-approval on-request
```

If you've set `default_permissions` as in the previous section, leave out `--sandbox` so your profile's `deny` entries still apply.

During an interactive session, you can also switch permissions with `/permissions`. According to the docs, with `approvals_reviewer = "auto_review"`, a second AI allows or denies the approval requests that would otherwise stop and wait for you. A command that needs to run outside the sandbox is one example. Actions that can already run skip the review, and the sandbox boundary stays the same.

Since 0.180.0, you can get auto-review without that setting. The release notes say it's now the default in eligible `workspace-write` sessions, and that can include ones you start with the first command above. Two of the conditions, for example, are that you haven't set a reviewer yourself and that you're using OpenAI's own endpoint (the address Codex sends its requests to).

For the full list, see [Codex Auto-Review Tested: Does It Stop Deletes or Leaks?](/posts/codex-auto-review-tested/). If you'd rather review requests yourself, the setting is `approvals_reviewer = "user"`, and that post also covers how to apply it.

As of 2026-12-29, the [Auto-review docs](https://learn.chatgpt.com/docs/sandboxing/auto-review) say that on ChatGPT plans, eligible Auto-review checks don't count toward Codex usage limits.

`--dangerously-bypass-approvals-and-sandbox` (also `--yolo`) turns off the sandbox and approvals. The docs recommend using it only in an already isolated environment, such as a container or an isolated CI runner.

## Use rules to make exceptions for specific commands

Commands like `gh` and `git push` need the network, so they fail inside the sandbox. Rules let you decide, command by command, what happens instead: `allow` runs a matching command outside the sandbox (unless you've set `deny`), `prompt` requires approval, and `forbidden` blocks it.

On 0.180.0, if you've set up `guarded` as above, an `allow` rule still won't give a command network access. I suggest running commands that need the network yourself, in your own terminal, and leaving `guarded` as it is. The trade-off is that Codex can't look up pull requests (PRs) for you.

On 2026-12-31, I tested `allow` rules and auto-review on 0.180.0 with a script that sends one request to a server on my own machine. I did six `codex exec` runs with the same script, four with `deny` set and two without. Apart from `deny`, the two groups used the same settings. I hadn't picked a reviewer, so approval requests went to auto-review by default.

The table shows what let the script run and whether it connected.

| Allowed by | With `deny` | Without `deny` |
| --- | --- | --- |
| `allow` rule | Failed 2/2 | Connected 1/1 |
| Auto-review | Failed 3/3 | Connected 1/1 |

The table has seven results from six runs, because one run with `deny` counts in both rows. In that run, the `allow` rule let the script run, but the script couldn't connect. Codex then asked for approval, auto-review approved the request, and the script still couldn't connect.

The 0.180.0 [source code](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/sandboxing.rs#L261-L275) points the same way: with `deny` set, an `allow` rule doesn't loosen the sandbox at all. I didn't test `prompt` rules or approval by a person, but going by the [approval code](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/core/src/tools/orchestrator.rs#L211-L244), the network would stay off in those cases too.

I also didn't try real `gh` or `git push` commands, or any server outside my machine. My test version of `guarded` blocked a dummy key file, not the real `~/.ssh`. I passed that profile with the `-c` launch option and kept the rule in the test project, so neither was saved in `~/.codex/`.

If you'd rather let Codex use the network, the other option is to turn on network access in `guarded`. Add the lines below to `~/.codex/config.toml`.

```toml
[permissions.guarded.network]
enabled = true
```
{: file="~/.codex/config.toml" }

I tried these settings on 0.180.0 with `codex sandbox`, again passing them with `-c`. A command in the sandbox could then reach a server on my own machine, but it still couldn't read a file marked `deny`.

The cost of turning on the network is that every command in the sandbox can connect directly, without approval. The [Permissions docs](https://learn.chatgpt.com/docs/permissions) (checked 2026-12-31) say this access is unrestricted unless you also turn on the separate network proxy. So a command could send out any file it can read, and `deny` protects only the files you've listed.

Even with the network on, `git push` over SSH may still fail, because `deny` keeps it from reading the keys in `~/.ssh`. I haven't tested that, or whether `gh` can get its login credentials inside the sandbox.

Either way, I wouldn't remove `deny` just to get online. Without it, commands in the sandbox could read your keys again, and approved commands would run outside the sandbox entirely.

Rules live under `rules/` in the config directory and are written in Starlark, which looks a lot like Python. The docs still mark them as experimental.

The example below lets Codex look up a PR with `gh pr view` but requires approval for `git push`. Those two entries are for setups without `deny`.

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

The [Auto-review docs](https://learn.chatgpt.com/docs/sandboxing/auto-review) (checked 2026-12-31) say a command matching a `prompt` rule can go to auto-review. So since 0.180.0, in an [eligible session](/posts/codex-auto-review-tested/), a second AI may decide on `git push` instead of you.

To confirm these commands yourself, set `approvals_reviewer = "user"` in `~/.codex/config.toml`. Put it at the top level, before any heading such as `[permissions.guarded]`, or Codex will read it as part of that section.

`pattern` matches the start of a command, and the list `["view", "list"]` accepts either word in that position. `match` lists examples that Codex checks against the rule when it loads the file. Restart Codex after changing the rules.

Once the file is ready, `codex execpolicy check` shows which rule a command matches.

```bash
codex execpolicy check --rules ~/.codex/rules/default.rules -- git push origin main
```

```text
{"matchedRules":[{"prefixRuleMatch":{"matchedPrefix":["git","push"],"decision":"prompt","justification":"Let me confirm the branch before pushing"}}],"decision":"prompt"}
```

I also tested `gh pr view 12` and `rm -rf build` and got `allow` and `forbidden`, respectively. `gh pr merge 12` matched no rule. According to the docs, it falls back to the usual sandbox and approval settings.

According to the docs, Codex splits simple command chains joined with operators like `&&`, checks each part, and uses the strictest result. From strictest to loosest, the order is `forbidden`, `prompt`, `allow`, so one forbidden part blocks the whole chain. `execpolicy check` doesn't split them, though: when I passed it a whole chain, it reported no match, so test each part separately with that tool.

When Codex asks for approval in an interactive session, it sometimes offers to allow similar commands in the future. According to the docs, if you take that option, Codex saves the rule to `~/.codex/rules/default.rules`. Check which commands the rule would allow before accepting it, and remove any overly broad rules from that file.

## Hooks and MCP servers run outside the command sandbox

Hooks and MCP servers are programs Codex launches itself, not commands it runs on your behalf. To see what that means, I used a `touch` command that creates a file in my home directory. First, I confirmed that the read-only sandbox blocks it.

```text
$ codex sandbox -P :read-only -C . -- touch ~/codex-hook-probe.txt
touch: /Users/me/codex-hook-probe.txt: Operation not permitted
```

Then I used `-c` to set the same `touch` as a temporary `SessionStart` hook, which fires when a session starts, and ran `codex exec` with `--sandbox read-only`. Because the hook only existed for this run, I added `--dangerously-bypass-hook-trust` to skip its trust check.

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

This time, `~/codex-hook-probe.txt` appeared in my home directory: the sandbox was read-only, but the hook wrote the file anyway. According to the docs, permission profiles also cover only sandboxed commands, and MCP servers have their own settings.

Codex guards both with trust and review. It loads project hooks only after you trust the project, and new or changed hooks also need your review in `/hooks` before they can run. Project-configured MCP servers, on the other hand, start as soon as you trust the project; I tested that in [Claude Code and Codex: What Runs in an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/).

So I check what each hook or MCP server will run before I add it, just as I would with a command I'm about to type in my terminal.

For an example of connecting a server with `codex mcp add`, see [Chrome DevTools MCP: AI Performance Traces, Telemetry Off](/posts/chrome-devtools-mcp-performance-trace/).

## codex exec is read-only by default and can exit 0 when a write fails

`codex exec` runs a task without opening the interactive interface, which makes it handy for scripts and CI jobs, such as checks that run on every push. I asked it to create `hello.txt` in a test repo and list the files. `--ignore-user-config` skips my user config, so the output shows the defaults.

```bash
codex exec --ignore-user-config "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
approval: on-request
sandbox: read-only
...
The approval request failed, so I couldn’t create `hello.txt` in the read-only workspace.
```

The startup output showed `on-request`, but the approval request failed during this non-interactive run. `hello.txt` never appeared, and `codex exec` still exited with code `0`.

According to the docs, `codex exec` uses a read-only sandbox by default. So in CI, don't rely on the exit code alone. Check that any expected files exist and contain what you asked for, or use `-o` to save Codex's final message for your script to inspect.

If the task needs to write to the workspace, use `--sandbox workspace-write`. This is also the flag to use if an older script relied on `--full-auto` to allow workspace edits.

```bash
codex exec --ignore-user-config --sandbox workspace-write "Create a file named hello.txt containing the word hi using a shell command, then reply with the exact output of: ls"
```

```text
sandbox: workspace-write [workdir, /tmp, $TMPDIR]
```

This time, `hello.txt` appeared. The output confirmed that the working directory and the two temporary paths, `/tmp` and `$TMPDIR`, were writable.

The failed request above came from my read-only run on 0.174.0. Since 0.180.0, a `codex exec` action that needs approval may no longer simply fail. Going by the [release notes](https://github.com/openai/codex/releases/tag/rust-v0.180.0), an eligible run with `--sandbox workspace-write` sends the request to auto-review by default. If the request is approved, the action can reach outside the sandbox.

Also, `codex exec` only loads project config for trusted repos, and passing `--trust` saves that decision for future sessions. The untrusted repo post linked above shows what gets loaded once you trust a repo.

For GitHub Actions, the docs recommend the Codex GitHub Action. Pass `OPENAI_API_KEY` or `CODEX_API_KEY` only to the step that needs it, because build scripts and dependencies in the same job can read a job-wide variable.

For how this site uses Codex to review PRs, see [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/).

## Check changes with codex review before committing

`codex review` reports issues in your changes and leaves the edits to you. In a test repo, I added a docstring and a cap to a discount function, then asked Codex to review the uncommitted changes.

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

My docstring said the function returned the price after the discount, but the formula calculated the discount amount. Codex pointed out that when the cap hits 100%, the formula returns the original price instead of zero. It ran this review in the read-only sandbox and marked the issue `P2`, its priority label.

Use `--base main` to review the current branch's changes against `main`, or `--commit <SHA>` to review a single commit. For reviews on GitHub, see this site's setup linked in the previous section.

## Where user and project settings go

Settings shared across projects go in `~/.codex/`.

- `~/.codex/config.toml` holds model, sandbox, approval, and permission profile settings.
- `~/.codex/<name>.config.toml` holds the config you select with `-p <name>`.
- `~/.codex/rules/` and `~/.codex/hooks.json` hold your personal rules and hooks.
- `~/.codex/AGENTS.md` holds personal preferences that apply across projects, such as reply style.

Once you trust a project, Codex also reads settings in the repo.

- `.codex/config.toml` holds project settings, including MCP servers.
- `.codex/rules/` and `.codex/hooks.json` hold the project's rules and hooks.

Put instructions for Codex in the repo's `AGENTS.md`. For the order in which Codex reads them, see [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/).

When a setting appears in more than one place, the docs give this order of precedence.

1. Command-line flags and `-c` overrides
2. Project `.codex/config.toml` files, with the closest one to the working directory taking precedence
3. The config selected with `-p`
4. `~/.codex/config.toml`
5. Workspace-managed defaults
6. The system-wide `/etc/codex/config.toml`
7. Built-in defaults

Project config takes precedence over `~/.codex/config.toml` and can override the sandbox you set there. So before trusting a repo, look at its `.codex/config.toml`.

## Examples for common Codex tasks

- Share project instructions between Codex and Claude Code. [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/)
- Decide whether to give a task to Codex or Claude Code. [Codex vs Claude Code: Same Bug, Three Runs Each, Compared](/posts/claude-code-vs-codex-hands-on-comparison/)
- Check what loads when you trust a repo. [Claude Code and Codex: What Runs in an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/)
- Set up Codex to review PRs on GitHub. [AI PR Review With Codex and GitHub Actions: A Real PR](/posts/github-actions-ai-agent-pr-review/)
- Scan your own code. [Codex Security Tutorial: Scan Your Own Repo With cs scan](/posts/codex-security-cs-scan-repo/)
- Connect an MCP server. [Chrome DevTools MCP: AI Performance Traces, Telemetry Off](/posts/chrome-devtools-mcp-performance-trace/)
- Inspect a third-party skill before installing it. [npx skills add Tutorial: Review Skills Before You Install](/posts/npx-skills-add-install-review/)
- Write and test your own skill. [How to Write an Agent Skill: SKILL.md, Triggers, Tests](/posts/agent-skill-authoring-guide/)

## Retest permissions in the repo you work in

Codex's sandbox blocks writes and network access, but not reads, and it doesn't cover hooks or MCP servers. So I'd start with a permission profile that denies reads of `~/.ssh` and `auth.json`, and from then on run commands that need the network in my own terminal. Once the profile is set up, rerun the read tests in the repo you normally work in to make sure the settings Codex actually loads block both paths.

## Further reading

- Compare the Claude Code sandbox and hooks with Codex. [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/)
- Check third-party extensions for supply chain risks. [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/)
- Audit your setup with the OWASP checklist. [OWASP Agentic Top 10 Checklist: Audit Your AI Workflow](/posts/owasp-agentic-top-10-ai-workflow-checklist/)
