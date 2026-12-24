---
title: "Mac 和 Linux 命令区别：sed、date、grep 在 macOS 27 实测"
description: "Linux 命令复制到 Mac 上就报错？我把 17 个常见的 Linux 写法拿到 macOS 27.2 实测，10 个要改，7 个现在能直接用。附 sed、date、grep 的完整报错信息，以及在 Mac 和 Debian 13 上都能运行的改法。"
date: 2026-12-24 16:00:00 +0800
categories: [软件开发]
tags: [macos, linux, command-line, sed, claude-code]
media_subpath: /assets/img/posts/mac-linux-command-differences/
image:
  path: cover.zh-CN.webp
  alt: "同名的命令，在 Mac 和 Linux 上是两套程序；最要小心的是不报错、文件也没改的那种。"
mermaid: true
faq:
  - question: "Mac 终端可以直接用 Linux 命令吗？"
    answer: "常用的命令大多同名，但参数不一定相同。我测的 17 个 Linux 写法，在 macOS 27.2 上有 7 个能直接用，10 个要改。"
  - question: "sed 报 invalid command code 是什么意思？"
    answer: "Mac 的 sed 把你的文件名当成脚本在读，因为 -i 后面少了备份后缀。改成 sed -i.bak，后缀和 -i 之间不要加空格，Mac 和 Linux 就都能运行。"
  - question: "macOS 自带 timeout 命令吗？"
    answer: "macOS 27.2 自带，位置在 /usr/bin/timeout，超时的退出码和 Linux 一样是 124。Apple 公开的 macOS 26.5 源码里还找不到它，旧版可以用 Homebrew 安装 coreutils。"
  - question: "在 Mac 上用 xargs 还需要加 -r 吗？"
    answer: "只在 Mac 上运行的话不用，因为没有输入时它本来就不会执行。脚本也要在 Linux 上运行就留着，否则 GNU 版的 xargs 会空跑一次。"
  - question: "要不要直接在 Mac 上安装 GNU 版的命令？"
    answer: "你的脚本只给自己用、又大量依赖 GNU 参数时，我建议装。要给别人运行的脚本，我建议写成两边都能用，因为对方的 Mac 不一定装了。"
---

你从 Linux 教程里复制了一行 `sed -i`，粘贴到 Mac 上按下回车。没有报错，文件却一个字都没改。

Mac 和 Linux 的同名命令，其实是两套不同的程序。我把 17 个常见的 Linux 写法拿到 macOS 27.2 上运行，10 个要改，包括 `sed -i`、`date -d` 和 `grep -P`。

另外 7 个现在能直接用，例如 `readlink -f`、`sort -V` 和 `timeout`。

> 2026-12-24（台北时间）实测。macOS 27.2（Apple 芯片）和 Debian 13.8 容器运行同一组 195 个测试用例，只用系统自带的命令。Debian 上是 coreutils 9.7、sed 4.9、grep 3.11、findutils 4.10.0。macOS 当天的最新版是 27.3.1，不在这次测试范围内。
{: .prompt-info }

Mac 的这些工具大多来自 BSD，Linux 发行版多半用 GNU 版。两边都有 `sed`、`date`、`grep`，但参数是各自加上去的，所以会对不上。

## 先看结论：10 个要改，7 个能直接用

下面都是把 Linux 的写法原封不动粘贴到 macOS 27.2 的结果。先看仍然不同的 10 个，最右列的改法在 Debian 13 上也运行过。

| Linux 写法 | Mac 上 | 改用 |
| :- | :- | :- |
| `sed -i` | 没改到 | `sed -i.bak` |
| `date -d` | 报错 | 接上 `date -v` |
| `grep -P` | 报错 | `grep -E` |
| `stat -c` | 报错 | `wc -c` |
| `find -printf` | 报错 | `find -exec` |
| `head -n -1` | 报错 | `sed '$d'` |
| `touch -d` | 报错 | `touch -t` |
| `rmdir` 长参数 | 报错 | 忽略错误 |
| `tac` | 没有 | `awk` |
| `nproc` | 没有 | `getconf` |

`touch -d` 指的是接 `yesterday` 这种写法。`rmdir` 的长参数是 `--ignore-fail-on-non-empty`。

