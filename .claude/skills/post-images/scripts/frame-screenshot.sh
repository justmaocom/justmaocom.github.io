#!/usr/bin/env bash
#
# Put a screenshot in the site's window frame: gradient backdrop, rounded window, traffic lights, title.
#
# Usage: bash .claude/skills/post-images/scripts/frame-screenshot.sh <capture.png> <out.webp> [title]
#
#   <capture.png>  the screenshot (PNG or WebP) at 2x pixels; its top-left corner color becomes the window color
#   <out.webp>     the framed image; set w and h in Markdown to half its size
#   [title]        text in the title bar, such as "zsh"; leave it out for traffic lights only
#
# Set CHROME to use a browser other than the macOS Google Chrome path.

set -euo pipefail

if [ $# -lt 2 ]; then
  sed -n '3,11p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi

if [ ! -f "$1" ]; then
  echo "error: $1 not found" >&2
  exit 1
fi

out="$2"
title="$(printf '%s' "${3:-}" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"
chrome="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"
srgb="/System/Library/ColorSync/Profiles/sRGB Profile.icc"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 幾何都以 2x 像素計：背景留白、視窗內距、標題列高度
pad=56 inner=16 bar=80

# 只取第一格，轉成 8-bit sRGB：Chrome 畫出的截圖顏色才會等於取樣到的視窗底色
magick "$1[0]" -profile "$srgb" -strip PNG32:"$tmp/capture.png"
# ink 是標題與分隔線的顏色：淺色底用黑、深色底用白
info="$(magick "$tmp/capture.png" -format '%w %h %[hex:p{2,2}] %[fx:intensity>0.5?0:255] %[fx:p{2,2}.a]' info:)"
read -r w h bg ink alpha <<<"$info"
if [ "$alpha" != 1 ]; then
  echo "error: the top-left corner of $1 is transparent; crop away the window shadow and rounded corners first" >&2
  exit 1
fi
width=$((w + 2 * inner + 2 * pad))
height=$((h + 2 * inner + bar + 2 * pad))

cat >"$tmp/page.html" <<EOF
<!DOCTYPE html>
<meta charset="utf-8">
<style>
  html, body { margin: 0; }
  body {
    width: ${width}px; height: ${height}px; box-sizing: border-box; padding: ${pad}px;
    background:
      radial-gradient(ellipse 60% 70% at 0% 55%, #8d8ad3, transparent),
      radial-gradient(ellipse 60% 70% at 100% 100%, #e5ae7c, transparent),
      linear-gradient(160deg, #cc7fcb, #d184b4 55%, #d99c8c);
  }
  .window {
    background: #${bg:0:6}; border-radius: 20px; overflow: hidden;
    box-shadow: 0 2px 0 1px rgba(0, 0, 0, .12), 0 24px 56px rgba(48, 24, 72, .45);
  }
  .bar {
    height: ${bar}px; box-sizing: border-box; display: flex; align-items: center; gap: 15px; padding-left: 30px;
    border-bottom: 2px solid rgba($ink, $ink, $ink, .1);
    font: 24px Menlo, monospace; color: rgba($ink, $ink, $ink, .58);
  }
  .bar i { flex: none; width: 22px; height: 22px; border-radius: 50%; }
  .bar span { margin: 0 30px 0 32px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  img { display: block; padding: ${inner}px; }
</style>
<div class="window">
  <div class="bar"><i style="background:#ed6a5e"></i><i style="background:#f5bf4f"></i><i style="background:#61c554"></i><span>${title}</span></div>
  <img src="capture.png" width="${w}" height="${h}" alt="">
</div>
EOF

"$chrome" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
  --window-size="$width,$height" --screenshot="$tmp/framed.png" "file://$tmp/page.html" >/dev/null 2>&1

size="$(magick identify -format '%wx%h' "$tmp/framed.png")"
if [ "$size" != "${width}x${height}" ]; then
  echo "error: rendered at $size, expected ${width}x${height}" >&2
  exit 1
fi

# Chrome 替漸層與陰影加了抖色雜點，WebP 壓不下來；視窗以外的背景改用平滑過的版本
magick "$tmp/framed.png" \( +clone -statistic Mean 4x4 \
  \( +clone -fill white -colorize 100 -fill black -draw "roundrectangle $pad,$pad $((width - pad - 1)),$((height - pad - 1)) 20,20" \) \
  -alpha off -compose CopyOpacity -composite \) -compose Over -composite -alpha off "$tmp/framed.png"

# 有損與無損各轉一次，留檔案較小的（規則見 docs/chirpy-post-authoring.md 的「圖片與媒體」）
cwebp -quiet -q 85 -m 6 -sharp_yuv "$tmp/framed.png" -o "$tmp/lossy.webp"
cwebp -quiet -lossless -z 9 "$tmp/framed.png" -o "$tmp/lossless.webp"
mode=lossless
[ "$(wc -c <"$tmp/lossy.webp")" -le "$(wc -c <"$tmp/lossless.webp")" ] && mode=lossy
cp "$tmp/$mode.webp" "$out"
echo "$out  ${width}x${height} (w=\"$((width / 2))\" h=\"$((height / 2))\")  $mode  $(($(wc -c <"$out") / 1024)) KB"
