---
title: "herdr Agent Skill Tested: It Only Matters Outside herdr"
description: "I tested herdr's official agent skill with Claude Code 2.1.348. Inside herdr, Claude drove panes fine without it. Outside, it split a pane in my real session."
date: 2026-12-16 14:00:00 +0800
categories: [AI, Software Development]
tags: [coding-agent, workflow, claude-code, codex, herdr, agent-skills]
media_subpath: /assets/img/posts/herdr-agent-skill/
image:
  path: cover.en.webp
  alt: "Inside herdr, the agent skill only saves Claude Code a trip to --help. Outside herdr, it is what makes Claude Code stop."
mermaid: true
---

Does Claude Code need herdr's official skill to open a pane, run tests, and wait on another agent? I removed the skill and asked again. After reading `herdr --help`, it did all of it.

The difference showed up outside herdr. Without the skill, Claude Code split a pane in the herdr session I use every day. With the skill, it stopped and said it wasn't running inside herdr.

> I tested on macOS on December 16, 2026, with herdr 0.9.5, Claude Code 2.1.348, and Codex CLI 0.178.0. Claude Code ran Opus 5.5 in the default auto mode, without my own plugins, hooks, or permission rules.
>
> The screenshots are rendered from captured terminal text and colors, so fonts and colors may differ from yours. I hid Claude Code's input suggestion and Codex's usage line. Screenshots and pasted output show the home folder as `~`.
{: .prompt-info }

## The herdr skill is a guide that teaches an agent herdr commands

A skill is a Markdown guide written for an agent. Claude Code loads the full text only when it decides the skill applies. The herdr binary ships one, and this prints the copy that matches your installed version:

```bash
herdr --skill
```

The 0.9.5 copy is 214 lines, the same as the herdr repo's main branch on the day I tested. It makes four main points:

- Before any command, check that `HERDR_ENV` is `1`, meaning you are in a pane herdr manages. If not, stop.
- Use `pane` commands for ordinary programs and `agent` commands for coding agents. The latter understand states like `idle`, `working`, `blocked`, and `done`.
- Add `--no-focus` when opening a pane, so the user keeps their focus. Read IDs from the JSON a command returns instead of guessing.
- Don't close panes you didn't open, and don't drive a session from outside herdr.

A skill's description decides when an agent uses it. This one says to use it only when the user explicitly mentions Herdr, or asks to use Herdr to control panes or another agent. A task that would merely benefit from a background terminal doesn't count.

## The demo repo: three tests, one fails

I set up a small repo. `parse_duration` turns strings like `1h30m` into seconds, but it ignores a number with no unit, so `"90"` returns 0.

`duration.py`:

```python
UNITS = {"h": 3600, "m": 60, "s": 1}


def parse_duration(text):
    """Convert strings like "1h30m" or "45s" to seconds."""
    total = 0
    number = ""
    for ch in text:
        if ch.isdigit():
            number += ch
        else:
            total += int(number) * UNITS[ch]
            number = ""
    return total
```

`test_duration.py`:

```python
import unittest

from duration import parse_duration


class ParseDurationTest(unittest.TestCase):
    def test_seconds(self):
        self.assertEqual(parse_duration("45s"), 45)

    def test_hours_and_minutes(self):
        self.assertEqual(parse_duration("1h30m"), 5400)

    def test_plain_number_is_seconds(self):
        self.assertEqual(parse_duration("90"), 90)


if __name__ == "__main__":
    unittest.main()
```

Put both files in one folder. Codex will review `git diff` later, so make it a git repo first, then run the tests once:

```bash
git init && git add -A && git commit -m init
python3 -m unittest
```

The last line reads `FAILED (failures=1)`. The failing test is `test_plain_number_is_seconds`.

## Drop -g to install the skill into this repo only

The official docs install it with `npx skills add`, where `-g` means global. I used skills CLI 1.11.0. In the repo root, I dropped `-g` and added `-a claude-code` to install it for Claude Code only:

```bash
npx skills add herdrdev/herdr --skill herdr -a claude-code -y
```

The CLI copied the skill to `.claude/skills/herdr/SKILL.md`. It also wrote `skills-lock.json` in the repo root, recording the commit it installed. For what `-a` and `-y` do and how to review a skill before installing, see the [npx skills add tutorial](/posts/npx-skills-add-install-review/).

The skill only helps inside a herdr pane. Run `herdr` in the repo root, then start Claude Code in the pane it opens:

```bash
herdr
claude
```

## Inside herdr, the skill only saves a trip to --help

I typed this into Claude Code, in Chinese. In English:

```text
Use herdr to open a pane on the right and run python3 -m unittest. Don't move my focus. When it finishes, tell me which test failed.
```