再看现在已经能用的 7 个。能用不代表完全相同，差别写在右列。

| Linux 写法 | 和 Linux 的差别 |
| :- | :- |
| `sort -V` | 测过的结果都相同 |
| `timeout` | 退出码相同 |
| `sha256sum` | 输出与 `-c` 都相同 |
| `xargs -r` | 不加 `-r` 时才不同 |
| `base64 -w0` | 末尾多一个换行 |
| `readlink -f` | 文件不存在时不同 |
| `realpath` | 文件不存在时不同 |

第二张表和一些流传的对照表不一样。我查到的[一份](https://cloudstreet-dev.github.io/macOS-and-Unix/part6-commands/bsd-vs-gnu.html)写着 Mac 没有 `sort -V` 和 `readlink -f`，[另一份](https://iamlyx.com/stem/macos-gnu-toolchain-ai-agents/)还列了 `xargs -r` 和 `timeout`。这些说法在 macOS 27.2 上已经过时，两页都是 2026-12-24 查阅的。

`timeout` 连近期的文章都说法不一。Flavio Copes 也用 macOS 27 测过，[12 月 12 日那篇](https://flaviocopes.com/macos-vs-linux/)说要另外装 GNU 版，[12 月 3 日那篇](https://flaviocopes.com/linux-command-timeout/)则说 Mac 上就有。我这台有，位置是 `/usr/bin/timeout`。

所以粘贴之前，我建议按这个顺序看：

```mermaid
flowchart TD
  A[要粘贴的 Linux 命令] --> B{有 sed -i 吗}
  B -->|有| C[可能不报错，先改]
  B -->|没有| D{用到上表的参数吗}
  D -->|有| E[会报错，照表改]
  D -->|没有| F{脚本也要跑 Linux？}
  F -->|要| G[进容器再跑一次]
  F -->|不用| H[直接粘贴]
  class H pass
  class C,E fail
```

## sed -i 在 Mac 上为什么会坏，有时候还不报错？

`-i` 的意思是直接改文件。GNU 版的备份后缀可写可不写，Mac 版则一定要给。

你没给，它就把下一个参数拿去用。于是你的表达式变成备份后缀，文件名变成 sed 要执行的脚本。

![同一行 sed -i，Linux 把第一个参数当成表达式，Mac 把它当成备份后缀，再把文件名当成脚本](sed-i-arguments.zh-CN.webp){: w="800" h="450" }
_同一行命令，两边的解读不同_

想跟着运行的话，先开一个空文件夹，在里面建三个小文件：

```bash
printf 'foo 1\n' > f.txt
printf 'foo report\n' > report.txt
printf 'foo summary\n' > summary.txt
```

### 报错的时候，信息跟着文件名的第一个字母走

在 Mac 上对 `f.txt` 执行这一行：

```bash
sed -i 's/foo/bar/' f.txt
```

会得到这个错误，退出码是 1，文件没有改变：

```text
sed: 1: "f.txt
": invalid command code f
```

`f` 就是文件名的第一个字母。sed 把 `f.txt` 当成脚本读，发现没有叫 `f` 的命令。换个文件名，报错就跟着变，但原因是同一个：

- `README.md`：`invalid command code R`
- `./f.txt`：`invalid command code .`
- `data.txt`：`extra characters at the end of d command`
- `package.json`：`extra characters at the end of p command`
- `index.html`：`command i expects \ followed by text`
- `test.txt`：`undefined label 'est.txt'`
- `src/a.ts`：`unterminated substitute pattern`

### 不报错的时候，退出码是 0，内容却没改

一次改两个文件，分隔符又刚好用 `|`，就可能碰到这种情况：

```bash
sed -i 's|foo|bar|' report.txt summary.txt
```

![在 macOS 27.2 上执行 sed -i 之后退出码是 0，两个文件里的 foo 都还在，文件夹里多了一个文件名带竖线的备份文件](sed-silent.webp){: w="534" h="395" }
_macOS 27.2 的实际输出，按终端里的文字重绘_

原因出在 `report.txt` 这个文件名。sed 把它读成 `r` 命令，意思是“读入文件 `eport.txt`”。这个文件不存在，sed 也不会报错。

接着它按这个脚本处理 `summary.txt`，内容当然没变，只多出一个叫 `summary.txts|foo|bar|` 的备份。我先建好一个 `eport.txt` 再运行一次，它的内容真的被加进了 `summary.txt`。

分隔符改用斜线，这一行反而会报错。备份文件名里有斜线，sed 会以为那是文件夹：

```text
sed: rename(): No such file or directory
```

我觉得更容易遇到的是 `-i` 后面接 `-E`：

```bash
sed -i -E 's/fo+/bar/' f.txt
```

这次被当成备份后缀的是 `-E`。少了 `-E`，`+` 只是普通的加号，所以什么都没匹配到。退出码一样是 0，文件夹里多一个 `f.txt-E`。

换成 `sed -i -e` 能改成功，但会留下一个 `f.txt-e`。

### 改法：把备份后缀紧贴在 -i 后面

这一行在 Mac 和 Debian 上结果相同，改完再删掉备份：

```bash
sed -i.bak 's/foo/bar/' f.txt && rm f.txt.bak
```

要用 `-E`，就放在 `-i` 前面：

```bash
sed -E -i.bak 's/fo+/bar/' f.txt && rm f.txt.bak
```

文件夹里本来就有 `f.txt.bak` 的话会被覆盖，这时换一个后缀。

另一种改法 `sed -i ''` 只适合 Mac。拿到 Debian 上运行，它会把表达式当成文件名，退出码是 2：

```text
sed: can't read s/foo/bar/: No such file or directory
```

## date -d 不能用，昨天的日期怎么算？

Linux 的 `date -d` 看得懂 `yesterday` 这种写法，Mac 没有这个参数：

```bash
date -d yesterday +%F
```

```text
date: illegal option -- d
usage: date [-jnRu] [-I[date|hours|minutes|seconds|ns]] [-f input_fmt]
            [ -z output_zone ] [-r filename|seconds] [-v[+|-]val[y|m|w|d|H|M|S]]
            [[[[mm]dd]HH]MM[[cc]yy][.SS] | new_date] [+output_fmt]]
```

Mac 用 `-v` 加减时间，昨天是 `date -v-1d +%F`。这个写法到了 Debian 又会变成 `date: invalid option -- 'v'`。

要两边都能运行，就先试 Linux 的写法，失败再用 Mac 的：

```bash
date -d yesterday +%F 2>/dev/null || date -v-1d +%F
```

把 Unix 时间戳（从 1970 年起算的秒数）换成日期也一样。下面这行在两边都输出 `2023-11-14`：

```bash
date -u -d @1700000000 +%F 2>/dev/null || date -u -r 1700000000 +%F
```

Mac 的 `date` 还有两个不报错的陷阱：

- **`date +%3N`**：在 Linux 上会输出三位数的毫秒，在 Mac 上会原样输出 `3N`。精确到纳秒的 `%N` 两边都能用。
- **`date -j -f '%Y-%m-%d' 2026-12-01 +%s`**：这是 Mac 解析日期的写法。你没写几点几分，它会补上现在的时刻，不是零点。

第二个要连时间一起写，才会得到零点的秒数 `1796083200`：

```bash
date -u -j -f '%Y-%m-%d %H:%M:%S' '2026-12-01 00:00:00' +%s
```

## grep -P 不能用，\d 为什么又可以？

`-P` 是 Perl 风格的正则表达式，Mac 自带的 `grep` 没有：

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

如果只是想用 `\d` 找数字，Mac 的 `grep -E` 就看得懂，但是我不建议这样改。我用这个三行的 `log.txt` 测：

```text
v1.2 build 345
no digits here
ddd
```

`grep -E '\d+' log.txt` 在 Mac 上只找到第一行，在 Debian 上三行全部找到。GNU 版把 `\d` 当成字母 d，而且没有任何警告。

所以找数字就写 `[0-9]`，两边结果相同：

```bash
grep -oE '[0-9]+' log.txt
```

真的要用到 Perl 才有的语法，例如只取 `v` 后面的数字，就直接用 `perl`。下面这行在两边都输出 `1`：

```bash
perl -nle 'print $& while /(?<=v)\d+/g' log.txt
```

## stat、find、head 这些要改成什么？

这几个都会报错，看得到信息就好处理。下面的改法在两边都运行过。

### stat -c：只要文件大小就用 wc

```text
stat: illegal option -- c
usage: stat [-FLnq] [-f format | -l | -r | -s | -x] [-t timefmt] [file ...]
```

Mac 的 `wc` 会在数字前面补空格，所以多接一个 `tr`：

```bash
wc -c < f.txt | tr -d ' '
```

要读其他字段就把两种写法接起来，而且 Linux 的一定要放前面：

```bash
stat -c '%s' f.txt 2>/dev/null || stat -f '%z' f.txt
```

顺序反过来，Debian 上会先输出五行文件系统的信息，再输出文件大小。因为 `stat -f` 在 Linux 上是查文件系统，虽然最后失败了，该输出的已经输出了。

### find -printf：改用 -exec，路径也不能省

```text
find: -printf: unknown primary or operator
```

只要文件名的话，用 `basename` 就好：

```bash
find src -name '*.ts' -exec basename {} \;
```

另外，Linux 的 `find` 可以不写路径，Mac 不行。`find -name 'a.ts'` 会得到 `find: illegal option -- n`，补上一个点，写成 `find . -name 'a.ts'`。

### head -n -1：去掉最后一行用 sed

```text
head: illegal line count -- -1
```

```bash
sed '$d' lines.txt
```

### touch -d yesterday：给完整的时间

```text
touch: out of range or illegal time specification: YYYY-MM-DDThh:mm:SS[.frac][tz]
```

Mac 的 `touch -d` 只接受完整的日期加时间，连 `2026-12-01` 都不行。固定的时间用 `-t`，格式是年月日时分：

```bash
touch -t 202612010930 f.txt
```

### rmdir \-\-ignore-fail-on-non-empty：自己忽略错误

```text
rmdir: illegal option -- -
usage: rmdir [-pv] directory ...
```

```bash
rmdir full 2>/dev/null || true
```

这样写会把其他错误也一起藏起来，例如没有权限，所以只用在删不掉也没关系的地方。

### tac 和 nproc：Mac 没有这两个命令

在 Mac 上会看到 `command not found: tac`。倒序输出每一行，用 `awk`：

```bash
awk '{ a[NR] = $0 } END { for (i = NR; i > 0; i--) print a[i] }' lines.txt
```

查 CPU 核心数，用 `getconf`：

```bash
getconf _NPROCESSORS_ONLN
```

## readlink、sort、xargs、timeout 现在可以直接用吗？

在 macOS 27.2 上可以，但是有几个地方和 Linux 不同。

### readlink -f 和 realpath：文件不存在时，Mac 算失败

两个都能把符号链接（指向另一个文件的快捷方式）解析成真正的路径。差别在最后那个文件不存在的时候，Debian 照样输出路径，退出码是 0。Mac 不输出路径，退出码是 1，`readlink` 连报错都没有。

如果脚本拿它们算“等一下才要创建的文件”，在 Mac 上就会失败。先建好文件，或只解析已经存在的上层文件夹。

### sort -V、sha256sum：测过的情况都相同

`sort -V` 按版本号排序，`1.10` 会排在 `1.2` 后面。带 `v` 开头和 `-rc1` 结尾的版本号，两边排出来也一样。

`sha256sum` 的输出格式相同，用 `sha256sum -c` 校验也相同。内容不符时，两边的退出码都是 1。

### timeout：时间到，两边的退出码都是 124

```bash
timeout 1 sleep 3
```

命令在时限内结束，会返回它自己的退出码。`timeout 0.5` 这种小数，还有 `-k`、`--preserve-status`，两边结果也相同。

### xargs：没有输入时，Linux 会空跑一次

```bash
printf '' | xargs echo ran
```

Mac 什么都不输出，Debian 会输出 `ran`。`-r` 就是用来关掉这次空跑的，所以在 Mac 上加不加都一样，在 Linux 上差很多。脚本两边都要运行，我建议一律加上。

`xargs -d` 就没有这么幸运，Mac 还是不支持。要一行当一个参数，可以这样写：

```bash
printf 'a b\nc\n' | tr '\n' '\0' | xargs -0 -n1 echo
```

### base64 -w0：Mac 的末尾多一个换行

`printf hi | base64 -w0` 在 Debian 上是 4 个字符，在 Mac 上是 5 个，多的是末尾的换行。用 `$( )` 接收时换行会被去掉，但是直接写进文件或算哈希，结果就不同。后面接 `tr -d '\n'`，两边就一致。

另外，`base64 f.txt` 在 Mac 上会报错，要写成 `base64 < f.txt`。

### 旧版 Mac 有没有这些功能？

我比对了 Apple 公开的[各版 macOS 源码](https://github.com/apple-oss-distributions/distribution-macOS)，下表是找得到这个功能的最早版本。这些版本来自源码，没有在旧版 Mac 上实机验证。

| 功能 | 源码最早出现 |
| :- | :- |
| `sort -V`、`xargs -r` | 12.0.1 或更早 |
| `readlink -f` | 12.3 |
| `realpath` | 13.0 |
| `base64 -w` | 约 14.0 |
| `sha256sum` | 15.0 |
| `timeout` | 26.5 还没有 |

`timeout` 在 [26.5 对应的源码](https://github.com/apple-oss-distributions/shell_cmds/tree/shell_cmds-329)里找不到，在我这台 27.2 上有。中间是哪一版加进来的，我在 Apple 公开的源码里查不到。

## 哪些写法不会报错，结果却不一样？

我觉得这一类比报错的更麻烦，因为退出码是 0，脚本会若无其事地往下跑。这次测到的整理在这里：

| 写法 | Mac | Debian |
| :- | :- | :- |
| `sed -i -E` | 可能没改 | 有改 |
| `sed 's/a\+/b/'` | 没匹配到 | 匹配到 |
| `sed 's/foo/\U&/'` | `Ufoo` | `FOO` |
| `grep -E '\d'` | 找数字 | 找字母 d |
| `date +%3N` | `3N` | 毫秒 |
| `xargs` 空输入 | 不执行 | 执行一次 |
| `find -size -1k` | 找得到 | 只找空的 |
| `cp -r src/ dst` | 复制内容 | 多一层 |

最后两个和标题的三个命令无关，但很容易踩到：

- **`find -size -1k`**：一个 12 字节的文件，Mac 找得到，Debian 找不到，因为 GNU 版会先进位成 1k 再比。改用字节就一致，写成 `-size -1024c`。
- **`cp -r src/ dst`**：`dst` 已经存在时，Mac 把 `src` 里面的文件复制进去，Debian 则是在里面放一个 `src` 文件夹。写成 `cp -r src/. dst`，两边都只复制内容。

## AI 代理老是用错命令，CLAUDE.md 该写什么？

我建议把常错的几个写进项目规则，已经过时的禁令则删掉。前面提到的一份对照表就附了规则，把 `readlink -f`、`timeout`、`sort -V` 都列为禁用。照抄到 macOS 27.2 上，代理会放着能用的命令不用。

下面这份只收这次测过的项目：

```markdown
## macOS shell 命令

这台 Mac 用系统自带的 BSD 工具，不是 GNU 版。以下在 macOS 27.2 测过，旧版不一定适用。

- 改文件用 `sed -i.bak '表达式' 文件`，确认后删掉 `.bak`。要加 `-E` 就放在 `-i.bak` 前面。
- 不要用 `sed -i '表达式'` 或 `sed -i -E`：可能退出码是 0，文件却没改。
- 没有 `date -d`。用 `date -v-1d +%F`；脚本也要跑 Linux 时，写 `date -d yesterday +%F 2>/dev/null || date -v-1d +%F`。
- 脚本里不要用 `grep -P`，也不要用 `\d`，改写 `[0-9]`。
- 没有 `stat -c`、`find -printf`、`head -n -1`、`tac`、`nproc`。依次改用 `stat -f`、`find -exec`、`sed '$d'`、`tail -r`、`getconf _NPROCESSORS_ONLN`。
- `find` 一定要写路径，例如 `find . -name '*.ts'`。
- 可以直接用：`readlink -f`、`realpath`、`sort -V`、`xargs -r`、`timeout`、`sha256sum`。
- 批量改完文件后执行 `git diff --stat`，不要只看退出码。
```
{: file="CLAUDE.md" }

最后一条别省，因为 `sed -i` 没改到文件时，可能一点迹象都没有。这份文件怎么写、放在哪里，见 [AGENTS.md 怎么写](/posts/agents-md-project-rules-for-coding-agents/)。规则只是给代理参考，一定要拦下的命令得用 [Claude Code 的 hook](/posts/claude-code-hooks-automate-checks/)。

### 代理说 grep -P 能用，写进脚本却坏掉

Claude Code 在 Mac 上还有一个容易误判的地方。我在 2.1.357 版里让它执行下面三行：

```bash
type -w grep
grep -P '\d+' log.txt
/usr/bin/grep -P '\d+' log.txt
```

结果是这样，第三行后面的用法说明省略：

```text
grep: function
v1.2 build 345
grep: invalid option -- P
```

Claude Code 把自己 shell 里的 `grep` 和 `find` 换成了附带的 ugrep 和 bfs，所以代理当场试 `grep -P` 或 `find -printf` 都会成功。

但是把 `grep -P` 那一行写进脚本，再用 `bash` 执行，用到的是系统的 `grep`，就会报错。

要让代理确认某个参数在 Mac 上能不能用，就叫它写成脚本文件再运行，或直接指定 `/usr/bin/grep`。

## 限制与不适合的情况

- 我只测了一台 Apple 芯片的 Mac，版本是 27.2。
- Linux 这边以 Debian 13 为准。Alpine 用的是 BusyBox，不能拿这份结果代表它。
- 我测的是常见参数，不是每个命令的全部功能。

**Ubuntu 新版要另外看。** 它[从 25.10 起改用 Rust 写的 coreutils](https://discourse.ubuntu.com/t/an-update-on-rust-coreutils/80773)，不是 GNU 版。我在 26.04 和 26.10 的容器里运行了同一组用例，上面两张结论表里的写法都能用，主要差在报错的文字。

有三种情况，我建议不要硬改成两边通用：

- **脚本只给自己用，又大量依赖 GNU 参数。** 用 Homebrew 装 `gnu-sed`、`grep`、`coreutils`、`findutils` 比较省事。[按安装说明](https://formulae.brew.sh/formula/gnu-sed)，命令名称前面会多一个 `g`，例如 `gsed`。
- **脚本最后要在 Linux 服务器或 CI 上运行。** 直接在 Debian 或 Ubuntu 的容器里开发，就不用猜两边差在哪里。
- **要算日期、解析文本，或逻辑超过十几行。** 改用 Python。Mac 和 Linux 的同名命令差异再多，Python 的标准库还是同一套。

## 常见问题

**Mac 终端可以直接用 Linux 命令吗？**

常用的命令大多同名，但参数不一定相同。我测的 17 个 Linux 写法，在 macOS 27.2 上有 7 个能直接用，10 个要改。

**sed 报 invalid command code 是什么意思？**

Mac 的 sed 把你的文件名当成脚本在读，因为 -i 后面少了备份后缀。改成 sed -i.bak，后缀和 -i 之间不要加空格，Mac 和 Linux 就都能运行。

**macOS 自带 timeout 命令吗？**

macOS 27.2 自带，位置在 /usr/bin/timeout，超时的退出码和 Linux 一样是 124。Apple 公开的 macOS 26.5 源码里还找不到它，旧版可以用 Homebrew 安装 coreutils。

**在 Mac 上用 xargs 还需要加 -r 吗？**

只在 Mac 上运行的话不用，因为没有输入时它本来就不会执行。脚本也要在 Linux 上运行就留着，否则 GNU 版的 xargs 会空跑一次。

**要不要直接在 Mac 上安装 GNU 版的命令？**

你的脚本只给自己用、又大量依赖 GNU 参数时，我建议装。要给别人运行的脚本，我建议写成两边都能用，因为对方的 Mac 不一定装了。

## 延伸阅读

- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：规则、hook 和配置文件各放哪里。
- [Claude Code auto mode 与 /goal](/posts/claude-code-auto-mode-goal/)：另一种退出码是 0、事情却没做完的情况。
- [Linux commands: touch](https://flaviocopes.com/linux-command-touch/)：Flavio Copes 的命令系列，这篇的题目就是从那里来的。
- [GNU sed 手册：命令行选项](https://www.gnu.org/software/sed/manual/html_node/Command_002dLine-Options.html)：`-i` 和备份后缀的规则。
