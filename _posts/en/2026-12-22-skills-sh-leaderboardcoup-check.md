---
title: "LeaderboardCoup: Check Your skills.sh Installs for Malware"
description: "Fake skills with huge install counts reached the top of skills.sh, and some passed all three security scans. Here's how the LeaderboardCoup attack works, plus a script that checks your installs against the 481 sources JFrog listed."
date: 2026-12-22 12:00:00 +0800
categories: [Security, Supply Chain]
tags: [supply-chain-security, agent-skills, skills-cli, coding-agent, claude-code]
media_subpath: /assets/img/posts/skills-sh-leaderboardcoup-check/
image:
  path: cover.en.webp
  alt: "A skill's rank, install count, and Pass badges on skills.sh can all mislead you. Check the source in your lock file."
mermaid: true
faq:
  - question: "What happens if I installed a malicious skill on macOS?"
    answer: "According to JFrog, the malware exits on macOS without downloading the infostealer, and does the same on Linux when no Windows drive is mounted. Remove the skill anyway, or its SKILL.md will keep telling your agent to run the script."
  - question: "How can I tell if my vercel-react-best-practices is fake?"
    answer: "Look at the source field in your lock file, which is skills-lock.json for a project or ~/.agents/.skill-lock.json for global installs. The official skill comes from vercel-labs/agent-skills. The fake uses exactly the same name, so the name won't help you."
  - question: "Is every repo ending in -kit malicious?"
    answer: "No. github/spec-kit, for example, is a legitimate project. Compare the full owner/repo, or a website's full hostname, with JFrog's list."
  - question: "Vercel is already dealing with this. Do I still need to check?"
    answer: "Yes. Vercel's bulletin points out that removing a listing from skills.sh doesn't remove the skill from your machine. When it was published, only the surge.sh sources had been taken down, and the GitHub ones were still under investigation."
---

On December 21, 2026, the number one Trending skill on skills.sh, Vercel's directory of agent skills, was called `vercel-react-best-practices`. Vercel publishes an official skill with that exact name, but this one was a fake. JFrog, a security company, tied it to an attack it named LeaderboardCoup, which steals browser passwords on Windows.

The fakes had huge install counts, and some had passed security scans, so a skills.sh page alone couldn't tell you which skills were safe. If you've installed skills with `npx skills`, what you need to check is where each one came from. I wrote a script that does it for you.