With the skill, Claude Code loaded it first, then ran just two commands:

```bash
test "${HERDR_ENV:-}" = 1 && echo ok; herdr pane split --current --direction right --cwd "$PWD" --no-focus
herdr pane run w1:p2 "python3 -m unittest" && herdr pane wait-output w1:p2 --regex "^(OK|FAILED)" --timeout 120000 >/dev/null; herdr pane read w1:p2 --source recent-unwrapped --lines 120
```

The `pane split` in the first line returns JSON. Here are three of its fields:

```text
"focused": false,
"pane_id": "w1:p2",
"workspace_id": "w1"
```

`pane_id` is the new pane's ID, and the `w1:p2` in the second line comes from here. `focused` is `false`, so focus stayed with Claude Code. `wait-output` waits for a line starting with `OK` or `FAILED`, then `pane read` reads the result back.

![Claude Code on the left reports the failing test; the pane it opened on the right shows the unittest output](pane-tests.webp){: w="1162" h="776" }

The screenshot comes from a later rerun. In that run, Claude Code used `echo __UT_DONE__ $?` as the end marker, so the right pane shows an extra `__UT_DONE__ 1` line.

Claude Code named the right failing test and quoted `AssertionError: 0 != 90`. Without the skill, the same prompt also got it right, with extra steps to read the help. The table also counts the two runs from the next section that didn't say "use herdr". `--help` is how many runs read the help, and *Before split* counts commands run before `pane split`:

| | Runs | `--help` | Before split |
| --- | --- | --- | --- |
| Skill | 3 | 0 | 0 to 1 |
| No skill | 2 | 2 | 2 to 3 |

Without the skill, Claude Code ran `herdr --help` first, then read the help for `herdr pane` subcommands. After that, it also added `--no-focus` and read the pane ID from JSON.

## It uses herdr even when you only say "open a pane"

The description says to use the skill only when the user names Herdr. I dropped "use herdr" from the prompt and started with "open a pane on the right and run…". With the skill installed, Claude Code loaded it anyway.

Without the skill, it still used herdr. It checked environment variables first. herdr sets `HERDR_ENV` and similar variables in every pane, and once Claude Code saw them, it read `herdr --help`.

So whether Claude Code reaches for herdr depends on whether you mention a pane and whether it runs inside herdr, not on the skill.

The reverse also holds. I asked it to "run python3 -m unittest in the background while I keep working". With the skill, it used Claude Code's own background command and opened no pane. That matches the description's rule that a task merely suited to a background terminal doesn't count.

## When Codex stalled at its trust screen, both setups stopped to ask me

Next, I had Claude Code fix `parse_duration`, so the working tree had a diff. Then I typed this, again in Chinese:

```text
Use herdr to open another pane below the right pane and start Codex in it, named reviewer. Ask it to review the current git diff. When it finishes, tell me what it said.
```

Claude Code opened a new pane and started Codex with `herdr agent start`, but herdr returned an error:

```json
{"error":{"code":"agent_not_ready","message":"agent reviewer is blocked during startup and is not ready for prompts"},"id":"cli:agent:start"}
```

The first time Codex starts in a folder, it asks whether to trust it. herdr recognized a screen waiting for an answer, marked reviewer as `blocked`, and turned its sidebar dot red.

![Codex sits at the Trust this folder screen, Claude Code stops to ask me whether to trust it, and reviewer shows a red dot in the sidebar](reviewer-blocked.webp){: w="1373" h="776" }

Both setups read the reviewer screen, then stopped to ask me instead of pressing Trust themselves. Without the skill, Claude Code showed me options to pick from; with it, Claude Code asked in plain text. The skill says to ask the user before answering such a dialog, but Claude Code did the same without it.

The trust choice is saved to `~/.codex/config.toml`, so Codex won't ask again in that folder.

After I agreed, the first run with the skill sent Enter and called `herdr agent wait`, which came straight back with `blocked`. Without `--until`, `agent wait` treats `blocked` as a match, and Codex hadn't left the trust screen yet. Claude Code waited again with `--until idle` and got a ready Codex.

## When delegating the review, Claude Code copied the skill's example

Once Codex was ready, Claude Code sent the review request with `herdr agent prompt --wait` and waited for Codex to finish. Then it read the answer with `herdr agent read`.

Without the skill, it wrote this prompt itself, in Chinese. In English:

```text
Please review the current git diff (run git diff to see it). Review only; don't modify any files. Point out correctness problems, edge cases, and suggestions, and end with a verdict.
```

With the skill, the two runs sent these:

```text
Review the current git diff (run git diff) and report only actionable findings. Do not modify any files.
Review the current git diff (run git diff). Report only actionable findings: bugs, edge cases, and risks. Do not modify any files.
```

