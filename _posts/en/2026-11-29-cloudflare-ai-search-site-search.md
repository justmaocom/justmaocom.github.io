---
title: "Cloudflare AI Search Setup: Add Semantic Search to Your Website"
description: "Add natural-language search to any website with Cloudflare AI Search: crawl the site, test in the Playground, enable the public endpoint, and embed the official snippet. Every step has a dashboard screenshot."
date: 2026-11-29 11:30:00 +0800
categories: [Software Development, Web Applications]
tags: [cloudflare, cloudflare-ai-search, site-search, semantic-search, web-components]
media_subpath: /assets/img/posts/cloudflare-ai-search-site-search/
image:
  path: cover.en.webp
  alt: "Cloudflare AI Search crawls your site and serves a search snippet that lets readers find posts in their own words."
mermaid: true
---

Typical site search only matches keywords, so readers who phrase a question differently find nothing. Cloudflare AI Search crawls your website, builds an index, and gives you a search component you can paste into any page.

This post goes from creating an instance to a working search box, with a Cloudflare dashboard screenshot for every step. It works for any stack, and the last section covers the choices I made for this site.

> Steps follow the [Cloudflare AI Search docs](https://developers.cloudflare.com/ai-search/) and the live dashboard, verified on 2026-11-29 (Taipei time). Screenshots show the dashboard in Traditional Chinese. Labels in the text are translated, so the English dashboard may word them differently. The snippet version is `@cloudflare/ai-search-snippet` 0.0.43.
{: .prompt-info }

## AI Search crawls your site, and reader queries go straight to Cloudflare

AI Search is Cloudflare's managed search service, formerly called AutoRAG. You create an "instance" (a separate index with its own settings) and connect a data source, and it chunks and indexes the content. Per the docs, hybrid search is on by default, matching both meaning and keywords.

In the whole flow, your server only serves pages:

```mermaid
flowchart LR
  site["Your site"] -->|sitemap| crawler["AI Search crawler"]
  crawler --> index[("Vector and keyword index")]
  reader["Reader's browser"] -->|loads page and snippet| site
  reader -->|"POST /search"| endpoint["Public endpoint"]
  endpoint --> index
```

What readers type goes from the browser straight to Cloudflare's public endpoint, not through your server. Static sites work fine, but your privacy policy needs to say so, as covered in the costs and privacy section below.

## Check three things before you start

1. **A Cloudflare account**: you need one to create an instance. The docs home page says AI Search is available on all plans.
2. **The domain on the same account**: with the website crawler as the data source, the docs say you can only crawl domains onboarded onto the same Cloudflare account. They don't require Proxy (the orange cloud).
3. **A sitemap**: the crawler reads the sitemap by default. Sites without one need Discover mode, which follows links from the start URL.

The site where you embed the snippet has none of these requirements. Per the docs, the snippet works on any website once you add its address to the authorized hosts.

If your site isn't on Cloudflare, other data sources are available:

| Data source | Good for | Requirement |
| --- | --- | --- |
| Website crawler (Web Crawl) | A live site with a sitemap | Domain on the same Cloudflare account |
| Built-in storage | Uploading Markdown, PDF, and other files yourself | None, every instance has it |
| R2 Bucket | Files already in R2 | R2 enabled; a service API token when connecting through the API |
| D1 database (beta) | Content in D1 tables | A read-only SQL query picks the rows; a service API token when connecting through the API |

Per the docs, connecting R2 from the dashboard or Wrangler creates and registers a service API token for you. This post uses the website crawler. Testing, the public endpoint, and the snippet work the same with any source.

## Step 1: create an instance with Web Crawl as the source

In the Cloudflare dashboard sidebar, go to **AI** > **AI Search**. The blue button in the top right defaults to **Create namespace**. Click the arrow beside it and choose **Create instance**.

![AI Search home page: the dropdown on the Create namespace button shows Create instance, the list below shows the justmao and default namespaces, and the usage panel on the right shows 16 / 1k semantic queries](create-menu.webp){: w="1246" h="560" }

A namespace groups instances. Every account has a `default` namespace, which is enough for a single site.

The first wizard step needs three things:

- **Instance name**: the dashboard fills in a random name. It allows up to 64 characters: lowercase letters, digits, underscores, and single hyphens.
- **Namespace**: keep `default`.
- **Data source**: built-in storage is always included. Below it, choose **Web Crawl**.

![First step of the create instance wizard: the name field has a random name, the namespace is default, built-in storage is selected, the Web Crawl card is selected below it, and R2 Bucket is unavailable because R2 isn't enabled on the account](wizard-source.webp){: w="720" h="590" }

Click **Next**.

## Step 2: enter the crawl target and pick Sitemap or Discover

Enter the site URL as the crawl target, for example `https://example.com`. The dashboard checks the domain right away. When it passes, a green check appears with a note that the domain is active in your Cloudflare account.

![Configure web crawl: the crawl target is https://justmao.com with a green check and a note that the domain is active in the account, parse type is Sitemap, and three expandable sections follow for parse options, content extraction, and path filters](wizard-crawl.webp){: w="720" h="630" }

I tried `https://example.com`, and the dashboard said it couldn't find a sitemap and asked me to check robots.txt. It looks for a sitemap first, and without one you can't use the default Sitemap mode.

Pick one parse type:

| | Sitemap | Discover |
| --- | --- | --- |
| How it finds pages | Reads URLs listed in the sitemap | Follows links from the start URL |
| Good for | Sites with a complete, current sitemap | Sites without a sitemap |
| Re-crawls | Uses `<lastmod>` to find changed pages | Re-fetches by cache age, 1 day by default |

Per the docs, Sitemap mode looks in three places in order: sitemap URLs you specify, `Sitemap:` lines in robots.txt, then `/sitemap.xml`. The docs recommend Sitemap mode when you have a complete sitemap.

Under parse options, **Show more** lets you set the parse mode, extra headers, specific sitemaps, and whether to include images. Including images is off by default. Parse mode is also a choice of two:

![The two parse modes: Static sites, described as fast and cost-effective for plain HTML pages, and Rendered sites, marked as the default and described as using a headless browser for JavaScript-rendered content](wizard-parse-mode.webp){: w="720" h="630" }

- **Static sites**: downloads the raw HTML. That's enough for sites built with static generators like Jekyll or Hugo.
- **Rendered sites**: runs JavaScript in a headless browser (a browser without a window) before reading the content. Choose it when front-end code renders the content.

Path filters limit the index to some URLs. Per the docs, rules match the full URL, so write `**/blog/**`. A bare `/blog/**` matches nothing.

If your site uses WAF, Bot protection, or Turnstile, those rules also apply to the AI Search crawler. The docs suggest a custom rule: Field "Bot Detection ID", equals `122933950`, action "Skip", placed first.

The crawler's User-Agent is `Cloudflare-AI-Search`, and it respects robots.txt. Pages blocked by robots.txt get a `blocked_by_robots_txt` error.

## Step 3: review the defaults and create

The third step lists the indexing and retrieval defaults. The dashboard notes that every setting uses smart defaults, so you don't need to change anything the first time.

![Review settings: AI Gateway is default; indexing is Hybrid search, 1024 tokens, 10% overlap; retrieval has query rewrite off, reranking off, 10 results, score 0.4; cache has similarity cache on, set to strong](wizard-review.webp){: w="720" h="460" }

You can change these later in the instance's Settings tab:

- **Chunk size 1024 tokens, 10% overlap**: each post is split into chunks of this size for indexing.
- **10 results, match threshold 0.4**: up to 10 chunks per query, skipping any with similarity below 0.4.
- **Similarity cache**: similar queries return cached results.

The last step shows the name, namespace, data source, and target. Click **Create**.

![Create your instance: the instance name, namespace default, data source Web Crawl, and target justmao.com, with the blue Create button in the bottom right](wizard-create.webp){: w="720" h="360" }

If you prefer the command line, the docs also show the Wrangler version. `--type web-crawler` means Web Crawl, and `--source` takes the domain:

```bash
npx wrangler ai-search create my-search --type web-crawler --source example.com
```

## Step 4: wait for indexing, then test in the Playground

After creation, the instance's Overview tab shows indexing progress. All 198 pages on this site are indexed with 0 errors, and the latest scheduled sync took about 6 minutes.

![Instance overview: the index summary shows 0 queued, 0 processing, 198 indexed, 0 errors; the jobs panel shows the latest scheduled sync completed in about 5 minutes 53 seconds, with the job log below; the Source panel shows Web Crawler and justmao.com](instance-overview.webp){: w="1160" h="480" }

AI Search then re-syncs on a schedule. Per the docs, new instances sync every 24 hours by default, and the sync button triggers one manually. The Limits page also says the Workers Free plan crawls at most 500 pages per day.

Once indexing finishes, open the Playground tab and type a sentence under Search:

![Playground search tab: the query asks how to build a blog in three languages; the first result is the Multilingual Sites category page with score 0.662, the second is the multilingual Jekyll blog post with score 0.633; the right panel has query rewrite, reranking, match threshold, and max results](playground.webp){: w="1246" h="720" }

Each result shows its score, title, source URL, and the matching passage. The right panel adjusts result count and match threshold, so you can try values here first.

The first result is a category page, because the crawler took every page in the sitemap. To return only posts, go back to the Settings tab and add an include rule under path filters.

![Path filter panel in Settings: include rules and exclude rules, each with an input and an add button, and a warning that saving triggers a full reindex](path-filter.webp){: w="1076" h="816" }

Changing path filters reindexes the whole instance, so decide on them when you create it.

## Step 5: enable the public endpoint, authorized hosts, and rate limit

A web page can only call AI Search through the public endpoint. Open the instance's Public Endpoint tab, turn on the **Public Endpoints** toggle at the top, then turn on the search endpoint.

![Public endpoint tab: the public endpoint toggle is on; the domain section shows the custom domain search.justmao.com; the search endpoint is on at https://search.justmao.com/search; chat completions and the MCP server are off; the security section shows a rate limit of 60 requests per 60s (fixed) and the authorized host justmao.com](public-endpoint.webp){: w="1080" h="800" }

Per the docs, the public endpoint URL looks like `https://<ID>.search.ai.cloudflare.com/`. The screenshot shows this site's custom domain instead, covered in the optional step below. Each of the three endpoints has its own toggle:

| Endpoint | Path | Purpose |
| --- | --- | --- |
| Search | `/search` | Returns relevant chunks; the search box uses this |
| Chat completions | `/chat/completions` | OpenAI-compatible chat with generated answers |
| MCP server | `/mcp` | Lets AI tools query the index over MCP |

For a search box, the search endpoint is all you need.

Scroll down to the security section and edit the authorized hosts first. They decide which sites' pages can call the endpoint from a browser, one per line:

![Authorized hosts dialog: the description says it lists hosts allowed to access this AI Search, one per line, and the box contains only justmao.com, with Cancel and Save buttons](authorized-hosts.webp){: w="800" h="420" }

Per the docs, website crawler sources allow the crawled domain by default. Other sources allow every origin (`*`), so change that to your own domain before launch. For local preview, add your local address too; the docs' example is `http://localhost:3000`.

I checked with curl. A request with `Origin: https://justmao.com` gets an `access-control-allow-origin` header back. Any other origin gets no such header.

Next, the rate limit:

![Rate limit dialog: rate limiting is on, 60 requests, a period of 1 minute, fixed window technique, with a note that fixed windows reset at set intervals while sliding windows are more precise](rate-limit.webp){: w="500" h="440" }

The docs give a default of 120 requests per minute, shared by all enabled endpoints on the instance. This site uses 60 per minute.

> Authorized hosts only restrict browsers; they aren't access control. The public endpoint needs no authentication, so anyone with the URL can query it with curl or a script, and the usage is billed to you. Always turn on the rate limit and tune it to your traffic.
{: .prompt-warning }

Call `/search` once from a terminal to check the endpoint. The request body matches what the snippet sends; replace the URL with your endpoint:

```bash
curl -X POST https://<ID>.search.ai.cloudflare.com/search \
  -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"how to limit coding agent permissions"}]}'
```

The response is JSON, and `result.chunks` holds the matching chunks. Each has a `score`, the `text`, the page URL in `item.key`, and the title, description, and preview image in `item.metadata`.

## Step 6: paste the search snippet into your page

Cloudflare provides four snippets. They're all Web Components (native custom HTML tags), so they don't need React or any other framework:

| Component | What it looks like |
| --- | --- |
| `search-bar-snippet` | An inline search box with results in a dropdown |
| `search-modal-snippet` | A search dialog that opens with Cmd/Ctrl+K |
| `chat-bubble-snippet` | A floating chat button in the page corner |
| `chat-page-snippet` | A full-page chat interface |

This post only covers the search snippets. The simplest setup loads the snippet from the public endpoint and puts the tag in your page. This is the docs' example; replace `<ID>` with your endpoint:

```html
<script type="module" src="https://<ID>.search.ai.cloudflare.com/assets/v0.0.25/search-snippet.es.js"></script>

<search-bar-snippet
  api-url="https://<ID>.search.ai.cloudflare.com/"
  placeholder="Search..."
  max-results="10">
</search-bar-snippet>
```

I replaced `<ID>` with this site's endpoint and added it to a page here, and the search box worked:

![The docs' example search box: the query Claude Code sandbox shows Found 10 results, mixing English posts, English and Traditional Chinese category pages, and posts in Traditional and Simplified Chinese](snippet-test.webp){: w="520" h="540" }

Other languages and category pages show up because the docs' example has no filter. To search only certain paths, set path filters at creation, or filter at query time like this site does (see the last section).

The docs' example URL says `v0.0.25`. When I checked, the same endpoint also served `v0.0.43`, the latest version on npm.

Projects with a bundler can use the npm package instead:

```bash
npm install @cloudflare/ai-search-snippet
```

Add `import "@cloudflare/ai-search-snippet";` to your front-end entry point, and use the same tags.

Common attributes:

| Attribute | What it does |
| --- | --- |
| `api-url` | Required; the public endpoint URL |
| `placeholder` | Hint text in the search box |
| `theme` | `light`, `dark`, or `auto` (the default, follows the system) |
| `max-results` | How many results to request from the endpoint |
| `translations` | Interface text translations, as JSON |
| `show-url`, `show-date` | Show the URL and date in results |
| `request-options` | Extra request body for every query, such as filters |
| `disable-analytics` | Stops sending search terms and clicks to the endpoint's `/stats` |

`show-url` and `show-date` appear only in the docs' React example. `request-options` and `disable-analytics` aren't in the docs; I found them in the 0.0.43 source's attribute list. The rest are in the docs' attribute table.

Colors and corner radius come from CSS variables starting with `--search-snippet-`, such as `--search-snippet-primary-color`.

## Check costs and privacy before launch

Per the docs' Limits & pricing page, AI Search billing starts on 2026-12-01. Monthly free allowances and overage prices:

| Item | Free each month | Overage |
| --- | --- | --- |
| Ingestion | 5 million tokens | $0.75 per million tokens |
| Storage | 10 GB-month | $2.00 per GB-month |
| Semantic, vector, and hybrid queries | 1,000 | $0.75 per 1,000 |
| Full-text queries | 1,000 | $0.10 per 1,000 |

Image processing adds $0.50 per million tokens. The usage panel on the right of the AI Search home page shows this month's usage; it's on the right of the step 1 screenshot.

The snippet searches as the reader types. In the 0.0.43 source, it sends a request after about 300 ms without typing, adjustable with `debounce-ms`, so one sentence can send more than one request.

As of the screenshot, this site had used 16 semantic queries and 1.34M ingestion tokens in November, well within the free allowance.

For privacy, your policy should state three things:

- Search terms readers type are sent to Cloudflare.
- By default, the snippet also sends search terms and clicks to the endpoint's `/stats`. Add `disable-analytics` to stop it.
- The snippet writes `search-snippet:recent-results` and `search-snippet:favorite-results` to localStorage to keep recent results and favorites.

## Optional: use your own domain for the public endpoint

To serve the endpoint from something like `search.example.com`, set a custom domain in the Public Endpoint tab. Per the docs, the requirements are:

- The public endpoint is already enabled.
- The hostname belongs to an active zone on the same Cloudflare account.
- Each instance gets one custom domain, and wildcards aren't allowed.
- A DNS CNAME points to `<ID>.search.ai.cloudflare.com`, set to **Proxied**, not DNS only.

Once it's set, you can turn off the default public domain so requests only go through your custom domain. The docs also recommend putting Cloudflare Access in front of the custom domain to restrict who can query.

## How this site does it (optional reading)

The steps above don't need Jekyll or multiple languages. This section records the extra choices I made for this site, and [PR #168](https://github.com/justmaocom/justmaocom.github.io/pull/168) has the full code.

**One sitemap per language**. This site builds separate sitemaps for Traditional Chinese, Simplified Chinese, and English, so I listed three URLs under specific sitemaps.

![Specific sitemaps panel: https://justmao.com/zh-CN/sitemap.xml, https://justmao.com/en/sitemap.xml, and https://justmao.com/sitemap.xml, with a warning that updating triggers a full reindex](sitemaps.webp){: w="1076" h="816" }

**Query-time filters instead of path filters**. All three languages share one index, so I can't keep only one language at creation. Instead, the snippet's `request-options` adds a `folder` range filter to every query, and Traditional Chinese pages send this:

```json
{"body":{"ai_search_options":{"retrieval":{"filters":{"folder":{"$gte":"https://justmao.com/posts/","$lt":"https://justmao.com/posts0"}}}}}}
```

`0` sorts right after `/`, so the range covers exactly the URLs that start with `https://justmao.com/posts/`. Category pages and posts in other languages stay out.

Simplified Chinese and English pages use the prefixes `/zh-CN/posts/` and `/en/posts/`. The [three-language blog setup](/posts/jekyll-blog-three-languages/) explains how the language paths are split.

**The snippet is self-hosted**. This site pins 0.0.43 through npm and copies the UMD file into the site instead of loading it from Cloudflare. The snippet loads only when a reader first clicks the search button in the top bar or presses Ctrl/⌘+K, so readers who never search don't download it.

**Dark and light follow the site**. The snippet's `theme` doesn't follow the site's theme toggle, so I set it from the `data-bs-theme` on `<html>` each time the dialog opens. In 0.0.43, the dark variables only apply when the system is in dark mode, so this site adds the `[theme='dark']` variables in its own CSS.

**Snippet analytics off, and listed in the privacy policy**. This site adds `disable-analytics` so search terms don't bypass the site's consent flow. The privacy policy in all three languages lists both localStorage keys.

This site also uses the custom domain `search.justmao.com` with the default domain turned off, and a rate limit of 60 per minute.

## Conclusion

Check the results in the Playground first, then enable the public endpoint with authorized hosts and a rate limit, and only then put the snippet on your pages. Before launch, update your privacy policy and watch the query count in the usage panel from December on.

## Further reading

- [AI Search docs](https://developers.cloudflare.com/ai-search/): overview and every setting.
- [Add search to your website](https://developers.cloudflare.com/ai-search/how-to/add-search-to-your-website/): the official website search tutorial.
- [Public endpoint](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/): the public endpoint, authorized hosts, and rate limits.
- [Embed search snippets](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/embed-search-snippets/): snippet attributes and styling.
- [Website data source](https://developers.cloudflare.com/ai-search/configuration/data-source/website/): crawler requirements, path filters, and WAF settings.
- [Limits & pricing](https://developers.cloudflare.com/ai-search/platform/limits-pricing/): usage limits and billing.
- [Custom domains](https://developers.cloudflare.com/ai-search/configuration/retrieval/public-endpoint/custom-domains/): requirements for serving the endpoint from your own domain.