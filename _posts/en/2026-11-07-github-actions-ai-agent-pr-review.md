---
title: "AI PR Review With Codex and GitHub Actions: A Real PR"
description: "What GitHub Actions checks, Codex AI review, and human approval each cover on this site's PR #29, with a copyable prompt and re-check steps for new commits."
date: 2026-11-07 00:00:00 +0800
categories: [AI, Software Development]
tags: [github-actions, coding-agent, code-review, codex, ci]
mermaid: true
media_subpath: /assets/img/posts/github-actions-ai-agent-pr-review/
image:
  path: cover.webp
  alt: "Before merging, separate what the automated checks, the AI review, and a person each verified, and which version they saw."
---

The article is finished and submitted for review. GitHub's automated checks are green, and the AI raised no issues. Ready to merge? Not so fast. I would still check three things:

- Which version did the AI review?
- Did the automated checks confirm that external links still work?
- Did anyone look again at the translation fixes added after the review?

This post uses a real article review on this site to show how GitHub Actions and an AI agent can form a review process you can trace from start to finish. Three terms come up constantly:

- **PR (pull request)**: a request to have a set of changes reviewed before they are merged into the published version.
- **Commit**: a saved record of one version. Fixes added after a PR is opened become new commits.
- **AI agent**: an AI assistant that can read files, compare content, and raise issues on its own. The review visible on this site's public PRs comes from OpenAI's Codex.

Other terms are explained where they first appear.

The problem I want to solve is concrete: **for every review, be able to say what was checked, which version was checked, and what still needs a human decision.**

> **Scope**: I checked this site's source and public PR records on 2026-11-07 and rechecked the Codex and GitHub docs on 2026-11-24. Site configuration is as of commit [`15a6041`](https://github.com/justmaocom/justmaocom.github.io/tree/15a6041c0974248f91f3dd678a35ace5d1bec995); the example is merged [PR #29](https://github.com/justmaocom/justmaocom.github.io/pull/29). The custom Codex Action near the end is only an extension example.
{: .prompt-info }

## If Content Changes After Review, Record Which Version Was Reviewed

I think it is worth recording who checked what, and which version, whenever:

- Changes continue after a review finishes, such as wording edits, translation fixes, or link changes.
- The same content exists in several languages, or describes how an external tool behaves.
- You already have automated checks and AI review, but cannot say what each one covers.

The example here, PR #29, meets the first two conditions.

## The Two Automated Checks This Site Already Has

### Actions: Fixed-Rule Checks

**GitHub Actions** is GitHub's built-in automation service. When an event you specify happens in a repository (where the site's source files and change history are stored), it runs the configured work. A few related terms:

- **Workflow**: one automation configuration file.
- **Job**: a separately run unit of work inside a workflow.
- **CI** (continuous integration): rerunning the same checks on every change. A CI workflow can also deploy the site, but deploying is not a check.

This site's [Build and Deploy workflow](https://github.com/justmaocom/justmaocom.github.io/blob/15a6041c0974248f91f3dd678a35ace5d1bec995/.github/workflows/pages-deploy.yml) has three jobs:

