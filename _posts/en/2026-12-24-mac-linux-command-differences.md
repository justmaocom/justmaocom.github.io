---
title: "Mac vs Linux Commands: What Still Breaks on macOS 27"
description: "I ran 17 common Linux commands on macOS 27.2, and 10 need changes. Full sed, date, and grep error messages, with fixes that work on both Mac and Linux."
date: 2026-12-24 16:00:00 +0800
categories: [Software Development]
tags: [macos, linux, command-line, sed, claude-code]
media_subpath: /assets/img/posts/mac-linux-command-differences/
image:
  path: cover.en.webp
  alt: "Commands with the same name are different programs on Mac and Linux. Watch for the ones that fail without an error."
mermaid: true
faq:
  - question: "Do Linux commands work in the Mac terminal?"
    answer: "Most everyday commands exist on both, but their options can differ. Of the 17 Linux commands I tested, 7 work unchanged on macOS 27.2 and 10 need changes."
  - question: "What does sed: invalid command code mean on a Mac?"
    answer: "The Mac version of sed is reading your file name as a script, because -i has no backup suffix after it. Use sed -i.bak, with no space before the suffix, and the command runs on both Mac and Linux."
  - question: "Does macOS have a timeout command?"
    answer: "macOS 27.2 does, at /usr/bin/timeout, and it exits with 124 when time runs out, just like Linux. It isn't in the source code Apple published for macOS 26.5. On an older Mac, you can install coreutils with Homebrew and run gtimeout."
  - question: "Do I need xargs -r on macOS?"
    answer: "Not if the script only runs on a Mac, because xargs there does nothing when it gets no input. Keep -r if the script also runs on Linux, where GNU xargs would otherwise run the command once."
  - question: "Should I just install the GNU tools on my Mac?"
    answer: "If the scripts are only for you and rely heavily on GNU options, I'd install them. For scripts other people run, I'd write commands that work on both, because their Macs may not have the GNU versions."
---

You copy a `sed -i` line from a Linux tutorial, paste it into the terminal on your Mac, and press Enter. You get no error, but the file hasn't changed at all.

Mac and Linux commands often share a name, but they're different programs. I ran 17 common Linux commands on macOS 27.2, and 10 of them need changes, including `sed -i`, `date -d`, and `grep -P`. The other 7 now work as they are, including `readlink -f`, `sort -V`, and `timeout`.

> Tested on December 24, 2026 (Taipei time). I ran the same 195 test cases on macOS 27.2 (Apple silicon) and in a Debian 13.8 container (a Linux environment kept separate from the Mac), using only the built-in commands. On Debian, basic commands like `date` and `head` come from coreutils 9.7. The other three packages are sed 4.9, grep 3.11, and findutils 4.10.0. The latest macOS that day was 27.3.1, which these tests don't cover.
{: .prompt-info }

The two sides differ because their tools come from different places. Most of the ones on a Mac come from BSD (an early branch of Unix). Debian and most other Linux distributions ship the GNU versions, written by the GNU free software project. Both sides have `sed`, `date`, and `grep`, but each added its own options (the parts after the command name, like `-i`), so they don't line up.

## The Short Answer: 10 Need Changes, 7 Work As Is

I pasted each Linux command into macOS 27.2 unchanged and sorted the results into two tables. The first table has the 10 that still differ. I ran the replacements in the last column on Debian 13 too.

| Linux | Mac | Use instead |
| :- | :- | :- |
| `sed -i` | No edit | `sed -i.bak` |
| `date -d` | Error | Add `date -v` |
| `grep -P` | Error | `grep -E` |
| `stat -c` | Error | `wc -c` |
| `find -printf` | Error | `find -exec` |
| `head -n -1` | Error | `sed '$d'` |
| `touch -d` | Error | `touch -t` |
| `rmdir` option | Error | Ignore errors |
| `tac` | Missing | `awk` |
| `nproc` | Missing | `getconf` |

Four of these rows need a note:

