#!/usr/bin/env bash
#
# Generate one text-free illustration with the Codex CLI image tool, then cut out its background.
#
# Usage: bash .claude/skills/post-images/scripts/generate-art.sh <prompt.txt> <out.png> <portrait|landscape> [bg]
#
#   <prompt.txt>  what to draw: the concept, the objects, and the palette colors to use (hex)
#   <out.png>     transparent PNG trimmed to the subject, ready for the cover or figure template
#                 <out>.raw.png keeps the original image, <out>.codex.log keeps the Codex output
#   [bg]          optional paper preset (warm|mist|sage|sand|lilac) or #RRGGBB hex (default: #F5F2EA)
#
# portrait (2:3) is for the cover art box, landscape (3:2) with a wide subject for a figure body.
# Codex must be logged in. The prompt is sent to OpenAI through Codex.

set -euo pipefail

if [ $# -lt 3 ] || [ $# -gt 4 ] || { [ "$3" != portrait ] && [ "$3" != landscape ]; }; then
  sed -n '3,14p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi
if [ ! -f "$1" ]; then
  echo "error: $1 not found" >&2
  exit 1
fi

bg_arg="${4:-warm}"
case "$bg_arg" in
  warm)  bg_hex="#F5F2EA" ;;
  mist)  bg_hex="#EDF2F6" ;;
  sage)  bg_hex="#EEF3EF" ;;
  sand)  bg_hex="#F4EFE6" ;;
  lilac) bg_hex="#F2EFF6" ;;
  \#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) bg_hex="$(echo "$bg_arg" | tr '[:lower:]' '[:upper:]')" ;;
  *) echo "error: invalid bg '$bg_arg' (use warm|mist|sage|sand|lilac or #RRGGBB)" >&2; exit 1 ;;
esac

dir="$(cd "$(dirname "$2")" && pwd)"
name="$(basename "$2" .png)"
raw="$dir/$name.raw.png"
out="$dir/$name.png"
ratio="portrait 2:3, the subject a little taller than wide"
[ "$3" = landscape ] && ratio="landscape 3:2, the subject spread in a wide horizontal band about three times wider than tall"
rm -f "$raw" "$out"

# 固定的要求由腳本附加，提示詞檔只寫這張圖要畫什麼
codex exec --skip-git-repo-check --sandbox workspace-write -C "$dir" "Use your image generation tool to create exactly one image from the prompt below. Save it in the current directory as $name.raw.png. Do not write any other files.

$(cat "$1")

Fixed requirements:
- Contemporary editorial illustration: minimal, geometric, conceptual, clean #24313B outlines, flat colors, very subtle print grain only inside shapes.
- Use only the colors named above, with their light tints, white, and #24313B outlines. Keep the color mood focused (for covers, stick to 1 dominant accent color plus its tint and neutrals, or at most 1 supporting accent if the concept needs contrast). The full palette is #3A7569 #876830 #A0574F #655D8E #456C8C #9E5329 #566D36 #8C4967, tints #C1D6CA #EDDDB5 #E8BFB2 #D0C9E3 #BCD2E3 #E9C3AC #CEDBB9 #E2C0CF. No other hues.
- Background: perfectly uniform solid $bg_hex over the whole canvas. No texture, gradient, cast shadow, frame, or ground plane reaching the edges. Leave generous empty margins on every side.
- No text, letters, numbers, code, logos, or watermarks anywhere.
- Avoid: humanoid robots, handshakes, glowing brains, chips, holograms, binary or code backgrounds, neon or gradient backgrounds, shields, padlocks, gears, clouds, stock corporate people, heavy 3D rendering, photorealism. People, if any, are simple flat figures without facial detail.
- Orientation: $ratio." >"$dir/$name.codex.log" 2>&1 || { echo "error: codex failed, see $dir/$name.codex.log" >&2; exit 1; }

if [ ! -f "$raw" ]; then
  echo "error: codex did not save $raw, see $dir/$name.codex.log" >&2
  exit 1
fi

# 繪圖模型給的底色只會接近 $bg_hex，差太多代表畫了外框、紋理或別的底色
bg="$(magick "$raw" -format '%[pixel:p{0,0}]' info:)"
tr_rgb="$(printf '%d %d %d' "0x${bg_hex:1:2}" "0x${bg_hex:3:2}" "0x${bg_hex:5:2}" | awk '{printf "%.3f %.3f %.3f", $1/255, $2/255, $3/255}')"
read -r tr tg tb <<<"$tr_rgb"
off="$(magick "$raw" -format "%[fx:round(100*sqrt(((p{0,0}.r-$tr)^2+(p{0,0}.g-$tg)^2+(p{0,0}.b-$tb)^2)/3))]" info:)"
if [ "$off" -gt 4 ]; then
  echo "error: the background of $raw is $bg, too far from $bg_hex. Regenerate it." >&2
  exit 1
fi

# 從四周挖空背景再裁到主體的外框。被線條圍住的空白不挖，按顏色全圖挖會把接近底色的淺色填色挖出破洞
magick "$raw" -alpha set -bordercolor "$bg" -border 1 -fuzz 8% -fill none -draw 'color 0,0 floodfill' -shave 1x1 "$out"

# 四個角沒挖空代表底色有漸層或陰影；剩下的不透明像素太少代表挖空漏進了主體
corners="$(magick "$out" -format '%[fx:round(100*(p{0,0}.a+p{w-1,0}.a+p{0,h-1}.a+p{w-1,h-1}.a))]' info:)"
kept="$(magick "$out" -format '%[fx:round(mean.a*100)]' info:)"
if [ "$corners" -gt 0 ] || [ "$kept" -lt 5 ]; then
  echo "error: background removal failed on $raw (corners left: $corners, subject: $kept%). Regenerate with clear outlines and a plain background." >&2
  exit 1
fi
magick "$out" -trim +repage "$out"
echo "$out  $(magick identify -format '%wx%h' "$out")  subject covers $kept% of the canvas"