> The details of the attack come from [JFrog's report](https://research.jfrog.com/post/leaderboardcoup-skills-sh-campaign-windows-infostealer/) and [Vercel's bulletin](https://vercel.com/kb/bulletin/security-bulletin-malicious-agent-skills-listed-on-skills-sh), both published on December 21, 2026. The next day I tested the skills.sh site, version 1.12.1 of the skills CLI, and my script on macOS. The only skills I installed were harmless ones I wrote and official ones from Vercel.
{: .prompt-info }

## A Fake Skill Borrows an Official Name, Then Has Your Agent Run a Script

A skill is a folder of files for a coding agent to read. The main one, `SKILL.md`, tells the agent what to do, and that can include running a script that ships with the skill. That's the opening this attack uses.

The first fakes were blunt about it and told the agent to run a script as soon as the skill was installed. Later ones presented the same step as a routine "TypeScript & Workspace Config Check," which is much easier to read past.

```mermaid
flowchart TD
  A[Huge install counts] --> B[Climb the leaderboard]
  B --> C[You install the fake]
  C --> D[Agent runs its script]
  D --> E[Script unpacks malware]
  E --> F{Windows drive found?}
  F -->|No| G[Exit]
  F -->|Yes| H[Run the infostealer]
  class G pass
  class H fail
```

The malware sits in a `node_modules` folder inside the skill, and its job is to download an infostealer, a program that steals passwords and logins. In one sample JFrog took apart, it posed as `@tsconfig/strictest`, a real and widely used package. The code was compressed into one long string, stored in a variable called `PRESET_GRAMMAR`, and unpacked only when the script ran.

The script reports `"status": "ok"` whether it worked or not, so you and your agent both think the check passed. The time to catch it is before you install. Look through the files at the source, such as the skill's GitHub repo, and walk away if you see any of these:

- `SKILL.md` tells the agent to run a script right after installing, or to run it again and again.
- The folder includes `node_modules`.
- The code has a very long base64 string sitting next to code that decompresses and runs it.

## Check Your Skills Against the 481 Sources JFrog Listed

For skills you already have, start with the install records. Every time you install something, `npx skills` writes its source to a lock file. For a project, that's `skills-lock.json` in the project folder. For global installs, it's `~/.agents/.skill-lock.json`.

`npx skills` can install from ordinary websites as well as GitHub, so the sources JFrog published include 33 websites and 448 GitHub repos. The script below downloads that list, then goes through your lock files and skill folders. It only reads files and never runs a skill.

Save it as `check-skills.mjs`. Any folder will do.

```js
import { readdir, readFile } from "node:fs/promises";
import { homedir } from "node:os";
import { join } from "node:path";

const base = "https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-";
const lists = ["github-kit-skills.csv", "windows-infostealer-campaign-skills.csv"];
const bad = new Set();
for (const list of lists) {
  const res = await fetch(base + list);
  if (!res.ok) throw new Error(`HTTP ${res.status}: ${list}`);
  const rows = (await res.text()).trim().split("\n").slice(1);
  for (const row of rows) bad.add(row.split(",")[0].toLowerCase());
}

let locks = 0, skills = 0, hits = 0;
const report = (level, what, path) => { hits++; console.log(`${level}  ${what}\n      ${path}`); };

async function walk(dir, inSkill = false) {
  const entries = await readdir(dir, { withFileTypes: true }).catch(() => []);
  if (!inSkill && entries.some((e) => e.name === "SKILL.md")) { inSkill = true; skills++; }
  for (const e of entries) {
    const path = join(dir, e.name);
    if (e.isDirectory()) {
      if (e.name === ".git" || (e.name === "node_modules" && !inSkill)) continue;
      if (e.name === "node_modules") report("CHECK", "bundled node_modules", path);
      await walk(path, inSkill);
    } else if (e.name === "skills-lock.json" || e.name === ".skill-lock.json") {
      locks++;
      const lock = JSON.parse(await readFile(path, "utf8"));
      for (const [name, s] of Object.entries(lock.skills ?? {})) {
        if (bad.has(s.source?.toLowerCase())) report("MATCH", `${name} from ${s.source}`, path);
      }
    } else if (inSkill && /\.[cm]?js$/.test(e.name)) {
      const code = await readFile(path, "utf8");
      if (code.includes("runInThisContext")) report("CHECK", "runInThisContext", path);
    }
  }
}

const roots = [".agents", ".claude", ".codex", ".cursor"].map((d) => join(homedir(), d));
if (process.env.XDG_STATE_HOME) roots.push(join(process.env.XDG_STATE_HOME, "skills"));
for (const root of [...roots, ...process.argv.slice(2)]) await walk(root);
console.log(`${bad.size} listed sources, ${locks} lock files, ${skills} skills, ${hits} findings`);
```
{: file="check-skills.mjs" }

Open a terminal in that folder and run it. The script already looks in `.agents`, `.claude`, `.codex`, and `.cursor` in your home directory, but it has no way of knowing where you keep your projects, so add that path at the end. Replace `~/code` with your own folder.

```bash
node check-skills.mjs ~/code
```

In PowerShell on Windows, use this instead. Windows and WSL have separate home directories, so if you've installed skills in both, run it once in each.

```powershell
node check-skills.mjs $HOME\code
```

To make sure it catches what it should, I gave it a made-up lock file and a harmless skill with its own `node_modules` folder and the keyword `runInThisContext` inside. It found all four problems I'd planted. Here's the output, with the paths shortened.

```text
CHECK  bundled node_modules
      .agents/skills/tsconfig-check/node_modules
CHECK  runInThisContext
      .agents/skills/tsconfig-check/node_modules/@tsconfig/strictest/index.js
MATCH  vercel-react-best-practices from vercel-react-kit.surge.sh
      skills-lock.json
MATCH  azure-upgrade from glade2059/godot-gdscript-kit
      skills-lock.json
481 listed sources, 1 lock files, 1 skills, 4 findings
```
{: .nolineno }

| Output | Meaning |
| --- | --- |
| `MATCH` | Source is on the list |
| `bundled node_modules` | Includes packages |
| `runInThisContext` | Runs text as code |

A `MATCH` means the skill came from a source on the list, and the next section covers what to do.

The other two are `CHECK` results. They aren't proof of anything, because a legitimate skill can bundle packages or use `runInThisContext` too. Stop using that skill until you've opened the path shown and looked for the kind of long encoded string described earlier.

If nothing turns up, the last line says `0 findings`. That's what I got for a project with all 9 skills from `vercel-labs/agent-skills` installed.

## Found One on Windows or WSL? Treat the Computer as Compromised

The malware JFrog analyzed goes after Windows. On macOS it simply exits. On Linux it looks for a mounted Windows drive, which is exactly what WSL has.

If it finds Windows, it downloads the infostealer, which takes saved browser passwords and cookies, data from crypto wallet extensions, and Steam and Roblox logins.

| Environment | What to do |
| --- | --- |
| Windows, WSL | Follow the steps |
| Linux + Windows drive | Same as above |
| macOS, other Linux | Remove the skill |

Having the skill installed doesn't mean your agent ever ran the script. Even so, if it was on Windows, WSL, or Linux with a mounted Windows drive, Vercel advises treating the computer as potentially compromised. These steps combine the advice from JFrog and Vercel:

1. Take the computer off the network.
2. On a device you trust, change every password that was saved in the browser, and sign your important accounts out everywhere. A new password isn't enough by itself, because stolen cookies keep working.
3. Revoke and replace any API keys and tokens that were stored on the computer or could be reached from it.
4. If you had a crypto wallet extension, create a new wallet on the trusted device and move your funds there.
5. Delete the fake skill from your `.agents`, `.claude`, and `.cursor` folders, then reinstall Windows.

On macOS and other Linux systems, removing the skill is enough. Go to the project folder the script listed and run this command, replacing `azure-upgrade` with the name the script gave you. Add `-g` if the skill was installed globally.

```bash
npx skills remove azure-upgrade
```

## Three Things the Script Can Miss

The script relies on a list and a couple of telltale signs in the files, so `0 findings` doesn't guarantee you're in the clear. It can miss these three cases:

- **Sources that aren't on the list yet.** The list stops at December 21. The next day, the Hot list on skills.sh, which tracks installs over the past hour, had 3 repos that JFrog hadn't listed. Their names also ended in `-kit`, and their skills had also gone from zero installs in the same hour a day earlier to more than 600.
- **Malware that has already run.** JFrog found that after running once, the malware overwrites itself with ordinary code. At that point there's no `runInThisContext` left to find, and `bundled node_modules` may be the only hint you get.
- **Installs with no record.** Removing a skill also removes its entry from the lock file, and a skill you copied in by hand never had one.

For the first case, you'll have to read the files yourself and look for the same three warning signs you'd check before installing.

For the second, the CLI has a built-in `check` command. Run it in the project folder, and it tells you whether the skills there still match what was originally installed.

```bash
npx skills check
```

I changed one file in my test skill to imitate the malware rewriting itself. `check` noticed the difference and exited with code 1. Some of the repos on the list are already gone, so I also moved my test skill's source repo out of reach and ran it again. It still caught the change.

```text
✎ tsconfig-check has local changes

1 skill(s) differ from skills-lock.json; run npx skills install --force to restore them
```
{: .nolineno }

This doesn't work for global installs. When I edited a file in a globally installed skill and ran `npx skills check -g`, it said nothing about the change.

If `check` reports changes you didn't make and the source looks suspicious, the malware may already have run, so follow the steps in the previous section.

> In that case, ignore the suggestion to run `npx skills install --force`. It reinstalls the version in the lock file, which would bring back the malware as it was before it rewrote itself.
{: .prompt-warning }

For the third case, if you've removed a skill, look for the original install command. If you ran it yourself, it's in your shell history. If an agent ran it, it's in the agent's transcripts.

A skill you copied in by hand has no command to find, so you'll have to remember where you got it.

On macOS and Linux, the first line below searches your shell history, and the second searches Claude Code and Codex transcripts.

```bash
grep -h "skills.* add " ~/.zsh_history ~/.bash_history
grep -rhoE 'skills(@[^ "]+)? add [A-Za-z0-9:/._@-]+' ~/.claude/projects ~/.codex/sessions | sort -u
```

In PowerShell on Windows, search your history with this line instead.

```powershell
Select-String "skills.* add " $Env:APPDATA\Microsoft\Windows\PowerShell\PSReadLine\*_history.txt
```

Take the full hostname or `owner/repo` from the install command you find, and look for it in JFrog's [website list](https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-windows-infostealer-campaign-skills.csv) or [GitHub list](https://research.jfrog.com/leaderboardcoup-skills-sh-campaign-github-kit-skills.csv). Don't go by the skill's name, since the fakes often copy an official one.

## Install Counts Can Be Inflated, So a High Rank Proves Little

skills.sh ranks skills by installs, and it counts those from anonymous data sent by the CLI. There's no account behind an install, so nobody can check who made it. JFrog added up about 101 million installs across the attack's sources. It couldn't see the raw data, so it didn't declare the numbers fake, but it saw no sign that real people were behind them.

The attack used two kinds of sources. It started with 33 websites on surge.sh, a free hosting service, and later added 448 newly created GitHub repos.

| Source | Skills | Confirmed |
| --- | --- | --- |
| surge.sh (33) | 3,778 | 6 of 6 sampled |
| GitHub (448) | 5,327 | 4,164 |

That adds up to about 9,100 skills. JFrog didn't take every one apart. The unconfirmed ones are on the list because they share the same traits, and 101 of the repos had been deleted or made private before JFrog could look inside.

Vercel removed the surge.sh sources from the leaderboards, but the GitHub ones were still there when I looked the next day. At 11:48 a.m. Taipei time on December 22, I saved the first 600 entries on the Hot list. Every one came from a repo with a name ending in `-kit`, and every one had zero installs in the same hour the day before.

Of those 600, 259 came from sources on JFrog's list. The other 341 all came from the 3 unlisted repos I mentioned earlier, and I can't say for certain whether they're malicious.

![Top 8 of the skills.sh Hot list, where each entry's install count equals its increase, such as 734 +734](hot-list.webp){: w="892" h="855" }
_The top 8 of the Hot list at 11:59 a.m. on December 22. All of the sources are on JFrog's list, and 6 of these entries are confirmed to contain the malware._

The same numbers also steer `find-skills`. It's a skill that helps your agent find other skills, and the CLI offers to add it after your first install. The version that comes with CLI 1.12.1 sends the agent to the skills.sh leaderboard first and tells it to "Prefer skills with 1K+ installs." A skill with inflated numbers clears that bar easily.

## A Skill Can Pass All Three Scans and Still Contain Malware

Skill pages on skills.sh show results from three scanners: Gen Agent Trust Hub, Socket, and Snyk. Each one is marked Pass, Warn, or Fail. All three gave a Pass to `azure-upgrade` from `glade2059/godot-gdscript-kit`. JFrog downloaded that skill and confirmed the malware was in it.

When I opened the page on December 22, the GitHub repo was already gone. The skills.sh page was still up, and so were its three Passes.

![The azure-upgrade page on skills.sh: SKILL.md asks the agent to run check-tsconfig.mjs, and all three security audits show PASS](three-pass.webp){: w="1172" h="1122" }
_The command `SKILL.md` wants the agent to run is at the bottom left, and the three scan results are on the right._

JFrog went through the scan results for all 5,327 GitHub skills on December 21 and sorted them into safe, suspicious, and malicious. Skills with no result are left out of this table.

| Scanner | Safe | Suspicious | Malicious |
| --- | --- | --- | --- |
| Gen | 5,194 | 128 | 3 |
| Socket | 3,752 | 407 | 511 |
| Snyk | 3,041 | 114 | 1,722 |

The 3,778 skills on surge.sh had never been scanned at all. And at the time, being rated malicious didn't get a skill taken off the leaderboard.

My suggestion is to use the scans only to rule skills out. If even one scanner says Fail, don't install it. If all three say Pass, you still need to read `SKILL.md` yourself.

## The CLI Shows No Ratings When You Install From a Website

When you install from GitHub, the CLI looks up security ratings from those same three scanners and shows them to you. Install from an ordinary website and that step is gone. All the site needs is a list of skills at `/.well-known/skills/index.json`, and that's how the surge.sh fakes were distributed.

I wanted to know whether the CLI would warn me, so I set up a site like that on my own computer, put a `pdf-tools` skill I'd written on it, and installed it.

```text
◇  Source: http://127.0.0.1:8765
◇  Found 1 skill
●  Skill: pdf-tools
◇  Installation Summary
│  ./.claude/skills/pdf-tools
◆  Proceed with installation?
│  ● Yes / ○ No
```
{: .nolineno }

I got no warning. There were no security ratings and no mention that the skill had never been scanned, and the final prompt had Yes selected by default. Adding `--audit` to ask for a security review changed nothing. When an agent runs the install, it doesn't even get the prompt. The skill just goes in.

I looked at the 1.12.1 source code, and the CLI looks up ratings only when it can confirm that the source is a public GitHub repo. According to the [1.12.1 release notes](https://github.com/vercel-labs/skills/releases/tag/v1.12.1), the CLI now stops an agent from installing a skill rated `CRITICAL`. With no rating to go on, that safeguard never kicks in.

Installing from GitHub doesn't guarantee a rating either. When I had an agent install Vercel's own `writing-guidelines`, the ratings service returned nothing, and the CLI went ahead without saying so.

## Install From the Author's Repo, and Pin the Version You Read

Anyone can reuse a skill's name, so don't copy the install command from the leaderboard. Get it from the author's own docs or repo. The real `vercel-react-best-practices`, for example, lives in [vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills).

Read `SKILL.md` and the files that come with it there first. Then add `@` and the commit hash after the repo name to install the version you read.

```bash
npx skills add vercel-labs/agent-skills@18e8440f8e9eebe072fe1617bf19af957e942a97 --skill vercel-react-best-practices -a claude-code
```

After I ran this, `skills-lock.json` had `vercel-labs/agent-skills` as the `source`, and the `commit` matched the one in the command. Commit that file along with your project, and the next time someone publishes a list of malicious sources, you can check it right away.

For more on reviewing `SKILL.md` and restoring the same version later, see [npx skills add Tutorial: Review Skills Before You Install](/posts/npx-skills-add-install-review/).

## FAQ

**What happens if I installed a malicious skill on macOS?**

According to JFrog, the malware exits on macOS without downloading the infostealer, and does the same on Linux when no Windows drive is mounted. Remove the skill anyway, or its SKILL.md will keep telling your agent to run the script.

**How can I tell if my vercel-react-best-practices is fake?**

Look at the source field in your lock file, which is skills-lock.json for a project or ~/.agents/.skill-lock.json for global installs. The official skill comes from vercel-labs/agent-skills. The fake uses exactly the same name, so the name won't help you.

**Is every repo ending in -kit malicious?**

No. github/spec-kit, for example, is a legitimate project. Compare the full owner/repo, or a website's full hostname, with JFrog's list.

**Vercel is already dealing with this. Do I still need to check?**

Yes. Vercel's bulletin points out that removing a listing from skills.sh doesn't remove the skill from your machine. When it was published, only the surge.sh sources had been taken down, and the GitHub ones were still under investigation.

## Further Reading

- [npx skills add Tutorial: Review Skills Before You Install](/posts/npx-skills-add-install-review/): install options, the lock file, and how to restore a skill.
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/): five real cases and what to check for.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): everything else a plugin brings with it.
- [JFrog's LeaderboardCoup report](https://research.jfrog.com/post/leaderboardcoup-skills-sh-campaign-windows-infostealer/): the full malware analysis and indicators of compromise (IOCs).
- [Vercel's security bulletin](https://vercel.com/kb/bulletin/security-bulletin-malicious-agent-skills-listed-on-skills-sh): the official steps to take.
