# JustMao

[![Build and Deploy](https://github.com/justmaocom/justmaocom.github.io/actions/workflows/pages-deploy.yml/badge.svg?branch=main)](https://github.com/justmaocom/justmaocom.github.io/actions/workflows/pages-deploy.yml?query=branch%3Amain) [![License: MIT](https://img.shields.io/github/license/justmaocom/justmaocom.github.io)](LICENSE) [![Content: CC BY 4.0](https://img.shields.io/badge/content-CC%20BY%204.0-lightgrey)](https://creativecommons.org/licenses/by/4.0/) [![Website](https://img.shields.io/website?url=https%3A%2F%2Fjustmao.com)](https://justmao.com) [![Last commit](https://img.shields.io/github/last-commit/justmaocom/justmaocom.github.io/main)](https://github.com/justmaocom/justmaocom.github.io/commits/main)

English | [正體中文](README.zh-TW.md)

Source code for [justmao.com](https://justmao.com), JustMao's personal site. The site covers coding agent skills and workflows, the security problems that agents bring in, and source-code deep dives into open-source tools.

The site is built with [Jekyll](https://jekyllrb.com/) and the [Chirpy](https://github.com/cotes2020/jekyll-theme-chirpy) theme, and GitHub Actions deploys it to GitHub Pages. Every post has three versions: Traditional Chinese, Simplified Chinese, and English. The guides in `docs/` are in Traditional Chinese.

## Tech stack and features

- Ruby 4.0 and Jekyll 4.4, with the Chirpy 7.6.0 theme code kept in this repository
- Multilingual output through [jekyll-polyglot](https://github.com/untra/polyglot), with Traditional Chinese at the site root, Simplified Chinese at `/zh-CN/`, and English at `/en/`
- Self-hosted fonts and front-end libraries in `assets/lib`, with versions pinned by `package.json` and `package-lock.json`
- A landing home page (featured guide, latest posts, newsletter signup, series, topics), with the post list at `/blog/`
- Post search on the post list only, with the search index downloaded on first use
- AI search on every page through Cloudflare AI Search: a top-bar button or Ctrl/⌘+K opens a search window that loads on first use and lists only posts in the current language
- A Newsletter page in the top navigation with a signup form that posts to a self-hosted [listmonk](https://listmonk.app/), with an [ALTCHA](https://altcha.org/) proof-of-work check that loads when a reader first focuses the form
- Google Analytics and Microsoft Clarity in production, loaded only after consent for visitors in European time zones
- An `llms.txt` post index, an `llms-full.txt` with the full text of every post, and Markdown versions of posts for requests that send `Accept: text/markdown`
- The custom domain `justmao.com`, served through Cloudflare

## The theme code lives in this repository

The site no longer uses the `jekyll-theme-chirpy` gem. The Chirpy layouts, includes, styles, scripts, and UI strings that the build reads were copied from Chirpy 7.6.0 into this repository. They stay at 7.6.0 and no longer follow upstream releases, so edit them in place.

## Run the site locally

Install Git, Ruby 4.0, Bundler, and Bash first. The Ruby 2.6 that ships with macOS cannot run this project. With Homebrew, install the `ruby` formula. If you set up `ruby@3.4` for an earlier version of these steps, run `brew unlink ruby@3.4` and `brew link ruby`, and take the `ruby@3.4` `bin` directory off `PATH`. Then `ruby -v` reports 4.0.

```bash
git clone https://github.com/justmaocom/justmaocom.github.io.git
cd justmaocom.github.io
bundle install
bash tools/run.sh
```

The site runs at [http://127.0.0.1:4000](http://127.0.0.1:4000) by default. The files in `assets/lib` are committed to the repository, so you do not need Node.js to build or preview the site. To update these front-end libraries, see the [`assets/lib` update steps](docs/local-development.md#更新-assetslib) in the local development guide.

The build reads Git history to find when each post last changed, so do not use a shallow clone. For the full environment setup, draft previews, and common problems, see the [local development guide](docs/local-development.md).

## Check your changes

Before you submit a change, run the same checks as CI:

```bash
bash tools/test.sh --e2e
```

The script checks posts, tabs, and locale keys across all three languages, and relative links in the docs, before building the site in production mode. It then checks localized URLs, SEO output, and asset versions, and runs html-proofer on internal links. `--e2e` then runs the browser tests in `tools/e2e` against the build. They need `npm ci && npx playwright install chromium` once; see [browser tests](docs/local-development.md#瀏覽器測試). Without `--e2e`, the script does not need Node.js.

## Repository layout

```text
_posts/          Posts, with Simplified Chinese and English translations in zh-CN/ and en/
_drafts/         Drafts, created when needed
_tabs/           Navigation and footer pages
_includes/       Partials, from Chirpy 7.6.0 or written for this site
_layouts/        Layouts, from Chirpy 7.6.0 or written for this site
_sass/           Chirpy 7.6.0 styles, with this site's own styles in site/
_plugins/        Custom Jekyll plugins, such as localized URL rewriting and SEO fixes
_data/           Contact links, the share menu, home page content, project page data, newsletter list UUIDs, front-end library paths, and UI strings per language
assets/img/      Site and post images
assets/js/       Custom front-end scripts
assets/lib/      Front-end assets for Chirpy, the ALTCHA widget, and the AI search widget, copied from npm packages by tools/sync-lib.mjs
docs/            Guides for local development, post authoring, writing style, series, and translation, plus how each part of the site works
tools/           Scripts that run the site locally, check it, and list URLs for IndexNow
.claude/skills/  Claude Code skill with the visual style rules, templates, and scripts for post covers and figures
_config.yml      Site and theme settings
index.html       Home page entry (the post list is blog/index.html)
```

Post file names use the `YYYY-MM-DD-title.md` format and go in `_posts/`. The Simplified Chinese and English translations use the same file name and go in `_posts/zh-CN/` and `_posts/en/`. For Chirpy front matter, images, code blocks, and drafts, see the [post authoring guide](docs/chirpy-post-authoring.md). Before you write or edit post text, read the [writing style guide](docs/post-writing-style.md). For posts in a series, see the [series guide](docs/series-playbook.md). For translation wording and category mappings, see the [translation guide](docs/translation-guide.md). The rules and steps for drawing post covers and illustrations are in the [`post-images` skill](.claude/skills/post-images/SKILL.md). The comments at the top of each file in `_plugins/` explain how the multilingual output and the SEO fixes work.

## Deployment

After a push to `main`, GitHub Actions builds the site with Ruby 4.0, runs the same checks as `tools/test.sh --e2e`, and confirms that `assets/lib` matches `package-lock.json`. The workflow deploys to GitHub Pages only after all of these pass. A push that changes only `README.md`, `README.zh-TW.md`, `LICENSE`, `.gitignore`, or files in `docs/` does not trigger a deployment. Pull requests run the build and the checks, but do not deploy. You can also run the workflow manually from the Actions tab.

Before each deployment, `tools/indexnow.rb` compares the new sitemaps with the live ones and lists the URLs that are new, updated, or removed. After the deployment, the `indexnow` job sends these URLs to [IndexNow](https://www.indexnow.org/), so that Bing and other search engines crawl them again sooner. The `<key>.txt` file in the repository root, whose name matches its content, is the IndexNow verification key. Do not rename it or change its content.

The last-modified time of each post comes from Git history. Some bulk commits do not change post content, such as an image conversion or a site-wide path change. After such a commit merges into `main`, add its full SHA to `.lastmod-ignore-revs`. Otherwise every post shows as just updated, and the `lastmod` values in the sitemap become wrong. Add the SHA only after the merge, because a rebase changes it.

A URL Rewrite Rule in the Cloudflare dashboard handles content negotiation for `Accept: text/markdown`. The rule is not in this repository. The comment at the top of `_plugins/markdown-hook.rb` records its conditions and rewrite expression. When you add a language, or make that plugin output other pages, update the rule to match.

## License

The code is licensed under the [MIT License](LICENSE). The posts in `_posts/` are licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), as the footer of each post on the site states.

This repository includes code from [Chirpy](https://github.com/cotes2020/jekyll-theme-chirpy) 7.6.0, copyright (c) 2019 Cotes Chung, under the MIT License. Its license text is in [`docs/licenses/jekyll-theme-chirpy.txt`](docs/licenses/jekyll-theme-chirpy.txt).
