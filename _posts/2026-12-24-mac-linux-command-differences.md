---
title: "Mac 和 Linux 指令差異：sed、date、grep 在 macOS 27 實測"
description: "從 Linux 教學或 AI 工具複製來的指令，貼到 Mac 上為什麼會壞？我把 17 個常見的 Linux 寫法拿到 macOS 27.2 實測，10 個要改，7 個現在能直接用。附 sed、date、grep 的完整錯誤訊息，以及在 Debian 13 上也跑得動的改法。"
date: 2026-12-24 16:00:00 +0800
categories: [軟體開發]
tags: [macos, linux, command-line, sed, claude-code]
media_subpath: /assets/img/posts/mac-linux-command-differences/
image:
  path: cover.webp
  alt: "同名的指令，在 Mac 和 Linux 上是兩套程式；最要小心的是不報錯、檔案也沒改的那種。"
mermaid: true
faq:
  - question: "Mac 終端機可以直接用 Linux 指令嗎？"
    answer: "常用的指令大多同名，但參數不一定相同。我測的 17 個 Linux 寫法，在 macOS 27.2 上有 7 個能直接用，10 個要改。"
  - question: "sed 出現 invalid command code 是什麼意思？"
    answer: "Mac 的 sed 把你的檔名當成程式在讀，因為 -i 後面少了備份字尾。改成 sed -i.bak，字尾和 -i 之間不要空格，Mac 和 Linux 就都能跑。"
  - question: "macOS 有 timeout 指令嗎？"
    answer: "macOS 27.2 有，位置在 /usr/bin/timeout，時間到的結束碼和 Linux 一樣是 124。Apple 公開的 macOS 26.5 原始碼裡還找不到它，舊版可以用 Homebrew 安裝 coreutils。"
  - question: "在 Mac 上用 xargs 還需要加 -r 嗎？"
    answer: "只在 Mac 上跑的話不用，因為沒有輸入時它本來就不會執行。腳本也要在 Linux 上跑就留著，否則 GNU 版的 xargs 會空跑一次。"
  - question: "要不要直接在 Mac 上安裝 GNU 版的指令？"
    answer: "你的腳本只給自己用、又大量依賴 GNU 參數時，我建議裝。要給別人跑的腳本，我建議寫成兩邊都能用，因為對方的 Mac 不一定裝了。"
---

你從 Linux 教學複製一行 `sed -i`，貼到 Mac 上按下 Enter。沒有錯誤訊息，檔案卻一個字都沒改。

Mac 和 Linux 的同名指令，其實是兩套不同的程式。我把 17 個常見的 Linux 寫法拿到 macOS 27.2 跑，10 個要改，包括 `sed -i`、`date -d` 和 `grep -P`。

另外 7 個現在能直接用，例如 `readlink -f`、`sort -V` 和 `timeout`。

> 2026-12-24（台北時間）實測。macOS 27.2（Apple 晶片）和 Debian 13.8 容器跑同一組 195 個測試案例，只用系統內建的指令。Debian 上是 coreutils 9.7、sed 4.9、grep 3.11、findutils 4.10.0。macOS 當天的最新版是 27.3.1，不在這次測試範圍。
{: .prompt-info }

Mac 的這些工具大多來自 BSD，Linux 發行版多半用 GNU 版。兩邊都有 `sed`、`date`、`grep`，但參數是各自加上去的，所以會對不起來。

## 先看結論：10 個要改，7 個能直接用

下面都是把 Linux 的寫法原封不動貼到 macOS 27.2 的結果。先看仍然不同的 10 個，最右欄的改法在 Debian 13 上也跑過。

| Linux 寫法 | Mac 上 | 改用 |
| :- | :- | :- |
| `sed -i` | 沒改到 | `sed -i.bak` |
| `date -d` | 報錯 | 接上 `date -v` |
| `grep -P` | 報錯 | `grep -E` |
| `stat -c` | 報錯 | `wc -c` |
| `find -printf` | 報錯 | `find -exec` |
| `head -n -1` | 報錯 | `sed '$d'` |
| `touch -d` | 報錯 | `touch -t` |
| `rmdir` 長參數 | 報錯 | 忽略錯誤 |
| `tac` | 沒有 | `awk` |
| `nproc` | 沒有 | `getconf` |

`touch -d` 指的是接 `yesterday` 這種寫法。`rmdir` 的長參數是 `--ignore-fail-on-non-empty`。