| Job | What it does | What success shows |
| --- | --- | --- |
| `build` | Builds the production site with Ruby 3.4, checks localized URLs, then runs html-proofer to check page links | The site builds, and the URLs and internal links covered by the checks meet the rules |
| `lib` | Runs `npm ci` and `npm run sync-lib`, then checks `assets/lib` | Committed frontend assets match the locked npm dependencies |
| `deploy` | Waits for both jobs to pass, then deploys to GitHub Pages (GitHub's site hosting service) | The published artifact passed those checks |

Three events trigger this workflow, and only a PR stops short of deployment:

```mermaid
flowchart LR
  PR[pull_request] & PS["push to main/master"] & WD[Manual dispatch] --> B[build] & L[lib]
  B & L -->|Both pass| D{Triggered by a PR?}
  D -->|Yes| N[No deploy]
  D -->|No| DP[Deploy to Pages]
  class DP pass
  class N fail
```

The condition on `deploy` is `github.event_name != 'pull_request'`, so a PR check does not publish the site directly. A direct push to `main` or `master`, or a manual dispatch, also deploys without any PR merge.

Push and `pull_request` also filter paths differently. `paths-ignore` on push excludes only `.gitignore`, `README.md`, and `LICENSE`. `pull_request` has no path filter, so an article-only PR still runs `build` and `lib`.

These fixed rules have clear limits; passing them does not mean the content is right:

- html-proofer uses `--disable-external`, so **whether external links are valid is outside that check's scope**.
- `check-i18n.rb` checks URLs in each language's `og:url`, search data, feed, sitemap, and related output. It cannot tell whether the English reads naturally or whether the Simplified Chinese retains Taiwan-specific phrasing.

### Codex: AI Review Inside the PR

The second check appears in the PR discussion. [The Codex summary on PR #29](https://github.com/justmaocom/justmaocom.github.io/pull/29#issuecomment-6655342679) shows one completed Codex Code Review. The trigger column in the summary's table says PR opened.

The comment comes from Codex's GitHub integration (the `chatgpt-codex-connector` account), which is not part of the workflow above. So the absence of `openai/codex-action` (the custom Codex Action covered near the end) from the workflow does not mean the site has no AI review. Nor did Actions start this review.

In my view, compared with fixed rules, AI review is good at reading prose, comparing claims, and spotting issues that take reasoning to find.

## Case Study: PR #29 Changed After Its Review

I submitted this PR for review. It added the [pstack series guide](/posts/pstack-series-guide/) in all three languages and updated the navigation links in four earlier articles in each language. I describe how this site maintains its three language versions in [Multilingual Jekyll Blog With Polyglot and hreflang](/posts/jekyll-blog-three-languages/).

To tell which version was reviewed, you need version identifiers. Each commit has a unique string of letters and digits called a **SHA**; I show only the first seven characters here. A PR's latest commit at any given moment is its **head**.

Only two versions matter here:

- [`6857f1f`](https://github.com/justmaocom/justmaocom.github.io/commit/6857f1fc9eae761b018d8c48ad6b77c017d991ab): the initial version. The Codex summary names this as the reviewed commit, with a completed status and no findings (issues raised by the review).
- [`ff4455b`](https://github.com/justmaocom/justmaocom.github.io/commit/ff4455b570ad97936f0cce3083fdf8c4ccfecee3): the head before merge. After the initial version, one commit revised the prose in all three languages. This final commit then changed a GitHub directory link from `blob` to `tree` and changed the Simplified Chinese “关光” to “关掉.”

The conclusion I can support is narrow. **The Codex review in that summary covered the initial `6857f1f`. It cannot establish that the final `ff4455b` was covered by the same review.** I do not assume Codex ran checks the summary omits, or that nobody reviewed the later changes.

To me, the two fixes in that final commit show why the work needs several kinds of review:

- Whether a GitHub link path is correct calls for checking the source or running a separate external-link check.
- A phrase such as “关光” calls for language editing.

Neither a successful build nor the absence of AI findings covers both on its own.

## Dividing the Work: Fixed Rules, AI Reasoning, Human Approval

I would start with this site's existing Actions workflow and Codex integration, and have Actions, Codex, and a person each supply evidence on the same PR:

```mermaid
flowchart TD
  A[Open PR or push another commit] --> B["Actions: build and deterministic checks"]
  A --> C["Codex: review the changes"]
  B --> D[Match CI version and reviewed head SHA]
  C --> D
  D --> E["Human: check sources, translations, and scope"]
  E --> F{Changes needed?}
  F -->|Yes| A
  F -->|Acceptable| G[Human approval and merge]
  class G pass
```

**Give fixed rules to Actions.** Front matter (the settings block at the top of a post, holding the title, date, and similar details) either parses or it doesn't. The site either builds or it doesn't, and localized URLs either land in the right place or they don't. These have clear right answers and can be checked repeatedly. To check on your own computer first, run this in the site's repository:

```bash
bash tools/test.sh
```

It rebuilds the production site and checks localized URLs, SEO output, and internal links. It does not include the npm asset comparison in the `lib` job. If CI fails, I do not count the change as passed, even if the AI raised no issues.

**Give questions that take reasoning to the AI agent.** For example:

- An article says an action runs for PRs from anyone by default, while the cited version restricts who can trigger it.
- The three language versions describe the same option in contradictory ways.

Ask the agent for the file, passage, evidence, and impact of each finding. A finding with those details is easier to verify than the reply to an open-ended “review everything.”

To see whether AI review catches the bugs this repo actually ships, measure it on past PRs. For Claude Code, see [Claude Code /eval-builder: /code-review Caught 10 of 11 Old Hono Bugs](/posts/claude-code-eval-builder/).

**Keep sources, voice, and publishing decisions with a human.** Statements such as “I tested this” or “this site has it enabled” need execution records or configuration to support them. Check AI suggestions against their sources too.

No findings means only that the review reported no issues. It does not replace editing, fact-checking, or approval to merge.

Codex Security, a dedicated vulnerability scanner, is no different: per the official docs, a report with no findings doesn't rule out vulnerabilities. For how to run a scan, see [Codex Security Tutorial: Scan Your Own Repo With cs scan](/posts/codex-security-cs-scan-repo/).

![Automated checks enforce fixed rules, AI flags possible problems, and a person verifies sources and decides whether to merge.](review-roles.webp){: w="800" h="450" }
_Keep the three apart: fixed rules, questions that take reasoning, and the decision to merge._

## Use the Existing Codex Integration and Recheck After New Commits

### Step 1: Trigger Review With the Existing Codex Integration

I would not rush into installing another bot (an automated account that performs tasks). [The official Codex documentation](https://learn.chatgpt.com/docs/third-party/github) describes two entry points: enable automatic review for the repository in Codex settings, or leave this comment on a PR:

```text
@codex review
```

A one-off focus can follow on the same line. The official docs use this example:

```text
@codex review for issues in the database migration
```

The public comment on PR #29 lists three ways a review starts:

- Opening a PR
- Marking a draft as ready
- Commenting `@codex review`

Pushing another commit is not on that list. But settings also let you choose a Review trigger, so this one comment does not tell me whether a new commit triggers another review. Check in Codex settings which events trigger automatic review, then decide who requests another review after new commits, and when.

The Step 2 review instructions can follow `@codex review` the same way. To keep them for every review, see Step 2.

### Step 2: Add Review Instructions (Copyable)

For a repository that is mostly articles, I suggest giving the agent instructions like these:

```text
Review only issues introduced by this PR. State the reviewed head SHA.
Check tool-behavior claims against the source version named in the article.
Compare commands, numbers, and limitations across all three languages.
Flag claims such as "tested" or "enabled" that lack supporting records.
For each finding, give the file, passage, evidence, impact, and suggested fix.
If a source is unavailable or you saw only part of the changes, say so and do not claim a full pass.
```

These instructions express the focus I want from the review; they do not guarantee a reply to every item. One reason is that, when I checked, the official documentation said Codex code review on GitHub flags only high-priority P0 and P1 issues (the most serious problems, to be fixed first). If you need paragraph-by-paragraph editing, or a complete report with fixed fields every time, design a separate process.

To reuse them on every review, put the rules in the repository's `AGENTS.md` (a project rules file written for agents to read) under a `## Code Review Rules` heading, as the official docs describe.

Codex on GitHub reads the file that is in the repository. But I currently list `AGENTS.md` in this site's `.gitignore` (the list of files kept out of version control), so these rules do not appear on a public PR.

Sharing the rules with the team and with Codex review on GitHub means deciding how to track the file. For how to write `AGENTS.md`, see my post [What Is AGENTS.md? Write One for Codex and Claude Code](/posts/agents-md-project-rules-for-coding-agents/).

### Step 3: After New Commits, Confirm the Latest Version Was Reviewed

I want more than a bare “review complete” before merge. In PR #29, the article changed after the review, so the earlier review covers only the old version, and the new version needs to be checked again.

![After an article changes, the earlier review still belongs to the old version; the updated version needs its checks confirmed again.](review-latest-revision.webp){: w="800" h="450" }
_A review note on the old version does not prove the new one was reviewed. Read the revised passages again._

The record below is the format I suggest, not a record that exists in the example:

```text
PR: #29
Current head: ff4455b
CI: link to the workflow run checking this version; list build/lib results
AI: reviewed head, report link, and coverage limitations
Human: checked the GitHub directory link and read the revised passages in all three languages
Outstanding: list unresolved issues; explicitly say none if there are none
```

Keep the sequence simple:

1. **Resolve CI failures first.** Fix reproducible problems such as a failed build or incorrect localized URLs.
2. **Read the evidence for each AI suggestion.** Accept and fix it, or record why you disagree. Supply missing context instead of counting an incomplete report as a pass. If an oversized diff, an unavailable source, or a timeout leaves the review partial, mark it incomplete; a missing result is not the same as no issues.
3. **Match versions after every new commit.** The head CI checked and the head the AI reviewed must both match the latest version. Request another review when needed.
4. **Have a person approve and merge last.** Required checks and approvals must be configured in a GitHub ruleset or branch protection. A workflow file in the repository does not by itself make its jobs merge requirements.

Matching the CI version in item 3 has one catch: CI does not actually check out the PR head.

This site's workflow does not set a ref for checkout, so it checks out the commit that `GITHUB_SHA` points to. [GitHub's event docs](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request) say `GITHUB_SHA` for `pull_request` is the synthetic merge commit, a temporary merge of the PR into its target branch.

```mermaid
flowchart LR
  H["PR head: ff4455b"] --> M[Temporary merge commit]
  T[Target branch] --> M
  M -->|Default checkout| C["CI: build/lib"]
  C -->|Result shown on| H
```

GitHub still reports the check on the PR head, so compare the head with the version the AI reviewed. The last `build` and `lib` runs on PR #29 are reported on `ff4455b`, the head before merge.

Also, if the PR has a merge conflict, the `pull_request` workflow does not run until the conflict is resolved.

## Advanced: When a Custom Codex Action Is Worth It

> This section is an extension example, not this site's current process.
{: .prompt-info }

Consider [`openai/codex-action`](https://github.com/openai/codex-action/tree/bdf19a4a223ec2549a3e2274a0cf61556bc07675) when you need:

- A fixed report format.
- Different review prompts for articles and code.
- Output connected to an existing review tool.

It installs Codex CLI (Codex's command-line tool) on a runner (the machine that executes Actions jobs) and runs a task through an API. You provide the API key (the credential for calling the service) and manage usage yourself. This is a different integration from the Codex reviews already visible on this site's PRs.

Below I show **only the Codex step inside a review job**, not a complete workflow you can paste and run. Earlier steps must do the following:

- Prepare trusted review instructions, the full PR diff (the before-and-after differences), and the required context.
- Record the base and head SHAs (the comparison starting point and the latest version).
- Check for truncated input.

**Do not run PR-supplied installation scripts and then introduce an API key into that same environment.**

{% raw %}
```yaml
- name: Review the prepared PR diff
  id: review
  uses: openai/codex-action@bdf19a4a223ec2549a3e2274a0cf61556bc07675 # v1.13
  with:
    openai-api-key: ${{ secrets.OPENAI_API_KEY }}
    permission-profile: ":read-only"
    safety-strategy: drop-sudo
    prompt-file: review-input/prompt.md
```
{% endraw %}

`openai-api-key` reads the key from GitHub secrets (encrypted, stored credentials), and `prompt-file` points to the prepared review prompt. The other two inputs restrict what Codex can do.

`:read-only` limits the files and network that commands run by Codex can access. `drop-sudo` limits the privileges of the Codex process itself. Two combinations do not work:

- Setting `permission-profile` and the legacy `sandbox` input together: the action fails before Codex starts.
- `safety-strategy: read-only` with a permission profile: it switches to the legacy read-only sandbox, so the two cannot be combined. It is not another spelling of `:read-only`.

This example follows the [README at the pinned commit](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/README.md). It says permission profiles require Codex CLI `0.138.0` or later, and they were still in beta when I checked.

The long string at the end of the `uses` line is a SHA that pins the action's version. It fixes only the action itself; it does not also pin the Codex CLI it installs or the model it uses. Before adoption, choose and record a tested `codex-version`, model, and report format, and check that the runner supports the required isolation.

The [official security document](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/docs/security.md) recommends running Codex as the last step in a job and notes that its output can go to a new job. The README example splits reviewing and posting into two jobs:

```mermaid
flowchart LR
  subgraph review[Review job]
    P[Prepare rules and diff] --> R[Codex runs last]
  end
  subgraph post[Posting job]
    N[Posting permission only] --> X[Comment on PR]
  end
  R -->|"job output, needs"| N
```

The comment text comes from `steps.review.outputs.final-message`. Map it to an output of the review job, then consume it through `needs` in the fresh posting job.

The README example passes the report to the posting step through `env`, and the security document says to pass untrusted values to the shell the same way. Based on that, I suggest treating the report as data and never splicing it into executable shell or JavaScript source.

Two more points are my own suggestions:

- Start with advisory output that a person reads before deciding what to fix. An action executing successfully does not mean the content has been approved.
- Before publishing a result, have the custom reporting program read the PR head again. If the head changed, mark the old report as stale and arrange review of the latest version.

`concurrency` allows only one run per group at a time. It works like this:

- With only a group, a new run waits by default and cancels an older run that is still queued.
- To stop the run already in progress, also set `cancel-in-progress: true`.

This site's Build and Deploy workflow sets a group with `cancel-in-progress: true`, which cancels an unfinished build or deploy on the same ref. Used on a custom review, it can only stop a run that has not finished. It cannot retract a report already posted, so it does not replace the head check above.

### Triggers and Permissions Are Part of the Design

[GitHub's event documentation](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request) lists which activities `pull_request` handles by default:

| Activity | Meaning | Handled by default |
| --- | --- | --- |
| `opened` | PR opened | Yes |
| `synchronize` | New commits pushed | Yes |
| `reopened` | PR reopened | Yes |
| `ready_for_review` | Draft marked ready | No; list it only if you want a review when a draft is marked ready |

Add a separate draft condition if drafts should be skipped.

`synchronize` covers additional commits, but it does not guarantee the Codex Action can run:

- By default, the action restricts triggering users to those with write access to the repository.
- PRs from forks (copies of the repository made by someone else) normally lack Actions secrets, so there is no API key to run with.

Posting the result on the PR is a separate question. `GITHUB_TOKEN` is the token a workflow receives automatically when it runs. Its permissions depend on where the PR comes from:

- On a PR from a fork: the token is read-only.
- On a PR from the same repository: it depends on the workflow or repository permissions.

This site's current workflow sets `contents: read` at the top level and does not grant `pull-requests: write`. So that workflow cannot use `GITHUB_TOKEN` to post a review comment. A custom review that needs to comment has to grant posting permission in a separate job.

When a fork PR lacks a secret or the actor lacks permission, skip explicitly or wait for a maintainer, rather than broadening everyone's permissions to make it run. I suggest limiting an initial rollout to trusted collaborators' PRs within the same repository. Before accepting external contributions, design trust, isolation, and reporting in full.

**Do not switch to `pull_request_target` just to obtain a secret and then check out and execute an external PR's code.** PR text, diffs, and added `AGENTS.md` files can all carry untrusted instructions. Prompt reminders help, but runners, tokens, and isolation must enforce the actual permissions.

Do not use `allow-users: "*"` as a shortcut that opens API usage to everyone. These constraints are covered by [GitHub's security guide](https://docs.github.com/en/actions/reference/security/secure-use) and the Codex Action security document above.

## Next: Review the Real Records

After running this review process for a while, tally three things: which suggestions were accepted, which were noise, and how much time and usage each review took.

The lesson I take from this site's example is that connecting existing evidence can already improve review. Actions supplies repeatable checks, the agent raises evidence-backed questions, and a person verifies references, prose, and publishing scope. Approval means something only when all three refer to the same changes.

## Sources and Further Reading

- [This site's workflow at `15a6041`](https://github.com/justmaocom/justmaocom.github.io/blob/15a6041c0974248f91f3dd678a35ace5d1bec995/.github/workflows/pages-deploy.yml) and [PR #29](https://github.com/justmaocom/justmaocom.github.io/pull/29): the configuration and case study.
- [Official Codex Code Review documentation](https://learn.chatgpt.com/docs/third-party/github): GitHub integration, automatic reviews, guidance, and manual triggers.
- [Pinned Codex Action README](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/README.md) and [security documentation](https://github.com/openai/codex-action/blob/bdf19a4a223ec2549a3e2274a0cf61556bc07675/docs/security.md): inputs, output, permissions, and job separation.
- GitHub's [workflow events](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request), [security guide](https://docs.github.com/en/actions/reference/security/secure-use), and [protected branches](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches): events, tokens, and merge requirements.
- [pstack, Part 3: After the Code Is Written, Prove It Works Before Merging](/posts/pstack-build-verify-merge/): put verification and review into the agent's workflow.
- [Agent Skill and MCP Security Risks: 5 Cases, a Checklist](/posts/coding-agent-supply-chain-permission-risks/): why file access, command execution, and credentials need separate consideration.
- [Claude Code Hooks: Format, Test, and Flag Sensitive Files](/posts/claude-code-hooks-automate-checks/): format files and run tests automatically inside a Claude Code session, before the PR is opened.
- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): setting up Claude Code's local rules, hooks, sandbox, and worktrees before a PR goes out.
- [Codex CLI Tutorial: Sandbox, Approvals, Rules, codex exec](/posts/codex-cli-complete-guide/): the sandbox, approvals, and `codex exec` defaults when you run Codex locally or in scripts.
- [Anthropic's AI-Native SDLC Playbook, With a Worked Example](/posts/ai-native-sdlc-playbook/): where PR review sits among the six stages from requirements to release, and what comes before and after it.