- **`grep -E`**: To match digits, write `[0-9]`, not `\d`.
- **`wc -c`**: This only gives you the file size. It can't do the other things `stat -c` does.
- **`touch -d`**: I mean `touch -d` followed by a word like `yesterday`.
- **`rmdir` option**: This is `--ignore-fail-on-non-empty`, which keeps `rmdir` quiet when the folder still has something in it.

The second table has the 7 that work now. Working doesn't mean identical, so the right column shows what differs. The exit code in the `timeout` row is the number a command reports when it finishes, and 0 means success.

| Linux | Difference from Linux |
| :- | :- |
| `sort -V` | None in my tests |
| `timeout` | Same exit codes |
| `sha256sum` | Same output and `-c` |
| `xargs -r` | Only without `-r` |
| `base64 -w0` | Extra newline at the end |
| `readlink -f` | When the file is missing |
| `realpath` | When the file is missing |

The second table disagrees with some comparison pages that are still online. [One](https://cloudstreet-dev.github.io/macOS-and-Unix/part6-commands/bsd-vs-gnu.html) says macOS has no `sort -V` or `readlink -f`, and [another](https://iamlyx.com/stem/macos-gnu-toolchain-ai-agents/) adds `xargs -r` and `timeout` to the list. I read both on December 24, 2026.

Both pages are out of date for macOS 27.2. To be fair, older versions of macOS really did lack some of these, as the version table further down shows.

Even recent articles disagree about `timeout`. Flavio Copes has two posts that mention it:

- The [December 12 post](https://flaviocopes.com/macos-vs-linux/), tested on macOS 27.2.1, says commands like `timeout` won't work until you install the GNU versions with Homebrew (a popular package manager for the Mac) or rewrite the command.
- The [December 3 post](https://flaviocopes.com/linux-command-timeout/) says `/usr/bin/timeout` is on both the author's Mac and Debian, but it doesn't say which macOS version.

My Mac on 27.2 has `timeout` too, also at `/usr/bin/timeout`.

So before you paste a command, I'd suggest checking it in this order. "First table" means the 10 commands above that need changes. The "no-error table" comes later, under "Which Commands Give Different Results Without an Error?"

```mermaid
flowchart TD
  A[Linux command to paste] --> B{Uses sed -i?}
  B -->|Yes| C[Silent risk, fix first]
  B -->|No| D{In first table?}
  D -->|Yes| E[Use the replacement]
  D -->|No| F{In no-error table?}
  F -->|Yes| C
  F -->|No| G{Also for Linux?}
  G -->|Yes| H[Rerun in container]
  G -->|No| I[Paste, check result]
  class I pass
  class C,E fail
```

## Why Does sed -i Break on a Mac, Sometimes Without an Error?

`-i` tells sed to edit the file directly. You can put a suffix for a backup file after it, such as `.bak`. GNU sed lets you leave the suffix out, but the Mac version requires one.

If you leave it out on a Mac, sed grabs the next argument instead. Your expression (the `s/foo/bar/` part that says what to replace) becomes the backup suffix, and your file name becomes the script sed runs.

![The same sed -i line read two ways: Linux treats the first argument as the expression, while a Mac treats it as the backup suffix and the file name as the script](sed-i-arguments.en.webp){: w="800" h="450" }
_The same command, read two different ways_

To follow along, create three small files in an empty folder:

```bash
printf 'foo 1\n' > f.txt
printf 'foo report\n' > report.txt
printf 'foo summary\n' > summary.txt
```

### When It Fails, the Error Depends on the File Name

Run this against `f.txt` on a Mac:

```bash
sed -i 's/foo/bar/' f.txt
```

You get this error with exit code 1, and the file stays the same:

```text
sed: 1: "f.txt
": invalid command code f
```

The `f` at the end is the first letter of the file name. sed is reading `f.txt` as a script, and it has no command called `f`. Change the file name and the error changes with it, but the cause is the same:

- `README.md`: `invalid command code R`
- `./f.txt`: `invalid command code .`
- `data.txt`: `extra characters at the end of d command`
- `package.json`: `extra characters at the end of p command`
- `index.html`: `command i expects \ followed by text`
- `test.txt`: `undefined label 'est.txt'`
- `src/a.ts`: `unterminated substitute pattern`

### When It Doesn't Fail, You Get Exit Code 0 and No Edit

This can happen when you edit two files at once and use `|` as the separator:

```bash
sed -i 's|foo|bar|' report.txt summary.txt
```

![After running sed -i on macOS 27.2, the exit code is 0, both files still say foo, and the folder has a new backup file with pipe characters in its name](sed-silent.webp){: w="534" h="395" }
_Actual output on macOS 27.2, re-rendered from the terminal text. The folder held only these two files_

The culprit is the file name `report.txt`. sed reads it as the `r` command, which means "read in the file `eport.txt`." That file doesn't exist, but sed doesn't complain.

sed then runs that script on `summary.txt`. Nothing in the file changes, but you now have a backup called `summary.txts|foo|bar|`. When I created an `eport.txt` first and ran the command again, its contents really did end up in `summary.txt`.

If you use slashes as the separator, the same command does give you an error. The backup name now has slashes in it, so sed thinks part of it is a folder:

```text
sed: rename(): No such file or directory
```

I think you're more likely to run into this one, where `-E` comes right after `-i`:

```bash
sed -i -E 's/fo+/bar/' f.txt
```

This time `-E` becomes the backup suffix. Without `-E`, the `+` is just a plus sign, so nothing matches. The exit code is still 0, and you get a new file called `f.txt-E`.

With `-e` instead, as in `sed -i -e`, the edit does go through, but it leaves an `f.txt-e` behind.

### The Fix: Attach a Backup Suffix to -i

This line gives the same result on a Mac and on Debian. The `rm` at the end deletes the backup:

```bash
sed -i.bak 's/foo/bar/' f.txt && rm f.txt.bak
```

If you need `-E`, put it before `-i`:

```bash
sed -E -i.bak 's/fo+/bar/' f.txt && rm f.txt.bak
```

If the folder already has an `f.txt.bak`, this overwrites it, so pick a different suffix.

Another fix, `sed -i ''`, only works on a Mac. On Debian, sed takes your expression for a file name and exits with code 2:

```text
sed: can't read s/foo/bar/: No such file or directory
```

## date -d Doesn't Work, So How Do You Get Yesterday's Date?

On Linux, `date -d` understands words like `yesterday`. The Mac version of `date` doesn't have that option:

```bash
date -d yesterday +%F
```

```text
date: illegal option -- d
usage: date [-jnRu] [-I[date|hours|minutes|seconds|ns]] [-f input_fmt]
            [ -z output_zone ] [-r filename|seconds] [-v[+|-]val[y|m|w|d|H|M|S]]
            [[[[mm]dd]HH]MM[[cc]yy][.SS] | new_date] [+output_fmt]
```

On a Mac, you add or subtract time with `-v`, so yesterday is `date -v-1d +%F`. Run that on Debian, though, and you get `date: invalid option -- 'v'`.

To cover both, try the Linux form first and fall back to the Mac one:

```bash
date -d yesterday +%F 2>/dev/null || date -v-1d +%F
```

The same trick turns a Unix timestamp (seconds since 1970) into a date. This prints `2023-11-14` on both:

```bash
date -u -d @1700000000 +%F 2>/dev/null || date -u -r 1700000000 +%F
```

The Mac version of `date` also has two traps that don't give you an error:

- **`date +%3N`**: Linux prints three digits of milliseconds. A Mac prints the text `3N`. Plain `%N`, for nanoseconds, works on both.
- **`date -j -f '%Y-%m-%d' 2026-12-01 +%s`**: This is how you parse a date on a Mac. If you leave out the time, it fills in the current time, not midnight.

To avoid the second trap, include the time. This line has `-u`, so `1796083200` is midnight in UTC (Coordinated Universal Time). Without `-u`, `date` uses your computer's time zone, so in Taipei you'd get a different number:

```bash
date -u -j -f '%Y-%m-%d %H:%M:%S' '2026-12-01 00:00:00' +%s
```

## grep -P Doesn't Work, So Why Does \d?

`grep` searches text with regular expressions, which are patterns that describe what to look for. For example, `[0-9]` means a digit. `-P` switches to Perl-style patterns, where you can write a digit as `\d`. The `grep` that comes with macOS doesn't have that option:

```bash
grep -P '\d+' log.txt
```

```text
grep: invalid option -- P
usage: grep [-abcdDEFGHhIiJLlMmnOopqRSsUVvwXxZz] [-A num] [-B num] [-C[num]]
	[-e pattern] [-f file] [--binary-files=value] [--color=when]
	[--context[=num]] [--directories=action] [--label] [--line-buffered]
	[--null] [pattern] [file ...]
```

If all you want is `\d` for digits, `grep -E` on a Mac understands it. I wouldn't switch to that, though. Here's the three-line `log.txt` I tested with:

```text
v1.2 build 345
no digits here
ddd
```

On a Mac, `grep -E '\d+' log.txt` finds only the first line. On Debian, it finds all three. The GNU grep in Debian 13 reads `\d` as the letter d, and it doesn't warn you.

So write `[0-9]` for digits. You get the same result on both:

```bash
grep -oE '[0-9]+' log.txt
```

If you really need Perl syntax, say to match only the digits after a `v`, use `perl` itself. This prints `1` on both:

```bash
perl -nle 'print $& while /(?<=v)\d+/g' log.txt
```

## What Should You Use Instead of stat -c, find -printf, and head -n -1?

These all give you an error, so at least you can see what went wrong. I ran every fix below on both systems. Replace `src`, `lines.txt`, and `full` in the examples with your own folders and files.

### stat -c: Use wc If You Only Need the Size

On a Mac, `stat -c` gives you this:

```text
stat: illegal option -- c
usage: stat [-FLnq] [-f format | -l | -r | -s | -x] [-t timefmt] [file ...]
```

If you only need the file size, use `wc`. The Mac version pads the number with spaces, so the extra `tr` strips them:

```bash
wc -c < f.txt | tr -d ' '
```

For other fields, chain the two forms, and always put the Linux one first. Here it is with the file size again:

```bash
stat -c '%s' f.txt 2>/dev/null || stat -f '%z' f.txt
```

If you flip the order, Debian prints five lines about the file system before the size. On Linux, `stat -f` reports on the file system. It does fail in the end, but by then it has already printed all that.

### find -printf: Use -exec, and Always Give a Path

On a Mac, `find -printf` gives you this:

```text
find: -printf: unknown primary or operator
```

If you only need the file names, `basename` will do:

```bash
find src -name '*.ts' -exec basename {} \;
```

Linux also lets you leave out the path, but a Mac doesn't. There, `find -name 'a.ts'` gives you `find: illegal option -- n`. Add a dot, which means the current folder, and `find . -name 'a.ts'` works.

### head -n -1: Drop the Last Line With sed

On a Mac, `head` doesn't accept a negative number:

```text
head: illegal line count -- -1
```

Use `sed` instead, where `$d` means "delete the last line":

```bash
sed '$d' lines.txt
```

### touch -d yesterday: Give a Full Timestamp

`touch` on a Mac does have `-d`, but it doesn't understand `yesterday`:

```text
touch: out of range or illegal time specification: YYYY-MM-DDThh:mm:SS[.frac][tz]
```

It only accepts a full date and time, so even `2026-12-01` fails. To set a fixed time, use `-t` with the year, month, day, hour, and minute:

```bash
touch -t 202612010930 f.txt
```

### rmdir \-\-ignore-fail-on-non-empty: Ignore the Error Yourself

`rmdir` on a Mac doesn't have this option:

```text
rmdir: illegal option -- -
usage: rmdir [-pv] directory ...
```

If you want your script to keep going when the folder can't be removed, ignore the error yourself:

```bash
rmdir full 2>/dev/null || true
```

This hides every other error too, such as missing permissions. Use it only where it doesn't matter if the folder stays.

### tac and nproc: Not on a Mac

Run `tac` on a Mac and you'll see `command not found: tac`. To print lines in reverse order, use `awk`:

```bash
awk '{ a[NR] = $0 } END { for (i = NR; i > 0; i--) print a[i] }' lines.txt
```

To get the number of CPU cores, use `getconf`:

```bash
getconf _NPROCESSORS_ONLN
```

## Can You Use readlink, sort, xargs, and timeout Now?

Yes, on macOS 27.2, but a few details differ from Linux.

### readlink -f and realpath: A Missing File Is an Error on a Mac

Both commands turn a symbolic link (a shortcut to another file) into the real path. The difference shows up when the last file in that path doesn't exist. Debian still prints the path and exits with 0. A Mac prints no path and exits with 1, and `readlink` doesn't even show an error.

If your script needs the path of a file it hasn't created yet, that step fails on a Mac. Create the file first, or resolve only the parent folder that already exists.

### sort -V and sha256sum: The Same in Everything I Tested

`sort -V` sorts by version number, so `1.10` comes after `1.2`. Versions that start with `v` or end with `-rc1` also came out in the same order on both.

`sha256sum` computes a file's hash, a fingerprint of the contents that changes when they do. The output format is the same on both, and so are the results of checking files with `sha256sum -c`. If the contents don't match, both exit with 1.

### timeout: Both Exit With 124 When Time Runs Out

`timeout` puts a time limit on a command. This one needs 3 seconds but only gets 1:

```bash
timeout 1 sleep 3
```

If the command finishes in time, `timeout` passes along that command's own exit code. Fractions like `timeout 0.5` work the same on both, and so do `-k` and `--preserve-status`.

### xargs: With No Input, Linux Runs the Command Once

`xargs` turns the text it receives into arguments for another command. This line gives it nothing on purpose:

```bash
printf '' | xargs echo ran
```

A Mac prints nothing, and Debian prints `ran`. The `-r` option turns off that empty run, so it makes no difference on a Mac and a big one on Linux. If a script runs on both, I'd always include it.

`xargs -d` isn't so lucky. Macs still don't support it. To pass each line as one argument, you can write:

```bash
printf 'a b\nc\n' | tr '\n' '\0' | xargs -0 -n1 echo
```

### base64 -w0: A Mac Adds a Newline

`printf hi | base64 -w0` gives you 4 characters on Debian and 5 on a Mac. The extra one is a newline at the end. If you capture the output with `$( )`, the newline goes away. If you write it straight to a file or hash it, you get different results.

To make them match, add `tr -d '\n'` at the end. Also, `base64 f.txt` is an error on a Mac, so write `base64 < f.txt`.

### Do Older Macs Have These?

I spot-checked the [source code Apple publishes for each macOS version](https://github.com/apple-oss-distributions/distribution-macOS). I picked 12 versions from 12.0.1 to 26.5 and didn't check every release. The table shows the earliest version I checked that has each feature, so some of them may have arrived sooner.

I only read the source code. I didn't run anything on an older Mac, so if yours is older, try the command yourself before you count on it.

| Feature | Earliest I checked |
| :- | :- |
| `sort -V`, `xargs -r` | By 12.0.1 |
| `readlink -f` | 12.3 |
| `realpath` | 13.0 |
| `base64 -w` | About 14.0 |
| `sha256sum` | 15.0 |
| `timeout` | Not in 26.5 |

The `base64 -w` row says "about" because the source published for 13.5 doesn't include a `base64` program, so I couldn't look any further back.

`timeout` isn't in the [source for 26.5](https://github.com/apple-oss-distributions/shell_cmds/tree/shell_cmds-329), but it is on my Mac running 27.2. Apple's published source doesn't show me which version in between added it.

## Which Commands Give Different Results Without an Error?

I think these are worse than the ones that fail, because the exit code is 0 and your script carries on as if nothing happened. I found 8 of them:

| Command | Mac | Debian |
| :- | :- | :- |
| `sed -i -E` | Can miss | Edits |
| `sed 's/a\+/b/'` | No match | Matches |
| `sed 's/foo/\U&/'` | `Ufoo` | `FOO` |
| `grep -E '\d'` | Digits | Letter d |
| `date +%3N` | `3N` | 3 digits |
| `xargs`, no input | No run | One run |
| `find -size -1k` | Finds it | Skips it |
| `cp -r src/ dst` | Contents | Folder |

I haven't covered the fix for four of them yet:

- **`sed 's/a\+/b/'`**: Write `sed -E 's/a+/b/'`, which matches on both.
- **`sed 's/foo/\U&/'`**: In GNU sed, `\U` means "make this uppercase." On a Mac, you just get the letter U. Use `perl -pe 's/foo/\U$&/'`, which prints `FOO` on both.
- **`find -size -1k`**: A Mac finds a 12-byte file and Debian doesn't, because GNU find rounds the size up to 1k before it compares. Use bytes, as in `-size -1024c`, and they agree.
- **`cp -r src/ dst`**: If `dst` already exists, a Mac copies the files inside `src` into it. Debian puts a `src` folder inside it. Write `cp -r src/. dst`, and both copy only the contents.

## Your AI Agent Keeps Getting Commands Wrong. What Goes in CLAUDE.md?

If you let an AI agent (a tool like Claude Code that runs commands for you) work on your Mac, I'd put the usual mistakes in your project rules. I'd also take out any bans that no longer apply. The second comparison page above comes with a set of rules that bans `readlink -f`, `timeout`, and `sort -V`. Copy those to a Mac on 27.2, and your agent may avoid commands that work fine.

This version only covers what I tested. I haven't tested whether adding it makes an agent get fewer commands wrong:

```markdown
## Shell commands on macOS

This Mac uses the built-in BSD tools, not GNU. Tested on macOS 27.2; older versions may differ.

- Edit files with `sed -i.bak 'expression' file`, then delete the `.bak` after checking. Put `-E` before `-i.bak`.
- Don't use `sed -i 'expression'` or `sed -i -E`: they can exit with 0 without changing the file.
- There is no `date -d`. Use `date -v-1d +%F`. If the script also runs on Linux, use `date -d yesterday +%F 2>/dev/null || date -v-1d +%F`.
- In scripts, don't use `grep -P`, and don't use `\d` in a `grep` pattern. Write `[0-9]`.
- There is no `stat -c`, `find -printf`, `head -n -1`, `tac`, or `nproc`. Use `stat -f`, `find -exec`, `sed '$d'`, `tail -r`, and `getconf _NPROCESSORS_ONLN`, in that order. `stat -f` and `tail -r` are Mac-only: if the script also runs on Linux, use `wc -c` for file size and `awk` to reverse lines.
- Always give `find` a path, such as `find . -name '*.ts'`.
- These work as is: `readlink -f`, `realpath`, `sort -V`, `xargs -r`, `timeout`, `sha256sum`.
- After a bulk edit, run `git diff --stat`. Don't rely on the exit code.
```
{: file="CLAUDE.md" }

Don't skip the last rule. When `sed -i` misses a file, there may be no sign of it at all. For what to put in this file and where it goes, see [how to write AGENTS.md](/posts/agents-md-project-rules-for-coding-agents/).

Rules are only guidance to an agent. If a command must be blocked, use a [Claude Code hook](/posts/claude-code-hooks-automate-checks/), a check that runs automatically before or after the agent does something.

### The Agent Says grep -P Works, Then the Script Breaks

Claude Code on a Mac has one more way to mislead you. I had version 2.1.357 run these three lines:

```bash
type -w grep
grep -P '\d+' log.txt
/usr/bin/grep -P '\d+' log.txt
```

Here's the output, without the usage text that follows the third line:

```text
grep: function
v1.2 build 345
grep: invalid option -- P
```

In its own shell (the environment where it runs commands), Claude Code swaps `grep` and `find` for ugrep and bfs, two search tools it ships with. So when the agent tries `grep -P` or `find -printf` there, it works.

Put that `grep -P` line in a script and run it with `bash`, though, and you're using the system `grep`. Now it fails.

So if you want an agent to check whether an option works on your Mac, tell it to put the command in a script file and run that. Or have it call `/usr/bin/grep` directly.

## Limits, and When to Do Something Else

- I tested one Mac with Apple silicon, running macOS 27.2.
- For Linux, I used Debian 13 as the reference. Alpine uses BusyBox (a separate, slimmed-down set of tools), so these results don't carry over.
- I tested common options, not everything each command can do.

**Newer Ubuntu releases are a separate case.** Since 25.10, basic commands like `date`, `stat`, and `head` [default to versions written in Rust](https://discourse.ubuntu.com/t/an-update-on-rust-coreutils/80773) instead of the GNU ones. The exceptions are `cp`, `mv`, and `rm` in 26.04, which are still GNU.

I ran the same cases in 26.04 and 26.10 containers. Every Linux command in the first two tables works there, and the main difference is the wording of the error messages.

In three situations, I wouldn't try to make a command work on both:

- **The script is only for you and relies heavily on GNU options.** It's easier to install `gnu-sed`, `grep`, `coreutils`, and `findutils` with Homebrew. [Per the install notes](https://formulae.brew.sh/formula/gnu-sed), commands that share a name with one built into the Mac get a `g` in front, as in `gsed`.
- **The script will end up on a Linux server or in CI (checks that run on every push).** Write it in a Debian or Ubuntu container, and you won't have to guess what differs.
- **You're calculating dates, parsing text, or past a dozen lines of logic.** Use Python. However much the commands differ, Python's standard library is the same on both.

## FAQ

**Do Linux commands work in the Mac terminal?**

Most everyday commands exist on both, but their options can differ. Of the 17 Linux commands I tested, 7 work unchanged on macOS 27.2 and 10 need changes.

**What does sed: invalid command code mean on a Mac?**

The Mac version of sed is reading your file name as a script, because -i has no backup suffix after it. Use sed -i.bak, with no space before the suffix, and the command runs on both Mac and Linux.

**Does macOS have a timeout command?**

macOS 27.2 does, at /usr/bin/timeout, and it exits with 124 when time runs out, just like Linux. It isn't in the source code Apple published for macOS 26.5. On an older Mac, you can install coreutils with Homebrew and run gtimeout.

**Do I need xargs -r on macOS?**

Not if the script only runs on a Mac, because xargs there does nothing when it gets no input. Keep -r if the script also runs on Linux, where GNU xargs would otherwise run the command once.

**Should I just install the GNU tools on my Mac?**

If the scripts are only for you and rely heavily on GNU options, I'd install them. For scripts other people run, I'd write commands that work on both, because their Macs may not have the GNU versions.

## Further Reading

- [Claude Code Tutorial: Hooks, Sandbox, Plugins, Worktrees](/posts/claude-code-complete-guide/): where rules, hooks, and settings each go.
- [Claude Code /goal in Auto Mode](/posts/claude-code-auto-mode-goal/): another case where exit code 0 doesn't mean the work got done.
- [Linux commands: touch](https://flaviocopes.com/linux-command-touch/): part of the Flavio Copes series that gave me the idea for this post.
- [GNU sed manual: command-line options](https://www.gnu.org/software/sed/manual/html_node/Command_002dLine-Options.html): the rules for `-i` and backup suffixes.
