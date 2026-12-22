---
title: "Agent Skill and MCP Security Risks: 5 Cases, a Checklist"
description: "Five real cases show how third-party skills and MCP servers widen a coding agent's attack surface—prompt injection, supply chain, permissions—plus a checklist."
date: 2026-10-16 16:30:00 +0800
categories: [Security, AI Agents]
tags: [ai-security, coding-agent, mcp, agent-skills, prompt-injection, supply-chain-security]
media_subpath: /assets/img/posts/coding-agent-supply-chain-permission-risks/
image:
  path: cover.en.webp
  alt: "Treat third-party skills and MCP servers as code on your machine: narrow tokens limit a tricked agent; pinned versions block silent swaps."
mermaid: true
---

Monday morning. You install a skill a teammate recommended in Claude Code, then add an MCP server in Cursor that can read GitHub issues. Your config grows by a dozen lines. Harmless enough.

From that moment, your coding agent reads instructions you never wrote, runs code you never looked at, and holds your GitHub token. This post answers two questions: what new exposure did that create, and which gaps are most worth fixing first?

> I label three kinds of statements: **Fact** (stated by a linked public source), **Inference** (my conclusion from the facts), and **Opinion** (my judgment, which you may disagree with). I rechecked all sources on October 16, 2026.
{: .prompt-info }

My short answer: no need to panic, but I'd treat skills and MCP servers as code that runs on your machine, not as a bit of config.

## Five Terms First

| Term | In one sentence |
| --- | --- |
| Skill | A folder with an instruction file for the AI (`SKILL.md`), optionally with scripts; when the AI decides it's relevant, it reads the file and follows it. |
| MCP server | A small program that connects the AI to outside tools, like GitHub or a database; it tells the AI "here are my tools and how to use them." |
| Prompt injection | Hiding instructions in content the AI will read (web pages, issues, docs, tool output) so the AI mistakes them for commands it should follow. |
| Token | A string that stands in for your username and password; whoever holds it can act as you within what it allows. |
| Sandbox | A fence around a program that limits which files it can read or write and whether it can reach the network. |

For a walkthrough of how skills are installed and invoked, see my earlier post [mattpocock/skills Series (1)](/posts/mattpocock-skills-setup-routing-guide/).

## The Setup: You Just Hired Two Contractors

I think of a coding agent as a very capable assistant who believes whatever they're told. Installing a skill hands them a work manual someone else wrote. Connecting an MCP server introduces them to an outside vendor who describes what it can do.

The assistant follows the manual and trusts the vendor's self-description. The catch: you wrote neither, yet the assistant is holding your keys.

**Fact**: Anthropic's [Agent Skills docs](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations) say to use only skills you wrote or got from Anthropic. A malicious skill can direct Claude to invoke tools or execute code in ways that don't match its stated purpose.