再看現在已經能用的 7 個。能用不代表完全相同，差別寫在右欄。

| Linux 寫法 | 和 Linux 的差別 |
| :- | :- |
| `sort -V` | 測過的結果都相同 |
| `timeout` | 結束碼相同 |
| `sha256sum` | 輸出與 `-c` 都相同 |
| `xargs -r` | 不加 `-r` 時才不同 |
| `base64 -w0` | 結尾多一個換行 |
| `readlink -f` | 檔案不存在時不同 |
| `realpath` | 檔案不存在時不同 |

第二張表和一些流傳的對照表不一樣。我查到的[一份](https://cloudstreet-dev.github.io/macOS-and-Unix/part6-commands/bsd-vs-gnu.html)寫 Mac 沒有 `sort -V` 和 `readlink -f`，[另一份](https://iamlyx.com/stem/macos-gnu-toolchain-ai-agents/)還列了 `xargs -r` 和 `timeout`。這些說法在 macOS 27.2 上已經過時，兩頁都是 2026-12-24 查閱的。

`timeout` 連近期的文章都說法不一。Flavio Copes 也用 macOS 27 測過，[12 月 12 日那篇](https://flaviocopes.com/macos-vs-linux/)說要另外裝 GNU 版，[12 月 3 日那篇](https://flaviocopes.com/linux-command-timeout/)則說 Mac 上就有。我這台有，位置是 `/usr/bin/timeout`。

所以貼上之前，我建議照這個順序看：

```mermaid
flowchart TD
  A[要貼的 Linux 指令] --> B{有 sed -i 嗎}
  B -->|有| C[可能不報錯，先改]
  B -->|沒有| D{用到上表的參數嗎}
  D -->|有| E[會報錯，照表改]
  D -->|沒有| F{腳本也要跑 Linux？}
  F -->|要| G[進容器再跑一次]
  F -->|不用| H[直接貼上]
  class H pass
  class C,E fail
```

## sed -i 在 Mac 上為什麼會壞，有時候還不報錯？

`-i` 的意思是直接改檔案。GNU 版的備份字尾可寫可不寫，Mac 版則一定要給。

你沒給，它就把下一個參數拿去用。於是你的運算式變成備份字尾，檔名變成 sed 要執行的程式。

![同一行 sed -i，Linux 把第一個參數當成運算式，Mac 把它當成備份字尾，再把檔名當成程式](sed-i-arguments.webp){: w="800" h="450" }
_同一行指令，兩邊的解讀不同_

想跟著跑的話，先開一個空資料夾，在裡面建三個小檔案：

```bash
printf 'foo 1\n' > f.txt
printf 'foo report\n' > report.txt
printf 'foo summary\n' > summary.txt
```

### 報錯的時候，訊息跟著檔名的第一個字走

在 Mac 上對 `f.txt` 跑這一行：

```bash
sed -i 's/foo/bar/' f.txt
```

會得到這個錯誤，結束碼是 1，檔案沒有改變：

```text
sed: 1: "f.txt
": invalid command code f
```

`f` 就是檔名的第一個字母。sed 把 `f.txt` 當成程式讀，發現沒有叫 `f` 的指令。換個檔名，訊息就跟著變，但原因是同一個：

- `README.md`：`invalid command code R`
- `./f.txt`：`invalid command code .`
- `data.txt`：`extra characters at the end of d command`
- `package.json`：`extra characters at the end of p command`
- `index.html`：`command i expects \ followed by text`
- `test.txt`：`undefined label 'est.txt'`
- `src/a.ts`：`unterminated substitute pattern`

### 不報錯的時候，結束碼是 0，內容卻沒改

一次改兩個檔案，分隔符號又剛好用 `|`，就可能碰到這種情況：

```bash
sed -i 's|foo|bar|' report.txt summary.txt
```

![在 macOS 27.2 上執行 sed -i 之後結束碼是 0，兩個檔案的 foo 都還在，資料夾裡多了一個檔名帶直線符號的備份檔](sed-silent.webp){: w="534" h="395" }
_macOS 27.2 的實際輸出，依終端機的文字重繪_

原因出在 `report.txt` 這個檔名。sed 把它讀成 `r` 指令，意思是「讀進檔案 `eport.txt`」。這個檔案不存在，sed 也不會報錯。

接著它照這個程式處理 `summary.txt`，內容當然沒變，只多出一個叫 `summary.txts|foo|bar|` 的備份。我先建好一個 `eport.txt` 再跑一次，它的內容真的被加進了 `summary.txt`。

分隔符號改用斜線，這一行反而會報錯。備份檔名裡有斜線，sed 會以為那是資料夾：

```text
sed: rename(): No such file or directory
```

我覺得更容易遇到的是 `-i` 後面接 `-E`：

```bash
sed -i -E 's/fo+/bar/' f.txt
```

這次被當成備份字尾的是 `-E`。少了 `-E`，`+` 只是普通的加號，所以什麼都沒比對到。結束碼一樣是 0，資料夾裡多一個 `f.txt-E`。

換成 `sed -i -e` 會改成功，但會留下一個 `f.txt-e`。

### 改法：把備份字尾黏在 -i 後面

這一行在 Mac 和 Debian 上結果相同，改完再刪掉備份：

```bash
sed -i.bak 's/foo/bar/' f.txt && rm f.txt.bak
```

要用 `-E`，就放在 `-i` 前面：

```bash
sed -E -i.bak 's/fo+/bar/' f.txt && rm f.txt.bak
```

資料夾裡本來就有 `f.txt.bak` 的話會被蓋掉，這時換一個字尾。

另一種改法 `sed -i ''` 只適合 Mac。拿到 Debian 上跑，它會把運算式當成檔名，結束碼是 2：

```text
sed: can't read s/foo/bar/: No such file or directory
```

## date -d 不能用，昨天的日期要怎麼算？

Linux 的 `date -d` 看得懂 `yesterday` 這種寫法，Mac 沒有這個參數：

```bash
date -d yesterday +%F
```

```text
date: illegal option -- d
usage: date [-jnRu] [-I[date|hours|minutes|seconds|ns]] [-f input_fmt]
            [ -z output_zone ] [-r filename|seconds] [-v[+|-]val[y|m|w|d|H|M|S]]
            [[[[mm]dd]HH]MM[[cc]yy][.SS] | new_date] [+output_fmt]]
```

Mac 用 `-v` 加減時間，昨天是 `date -v-1d +%F`。這個寫法到 Debian 又會變成 `date: invalid option -- 'v'`。

要兩邊都能跑，就先試 Linux 的寫法，失敗再用 Mac 的：

```bash
date -d yesterday +%F 2>/dev/null || date -v-1d +%F
```

把 Unix 時間（從 1970 年起算的秒數）換成日期也一樣。下面這行在兩邊都印出 `2023-11-14`：

```bash
date -u -d @1700000000 +%F 2>/dev/null || date -u -r 1700000000 +%F
```

Mac 的 `date` 還有兩個不報錯的陷阱：

- **`date +%3N`**：在 Linux 會印出三位數的毫秒，在 Mac 會原樣印出 `3N`。印到奈秒的 `%N` 兩邊都能用。
- **`date -j -f '%Y-%m-%d' 2026-12-01 +%s`**：這是 Mac 解析日期的寫法。你沒寫幾點幾分，它會補上現在的時刻，不是午夜。

第二個要連時間一起寫，才會得到午夜的秒數 `1796083200`：

```bash
date -u -j -f '%Y-%m-%d %H:%M:%S' '2026-12-01 00:00:00' +%s
```

## grep -P 不能用，\d 為什麼又可以？

`-P` 是 Perl 風格的正規表達式，Mac 內建的 `grep` 沒有：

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

如果只是想用 `\d` 找數字，Mac 的 `grep -E` 就看得懂，但是我不建議這樣改。我用這個三行的 `log.txt` 測：

```text
v1.2 build 345
no digits here
ddd
```

`grep -E '\d+' log.txt` 在 Mac 上只找到第一行，在 Debian 上三行全部找到。GNU 版把 `\d` 當成字母 d，而且沒有任何警告。

所以找數字就寫 `[0-9]`，兩邊結果相同：

```bash
grep -oE '[0-9]+' log.txt
```

真的要用到 Perl 才有的語法，例如只抓 `v` 後面的數字，就直接用 `perl`。下面這行在兩邊都印出 `1`：

```bash
perl -nle 'print $& while /(?<=v)\d+/g' log.txt
```

## stat、find、head 這些要改成什麼？

這幾個都會報錯，看得到訊息就好處理。下面的改法在兩邊都跑過。

### stat -c：只要檔案大小就用 wc

```text
stat: illegal option -- c
usage: stat [-FLnq] [-f format | -l | -r | -s | -x] [-t timefmt] [file ...]
```

Mac 的 `wc` 會在數字前面補空格，所以多接一個 `tr`：

```bash
wc -c < f.txt | tr -d ' '
```

要讀其他欄位就兩種寫法接起來，而且 Linux 的一定要放前面：

```bash
stat -c '%s' f.txt 2>/dev/null || stat -f '%z' f.txt
```

順序反過來，Debian 上會先印出五行檔案系統的資訊，再印出檔案大小。因為 `stat -f` 在 Linux 是查檔案系統，雖然最後失敗了，該印的已經印出來。

### find -printf：改用 -exec，路徑也不能省

```text
find: -printf: unknown primary or operator
```

只要檔名的話，用 `basename` 就好：

```bash
find src -name '*.ts' -exec basename {} \;
```

另外，Linux 的 `find` 可以不寫路徑，Mac 不行。`find -name 'a.ts'` 會得到 `find: illegal option -- n`，補上一個點，寫成 `find . -name 'a.ts'`。

### head -n -1：去掉最後一行用 sed

```text
head: illegal line count -- -1
```

```bash
sed '$d' lines.txt
```

### touch -d yesterday：給完整的時間

```text
touch: out of range or illegal time specification: YYYY-MM-DDThh:mm:SS[.frac][tz]
```

Mac 的 `touch -d` 只收完整的日期加時間，連 `2026-12-01` 都不行。固定的時間用 `-t`，格式是年月日時分：

```bash
touch -t 202612010930 f.txt
```

### rmdir \-\-ignore-fail-on-non-empty：自己忽略錯誤

```text
rmdir: illegal option -- -
usage: rmdir [-pv] directory ...
```

```bash
rmdir full 2>/dev/null || true
```

這樣寫會把其他錯誤也一起藏起來，例如沒有權限，所以只用在刪不掉也沒關係的地方。

### tac 和 nproc：Mac 沒有這兩個指令

在 Mac 上會看到 `command not found: tac`。倒著印出每一行，用 `awk`：

```bash
awk '{ a[NR] = $0 } END { for (i = NR; i > 0; i--) print a[i] }' lines.txt
```

查 CPU 核心數，用 `getconf`：

```bash
getconf _NPROCESSORS_ONLN
```

## readlink、sort、xargs、timeout 現在可以直接用嗎？

在 macOS 27.2 上可以，但是有幾個地方和 Linux 不同。

### readlink -f 和 realpath：檔案不存在時，Mac 算失敗

兩個都能把符號連結（指向另一個檔案的捷徑）解析成真正的路徑。差別在最後那個檔案不存在的時候，Debian 照樣印出路徑，結束碼是 0。Mac 不印路徑，結束碼是 1，`readlink` 連錯誤訊息都沒有。

如果腳本拿它們算「等一下才要建立的檔案」，在 Mac 上就會失敗。先建好檔案，或只解析已經存在的上層資料夾。

### sort -V、sha256sum：測過的情況都相同

`sort -V` 依版本號排序，`1.10` 會排在 `1.2` 後面。帶 `v` 開頭和 `-rc1` 結尾的版本號，兩邊排出來也一樣。

`sha256sum` 的輸出格式相同，用 `sha256sum -c` 核對也相同。內容不符時，兩邊的結束碼都是 1。

### timeout：時間到，兩邊的結束碼都是 124

```bash
timeout 1 sleep 3
```

指令在時限內結束，會傳回它自己的結束碼。`timeout 0.5` 這種小數，還有 `-k`、`--preserve-status`，兩邊結果也相同。

### xargs：沒有輸入時，Linux 會空跑一次

```bash
printf '' | xargs echo ran
```

Mac 什麼都不印，Debian 會印出 `ran`。`-r` 就是用來關掉這次空跑的，所以在 Mac 上加不加都一樣，在 Linux 上差很多。腳本兩邊都要跑，我建議一律加上。

`xargs -d` 就沒有這麼幸運，Mac 還是不支援。要一行當一個參數，可以這樣寫：

```bash
printf 'a b\nc\n' | tr '\n' '\0' | xargs -0 -n1 echo
```

### base64 -w0：Mac 的結尾多一個換行

`printf hi | base64 -w0` 在 Debian 是 4 個字元，在 Mac 是 5 個，多的是結尾的換行。用 `$( )` 接起來時換行會被去掉，但是直接寫進檔案或算雜湊，結果就不同。後面接 `tr -d '\n'`，兩邊就一致。

另外，`base64 f.txt` 在 Mac 上會報錯，要寫成 `base64 < f.txt`。

### 舊版 Mac 有沒有這些功能？

我比對了 Apple 公開的[各版 macOS 原始碼](https://github.com/apple-oss-distributions/distribution-macOS)，下表是找得到這個功能的最早版本。這些版本來自原始碼，沒有在舊版 Mac 上實機驗證。

| 功能 | 原始碼最早出現 |
| :- | :- |
| `sort -V`、`xargs -r` | 12.0.1 或更早 |
| `readlink -f` | 12.3 |
| `realpath` | 13.0 |
| `base64 -w` | 約 14.0 |
| `sha256sum` | 15.0 |
| `timeout` | 26.5 還沒有 |

`timeout` 在 [26.5 對應的原始碼](https://github.com/apple-oss-distributions/shell_cmds/tree/shell_cmds-329)裡找不到，在我這台 27.2 上有。中間是哪一版加進來的，我在 Apple 公開的原始碼裡查不到。

## 哪些寫法不會報錯，結果卻不一樣？

我覺得這一類比報錯的更麻煩，因為結束碼是 0，腳本會若無其事地往下跑。這次測到的整理在這裡：

| 寫法 | Mac | Debian |
| :- | :- | :- |
| `sed -i -E` | 可能沒改 | 有改 |
| `sed 's/a\+/b/'` | 沒比對到 | 有比對到 |
| `sed 's/foo/\U&/'` | `Ufoo` | `FOO` |
| `grep -E '\d'` | 找數字 | 找字母 d |
| `date +%3N` | `3N` | 毫秒 |
| `xargs` 空輸入 | 不執行 | 執行一次 |
| `find -size -1k` | 找得到 | 只找空的 |
| `cp -r src/ dst` | 複製內容 | 多一層 |

最後兩個和標題的三個指令無關，但很容易踩到：

- **`find -size -1k`**：一個 12 位元組的檔案，Mac 找得到，Debian 找不到，因為 GNU 版會先進位成 1k 再比。改用位元組就一致，寫成 `-size -1024c`。
- **`cp -r src/ dst`**：`dst` 已經存在時，Mac 把 `src` 裡面的檔案複製進去，Debian 則是在裡面放一個 `src` 資料夾。寫成 `cp -r src/. dst`，兩邊都只複製內容。

## AI 代理一直下錯指令，CLAUDE.md 該寫什麼？

我建議把常錯的幾個寫進專案規則，已經過時的禁令則刪掉。前面提到的一份對照表就附了規則，把 `readlink -f`、`timeout`、`sort -V` 都列為禁用。照抄到 macOS 27.2 上，代理會放著能用的指令不用。

下面這份只收這次測過的項目：

```markdown
## macOS shell 指令

這台 Mac 用系統內建的 BSD 工具，不是 GNU 版。以下在 macOS 27.2 測過，舊版不一定適用。

- 改檔案用 `sed -i.bak '運算式' 檔案`，確認後刪掉 `.bak`。要加 `-E` 就放在 `-i.bak` 前面。
- 不要用 `sed -i '運算式'` 或 `sed -i -E`：可能結束碼是 0，檔案卻沒改。
- 沒有 `date -d`。用 `date -v-1d +%F`；腳本也要跑 Linux 時，寫 `date -d yesterday +%F 2>/dev/null || date -v-1d +%F`。
- 腳本裡不要用 `grep -P`，也不要用 `\d`，改寫 `[0-9]`。
- 沒有 `stat -c`、`find -printf`、`head -n -1`、`tac`、`nproc`。依序改用 `stat -f`、`find -exec`、`sed '$d'`、`tail -r`、`getconf _NPROCESSORS_ONLN`。
- `find` 一定要寫路徑，例如 `find . -name '*.ts'`。
- 可以直接用：`readlink -f`、`realpath`、`sort -V`、`xargs -r`、`timeout`、`sha256sum`。
- 批次改完檔案後跑 `git diff --stat`，不要只看結束碼。
```
{: file="CLAUDE.md" }

最後一條別省，因為 `sed -i` 沒改到檔案時，可能一點跡象都沒有。這份檔案怎麼寫、放在哪裡，見 [AGENTS.md 怎麼寫](/posts/agents-md-project-rules-for-coding-agents/)。規則只是給代理參考，一定要擋下的指令得用 [Claude Code 的 hook](/posts/claude-code-hooks-automate-checks/)。

### 代理說 grep -P 能用，寫進腳本卻壞掉

Claude Code 在 Mac 上還有一個容易誤判的地方。我在 2.1.357 版裡請它執行下面三行：

```bash
type -w grep
grep -P '\d+' log.txt
/usr/bin/grep -P '\d+' log.txt
```

結果是這樣，第三行後面的用法說明省略：

```text
grep: function
v1.2 build 345
grep: invalid option -- P
```

Claude Code 把自己 shell 裡的 `grep` 和 `find` 換成了附帶的 ugrep 和 bfs，所以代理當場試 `grep -P` 或 `find -printf` 都會成功。

但是把 `grep -P` 那一行寫進腳本，再用 `bash` 執行，用到的是系統的 `grep`，就會報錯。

要請代理確認某個參數在 Mac 上能不能用，就叫它寫成腳本檔再跑，或直接指定 `/usr/bin/grep`。

## 限制與不適合的情況

- 我只測了一台 Apple 晶片的 Mac，版本是 27.2。
- Linux 這邊以 Debian 13 為準。Alpine 用的是 BusyBox，不能拿這份結果代表它。
- 我測的是常見參數，不是每個指令的全部功能。

**Ubuntu 新版要另外看。** 它[從 25.10 起改用 Rust 寫的 coreutils](https://discourse.ubuntu.com/t/an-update-on-rust-coreutils/80773)，不是 GNU 版。我在 26.04 和 26.10 的容器裡跑了同一組案例，上面兩張結論表裡的寫法都能用，主要差在錯誤訊息的文字。

有三種情況，我建議不要硬改成兩邊通用：

- **腳本只給自己用，又大量依賴 GNU 參數。** 用 Homebrew 裝 `gnu-sed`、`grep`、`coreutils`、`findutils` 比較省事。[依安裝說明](https://formulae.brew.sh/formula/gnu-sed)，指令名稱前面會多一個 `g`，例如 `gsed`。
- **腳本最後要在 Linux 伺服器或 CI 上跑。** 直接在 Debian 或 Ubuntu 的容器裡開發，就不用猜兩邊差在哪裡。
- **要算日期、解析文字，或邏輯超過十幾行。** 改用 Python。Mac 和 Linux 的同名指令差異再多，Python 的標準函式庫還是同一套。

## 常見問題

**Mac 終端機可以直接用 Linux 指令嗎？**

常用的指令大多同名，但參數不一定相同。我測的 17 個 Linux 寫法，在 macOS 27.2 上有 7 個能直接用，10 個要改。

**sed 出現 invalid command code 是什麼意思？**

Mac 的 sed 把你的檔名當成程式在讀，因為 -i 後面少了備份字尾。改成 sed -i.bak，字尾和 -i 之間不要空格，Mac 和 Linux 就都能跑。

**macOS 有 timeout 指令嗎？**

macOS 27.2 有，位置在 /usr/bin/timeout，時間到的結束碼和 Linux 一樣是 124。Apple 公開的 macOS 26.5 原始碼裡還找不到它，舊版可以用 Homebrew 安裝 coreutils。

**在 Mac 上用 xargs 還需要加 -r 嗎？**

只在 Mac 上跑的話不用，因為沒有輸入時它本來就不會執行。腳本也要在 Linux 上跑就留著，否則 GNU 版的 xargs 會空跑一次。

**要不要直接在 Mac 上安裝 GNU 版的指令？**

你的腳本只給自己用、又大量依賴 GNU 參數時，我建議裝。要給別人跑的腳本，我建議寫成兩邊都能用，因為對方的 Mac 不一定裝了。

## 延伸閱讀

- [Claude Code 完整教學：hooks、沙箱、plugin、worktree](/posts/claude-code-complete-guide/)：規則、hook 和設定檔各放哪裡。
- [Claude Code auto mode 與 /goal](/posts/claude-code-auto-mode-goal/)：另一種結束碼是 0、事情卻沒做完的情況。
- [Linux commands: touch](https://flaviocopes.com/linux-command-touch/)：Flavio Copes 的指令系列，這篇的題目就是從那裡來的。
- [GNU sed 手冊：命令列選項](https://www.gnu.org/software/sed/manual/html_node/Command_002dLine-Options.html)：`-i` 和備份字尾的規則。
