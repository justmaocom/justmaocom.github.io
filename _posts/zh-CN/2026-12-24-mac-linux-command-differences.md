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
    answer: "常用命令大多同名，但参数不一定相同。我测的 17 个 Linux 写法，在 macOS 27.2 上有 7 个能直接用，10 个要改。"
  - question: "sed 报 invalid command code 是什么意思？"
    answer: "Mac 的 sed 把你的文件名当成脚本来读了，因为 -i 后面少了备份后缀。改成 sed -i.bak，后缀和 -i 之间不要加空格，Mac 和 Linux 就都能运行。"
  - question: "macOS 自带 timeout 命令吗？"
    answer: "macOS 27.2 自带，路径是 /usr/bin/timeout，超时的退出码和 Linux 一样是 124。Apple 公开的 macOS 26.5 源码里还找不到它。旧版可以用 Homebrew 安装 coreutils，装好后用 gtimeout 执行。"
  - question: "在 Mac 上用 xargs 还需要加 -r 吗？"
    answer: "只在 Mac 上运行就不用加，因为没有输入时，它本来就不会执行后面的命令。如果脚本也要在 Linux 上运行，就保留 -r，否则 GNU 版的 xargs 会空跑一次。"
  - question: "要不要直接在 Mac 上安装 GNU 版的命令？"
    answer: "如果脚本只给自己用，又大量依赖 GNU 参数，我建议装。要给别人运行的脚本，我建议写成两边都能用，因为对方的 Mac 不一定装了 GNU 版。"
---

你从 Linux 教程里复制了一行 `sed -i`，粘贴到 Mac 终端，按下回车。没有报错，可文件一个字都没改。

Mac 和 Linux 上的命令虽然同名，但其实是两套不同的程序。我把 17 个常见的 Linux 写法放到 macOS 27.2 上逐个运行，有 10 个需要改，包括 `sed -i`、`date -d` 和 `grep -P`。另外 7 个现在可以直接用，比如 `readlink -f`、`sort -V` 和 `timeout`。

> 2026-12-24（台北时间）实测。我用同一组 195 个测试用例，分别在 macOS 27.2（Apple 芯片）和 Debian 13.8 容器（一套与 Mac 隔离的 Linux 环境）里运行，只用系统自带的命令。Debian 上的 `date`、`head` 等基础命令来自 coreutils 9.7，另外三套是 sed 4.9、grep 3.11 和 findutils 4.10.0。当天 macOS 的最新版是 27.3.1，不在这次测试范围内。
{: .prompt-info }

之所以有差异，是因为两边的工具来源不同。Mac 上的大多来自 BSD（早期从 Unix 分出来的一个系统分支），Debian 这类 Linux 发行版多半用 GNU 版（GNU 自由软件项目编写的版本）。`sed`、`date`、`grep` 两边都有，但参数（跟在命令后面的选项，比如 `-i`）是各自加的，所以会对不上。

## 先看结论：10 个要改，7 个能直接用

我把 Linux 的写法原样粘贴到 macOS 27.2 上执行，结果整理成两张表。第一张表是仍然有差异的 10 个，最右列的改法在 Debian 13 上也运行过。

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

有四行只看表格容易用错，补充说明一下：

- **`grep -E`**：匹配数字要写 `[0-9]`，不要写 `\d`。
- **`wc -c`**：只能用来代替查文件大小，`stat -c` 的其他用途它做不到。
- **`touch -d`**：这里指后面跟 `yesterday` 的写法。
- **`rmdir` 长参数**：指 `--ignore-fail-on-non-empty`，作用是文件夹非空时不报错。

第二张表是现在已经能用的 7 个。能用不等于完全一样，区别写在右列。`timeout` 那一行提到的退出码，是命令结束时返回的数字，0 代表成功。

| Linux 写法 | 和 Linux 的差别 |
| :- | :- |
| `sort -V` | 测过的结果都相同 |
| `timeout` | 退出码相同 |
| `sha256sum` | 输出与 `-c` 都相同 |
| `xargs -r` | 不加 `-r` 时才不同 |
| `base64 -w0` | 末尾多一个换行 |
| `readlink -f` | 文件不存在时不同 |
| `realpath` | 文件不存在时不同 |

