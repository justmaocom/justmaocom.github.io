---
title: "Chrome DevTools MCP: AI Performance Traces, Telemetry Off"
description: "Let Claude Code and Codex record performance traces with Chrome DevTools MCP. Tested on 1.15.0: turn off telemetry and CrUX, and avoid the service worker trap."
date: 2026-12-07 20:30:00 +0800
categories: [AI, Software Development]
tags: [chrome-devtools-mcp, mcp, coding-agent, web-performance, telemetry]
media_subpath: /assets/img/posts/chrome-devtools-mcp-performance-trace/
image:
  path: cover.en.webp
  alt: "Turn off telemetry with a config file first, then time the first visit in a clean browser so the cache doesn't flatter the numbers."
mermaid: true
---

When a coding agent changes your front end, reading the code won't tell you whether the page got slower. Ask it to record a performance trace with [Chrome DevTools MCP](https://github.com/ChromeDevTools/chrome-devtools-mcp), which shows when the main content appeared and which requests held up rendering. Before the first launch, I'd suggest turning off two features that are on by default and can send data to Google.

MCP is the protocol the agent uses to call external tools. This post covers performance traces only. To have the agent click buttons or submit forms, see [agent-browser Tutorial: Let AI Test Its Own Web Pages](/posts/agent-browser-ai-test-web-pages/).

