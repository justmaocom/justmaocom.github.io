---
title: "Doufu: Turn a Photo Into a Lunar New Year Doufang With Claude Code or Codex"
description: "Doufu is an agent skill I built that turns a portrait, pet photo, landscape, or logo into a Lunar New Year doufang red envelope. I tested three styles on one tabby cat photo in Claude Code: how it lays out the design, how it caught its own miswritten character, and how long each image takes."
date: 2026-12-21 21:00:00 +0800
categories: [AI, skills]
tags: [agent-skills, claude-code, codex, side-project, image-generation]
media_subpath: /assets/img/posts/doufu-doufang-red-envelope/
image:
  path: cover.en.webp
  alt: "One cat photo became three doufang red envelopes, and Doufu sent back its first draft over a character that looked wrong."
mermaid: true
faq:
  - question: "Does Doufu cost anything?"
    answer: "Doufu is free and open source under the MIT license. I used Codex to generate images from Claude Code. If you do the same, image generation counts toward your Codex usage limits."
  - question: "How long does one image take?"
    answer: "My three designs took 8 to 15 minutes each, including the revisions Codex made before returning an image. The first took the longest because Doufu asked for another pass."
  - question: "Can I make one for next year's zodiac animal?"
    answer: "Yes. Tell Doufu you want a design for next Lunar New Year, or specify a year or zodiac animal. If Doufu can't confirm the year on the lunar calendar, it suggests greetings that work in any year."
  - question: "Can I use it without Codex?"
    answer: "Yes. If there's no built-in image tool and you aren't signed in to Codex, Doufu gives you the full prompt. Paste it along with your photo into ChatGPT or another image tool that accepts reference images."
---

I used the same photo of a tabby kitten to make three Lunar New Year red envelope designs. Doufu rejected the first draft because the 未 in 丁未羊年 (Year of the Goat) looked like 末.

I wrote Doufu, an agent skill that tells Claude Code or Codex how to arrange the lettering around the subject of a photo, generate the image, and check every character.

> On December 21, 2026 (Taipei time), I tested Doufu 1.2.0 on macOS. I used Claude Code 2.1.353 (Opus 5.5) and generated the images with Codex CLI 0.179.0.
{: .prompt-info }

## What a Doufang Looks Like

A doufang (斗方) is a square of red paper that people hang on a door or wall for Lunar New Year. They often turn it 45 degrees to form a diamond and write 春 (spring), 福 (fortune), or a four-character greeting on it.

Doufu draws the red diamond on a square, off-white canvas. It places the subject of your photo on the red paper alongside a four-character greeting and a smaller inscription. Both are in Traditional Chinese.

You can use a portrait, a pet photo, a landscape, or a brand logo. Pick one of 12 styles across three groups (graphic design, arts and crafts, and classic) or describe your own.

The layout takes the longest. This kitten is looking to the left. Would you put the greeting right in front of its nose or above its head?