第二张表和网上流传的一些对照表不一致。我查到的[一份](https://cloudstreet-dev.github.io/macOS-and-Unix/part6-commands/bsd-vs-gnu.html)说 Mac 没有 `sort -V` 和 `readlink -f`，[另一份](https://iamlyx.com/stem/macos-gnu-toolchain-ai-agents/)还列了 `xargs -r` 和 `timeout`。这两页我都是在 2026-12-24 查阅的。

对 macOS 27.2 来说，这些说法已经过时。不过旧版 macOS 确实缺少其中几个，具体可以看后面的版本表。

关于 `timeout`，连近期的文章都说法不一。Flavio Copes 有两篇提到它：

- [12 月 12 日那篇](https://flaviocopes.com/macos-vs-linux/)是在 macOS 27.2.1 上测试的，说 `timeout` 等命令用不了，除非用 Homebrew（Mac 上常用的包管理器）安装 GNU 版，或者改写命令。
- [12 月 3 日那篇](https://flaviocopes.com/linux-command-timeout/)说作者的 Mac 和 Debian 上都有 `/usr/bin/timeout`，但没写是哪个版本的 macOS。

我这台 27.2 上也有 `timeout`，路径同样是 `/usr/bin/timeout`。

所以在粘贴之前，我建议按下面的顺序检查。图里的“第一张表”是上面需要改的那 10 个，“不报错的表”在后面“哪些写法不会报错，结果却不一样？”一节：

```mermaid
flowchart TD
  A[要粘贴的 Linux 命令] --> B{有 sed -i 吗}
  B -->|有| C[可能不报错，先改]
  B -->|没有| D{在第一张表里吗}
  D -->|在| E[按第一张表改]
  D -->|不在| F{在不报错的表里吗}
  F -->|在| C
  F -->|不在| G{脚本也要跑 Linux？}
  G -->|要| H[进容器再跑一次]
  G -->|不用| I[粘贴，再看结果]
  class I pass
  class C,E fail
```

## sed -i 在 Mac 上为什么会出错，有时候还不报错？

`-i` 的意思是直接修改文件，后面可以跟备份文件的后缀，比如 `.bak`。这个后缀在 GNU 版里可写可不写，在 Mac 版里必须写。

如果没写，Mac 的 sed 就会把下一个参数当成后缀。结果，你的表达式（也就是 `s/foo/bar/` 这条替换规则）成了备份后缀，文件名成了 sed 要执行的脚本。

![同一行 sed -i，Linux 把第一个参数当成表达式，Mac 把它当成备份后缀，再把文件名当成脚本](sed-i-arguments.zh-CN.webp){: w="800" h="450" }
_同一行命令，两边的理解不同_

想跟着操作的话，先新建一个空文件夹，在里面创建三个小文件：

```bash
printf 'foo 1\n' > f.txt
printf 'foo report\n' > report.txt
printf 'foo summary\n' > summary.txt
```

### 报错的时候，信息取决于文件名的开头

在 Mac 上对 `f.txt` 执行这一行：

```bash
sed -i 's/foo/bar/' f.txt
```

你会看到下面的报错，退出码是 1，文件没有变化：

```text
sed: 1: "f.txt
": invalid command code f
```

末尾的 `f` 就是文件名的第一个字母。sed 把 `f.txt` 当成脚本来读，却找不到名为 `f` 的命令。换个文件名，报错信息也会跟着变，但原因都一样：

- `README.md`：`invalid command code R`
- `./f.txt`：`invalid command code .`
- `data.txt`：`extra characters at the end of d command`
- `package.json`：`extra characters at the end of p command`
- `index.html`：`command i expects \ followed by text`
- `test.txt`：`undefined label 'est.txt'`
- `src/a.ts`：`unterminated substitute pattern`

### 不报错的时候，退出码是 0，内容却没改

如果一次改两个文件，分隔符又恰好用了 `|`，就可能碰到这种情况：

```bash
sed -i 's|foo|bar|' report.txt summary.txt
```

![在 macOS 27.2 上执行 sed -i 之后退出码是 0，两个文件里的 foo 都还在，文件夹里多了一个文件名带竖线的备份文件](sed-silent.webp){: w="534" h="395" }
_macOS 27.2 的实际输出，按终端里的文字重绘。文件夹里只放了这两个文件_

问题出在 `report.txt` 这个文件名上。sed 把它读成了 `r` 命令，意思是“读入文件 `eport.txt`”。虽然这个文件不存在，sed 也不会报错。

随后，sed 按这个脚本去处理 `summary.txt`。内容当然没变，只是多出一个名为 `summary.txts|foo|bar|` 的备份文件。我先建好 `eport.txt` 再运行一次，它的内容真的被插进了 `summary.txt`。

分隔符换成斜杠，这一行反而会报错。因为备份文件名里带了斜杠，sed 会把它当成目录：

```text
sed: rename(): No such file or directory
```

我觉得更容易遇到的情况，是 `-i` 后面跟着 `-E`：

```bash
sed -i -E 's/fo+/bar/' f.txt
```

这次被当成备份后缀的是 `-E`。少了 `-E`，`+` 就只是普通的加号，所以什么都没匹配到。退出码同样是 0，文件夹里多了一个 `f.txt-E`。

如果后面跟的是 `-e`，也就是 `sed -i -e`，文件能改成功，但会留下一个 `f.txt-e`。

### 改法：把备份后缀紧贴在 -i 后面

下面这行在 Mac 和 Debian 上结果相同，后半段的 `rm` 会把备份删掉：

```bash
sed -i.bak 's/foo/bar/' f.txt && rm f.txt.bak
```

需要用 `-E` 时，把它放在 `-i` 前面：

```bash
sed -E -i.bak 's/fo+/bar/' f.txt && rm f.txt.bak
```

如果文件夹里原本就有 `f.txt.bak`，它会被覆盖，这时要换一个后缀。

另一种改法 `sed -i ''` 只适合 Mac。放到 Debian 上执行，sed 会把表达式当成文件名，退出码是 2：

```text
sed: can't read s/foo/bar/: No such file or directory
```

## date -d 不能用，昨天的日期怎么算？

Linux 的 `date -d` 能识别 `yesterday` 这种写法，Mac 的 `date` 没有这个参数：

```bash
date -d yesterday +%F
```

```text
date: illegal option -- d
usage: date [-jnRu] [-I[date|hours|minutes|seconds|ns]] [-f input_fmt]
            [ -z output_zone ] [-r filename|seconds] [-v[+|-]val[y|m|w|d|H|M|S]]
            [[[[mm]dd]HH]MM[[cc]yy][.SS] | new_date] [+output_fmt]
```

Mac 用 `-v` 来加减时间，昨天写成 `date -v-1d +%F`。可是把这个写法放到 Debian 上，又会报 `date: invalid option -- 'v'`。

想让两边都能运行，就先试 Linux 的写法，失败了再用 Mac 的：

```bash
date -d yesterday +%F 2>/dev/null || date -v-1d +%F
```

把 Unix 时间戳（从 1970 年开始计算的秒数）转成日期，也是同样的思路。下面这行在两边都输出 `2023-11-14`：

```bash
date -u -d @1700000000 +%F 2>/dev/null || date -u -r 1700000000 +%F
```

Mac 的 `date` 还有两个不报错的坑：

- **`date +%3N`**：Linux 会输出三位数的毫秒，Mac 则原样输出 `3N`。输出纳秒的 `%N` 两边都能用。
- **`date -j -f '%Y-%m-%d' 2026-12-01 +%s`**：这是 Mac 解析日期的写法。如果没写几点几分，它会补上当前时刻，而不是零点。

要避开第二个坑，就把时间也写上。下面这行加了 `-u`，所以 `1796083200` 对应的是 UTC（世界标准时间）零点。去掉 `-u` 就会按你电脑的时区计算，在台北会得到另一个数字：

```bash
date -u -j -f '%Y-%m-%d %H:%M:%S' '2026-12-01 00:00:00' +%s
```

## grep -P 不能用，\d 为什么又可以？

`grep` 用正则表达式查找文本，也就是用一串符号描述要找的内容，比如 `[0-9]` 代表一个数字。`-P` 会切换到 Perl 风格的正则表达式，数字可以写成 `\d`。Mac 自带的 `grep` 没有这个参数：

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

如果只是想用 `\d` 找数字，Mac 的 `grep -E` 也能识别，但我不建议这么改。我用下面这个三行的 `log.txt` 测过：

```text
v1.2 build 345
no digits here
ddd
```

`grep -E '\d+' log.txt` 在 Mac 上只找到第一行，在 Debian 上三行全都找到了。原因是 Debian 13 的 GNU grep 把 `\d` 当成了字母 d，而且没有任何警告。

所以找数字就用 `[0-9]`，两边结果一致：

```bash
grep -oE '[0-9]+' log.txt
```

如果确实需要 Perl 才有的语法，比如只取 `v` 后面的数字，就直接用 `perl`。下面这行在两边都输出 `1`：

```bash
perl -nle 'print $& while /(?<=v)\d+/g' log.txt
```

## stat、find、head 这些要改成什么？

这几个都会报错，看得到报错信息就好办。下面的改法在两边都运行过，示例里的 `src`、`lines.txt` 和 `full` 请换成你自己的文件夹或文件。

### stat -c：只查文件大小就用 wc

在 Mac 上执行 `stat -c` 会看到：

```text
stat: illegal option -- c
usage: stat [-FLnq] [-f format | -l | -r | -s | -x] [-t timefmt] [file ...]
```

如果只需要文件大小，可以改用 `wc`。Mac 的 `wc` 会在数字前面补空格，所以后面再接一个 `tr` 去掉空格：

```bash
wc -c < f.txt | tr -d ' '
```

要读取其他字段，就把两边的写法连起来，而且 Linux 的必须放在前面。这里仍以文件大小为例：

```bash
stat -c '%s' f.txt 2>/dev/null || stat -f '%z' f.txt
```

如果顺序反过来，Debian 会先输出五行文件系统信息，再输出文件大小。因为 `stat -f` 在 Linux 上是用来查文件系统的，它最后虽然失败了，但该输出的已经输出了。

### find -printf：改用 -exec，路径也不能省

在 Mac 上执行 `find -printf` 会看到：

```text
find: -printf: unknown primary or operator
```

如果只要文件名，用 `basename` 就够了：

```bash
find src -name '*.ts' -exec basename {} \;
```

另外，Linux 的 `find` 可以省略路径，Mac 不行。在 Mac 上执行 `find -name 'a.ts'` 会得到 `find: illegal option -- n`。加上一个代表当前文件夹的点，写成 `find . -name 'a.ts'` 就可以了。

### head -n -1：去掉最后一行用 sed

Mac 的 `head` 不接受负数：

```text
head: illegal line count -- -1
```

可以改用 `sed`，`$d` 的意思是删除最后一行：

```bash
sed '$d' lines.txt
```

### touch -d yesterday：给完整的时间

Mac 的 `touch` 也有 `-d`，但不认识 `yesterday`：

```text
touch: out of range or illegal time specification: YYYY-MM-DDThh:mm:SS[.frac][tz]
```

它只接受完整的日期加时间，连 `2026-12-01` 都不行。要设成某个固定时间，可以用 `-t`，格式是年月日时分：

```bash
touch -t 202612010930 f.txt
```

### rmdir \-\-ignore-fail-on-non-empty：自己忽略错误

Mac 的 `rmdir` 没有这个长参数：

```text
rmdir: illegal option -- -
usage: rmdir [-pv] directory ...
```

如果希望删不掉时脚本也能继续往下执行，就自己把错误忽略掉：

```bash
rmdir full 2>/dev/null || true
```

这种写法会把其他错误也一并隐藏，比如没有权限，所以只适合用在删不掉也没关系的地方。

### tac 和 nproc：Mac 没有这两个命令

在 Mac 上执行 `tac`，会看到 `command not found: tac`。要把各行倒序输出，可以用 `awk`：

```bash
awk '{ a[NR] = $0 } END { for (i = NR; i > 0; i--) print a[i] }' lines.txt
```

查看 CPU 核心数，用 `getconf`：

```bash
getconf _NPROCESSORS_ONLN
```

## readlink、sort、xargs、timeout 现在可以直接用吗？

在 macOS 27.2 上可以，不过有几个地方和 Linux 不一样。

### readlink -f 和 realpath：文件不存在时，Mac 算失败

这两个命令都能把符号链接（指向另一个文件的快捷方式）解析成真实路径，区别在于最后那个文件不存在的时候。Debian 照样输出路径，退出码是 0。Mac 不输出路径，退出码是 1，`readlink` 甚至连报错都没有。

如果脚本要提前获取“稍后才会创建的文件”的路径，这一步在 Mac 上就会失败。可以先创建文件，或者只解析已经存在的上级文件夹。

### sort -V、sha256sum：测过的情况都相同

`sort -V` 按版本号排序，`1.10` 会排在 `1.2` 后面。以 `v` 开头或以 `-rc1` 结尾的版本号，两边的排序结果也一样。

`sha256sum` 用来计算文件的哈希值，也就是根据内容算出的一串指纹，内容一改就会变。两边的输出格式相同，用 `sha256sum -c` 校验的结果也相同。内容不匹配时，两边的退出码都是 1。

### timeout：时间到，两边的退出码都是 124

`timeout` 用来给命令限时。下面这条命令需要 3 秒，但只给它 1 秒：

```bash
timeout 1 sleep 3
```

如果命令在时限内结束，`timeout` 会返回该命令自己的退出码。`timeout 0.5` 这样的小数，以及 `-k`、`--preserve-status`，两边的结果也相同。

### xargs：没有输入时，Linux 会空跑一次

`xargs` 会把收到的文本变成下一个命令的参数。下面这行故意不给它任何输入：

```bash
printf '' | xargs echo ran
```

Mac 什么都不输出，Debian 会输出 `ran`。`-r` 就是用来关掉这次空跑的，所以在 Mac 上加不加都一样，在 Linux 上差别很大。如果脚本要在两边运行，我建议一律加上。

`xargs -d` 就没这么走运了，Mac 至今不支持。想把每一行各作为一个参数，可以这样写：

```bash
printf 'a b\nc\n' | tr '\n' '\0' | xargs -0 -n1 echo
```

### base64 -w0：Mac 的末尾多一个换行

`printf hi | base64 -w0` 在 Debian 上输出 4 个字符，在 Mac 上是 5 个，多出来的是末尾的换行符。用 `$( )` 获取输出时，这个换行符会被去掉。但如果直接写入文件，或者拿去算哈希值，两边的结果就不同了。

想让两边一致，在后面接上 `tr -d '\n'` 即可。另外，`base64 f.txt` 在 Mac 上会报错，要写成 `base64 < f.txt`。

### 旧版 Mac 有没有这些功能？

我抽查了 Apple 公开的[各版 macOS 源码](https://github.com/apple-oss-distributions/distribution-macOS)，从 12.0.1 到 26.5 选了 12 个版本，没有逐个版本检查。所以下表写的是“抽查到的最早版本”，有些功能实际上可能更早就有了。

我只看了源码，没有在旧版 Mac 上实际验证。如果你的 Mac 系统比较旧，还是要自己运行一次才算数。

| 功能 | 抽查到的最早版本 |
| :- | :- |
| `sort -V`、`xargs -r` | 12.0.1 或更早 |
| `readlink -f` | 12.3 |
| `realpath` | 13.0 |
| `base64 -w` | 约 14.0 |
| `sha256sum` | 15.0 |
| `timeout` | 26.5 还没有 |

`base64 -w` 那一行写“约”，是因为 13.5 公开的源码里没有 `base64` 这个程序，没法再往前对比。

`timeout` 在 [26.5 对应的源码](https://github.com/apple-oss-distributions/shell_cmds/tree/shell_cmds-329)里找不到，在我这台 27.2 上却有。至于是中间哪个版本加进来的，我在 Apple 公开的源码里查不到。

## 哪些写法不会报错，结果却不一样？

我觉得这一类比直接报错的更麻烦，因为退出码是 0，脚本会若无其事地继续往下跑。这次测到的有 8 个：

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

其中四个前面还没讲过改法：

- **`sed 's/a\+/b/'`**：改成 `sed -E 's/a+/b/'`，两边都能匹配到。
- **`sed 's/foo/\U&/'`**：`\U` 在 GNU 版里表示转成大写，Mac 版只会输出字母 U。改用 `perl -pe 's/foo/\U$&/'`，两边都输出 `FOO`。
- **`find -size -1k`**：一个 12 字节的文件，Mac 找得到，Debian 找不到，因为 GNU 版会先把大小向上取整到 1k，再做比较。改用字节，写成 `-size -1024c`，两边就一致了。
- **`cp -r src/ dst`**：如果 `dst` 已经存在，Mac 会把 `src` 里面的文件复制进去，Debian 则会在里面放一个 `src` 文件夹。写成 `cp -r src/. dst`，两边都只复制内容。

## AI 代理老是用错命令，CLAUDE.md 该写什么？

如果你让 AI 代理（会自己执行命令的 AI 工具，比如 Claude Code）在 Mac 上干活，我建议把常错的几个写进项目规则，已经过时的禁令则删掉。前面提到的第二份对照表就附带了一套规则，把 `readlink -f`、`timeout`、`sort -V` 都列为禁用。原样照搬到 macOS 27.2 上，代理可能会放着能用的命令不用。

下面这份只包含这次测过的项目。加上之后，代理会不会少出错，我没有另外测试：

```markdown
## macOS shell 命令

这台 Mac 用系统自带的 BSD 工具，不是 GNU 版。以下在 macOS 27.2 测过，旧版不一定适用。

- 改文件用 `sed -i.bak '表达式' 文件`，确认后删掉 `.bak`。要加 `-E` 就放在 `-i.bak` 前面。
- 不要用 `sed -i '表达式'` 或 `sed -i -E`：可能退出码是 0，文件却没改。
- 没有 `date -d`。用 `date -v-1d +%F`；脚本也要跑 Linux 时，写 `date -d yesterday +%F 2>/dev/null || date -v-1d +%F`。
- 脚本里不要用 `grep -P`，`grep` 的表达式里也不要用 `\d`，改写 `[0-9]`。
- 没有 `stat -c`、`find -printf`、`head -n -1`、`tac`、`nproc`。依次改用 `stat -f`、`find -exec`、`sed '$d'`、`tail -r`、`getconf _NPROCESSORS_ONLN`。其中 `stat -f` 和 `tail -r` 只适用于 Mac；脚本也要跑 Linux 时，文件大小用 `wc -c`，倒序输出用 `awk`。
- `find` 一定要写路径，例如 `find . -name '*.ts'`。
- 可以直接用：`readlink -f`、`realpath`、`sort -V`、`xargs -r`、`timeout`、`sha256sum`。
- 批量改完文件后执行 `git diff --stat`，不要只看退出码。
```
{: file="CLAUDE.md" }

最后一条不要省，因为 `sed -i` 没改到文件时，可能一点迹象都没有。这个文件怎么写、放在哪里，可以看 [AGENTS.md 怎么写](/posts/agents-md-project-rules-for-coding-agents/)。

规则对代理来说只是参考。必须拦下的命令，要用 [Claude Code 的 hook](/posts/claude-code-hooks-automate-checks/)，也就是在代理操作前后自动执行的检查。

### 代理说 grep -P 能用，写进脚本却报错

Claude Code 在 Mac 上还有一个容易误判的地方。我在 2.1.357 版里让它执行下面三行：

```bash
type -w grep
grep -P '\d+' log.txt
/usr/bin/grep -P '\d+' log.txt
```

结果如下，第三行后面的用法说明省略了：

```text
grep: function
v1.2 build 345
grep: invalid option -- P
```

Claude Code 在自己的 shell（执行命令的环境）里，把 `grep` 和 `find` 换成了自带的搜索工具 ugrep 和 bfs。所以代理当场试 `grep -P` 或 `find -printf`，都会成功。

可一旦把 `grep -P` 那一行写进脚本，再用 `bash` 执行，用的就是系统自带的 `grep`，结果就会报错。

所以要让代理确认某个参数在 Mac 上能不能用，就让它写成脚本文件再执行，或者直接指定 `/usr/bin/grep`。

## 限制与不适合的情况

- 我只测了一台 Apple 芯片的 Mac，系统是 macOS 27.2。
- Linux 这边以 Debian 13 为准。Alpine 用的是 BusyBox（另一套精简的命令行工具），这份结果不能直接套用。
- 我测的是常见参数，没有覆盖每个命令的全部功能。

**Ubuntu 新版要另外看。** `date`、`stat`、`head` 这类基础命令，[从 25.10 起默认改用 Rust 编写的版本](https://discourse.ubuntu.com/t/an-update-on-rust-coreutils/80773)，不再是 GNU 版。26.04 的 `cp`、`mv`、`rm` 是例外，仍然是 GNU 版。

我在 26.04 和 26.10 的容器里运行了同一组用例。前面两张结论表里的 Linux 写法都能用，区别主要在报错信息的措辞。

有三种情况，我建议不要硬改成两边通用：

- **脚本只给自己用，又大量依赖 GNU 参数。** 用 Homebrew 安装 `gnu-sed`、`grep`、`coreutils`、`findutils` 更省事。[按安装说明](https://formulae.brew.sh/formula/gnu-sed)，和 Mac 自带命令同名的，前面会多一个 `g`，比如 `gsed`。
- **脚本最终要在 Linux 服务器或 CI（每次推送代码就自动运行的检查）上运行。** 直接在 Debian 或 Ubuntu 容器里开发，就不用猜两边差在哪里。
- **要计算日期、解析文本，或者逻辑超过十几行。** 改用 Python。Mac 和 Linux 的同名命令差异再多，Python 的标准库还是同一套。

## 常见问题

**Mac 终端可以直接用 Linux 命令吗？**

常用命令大多同名，但参数不一定相同。我测的 17 个 Linux 写法，在 macOS 27.2 上有 7 个能直接用，10 个要改。

**sed 报 invalid command code 是什么意思？**

Mac 的 sed 把你的文件名当成脚本来读了，因为 -i 后面少了备份后缀。改成 sed -i.bak，后缀和 -i 之间不要加空格，Mac 和 Linux 就都能运行。

**macOS 自带 timeout 命令吗？**

macOS 27.2 自带，路径是 /usr/bin/timeout，超时的退出码和 Linux 一样是 124。Apple 公开的 macOS 26.5 源码里还找不到它。旧版可以用 Homebrew 安装 coreutils，装好后用 gtimeout 执行。

**在 Mac 上用 xargs 还需要加 -r 吗？**

只在 Mac 上运行就不用加，因为没有输入时，它本来就不会执行后面的命令。如果脚本也要在 Linux 上运行，就保留 -r，否则 GNU 版的 xargs 会空跑一次。

**要不要直接在 Mac 上安装 GNU 版的命令？**

如果脚本只给自己用，又大量依赖 GNU 参数，我建议装。要给别人运行的脚本，我建议写成两边都能用，因为对方的 Mac 不一定装了 GNU 版。

## 延伸阅读

- [Claude Code 完整教程：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：规则、hook 和配置文件分别放在哪里。
- [Claude Code auto mode 与 /goal](/posts/claude-code-auto-mode-goal/)：另一种退出码是 0、事情却没做完的情况。
- [Linux commands: touch](https://flaviocopes.com/linux-command-touch/)：Flavio Copes 的命令系列，这篇文章的选题就来自那里。
- [GNU sed 手册：命令行选项](https://www.gnu.org/software/sed/manual/html_node/Command_002dLine-Options.html)：`-i` 和备份后缀的规则。
