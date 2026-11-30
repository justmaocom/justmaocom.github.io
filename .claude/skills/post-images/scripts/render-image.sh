#!/usr/bin/env bash
#
# Render a cover or figure page built from .claude/skills/post-images/templates/ to WebP in three languages.
#
# Usage: bash .claude/skills/post-images/scripts/render-image.sh <page.html> <out-prefix> [width height]
#
#   <out-prefix>.webp        zh-TW (page.html#zh-TW)
#   <out-prefix>.zh-CN.webp  zh-CN (page.html#zh-CN)
#   <out-prefix>.en.webp     en    (page.html#en)
#
# Size defaults to 2000x1050 (cover). Use 1600 900 for figures.
# Fonts come from Google Fonts, so rendering needs network access.
# Set CHROME to use a browser other than the macOS Google Chrome path.

set -euo pipefail

if [ $# -lt 2 ]; then
  sed -n '3,13p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi

if [ ! -f "$1" ]; then
  echo "error: $1 not found" >&2
  exit 1
fi

page="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
out="$2"
width="${3:-2000}"
height="${4:-1050}"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 三個語系都通過檢查才寫出，避免輸出目錄留下半套
for lang in zh-TW zh-CN en; do
  png="$tmp/$lang.png"

  "$chrome" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
    --window-size="$width,$height" --virtual-time-budget=15000 \
    --screenshot="$png" "file://$page#$lang" >/dev/null 2>&1

  size="$(magick identify -format '%wx%h' "$png")"
  if [ "$size" != "${width}x${height}" ]; then
    echo "error: $lang rendered at $size, expected ${width}x${height}" >&2
    exit 1
  fi

  # 範本的檢查沒跑完或沒通過時，圖上會留著紅色警告，左上角是洋紅色條
  if [ "$(magick "$png" -format '%[hex:p{4,4}]' info:)" = FF00FF ]; then
    reason="$("$chrome" --headless=new --disable-gpu --window-size="$width,$height" --virtual-time-budget=15000 \
      --dump-dom "file://$page#$lang" 2>/dev/null | sed -n 's/.*id="check">\([^<]*\)<.*/\1/p')"
    echo "error: $lang failed the template checks: ${reason:-unknown}. Open $page#$lang in Chrome to see it." >&2
    exit 1
  fi

  # 有損與無損各轉一次，留檔案較小的（規則見 docs/chirpy-post-authoring.md 的「圖片與媒體」）
  cwebp -quiet -q 85 -m 6 -sharp_yuv "$png" -o "$tmp/$lang.lossy.webp"
  cwebp -quiet -lossless -z 9 "$png" -o "$tmp/$lang.lossless.webp"
done

for lang in zh-TW zh-CN en; do
  suffix=".$lang"
  [ "$lang" = zh-TW ] && suffix=""
  mode=lossless
  [ "$(wc -c <"$tmp/$lang.lossy.webp")" -le "$(wc -c <"$tmp/$lang.lossless.webp")" ] && mode=lossy
  cp "$tmp/$lang.$mode.webp" "$out$suffix.webp"
  echo "$out$suffix.webp  ${width}x${height}  $mode  $(($(wc -c <"$out$suffix.webp") / 1024)) KB"
done