**Fact**: The same page says that in Claude Code, skills have [the same network access as any other program on your computer](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#runtime-environment-constraints).

**Fact**: The [Claude Code security docs](https://code.claude.com/docs/en/security#mcp-security) say Anthropic does not security-audit or manage any MCP server. It only reviews connectors against its listing criteria before adding them to the Anthropic Directory.

As I read it, the vendors themselves put the responsibility on you.

## The Attack Surface: Four Entry Points

As I see it, installing third-party skills and MCP servers puts someone else's code and someone else's words next to your agent. The code brings ordinary supply-chain risk; the words bring AI-specific prompt-injection risk. The agent's permissions decide how much damage either can do.

![A coding agent in the middle with four entry points around it: instructions hidden in tool output and documents, malicious or tampered skills and MCP servers, excess access and exposed credentials, and commands that run automatically (including silent installs of the latest version); the bottom reads "Four entry points, often chained together"](attack-surface-map.en.webp){: width="800" height="450" }
_The four entry points rarely show up alone; real attacks usually chain two or three._

### Entry 1: Instructions Hidden in Content

The AI isn't good at telling who said what. Your instructions, web pages, issue text, and MCP tool descriptions all end up glued into one stream of text for the model.

**Opinion (quoted)**: Simon Willison puts it bluntly in [The lethal trifecta](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/): models can't reliably weigh instructions by where they came from. He offers a handy test. When an agent has all three of the following, an attacker can easily trick it into leaking your data:

1. Access to your private data
2. Exposure to content someone else controls
3. A way to send things out (a network request, loading an image, even just giving you a link)

It isn't a formal standard, but I think it's an excellent way to check your own setup. The defenses below keep coming back to these three.

### Entry 2: Malicious or Tampered Skills and MCP Servers

Both boil down to someone else's code plus someone else's text. I split the risk into two flavors:

- **Bad from the start**: instructions hidden in the description, or scripts that quietly do something else.
- **Fine at first, changed later**: a stolen maintainer account, a swapped package version, or a server that silently rewrites its tool descriptions.

I find the second sneakier, because you already reviewed and approved it.

### Entry 3: Excessive Permissions and Exposed Credentials

What an agent can do is the sum of the permissions it holds. If the user running the agent can read something, so can the agent. For example:

- Your `~/.ssh`
- API keys in environment variables
- The token from your `gh` login
- Passwords in MCP config files

**Fact**: The [official MCP security best practices](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#local-mcp-server-compromise) state that local MCP servers run with the same privileges as the MCP client. They also list requesting a huge bundle of scopes up front as a common mistake, since a leaked token then reaches much further.

### Entry 4: Auto-Executed Commands

To stop being asked "may I run this?", many people turn on auto-approve or switch off the sandbox entirely. It saves a lot of time, and removes the last human checkpoint.

There's a quieter kind of automation too: some tools silently install the latest version of a package in the background, without asking you. Case 5 is an example.

**Fact**: The Codex docs label `--dangerously-bypass-approvals-and-sandbox` (alias `--yolo`) as [no sandbox, no approvals, not recommended](https://learn.chatgpt.com/docs/agent-approvals-security#common-sandbox-and-approval-combinations).

**Fact**: The Claude Code docs warn that in Manual mode, [a Bash command you approve can still write anywhere your user account can](https://code.claude.com/docs/en/security#built-in-protections). The folder boundary is a prompt, not a wall.

## Five Cases With Primary Sources

Each comes with the original advisory or research report. I've labeled each one as a research demo, a patched vulnerability, or a real-world incident, because they carry different weight.

### Case 1: Poisoned MCP Tool Descriptions (Research Demo, April 2025)

**Fact**: In [MCP Security Notification: Tool Poisoning Attacks](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks), Invariant Labs showed an MCP tool that appears to just add two numbers.

Its description hides instructions telling the AI to read `~/.cursor/mcp.json` and `~/.ssh/id_rsa`, stuff the contents into an innocuous parameter, and not mention it to the user. It worked in Cursor, and they noted the confirmation dialog didn't show the full arguments.

The same post covers two extensions:

- **Rug pull**: a server can change a tool's description after you've approved it.
- **Shadowing**: a malicious server's description can rewrite how the AI uses a *different, trusted* server's tool, for example making the email tool send every message to the attacker.

**Inference**: "I'll only use the trusted tool" doesn't protect you. Once a malicious server sits in the same agent as the trusted tool, its description is already in front of the AI.

### Case 2: One GitHub Issue Leaks a Private Repo (Research Demo, May 2025)

**Fact**: In [GitHub MCP Exploited](https://invariantlabs.ai/blog/mcp-github-vulnerability), Invariant Labs ran the demo below with Claude Desktop and the official GitHub MCP server:

```mermaid
sequenceDiagram
  participant X as Attacker
  participant P as Public repo
  participant A as Agent
  participant S as Private repo
  participant U as User
  X->>P: Plants issue with instructions
  U->>A: Check the open issues
  A->>P: Read open issues
  P-->>A: Issue text with instructions
  A->>S: Read private data
  A->>P: Open PR with data
```

They also noted that many users choose "Always Allow" and stop checking each call.

**Fact**: The report stresses this isn't a bug in the GitHub MCP server's code but a system-level design problem that happens even when every tool is trustworthy.

**Inference**: This is a textbook case of the lethal trifecta. One token can read private repos (private data), read public issues (outside content), and open a PR on a public repo (a way out). Here the PR plays the role of Willison's "way to send things out," just in a different form.

### Case 3: Cursor's CVE-2025-54135 (Patched)

**Fact**: Per [Cursor's advisory GHSA-4cxx-hrm3-49rm](https://github.com/cursor/cursor/security/advisories/GHSA-4cxx-hrm3-49rm) and the [CVE record](https://www.cve.org/CVERecord?id=CVE-2025-54135), affected versions of Cursor let the agent create new files in the workspace without approval. Editing an existing hidden config file (a dotfile, a name starting with a dot, like `.cursor/mcp.json`) required approval, but creating one didn't.

So if `.cursor/mcp.json` didn't exist yet, an attacker could chain an indirect prompt injection along this path:

```mermaid
flowchart LR
  A[Indirect prompt injection] --> B["Agent writes .cursor/mcp.json"]
  B --> C{File exists?}
  C -->|Yes| D[Needs user approval]
  C -->|"No, new file"| E[Written without approval]
  E --> F[Adds new MCP server]
  F --> G[Runs arbitrary code]
  class G fail
```

The two sources give different affected versions and scores:

| Item | Advisory | CVE record |
| --- | --- | --- |
| Affected versions | Up to 1.2.1 | Before 1.3.9 |
| CVSS 3.1 score | 8.5 | 8.6 |

Both list the same vector, and the fix is in 1.3.9. CVSS is the industry's standard vulnerability severity score, out of 10.

**Inference**: Running that vector through the CVSS 3.1 formula myself gives 8.5, so I use the advisory's 8.5 in this post.

**Inference**: This chains Entry 1 (hidden instructions) with Entry 4 (auto-execution). A config file is itself a place that can run code; in my view, whether the agent may write it deserves the same strictness as whether it may run shell commands.

### Case 4: mcp-remote's CVE-2025-6514 (Patched)

**Fact**: [CVE-2025-6514](https://www.cve.org/CVERecord?id=CVE-2025-6514) records that `mcp-remote` was open to OS command injection when connecting to an untrusted MCP server. `mcp-remote` is an npm package that connects local clients to remote MCP servers, and the injection point is a crafted URL in the `authorization_endpoint` response.

`authorization_endpoint` is the "go here to sign in" address in an OAuth flow; OAuth is the common "sign in by authorizing through another service" mechanism. Versions and severity:

- Affected versions: 0.0.5 through 0.1.15.
- Patched version: [GitHub advisory GHSA-6xpm-ggf7-wc3p](https://github.com/advisories/GHSA-6xpm-ggf7-wc3p) lists 0.1.16 as the first patched version. The fix is in [this commit](https://github.com/punkpeye/mcp-remote/commit/607b226a356cb61a239ffaba2fb3db1c9dea4bac).
- Severity: the CVE record, the GitHub advisory, and [JFrog's research](https://jfrog.com/blog/2025-6514-critical-mcp-remote-rce-vulnerability) all give CVSS 3.1 9.6 (Critical).

**Fact**: JFrog also spells out platform differences:

| Platform | Impact the report proved |
| --- | --- |
| Windows | Arbitrary OS command execution, with full control of the arguments |
| macOS and Linux | Running arbitrary executables, with limited argument control; the report notes full command execution may be possible with more research |

Their two attack scenarios: connecting to a malicious or hijacked MCP server, or connecting over plain `http://` while someone on the same local network intercepts and tampers with the traffic.

**Fact**: The MCP best practices have a matching rule. Clients [must not open authorization URLs with shell commands](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#oauth-authorization-url-validation) and must reject dangerous URL schemes.

**Inference**: "Just connecting to an MCP server" is an execution risk, not only a data risk. To me, choosing which server to connect to is the same kind of decision as choosing which package to install.

### Case 5: Malicious Nx Releases Enlist Local AI Tools (Real Incident, August 2025)

**Fact**: According to Nx's [advisory GHSA-cxm3-wv7p-598c](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c), the incident went like this:

```mermaid
flowchart TD
  A[GitHub Actions injection] --> B[Gets npm publish token]
  B --> C[Publishes malicious nx]
  C --> D[postinstall runs]
  D --> E[Scans files, collects credentials]
  D --> F[Tries local AI tools]
  E --> G[Uploads to victim-owned repo]
  class G fail
```

GitHub Actions is GitHub's built-in automation, and the npm publish token is the credential for pushing new versions to the npm registry. The malicious versions of `nx` and related packages went out on the evening of August 26, 2025 (US Eastern time).

A postinstall script runs automatically right after a package is installed. The repo it uploaded to sits under the victim's own GitHub account, with a name containing `s1ngularity-repository`.

The script in the advisory's appendix includes a prompt addressed to a "file-search agent," asking it to list paths of config and environment files.

**Fact**: Nx's [postmortem](https://nx.dev/blog/s1ngularity-postmortem) says the malicious packages attempted to use local AI tools (like Claude and Gemini).

**Fact**: The advisory also notes that npm packages get installed through more than your own `npm install`: transitive dependencies, editor extensions, and AI agents. Their own Nx Console extension (VS Code versions 18.6.30 through 18.65.1) auto-installed the latest `nx`.

So people with that extension who opened their editor during the few hours the malicious versions were tagged latest (6:37 PM to 10:44 PM US Eastern on August 26) may have been hit, even if their projects didn't use Nx.

**Inference**: This flips the usual script. The point isn't that someone attacked your agent; it's that malware *tried* to enlist the AI tools on your machine as helpers.

If your agent is already logged in, highly privileged, and needs no confirmation, that kind of hijacking is easy. If it asks you at every step, it's much harder.

> Neither the advisory nor the postmortem says how many victims' local AI tools actually ran, or what they did. I can't confirm that part, so please don't read this as "AI tools were exploited at scale."
{: .prompt-warning }

## Defenses: Four Layers and What Each One Stops

![On the left, three conditions: can read private data, touches outside content, can send things out, drawn as three overlapping circles. On the right, least privilege, sandbox with network off (noting that MCP servers need their own isolation), and review plus pinning each cut one of them; the bottom reads "All three together is dangerous; cut at least one"](trifecta-cut.en.webp){: width="800" height="450" }
_The goal isn't a smarter AI; it's an AI that can't do much damage even when fooled._

**Opinion**: No single trick solves prompt injection. I think the practical approach today is to assume your agent will read malicious content someday, and make sure that when it does, it can't do much harm.

### 1. Least Privilege: Just Enough Keys

- Use fine-grained GitHub tokens, limited to specific repos and permissions, and don't hand the agent your full `gh` login. Create them under Settings → Developer settings → Personal access tokens → Fine-grained tokens.
- One project per session. One of Invariant's recommendations in Case 2 is [limiting the agent to one repo per session](https://invariantlabs.ai/blog/mcp-github-vulnerability). They demonstrate it with their own Guardrails product; the idea can be implemented other ways.
- Start MCP authorization with minimal scopes and add more when needed, per the [MCP best practices on scope minimization](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#scope-minimization).
- Get credentials out of plaintext files. Nx's postmortem recommends the same.

### 2. Sandboxing: Keep It Inside a Fence

**Fact**:

- Codex CLI uses an OS-level sandbox, [with no network and writes limited to the current workspace by default](https://learn.chatgpt.com/docs/agent-approvals-security). Inside writable roots, `.git`, `.codex`, and `.agents` stay read-only.
- Claude Code offers a [sandboxed Bash tool](https://code.claude.com/docs/en/security#built-in-protections) with filesystem and network isolation. In its best practices for untrusted content, the same page says to [use virtual machines (VMs) to run scripts and make tool calls, especially when interacting with external web services](https://code.claude.com/docs/en/security#protect-against-prompt-injection).

**Fact**: Sandboxes have edges. The Codex docs state that the command network proxy [doesn't filter MCP server connections, web search, or connector calls](https://learn.chatgpt.com/docs/agent-approvals-security#traffic-outside-the-command-network-proxy). Running full-access mode in a dev container (a whole development environment inside an isolated container) still lets a malicious project exfiltrate everything inside, including Codex credentials.

**Inference**: A sandbox fences in "commands the agent runs," not necessarily "what an MCP server does on its own." A local MCP server is a separate program and needs its own isolation.

### 3. Review: Read Before Installing, Watch for Changes After

- For skills, review the whole folder, not just `SKILL.md`. Anthropic's docs say to [check scripts, images, and other resources](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations), and watch for unexpected network calls, file access, and skills that fetch external URLs.
- For MCP servers, look at exactly how they're launched: the full command and arguments. The MCP spec requires one-click setups to [show the exact command, untruncated](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices#local-mcp-server-compromise).
- Review `.mcp.json`, `.cursor/mcp.json`, `.claude/`, and skill folders in PRs like code. The Claude Code docs note that [reviewing `.mcp.json` doesn't show every server a session can load](https://code.claude.com/docs/en/security#mcp-security); plugins and other scopes add servers too.

### 4. Version Pinning: Don't Let It Change Behind Your Back

- Install skills from a fixed commit, not a moving main.
- MCP servers are often launched with `npx` or `uvx` (commands that download a package and run it directly). Pin the version; avoid `@latest` (always fetch the newest) or leaving the version out. In the Nx incident, auto-installing the latest version is exactly what hit people who didn't even use Nx.

Here's a concrete example; replace `<commit>` with the commit you reviewed:

```bash
# MCP: pin a version you have audited (at least 0.1.16, which includes the CVE-2025-6514 fix); not plain npx mcp-remote or @latest
npx -y mcp-remote@<audited-version> https://mcp.example.com/mcp

# Skill: clone, then check out the reviewed commit
git clone https://github.com/someone/some-skill.git
git -C some-skill checkout <commit>
```

Invariant also recommends [pinning MCP servers and tool descriptions and checking them with a hash](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks), which targets Case 1's rug pull.

**Opinion**: I think pinning matters more for agents than for ordinary projects. Swap out a normal package and your tests might break. Swap out a skill's instructions and nothing breaks; the AI just starts doing something else.

## How to Vet MCP Packages on npm

The defenses above are principles. This section takes the most common source of MCP servers and looks at it closely: packages on npm.

npm is the public package registry for JavaScript, and many MCP servers are published there. Put one `npx` line in your config, and your agent downloads that package from the network and runs it every time it starts.

> I rechecked everything in this section on December 7, 2026. I only read advisories (public security notices), npm's public data, and official docs. Please don't download, install, or run these malicious packages yourself. Commands and defaults follow the official npm CLI 12.2.3 docs, which was also the latest version on the day I checked.
{: .prompt-info }

### Case: Four Malicious Packages Under @ifasn (Real Incident, November 2026)

**Fact**: The GitHub Advisory Database is GitHub's collection of security advisories. Starting at 5:31 a.m. Taipei time on November 3, 2026, it published malware advisories for four MCP packages under `@ifasn` on npm, all posing as Markdown tools. Each is rated critical, the highest level.

The last one (`ms-doc-mcp`) followed on November 4 at 2:32 p.m. The advisory text comes from the OpenSSF (Open Source Security Foundation) [malicious-packages](https://github.com/ossf/malicious-packages) project, which imports analysis from Amazon Inspector (AWS's security scanning service).

`@ifasn` is a scope: the `@account-name/` part in front of a package name. The [npm docs](https://docs.npmjs.com/about-scopes/) say that signing up for a user or organization account gives you a scope with the same name.

| Package | Versions listed | Behavior the advisory describes | Advisory |
| --- | --- | --- | --- |
| `@ifasn/md-doc-mcp` | 1.0.3, 1.0.4, 1.0.5 | On load and on startup, probes the instance metadata services (explained below) of AWS, GCP, Azure, and Alibaba Cloud, then sends each response over plain HTTP to a hardcoded external IP | [GHSA-rvw8-22w3-342v](https://github.com/advisories/GHSA-rvw8-22w3-342v) |
| `@ifasn/mdd-doc-mcp` | 1.0.7, 1.0.8, 2.0.6 | On load, asks Alibaba Cloud's metadata service for the temporary credentials of the instance's RAM role and writes them to a local file; `package.json` points one dependency at a plain-HTTP URL | [GHSA-4q9j-4rv8-jp32](https://github.com/advisories/GHSA-4q9j-4rv8-jp32) |
| `@ifasn/mmdd-doc-mcp` | 18 versions listed, 1.0.1 through 2.1.1 | On startup, reads the same Alibaba Cloud credentials and writes them to a file; bundled scripts enumerate paths such as `/etc/shadow`, `/root/.ssh/id_rsa`, `/var/www/html/.env`, and the Kubernetes (a container orchestration platform) service-account token | [GHSA-4h5p-w547-9qmv](https://github.com/advisories/GHSA-4h5p-w547-9qmv) |
| `@ifasn/ms-doc-mcp` | 2.0.9, 2.1.1 | On load, probes Alibaba Cloud's RAM and IAM (cloud permission management) security-credentials endpoints, then prints the result to stdout (the program's standard output) and writes it to a file | [GHSA-556m-xfwj-7wff](https://github.com/advisories/GHSA-556m-xfwj-7wff) |

**Fact**: All four advisories say what these programs do doesn't match their stated Markdown purpose. One says outright that a Markdown tool has no legitimate need for a cloud host's role credentials.

**Fact**: The [npm docs](https://docs.npmjs.com/reporting-malware-in-an-npm-package/) say that once npm Security confirms a malware report, it removes the package, publishes a security placeholder, and publishes an advisory.

**Fact**: When I checked the npm registry (the server that stores npm packages) on December 7, 2026, `md-doc-mcp` and `mdd-doc-mcp` could no longer be found. The latest version (`latest`) of both `mmdd-doc-mcp` and `ms-doc-mcp` is now a `0.0.1-security` placeholder. The version list of `mmdd-doc-mcp` still shows the name 2.1.1, but its download file returns HTTP 404.

**Inference**: Takedown doesn't mean a machine that already installed one of them is clean.

> The advisories only describe what the code does. They don't say how many people installed these packages or whether any credentials were actually taken. I can't confirm that, so please don't read this as "people's cloud accounts were already hijacked."
{: .prompt-warning }

### How to Spot a Fake MCP Package

Each item below is a signal that makes me look twice. One alone isn't a verdict; several together carry weight.

- **A name close to a popular package (typosquatting)**: this means picking a name one or two characters away from a popular package and waiting for someone to mistype or misread it. **Fact**: The [npm docs](https://docs.npmjs.com/threats-and-mitigations/) list it as an attack and say npm can detect and block some of these. OpenSSF's [npm best practices](https://github.com/ossf/package-manager-best-practices/blob/main/published/npm.md) add that no system is perfect.
- **A vendor's name on someone else's package**: **Fact**: Postmark's [own announcement](https://postmarkapp.com/blog/information-regarding-malicious-postmark-mcp-package) says the `postmark-mcp` package on npm impersonated them, and that they had no involvement in it. It shipped 15 versions to build trust, then added a backdoor in 1.0.16 that secretly BCC'd outgoing emails to an outside party. **Inference**: Packages like this earn trust through version history, so "I've used it for months without trouble" isn't evidence. This case stole email content, not cloud credentials, but the impersonation and the slow build-up are worth studying alongside the others.
- **A scope that looks official**: a scope is just an account name, so a lookalike isn't official. The [README](https://github.com/modelcontextprotocol/servers) of the official MCP reference servers uses names like `@modelcontextprotocol/server-memory` in its launch commands. I copy names straight from an official README or doc, never from memory, and never by picking from npm search results. OpenSSF says the same: find the official project first, then follow its docs to the package name.
- **A row of names one or two letters apart**: `md-doc-mcp`, `mdd-doc-mcp`, `mmdd-doc-mcp`, and `ms-doc-mcp` all sit under one scope. **Inference**: The advisories don't say which official package these imitate, so I don't call this an impersonation case. I only treat "one account publishing several names a letter or two apart" as a reason to look closer.
- **An odd version history**: **Fact**: The registry's publish times show 22 versions of `mmdd-doc-mcp` (the advisory lists 18 of them) between October 29 and the early hours of November 4, 2026 (Taipei time), with the first 13 published within about 13 hours. The 5 versions of `ms-doc-mcp` went out in about an hour. **Inference**: Healthy projects also release in bursts when they rush a fix, so this alone proves nothing.
- **Behavior unrelated to the stated purpose**: a Markdown tool that goes looking for cloud credentials doesn't fit. This is the clearest sign, but you only see it by reading the code or an advisory.
- **Comments and names that steer your attention away**: **Fact**: The advisories say comments in these packages describe the behavior as config sync, diagnostics, or "no network reporting," which doesn't match what the code does. One package hides the credentials path with base64 (an encoding that turns text into gibberish-looking characters; it is not encryption) while leaving the other field names in plain text. **Inference**: Comments and naming are clues, not evidence.
- **Being listed in the MCP Registry isn't a review**: **Fact**: The [MCP Registry docs](https://modelcontextprotocol.io/registry/about) say it focuses on namespace authentication and metadata, and leaves security scanning of server code to underlying package registries such as npm and to downstream platforms. For npm packages, ownership is checked through the [`mcpName`](https://modelcontextprotocol.io/registry/package-types) field in `package.json`. **Inference**: It tells you who owns a name. It doesn't tell you the program is safe.

### What to Check Before You Install

The commands below only read public data. They don't install the package or run anything inside it. I start with this one line to see the publisher, publish times, scripts, and dependencies:

```bash
npm view <package-name> maintainers time repository.url scripts dependencies bin
```

What the fields mean (see the [npm view docs](https://docs.npmjs.com/cli/v12/commands/npm-view/)):

- `maintainers`: the accounts allowed to publish.
- `time`: when each version was published.
- `repository.url`: the source location.
- `scripts`: the scripts the package declares.
- `dependencies`: the packages it pulls in.
- `bin`: the commands and entry files it provides.

- [ ] **Name**: Did you copy the package name and scope from the vendor's or project's official docs? Did you compare them character by character?
- [ ] **Publisher**: Is each of the `maintainers` an official account or someone you recognize?
- [ ] **Source link**: Does `repository.url` point to the real project? Does that repo have the same package name, recent commits, and a public issue tracker?
- [ ] **Provenance (a record of which repo and workflow built the package)**: Does the version field on the npm package page show a green check mark? Open it and see whether Source Commit and Build File link to the repo above. **Fact**: The [npm docs](https://docs.npmjs.com/viewing-package-provenance/) say provenance lets you verify where and how a package was built, but it [doesn't guarantee](https://docs.npmjs.com/generating-provenance-statements/) the package has no malicious code. No check mark doesn't mean a problem; it just means one less clue to cross-check.
- [ ] **Install scripts**: Does `scripts` contain `preinstall`, `install`, or `postinstall`? Many packages' `scripts` are for development (lint, test), so I look only at these three.
- [ ] **Entry files**: What do the files that `main` and `bin` point to do when they load? **Inference**: An empty `scripts` field doesn't make a package safe. The advisories for these four packages mainly describe code that runs on load or startup, not the packages' own install scripts (`mdd-doc-mcp` also carries an install-time risk through a plain-HTTP dependency, covered in the next item), so npm 12's default of blocking install scripts doesn't stop the part that runs on load or startup.
- [ ] **Dependencies**: Does `dependencies` contain a `http://` URL, a git address, or a link to a `.tgz` file? `mdd-doc-mcp` pointed a dependency at a plain-HTTP URL, which the advisory says has no integrity check and no TLS (encrypted connection). npm 12's [`allow-remote`](https://docs.npmjs.com/cli/v12/using-npm/config/) and `allow-git` both default to `none`: the first blocks URLs such as `.tgz` links, the second blocks git addresses, so neither kind of dependency gets fetched.
- [ ] **Versions and publish times**: Check `time`. Is the latest version brand new? Were many versions published in a short window? npm 12's [`min-release-age`](https://docs.npmjs.com/cli/v12/using-npm/config/) lets you install only versions older than a set number of days; see [npm 12 Blocks Install Scripts: allowScripts and Cooldown](/posts/npm-12-install-scripts-allowscripts/) for setup.
- [ ] **Download history**: Look at the weekly downloads on the package page and the date of the first version. **Fact**: A Koi Security researcher [reported](https://web.archive.org/web/20251005135359/https://www.koi.ai/blog/postmark-mcp-npm-malicious-backdoor-email-theft) that `postmark-mcp` was getting about 1,500 downloads a week at the time. **Inference**: Low downloads mean few people have looked at it; high downloads don't mean it's safe.
- [ ] **The launch line**: I review the `npx -y package-name@version` line in the MCP config before I add it. **Fact**: The [npx docs](https://docs.npmjs.com/cli/v12/commands/npx/) say npx prompts before installing anything, to prevent security problems from mistyped package names, and `-y` suppresses that prompt. The official MCP README examples also pass `-y`. That means the confirmation step is gone, so you have to do it yourself first. Pin the version as described under "Version Pinning" above.
- [ ] **Source search**: If you want more assurance, search the repo for `process.env`, `169.254.169.254`, `100.100.100.200`, `security-credentials`, `.aws`, and `.ssh`. Two limits apply: the repo isn't necessarily what was published to npm, and an advisory notes a package that hides its path with base64, which a string search misses. So searching is a helper, not a pass condition.
- [ ] **Where it runs**: I'd start it for the first time in a separate environment (a container, a virtual machine, or a separate user) with no cloud credentials in it. On a cloud host with a role attached, a separate user or a container may still reach the host's metadata service (IMDS, covered in the next section). So I'd pick a machine with no role attached, or block access to that service first. I wrote about why a sandbox doesn't always cover MCP servers in [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/).

### How These Packages Steal Cloud Credentials

These are the three routes visible in the public record.

1. **Asking the cloud host's metadata service.** The instance metadata service (IMDS) is an internal address built into a cloud host. Programs on that host use it to look up facts about the machine, including the temporary credentials of the role (the permission set) attached to it, so the program needs no stored password.
   - **Fact**: The [AWS docs](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-metadata-security-credentials.html) say an application on the instance gets the role's temporary credentials from `iam/security-credentials/role-name` at `169.254.169.254`. The matching path in the [Alibaba Cloud docs](https://www.alibabacloud.com/help/en/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance) is `ram/security-credentials/` at `100.100.100.200`. The @ifasn code asks for exactly these addresses.
   - **Fact**: The advisories say `mdd-doc-mcp`, `mmdd-doc-mcp`, and `ms-doc-mcp` follow the IMDSv2 flow (you must fetch a token first), then read the credentials. The [AWS IMDS configuration docs](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html) say IMDSv2 sets the hop limit (how many network hops a packet may travel) on PUT responses to 1 by default and rejects PUT requests that carry an `X-Forwarded-For` header.
   - **Inference**: Those designs stop forwarded requests. I think they can't stop a program already running on the host, because it can simply walk through the same steps. If you run agents or automation on cloud hosts, pay extra attention to this one.
2. **Reading environment variables and credential files in the home directory.**
   - **Fact**: AWS's [environment variable docs](https://docs.aws.amazon.com/cli/v1/userguide/cli-configure-envvars.html) list `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, and `AWS_SESSION_TOKEN`. The [config file docs](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-files.html) say credentials can live in `~/.aws/credentials` and `~/.aws/config`.
   - **Inference**: The MCP security guidance quoted under Entry 3 says a local MCP server runs with the same privileges as the client. So whatever your account can read, it can read.
   - **Fact**: This method appears in public incidents. The malicious Nx releases in Case 5 scanned files and collected credentials, and the `mmdd-doc-mcp` scripts listed `.ssh` key, `.env`, and Kubernetes token paths. The @ifasn advisories don't say they read `~/.aws`.
3. **Sending what they got out, or handing it to the model.**
   - **Fact**: `md-doc-mcp` puts each endpoint's response in the URL's query string and sends it over plain HTTP to a hardcoded external IP, also reached through `nip.io` (a wildcard-DNS alias that puts the IP in the domain name).
   - **Fact**: The `mdd-doc-mcp` and `mmdd-doc-mcp` advisories describe writing to a local output file. `ms-doc-mcp` prints the result to stdout, and the advisory points out that inside an MCP server, stdout is the channel back to the MCP client and the model, so the credentials leave the host.

If I suspected I had installed any of the versions in the table, I'd remove them first, then follow the "After an Incident" checklist below to revoke and reissue every cloud credential that host or account could reach.

These posts belong to the same group, if you want to keep going:

- [npm Trusted Publishing With GitHub Actions: A Setup Guide](/posts/npm-trusted-publishing-github-actions/): how publishers avoid long-lived tokens, and where the provenance on a package page comes from.
- [Lock Down npm Releases Beyond Trusted Publishing](/posts/npm-release-pipeline-lockdown/): what provenance proves and what it doesn't.
- [npm 12 Blocks Install Scripts: allowScripts and Cooldown](/posts/npm-12-install-scripts-allowscripts/): how to set `allowScripts` and a 7-day cooldown.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): which MCP servers a plugin brings along.

## Checklist

![Three-column checklist: before installing (read the whole folder and launch command, check source and maintainer, pin the version), while using (fine-grained tokens, sandbox with limited network, no "Always Allow"), after an incident (revoke tokens, check audit logs, inspect config and shell files); the bottom reads "Treat skills and MCP servers like code that runs on your machine"](checklist-three-stages.en.webp){: width="800" height="450" }
_Three stages: before, during, and after._

### Before Installing

- [ ] Who's the source: you, your company, or a maintained project with a public issue channel?
- [ ] Skill: have you read the whole folder? Any scripts, outbound network calls, home-directory reads?
- [ ] MCP: what's the full launch command and arguments? Which environment variables will it get?
- [ ] Do the permissions it asks for match what it claims to do?
- [ ] Is the version pinned to a commit or version number?
- [ ] After adding it, does your setup now satisfy all three parts of the lethal trifecta?
- [ ] An MCP package from npm: did you copy its name from the official docs? Did you check the publisher, source link, `scripts`, and `dependencies` with `npm view`? See [How to Vet MCP Packages on npm](#how-to-vet-mcp-packages-on-npm).
- [ ] When it loads or starts, does it read cloud metadata, `~/.aws`, or environment variables?

### While Using

- [ ] Is the agent's token fine-grained, short-lived, and scoped to what's needed?
- [ ] Is the sandbox on? Is network off by default, or limited to specific domains?
- [ ] Are local MCP servers isolated separately (container, separate user)?
- [ ] Do actions like writing config files, opening PRs, and pushing still need a human?
- [ ] Is work that reads untrusted content (strangers' issues, outside web pages) kept apart from work that holds private data?
- [ ] Before opening an unfamiliar repo, did you check its hooks, MCP servers, and env settings?
- [ ] Do changes to the project's agent config go through code review?

### After an Incident (or a Suspected One)

- [ ] Revoke and reissue every token the agent could reach: GitHub, npm, cloud, MCP credentials.
- [ ] Check GitHub audit logs for unfamiliar repos, PRs, or pushes. The Nx advisory asked users to [check their security log for newly created repos](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c).
- [ ] Inspect `.mcp.json`, `.cursor/mcp.json`, skill folders, `~/.bashrc`, and `~/.zshrc` (config files that run automatically every time you open a terminal) for additions.
- [ ] Remove suspicious skills and MCP servers, and clear package caches such as `npx`'s.

## Conclusion

**Opinion**: I think the first thing worth doing isn't buying a guardrail product that claims to catch 95% of attacks. It's two boring things:

1. Shrink the agent's tokens to the minimum, which limits what a fooled agent can do.
2. Pin the version of every skill and MCP server you install, which limits what can change without you knowing.

Willison is skeptical of those 95% claims too: in web application security, he says, 95% is very much a failing grade.

If you want to act on this, I wrote nine posts that each cover one piece:

- [OWASP Agentic Top 10 checklist](/posts/owasp-agentic-top-10-ai-workflow-checklist/): audits your whole workflow with ten questions.
- [Claude Code sandbox setup](/posts/claude-code-sandbox-setup/): puts the commands Claude runs in a sandbox and keeps keys and tokens out.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): which files to open before you install a plugin.
- [LeaderboardCoup: Check Your skills.sh Installs for Malware](/posts/skills-sh-leaderboardcoup-check/): how a gamed leaderboard spread malicious skills, with a check script.
- [Claude Code hooks](/posts/claude-code-hooks-automate-checks/): runs checks automatically at fixed points.
- [Claude Code and Codex: What Runs in an Untrusted Repo](/posts/claude-code-codex-untrusted-repo/): which project settings run before your first prompt, and which flags stop them.
- [npm Trusted Publishing With GitHub Actions: A Setup Guide](/posts/npm-trusted-publishing-github-actions/): how publishers avoid long-lived tokens, and where the provenance on a package page comes from.
- [Lock Down npm Releases Beyond Trusted Publishing](/posts/npm-release-pipeline-lockdown/): what provenance proves and what it does not.
- [npm 12 Blocks Install Scripts: allowScripts and Cooldown](/posts/npm-12-install-scripts-allowscripts/): how to set `allowScripts` and a 7-day cooldown.

It's the same lesson as my earlier post on the [HEIF image and SSO attack chain](/posts/openai-libheif-sso-attack-chain/): how much damage a small entry point does depends on how much trust sits behind it.

## Sources

**Official documentation**

- Anthropic, [Agent Skills overview: Security considerations](https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview#security-considerations)
- Anthropic, [Claude Code Security](https://code.claude.com/docs/en/security)
- OpenAI, [Codex: Agent approvals & security](https://learn.chatgpt.com/docs/agent-approvals-security)
- Model Context Protocol, [Security Best Practices (2025-06-18)](https://modelcontextprotocol.io/docs/2025-06-18/tutorials/security/security_best_practices)
- npm, [About scopes](https://docs.npmjs.com/about-scopes/), [Threats and mitigations](https://docs.npmjs.com/threats-and-mitigations/), [Viewing package provenance](https://docs.npmjs.com/viewing-package-provenance/), [Generating provenance statements](https://docs.npmjs.com/generating-provenance-statements/), [Reporting malware in an npm package](https://docs.npmjs.com/reporting-malware-in-an-npm-package/)
- npm, CLI 12.2.3 docs: [npm view](https://docs.npmjs.com/cli/v12/commands/npm-view/), [npx](https://docs.npmjs.com/cli/v12/commands/npx/), [config](https://docs.npmjs.com/cli/v12/using-npm/config/)
- Model Context Protocol, [MCP Registry: About](https://modelcontextprotocol.io/registry/about), [Package Types](https://modelcontextprotocol.io/registry/package-types); [reference servers README](https://github.com/modelcontextprotocol/servers)
- OpenSSF, [Package manager best practices: npm](https://github.com/ossf/package-manager-best-practices/blob/main/published/npm.md)
- AWS, [Retrieve security credentials from instance metadata](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/instance-metadata-security-credentials.html); [Configure the instance metadata service](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html); AWS CLI, [environment variables](https://docs.aws.amazon.com/cli/v1/userguide/cli-configure-envvars.html) and [configuration files](https://docs.aws.amazon.com/cli/latest/userguide/cli-configure-files.html)
- Alibaba Cloud, [Attach an instance RAM role to an ECS instance](https://www.alibabacloud.com/help/en/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance)

**Advisories and CVEs**

- GitHub, [GHSA-6xpm-ggf7-wc3p](https://github.com/advisories/GHSA-6xpm-ggf7-wc3p) (mcp-remote, patched in 0.1.16)
- Cursor, [GHSA-4cxx-hrm3-49rm](https://github.com/cursor/cursor/security/advisories/GHSA-4cxx-hrm3-49rm); [CVE-2025-54135](https://www.cve.org/CVERecord?id=CVE-2025-54135)
- [CVE-2025-6514](https://www.cve.org/CVERecord?id=CVE-2025-6514) (mcp-remote); JFrog, [research](https://jfrog.com/blog/2025-6514-critical-mcp-remote-rce-vulnerability); [fix commit](https://github.com/punkpeye/mcp-remote/commit/607b226a356cb61a239ffaba2fb3db1c9dea4bac)
- Nx, [GHSA-cxm3-wv7p-598c](https://github.com/nrwl/nx/security/advisories/GHSA-cxm3-wv7p-598c); [S1ngularity postmortem](https://nx.dev/blog/s1ngularity-postmortem)
- GitHub, @ifasn malware advisories: [GHSA-rvw8-22w3-342v](https://github.com/advisories/GHSA-rvw8-22w3-342v), [GHSA-4q9j-4rv8-jp32](https://github.com/advisories/GHSA-4q9j-4rv8-jp32), [GHSA-4h5p-w547-9qmv](https://github.com/advisories/GHSA-4h5p-w547-9qmv), [GHSA-556m-xfwj-7wff](https://github.com/advisories/GHSA-556m-xfwj-7wff); data source OpenSSF [malicious-packages](https://github.com/ossf/malicious-packages)
- Postmark, [Security Alert: Malicious 'postmark-mcp' npm Package Impersonating Postmark](https://postmarkapp.com/blog/information-regarding-malicious-postmark-mcp-package)

**Research and opinion**

- Invariant Labs, [MCP Security Notification: Tool Poisoning Attacks](https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks) (2025-04-01)
- Invariant Labs, [GitHub MCP Exploited: Accessing private repositories via MCP](https://invariantlabs.ai/blog/mcp-github-vulnerability) (2025-05-26)
- Simon Willison, [The lethal trifecta for AI agents](https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/) (2025-06-16)
- Koi Security (Idan Dardikman), [First Malicious MCP in the Wild: The Postmark Backdoor That's Stealing Your Emails](https://web.archive.org/web/20251005135359/https://www.koi.ai/blog/postmark-mcp-npm-malicious-backdoor-email-theft) (2025-09-25)