![The test photo: a tabby kitten with a red collar stands sideways on a railing, looking left](cat-photo.webp){: w="600" h="400" }
_W.carter released this [tabby kitten photo](https://commons.wikimedia.org/wiki/File:Young_tabby_cat_keeping_watch.jpg) under CC0 on Wikimedia Commons._

## Install Doufu in Claude Code or Codex

To install Doufu from the plugin marketplace, enter these two commands in Claude Code.

```text
/plugin marketplace add justmaocom/doufu
/plugin install doufu@doufu
```

If you use Codex, run these two commands in your terminal.

```bash
codex plugin marketplace add justmaocom/doufu
codex plugin add doufu@doufu
```

To install Doufu in several agents at once, use the skills CLI.

```bash
npx skills add justmaocom/doufu
```

For Claude.ai and Claude Desktop, zip the skill folder and upload it. The [Doufu README](https://github.com/justmaocom/doufu/blob/v1.2.0/README.md) has the steps.

## Where Does Your Photo Go?

An image model processes your photo. Doufu uses the first available option.

1. If your agent has a built-in image tool, Doufu uses it directly.
2. If there's no built-in tool and you're signed in to the Codex CLI, Doufu sends the prompt and photo to Codex using `codex exec`.
3. If neither is available, Doufu gives you the full prompt. Paste it alongside your photo into ChatGPT or another tool that accepts reference images.

In my Claude Code session, Doufu couldn't find a built-in image tool, so it sent my photo and prompt to OpenAI through Codex. To use Codex the way I did, open a terminal and check that you're signed in.

```bash
codex login status
```

If you see `Logged in using ChatGPT`, you're signed in. Generating images counts toward that account's usage limits.

Before generating an image from a photo of people, Doufu asks you to confirm that everyone in the photo has given permission.

The image model redraws logos, so the result may differ from the original. If your brand guidelines require the original artwork, Doufu isn't a good fit.

## Doufu Asks for Any Missing Details

I saved the photo as `cat.jpg` and opened Claude Code in the same folder. Here's what I typed.

```text
Turn cat.jpg into a Lunar New Year doufang red envelope. It's for next year's Spring Festival.
```

I said "next year's Spring Festival," so Doufu checked the lunar calendar and found that the 丁未 Year of the Goat begins on February 6, 2027. If you leave out the year, it uses the current lunar year.

Doufu picked out features to keep, including the red collar and the rings on the kitten's tail. I hadn't chosen a style, greeting, or inscription, so it asked about all three in one message.

![Doufu describes the kitten, recommends an ink painting, and suggests three greetings and a short inscription](doufu-ask.en.webp){: w="1104" h="1230" }
_A separate English conversation, redrawn from terminal text captured with tmux_

The screenshot shows what happened when I asked in English. Doufu suggested an ink painting. When I asked in Simplified Chinese, it suggested a typographic poster and put 喜氣洋洋 at the top of the list.

I made all three designs below in a separate conversation in Traditional Chinese. The numbers in my follow-up requests refer to the greetings Doufu suggested in that conversation.

Doufu suggested a typographic poster here too. The kitten's profile was so distinct that the lettering could almost touch its nose. Of the three greetings, Doufu picked 前程似錦 ("a bright future ahead") because the kitten was looking ahead.

For the smaller inscription, Doufu suggested 丁未羊年 新春大吉, a New Year wish for the Year of the Goat. You can write your own, up to 10 characters long.

I replied, "Use all the recommendations." Doufu wrote the prompt and passed it to Codex.

## Codex Fixed 未 but Missed the Margin by 3 Pixels

Codex took about 10 minutes to return the first draft. Doufu checked the text, the reading order, the kitten's features, and the layout. It spotted two problems.

- The top horizontal stroke in 未 should be shorter than the one below it. In the inscription, the two were the same length, making 未 look like 末.
- Each tip of the diamond sat only 53–54 px from the nearest canvas edge. Doufu calls for exactly 5% of the canvas width, or 63 px in the original image.

![Two versions of the inscription side by side. The two horizontal strokes in 未 are the same length on the left. The top stroke is shorter on the right.](signature-fix.webp){: w="560" h="170" }
_Left: first draft. Right: after the retry_

Doufu asked Codex to fix just those two things. The retry took about 4 minutes. This time 未 looked right, but the margin measured 66 px, 3 px over the target.

Doufu figured another pass was unlikely to hit exactly 63 px, and every pass would redraw the kitten's fur. It gave me the second draft and told me how far off the margin was.

![The typographic poster: the cut-out kitten faces left, nose toward the bold white characters 前程似錦](poster.webp){: w="600" h="600" }
_Typographic poster, about 15 minutes from my request to the finished image_

The greeting runs in two vertical columns, read from 前程 on the right to 似錦 on the left. The kitten's nose almost touches the lettering, just as Doufu proposed.

When Doufu uses `codex exec`, look for `doufu.png` in your current folder. Before asking for another style, rename the file to something like `poster.png` so the next image won't overwrite it.

## A New Style Brings a New Layout

For the vintage shop sign, I asked for the lettering to arc above the kitten. I translated both follow-up requests from Traditional Chinese.

In that conversation, greeting 2 was 喜氣洋洋 ("full of joy"). The pun works for the Year of the Goat because 洋 and 羊 ("goat") are both pronounced *yáng*.

That greeting doesn't appear in the English screenshot. If your list looks different, you can type the four characters directly.

```text
Switch to the vintage shop sign, use greeting 2, and arc the characters above the cat.
```

The four characters of 喜氣洋洋 form an arc, with 喜 just above the kitten's ears. The kitten still looks straight to the left, this time into a patch of plain red.

![The vintage shop sign: cream hand-painted characters 喜氣洋洋 arc above a gouache kitten](retro.webp){: w="600" h="600" }
_Vintage shop sign, about 10 minutes. Doufu accepted the first draft._

The kitten looks like a photo cutout on the poster and a gouache painting here. Doufu noted that the creamy yellow highlights made the fur look warmer and more golden brown than in the photo.

I chose jacquard for the third design because Doufu had suggested it would bring out the kitten's stripes. Greeting 3 was 三陽開泰 in the Traditional Chinese conversation. In the English screenshot, the third option is 年年有餘.

```text
Make one more in jacquard, with greeting 3.
```

The kitten now fills the upper half of the design. A woven band runs under its paws, with chevrons pointing left, the same way the kitten is looking. 三陽開泰, a traditional greeting for the Year of the Goat, runs in a single line below the band.

![The jacquard version: the kitten on a red woven ground, a row of left-pointing chevrons under it, and 三陽開泰 in off-white below](jacquard.webp){: w="600" h="600" }
_Jacquard, about 8 minutes. Doufu didn't ask for another pass._

The lettering, subject, and margins passed Doufu's checks, but it flagged two differences from the prompt. The woven band was supposed to give way to plain red near the lettering, yet the pattern stayed uniform. The kitten looked embroidered instead of woven in flat blocks of color.

Doufu didn't redraw the image on its own. It asked whether I wanted those two details fixed.

## Why Did Codex Generate 10 Images If Doufu Accepted the First Draft?

Doufu asks Codex to check the text and layout and fix any problems before returning an image. By the time Doufu saw the first draft of the shop sign, Codex had already generated 10 images.

I counted the files in `~/.codex/generated_images/`. For the poster, Codex drew 11 images before returning the first draft and another 4 after Doufu sent it back.

| Style | Greeting | Total time | Images generated by Codex | Retries requested by Doufu |
| --- | --- | ---: | ---: | ---: |
| Poster | 前程似錦 | 15 min | 15 | 1 |
| Shop sign | 喜氣洋洋 | 10 min | 10 | 0 |
| Jacquard | 三陽開泰 | 8 min | 5 | 0 |

I timed each design from the moment I sent the message until I got the finished image, including any retries. The estimate of 2 to 5 minutes in Doufu's `SKILL.md` covers a single `codex exec` run. The first run for the poster alone took about 10 minutes.

## How Does Doufu Decide When to Try Again?

I figured people would want a greeting on their doufang, so I had the image model draw the lettering along with the subject. For the poster, the prompt specifies how close the kitten's nose should come to the lettering. It also puts 前程 in the right column and 似錦 in the left.

In `SKILL.md`, I tell the agent to avoid using code to draw, crop, or composite images. Four reference files cover subject types, styles, greetings, and composition. The agent reads them as needed.

The trade-off is that the image model can get a character wrong. This diagram shows the generation and review steps I specified in `SKILL.md`.

```mermaid
flowchart TD
  A[Spot traits] --> B[Ask for missing details]
  B --> C[Write prompt]
  C --> D[Generate image]
  D --> E{Check each item}
  E -->|Pass| F[Deliver]
  E -->|Fail| G[Fix failed parts]
  G -->|Up to two retries| D
  E -->|Still failing| H[Deliver best, explain]
  class F pass
  class H fail
```

If any check fails, the rules call for up to two retries. In practice, Doufu asked Codex to fix 未 but let the extra 3 px slide. For the jacquard design, it asked me to decide.

The agent checks the text by reading the image. It spotted the problem with the two strokes in 未 this time, but I still check the lettering myself. Before you print the design or send it to family, read the inscription character by character.

## FAQ

**Does Doufu cost anything?**

Doufu is free and open source under the MIT license. I used Codex to generate images from Claude Code. If you do the same, image generation counts toward your Codex usage limits.

**How long does one image take?**

My three designs took 8 to 15 minutes each, including the revisions Codex made before returning an image. The first took the longest because Doufu asked for another pass.

**Can I make one for next year's zodiac animal?**

Yes. Tell Doufu you want a design for next Lunar New Year, or specify a year or zodiac animal. If Doufu can't confirm the year on the lunar calendar, it suggests greetings that work in any year.

**Can I use it without Codex?**

Yes. If there's no built-in image tool and you aren't signed in to Codex, Doufu gives you the full prompt. Paste it along with your photo into ChatGPT or another image tool that accepts reference images.

## Further Reading

- [Doufu on GitHub](https://github.com/justmaocom/doufu): sample images of all 12 styles and install steps for each platform
- [How to Write an Agent Skill: SKILL.md, Triggers, Tests](/posts/agent-skill-authoring-guide/): how to split `SKILL.md` and reference files
- [npx skills add Tutorial: Review Skills Before You Install](/posts/npx-skills-add-install-review/): install into several agents at once
- [Claude Code Plugins: What to Check Before You Install One](/posts/claude-code-plugin-safe-install/): files to read before installing a plugin
- [Codex CLI Tutorial: Sandbox, Approvals, Rules, codex exec](/posts/codex-cli-complete-guide/): the `codex exec` command Doufu calls to generate images