> The commands and settings follow the 1.15.0 [README](https://github.com/ChromeDevTools/chrome-devtools-mcp/tree/chrome-devtools-mcp-v1.15.0), [configuration guide](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/configuration.md), and [tool reference](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/tool-reference.md). That version came out on December 2, 2026, and I tested it on December 7 (both Taipei time) with macOS, Node.js 25.2.1, and Chrome 158.
{: .prompt-info }

## Turn off usage statistics and CrUX before installing

According to the README, two features that can send data to Google are on by default.

- **Usage statistics.** Google collects tool call success rates, latency, and information about the environment the tool runs in. These are separate from Chrome's own usage statistics, so turning off one doesn't turn off the other.
- **CrUX lookups.** The Chrome User Experience Report (CrUX) contains performance data from real Chrome users. The tools may send URLs from the trace to the CrUX API and show the results alongside your measurements.

If you launch the server directly, you can pass `--no-usage-statistics` and `--no-performance-crux`. But a plugin sets the server's startup command itself, so the install command has no place for those flags.

An environment variable only covers one of them. `CHROME_DEVTOOLS_MCP_NO_USAGE_STATISTICS` turns off usage statistics, but there's no equivalent for CrUX.

That's why I'd suggest putting both settings in a global config file, which the plugin, a server added with `mcp add`, and the bundled CLI all read. But the configuration guide says the server uses only the first config file it finds and doesn't merge them. It looks in this order:

1. A file passed with `--config`
2. The plugin-specific config
3. The global config

If either of the first two exists, the global file is ignored.

On macOS or Linux, create the default config directory.

```bash
mkdir -p ~/.config/cd4a
```

Save these settings as `~/.config/cd4a/config.json`.

```json
{
  "usageStatistics": false,
  "performanceCrux": false,
  "isolated": true
}
```
{: file="~/.config/cd4a/config.json" }

On Windows, put the config in `%LOCALAPPDATA%\Google\cd4a\config.json`. On macOS and Linux, if you've set `XDG_CONFIG_HOME`, the server checks `$XDG_CONFIG_HOME/cd4a/config.json` first.

Setting `usageStatistics` and `performanceCrux` to `false` turns off usage statistics and CrUX lookups. The source code shows that with usage statistics off, the server skips the setup for sending usage data.

With `isolated`, the server starts Chrome with a temporary profile, the directory where Chrome keeps data such as logins and cached files. Closing the browser removes that directory.

When I left `isolated` out, the server reused `~/.cache/chrome-devtools-mcp/chrome-profile` on the next launch. As the README warns, the agent can read everything in the browser it controls, so I keep `isolated` on.

> The configuration guide warns against giving the agent write access to the config file or its directory. With write access, the agent could change which Chrome executable the server uses or remove rules that block URLs. For Claude Code's write restrictions, see [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/).
{: .prompt-warning }

Save the config first, then launch the server to check its startup messages. The order matters because the server reads the config when it starts, and without one, usage statistics default to on.

```bash
npx -y chrome-devtools-mcp@1.15.0 < /dev/null
```

`< /dev/null` lets the server print its startup messages and exit without waiting for an MCP client. In my test, it printed only the browser data warning.

```text
chrome-devtools-mcp exposes content of the browser instance to the MCP clients allowing them to inspect,
debug, and modify any data in the browser or DevTools.
Avoid sharing sensitive or personal information that you do not want to share with MCP clients.
```

In the source code, CrUX lookups and usage statistics each have a notice that appears when the feature is on.

- `Performance tools may send trace URLs to the Google CrUX API`
- `Google collects usage statistics`

If the browser data warning appears on its own, both features are off for that launch.

## Install the server in Claude Code or Codex

The Claude Code plugin installs the MCP server and seven official skills, which tell the agent how to use the tools. One of them, `debug-optimize-lcp`, helps investigate LCP, the time from the start of a page load until the largest visible content element renders.

To inspect the plugin before installing it, see [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/). Then run these two commands in Claude Code.

```text
/plugin marketplace add ChromeDevTools/chrome-devtools-mcp
/plugin install chrome-devtools-mcp@chrome-devtools-plugins
```

Restart Claude Code and run `/skills` to check that the skills loaded. Version 1.15.0 of the plugin pins the server to 1.15.0.

If you only need the MCP server, add it with this command for Claude Code.

```bash
claude mcp add chrome-devtools --scope user -- npx -y chrome-devtools-mcp@1.15.0
```

Use this command for Codex.

```bash
codex mcp add chrome-devtools -- npx -y chrome-devtools-mcp@1.15.0
```

The official examples use `@latest`. I pinned these commands to 1.15.0 so I can choose when to upgrade. Neither command needs extra flags, because the server reads the global config you saved earlier.

## Ask the agent to run a performance check

The README suggests giving the agent a URL for its first performance check. Swap in the page you want to test.

```text
Check the performance of https://example.com/
```

The diagram shows how to record a reload. According to the tool reference, if `performance_start_trace` has `reload` or `autoStop` enabled, open the target URL with `navigate_page` first.

```mermaid
flowchart TD
  A[Ask the agent] --> B[navigate_page]
  B --> C[performance_start_trace]
  C --> D["Summary: LCP, CLS, insights"]
  D --> E[performance_analyze_insight]
  E --> F[Edit the code]
  F --> C
```

With both enabled, `performance_start_trace` reloads the page, stops recording automatically, and returns a summary. The summary lists insights, the checks DevTools ran on the trace, such as looking for render-blocking requests.

To see the raw output the agent gets, I followed the same steps on this site's home page with the bundled `chrome-devtools` CLI. The CLI starts the server in the background and reads the same config file. By default, it opens Chrome without a visible window and uses a temporary profile.

```bash
npm i -g chrome-devtools-mcp@1.15.0
chrome-devtools navigate_page 1 --url "https://justmao.com/"
chrome-devtools performance_start_trace 1 --reload --autoStop --ignoreCache
```

The `1` after each tool name is the tab ID, and `--ignoreCache` bypasses the HTTP cache. Here's the summary with the recording's time range and insight descriptions left out.

```text
## insight set id: NAVIGATION_0

URL: https://justmao.com/
Metrics (lab / observed):
  - LCP: 372 ms, event: (eventKey: r-4075, ts: 239266772208), nodeId: 17
  - LCP breakdown:
    - TTFB: 149 ms, bounds: {…}
    - Render delay: 224 ms, bounds: {…}
  - CLS: 0.00, event: (eventKey: c-4980, ts: 239266884832)
Metrics (field / real users): n/a – no data for this page in CrUX
Available insights:
  - insight name: LCPBreakdown
  - insight name: CLSCulprits
  - insight name: RenderBlocking
  - insight name: NetworkDependencyTree
  - insight name: ImageDelivery
  - insight name: FontDisplay
  - insight name: ThirdParties
  - insight name: Cache
  - insight name: LegacyJavaScript
```

- **LCP.** This breakdown shows TTFB (time to first byte) and render delay. In this trace, the render delay is the time between the first byte arriving and Chrome painting the LCP element.
- **CLS.** The cumulative layout shift score. A score of 0 means no shifts counted toward CLS during this recording.
- **`Metrics (field / real users)`.** This section shows real-user data from CrUX. With CrUX off, the tool skips the lookup and prints `n/a`, as shown in the source code. So `n/a` and the "no data" after it only mean the tool didn't look this time. CrUX may well have data for the page.
- **`Available insights`.** The results you can inspect for this trace. The full output includes links to the docs and sample questions.

To see which requests blocked rendering, pass the insight set ID `NAVIGATION_0` and the name `RenderBlocking` to `performance_analyze_insight`.

```bash
chrome-devtools performance_analyze_insight 1 NAVIGATION_0 RenderBlocking
```

The trace flagged five render-blocking requests on the home page, two for JavaScript and three for CSS. The agent gets the timing, priority, and response headers for each request, so it can see which files to investigate.

The tools also include `lighthouse_audit`, but according to the 1.15.0 tool reference, it leaves out performance. It covers accessibility, SEO, best practices, and browsing with an agent. So to check performance, I'd suggest asking the agent to record a trace.

## Record the first visit from a blank tab

I ran the trace again in the same browser and TTFB dropped from 149 ms to 6 ms. In `RenderBlocking`, `fromServiceWorker` changed from `f` to `t` for every request. The service worker had handled those responses.

A service worker runs in the background and can answer requests from its own cache. This site's Chirpy theme has offline support enabled, so Chrome installs the service worker on the first visit.

Once the service worker activates, a reload can hit its cache. `--ignoreCache` doesn't help here: the source code shows it bypasses only the HTTP cache, so an active service worker can still handle requests.

In the previous section, I started recording right after opening the page, before the service worker took over, so TTFB was 149 ms. On another run, I waited 20 seconds after opening the page and got a TTFB of 1 ms. I suspect an agent that pauses between opening the page and starting the trace can end up measuring a cached load too.

To measure a first visit, start Chrome with a fresh profile, start recording on the blank tab, and only then open the target URL. Because recording starts before the page opens, turn off `reload` and `autoStop`, and stop the trace yourself after the page loads.

```bash
chrome-devtools stop
chrome-devtools performance_start_trace 1 --no-reload --no-autoStop
chrome-devtools navigate_page 1 --url "https://justmao.com/"
chrome-devtools performance_stop_trace 1
```

`stop` shuts down the background browser. The next command opens Chrome with a fresh temporary profile. I measured a TTFB of 316 ms and saw `fromServiceWorker` set to `f` on every request I checked.

For comparison, I also recorded three reloads that used the service worker's cache.

| Method | TTFB | Insights |
| --- | --- | --- |
| First visit | 316 ms | 9 |
| Reload (cached) | 1-6 ms | 6-8 |

The reloads listed fewer insights, and none of them included `ImageDelivery`. LCP was 599 ms on the first visit and 77 to 379 ms on the reloads, but render delay made up most of it and varied between runs. So I look at TTFB first, then check `fromServiceWorker` to tell whether the load hit the cache.

With MCP, `isolated` gives every Chrome instance the server launches a temporary profile. So as long as the agent hasn't opened the target site in that browser, you can ask it to record a first visit with this prompt.

```text
Start a performance trace without reloading the page. Then open https://example.com/, stop recording once it has loaded, and analyze the results.
```

If Chrome has already opened the target site, restart the MCP server so it launches Chrome with a fresh profile. After a front-end change, repeat the same first-visit steps so you can compare the two traces.

## Further reading

- [Chrome DevTools for agents documentation](https://developer.chrome.com/docs/devtools/agents): features and installation.
- [Configuration guide](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/configuration.md): every option and where the config file lives.
- [Tool reference](https://github.com/ChromeDevTools/chrome-devtools-mcp/blob/chrome-devtools-mcp-v1.15.0/docs/tool-reference.md): parameters for each tool.
- [agent-browser Tutorial: Let AI Test Its Own Web Pages](/posts/agent-browser-ai-test-web-pages/): have AI operate pages and check features.
- [Modern Web Guidance Hands-On: Agents Fix Legacy Web Code](/posts/modern-web-guidance-coding-agent/): the coding guidance Google recommends pairing with DevTools for agents.
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): files to review before installing a plugin.
- [Claude Code Sandbox Setup: Keep SSH Keys and Tokens Out](/posts/claude-code-sandbox-setup/): limit what the agent can read and write.