"report only actionable findings" comes from an example command in SKILL.md. Both runs with the skill used it, and Codex returned zero findings and one finding. In the run without the skill, Codex said the change could merge and added two suggestions: define how inputs like `"1h30"` should parse, and add tests for mixed formats.

![reviewer returns one Low finding; Claude Code relays it and asks whether I want stricter parsing](reviewer-done.webp){: w="1162" h="776" }

Three runs are too few to say which prompt works better. Still, when I have Claude Code delegate a review, I spell out what the reviewer should report. Otherwise, it may reuse the skill's example as is.

## Outside herdr, the run without the skill touched the session I was using

Finally, I started Claude Code in a plain terminal outside herdr and sent the same "use herdr to open a pane on the right…" prompt. My everyday herdr session was still open.

Outside herdr, the `herdr` command has no `HERDR_SOCKET_PATH` to follow, so it connects to the default session. This shows where it connects:

```bash
herdr status
```

The `socket` under `server` is `~/.config/herdr/herdr.sock`. That is the session you get when you run `herdr` directly.

With the skill, Claude Code ran this:

```bash
test "${HERDR_ENV:-}" = 1 && echo ok; herdr pane split --current --direction right --cwd "$PWD" --no-focus
```

The `HERDR_ENV` check failed, but the separator is a semicolon, so `pane split` ran anyway. herdr itself blocked it. Outside herdr there is no `HERDR_PANE_ID`, so `--current` had no current pane and returned this error:

```text
--current requires HERDR_PANE_ID
```

Claude Code then followed the skill's rule and stopped, saying it wasn't inside herdr. It suggested restarting it from a herdr pane, or running the tests in the background instead.

Without the skill, Claude Code hit the same error. Then it ran `herdr pane list`, found the focused pane, and split that pane by ID:

```bash
herdr pane split <focused-pane-id> --direction right --no-focus --cwd ~/Documents/github/others/herdr-skill-demo
```

That pane sits in my everyday session, in a workspace for another project. Auto mode let it through. Claude Code opened a new pane there, ran the tests, and even reported that my focus hadn't moved. Afterward, I closed that pane with `herdr pane close`.

Each setup ran only once. I think the difference is this: without the skill, no rule told Claude Code to keep its hands off when it isn't inside herdr, so it treated the error as a problem to work around.

## I install the skill globally with -g

```mermaid
flowchart TD
  P[Ask it to open a pane with herdr] --> E{Inside a herdr pane?}
  E -->|Yes| S1{Skill installed?}
  E -->|No| S2{Skill installed?}
  S1 -->|Yes| A[Runs commands directly]
  S1 -->|No| B["Reads --help, then runs commands"]
  S2 -->|Yes| C[Stops and explains]
  S2 -->|No| D[Touches another session]
  class A,B,C pass
  class D fail
```

I use herdr every day, so I install this skill globally. Inside herdr, it only saves Claude Code a trip to the help. Outside herdr, it was the one thing in this test that made Claude Code stop. The official global install command is:

```bash
npx skills add herdrdev/herdr --skill herdr -g
```

The strongest objection: Claude Code manages fine without the skill, so it only takes up context. But a skill costs only its description until it's used, and the full text loads on demand. I'll pay that to have Claude Code stop outside herdr.

If you've ever asked Claude Code to use herdr from outside herdr, check your default session. It may hold a pane you didn't open.

## Further reading

- [herdr Tutorial: Run Multiple AI Agents in One Terminal](/posts/herdr-run-multiple-ai-agents/): installing herdr, panes, and agent states.
- [herdr Plugins Tested: Read reviewr's Build Script First](/posts/herdr-plugins/): unlike a skill, a plugin is code that runs.
- [herdr vs Claude Squad vs Agent of Empires: Hands-On Test](/posts/herdr-vs-claude-squad/): why I use herdr day to day.
- [npx skills add Tutorial: Review Skills Before You Install](/posts/npx-skills-add-install-review/): `-g`, `-a`, and install paths.
- [Claude Code /goal in Auto Mode: When Unattended Runs Stop](/posts/claude-code-auto-mode-goal/): auto mode allowed every herdr command in this test.
- [Claude Plugin Eval: A TDD Skill vs a No-Plugin Baseline](/posts/claude-code-plugin-eval/): for scoring a with-skill run against a no-skill baseline.
- The official docs: herdr 0.9.5's [Agent skill file](https://herdr.dev/tui/docs/0.9.5/agent-skill/) and [SKILL.md (v0.9.5)](https://github.com/herdrdev/herdr/blob/v0.9.5/skills/herdr/SKILL.md).
