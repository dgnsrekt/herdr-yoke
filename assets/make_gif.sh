#!/usr/bin/env bash
# yoke README loop — from the raw screencast to a seamless GIF.
#
# Beats in the source (yoke-demo.mp4, 3440x1440@60):
#   ~8.3  picker opens      ~13.4 snaps to two panes
#   ~19.2 snaps apart       13.5-19.0 is a static hold (invisible jump cut)
set -euo pipefail

SRC=${1:-$HOME/Videos/Screencasts/yoke-demo.mp4}
OUT=${2:-.}
FONT=/usr/share/fonts/adwaita-mono-fonts/AdwaitaMono-Bold.ttf
# herdr window only: drops the browser (right half), the OS title bar (top 12px)
# and the desktop wallpaper strip below the window (from y=1404).
CROP="crop=2288:1392:0:12"

# 1. cut. typing runs 2x; both snaps stay at 1x because they are the whole point.
ffmpeg -v error -y -i "$SRC" -filter_complex "\
[0:v]trim=7.3:8.6,setpts=PTS-STARTPTS,$CROP[a1];\
[0:v]trim=8.6:13.3,setpts=0.5*(PTS-STARTPTS),$CROP[a2];\
[0:v]trim=13.3:14.3,setpts=PTS-STARTPTS,$CROP[a3];\
[0:v]trim=18.7:20.3,setpts=PTS-STARTPTS,$CROP[b];\
[a1][a2][a3][b]concat=n=4:v=1:a=0[out]" -map "[out]" -c:v libx264 -crf 18 -r 60 "$OUT/_cut.mp4"

# 2. keycaps. Same legend both times — that IS the pitch: one binding, two directions.
#    Written to a file because the quoting is a nightmare inline.
cat > "$OUT/_keys.filter" <<'EOF'
[0:v]drawbox=x=(iw-760)/2:y=ih-320:w=760:h=160:color=0x0d1117@0.90:t=fill:enable='between(t,0.45,1.30)+between(t,4.70,5.55)',
drawbox=x=(iw-760)/2:y=ih-320:w=760:h=5:color=0x2dd4bf:t=fill:enable='between(t,0.45,1.30)+between(t,4.70,5.55)',
drawtext=fontfile=FONTPATH:text='prefix + y':fontcolor=white:fontsize=66:x=(w-text_w)/2:y=h-290:enable='between(t,0.45,1.30)+between(t,4.70,5.55)',
drawtext=fontfile=FONTPATH:text='yoke':fontcolor=0x2dd4bf:fontsize=42:x=(w-text_w)/2:y=h-205:enable='between(t,0.45,1.30)',
drawtext=fontfile=FONTPATH:text='unyoke':fontcolor=0x2dd4bf:fontsize=42:x=(w-text_w)/2:y=h-205:enable='between(t,4.70,5.55)'[v]
EOF
sed -i "s|FONTPATH|$FONT|g" "$OUT/_keys.filter"
tr -d '\n' < "$OUT/_keys.filter" > "$OUT/_keys1.filter" && mv "$OUT/_keys1.filter" "$OUT/_keys.filter"
ffmpeg -v error -y -i "$OUT/_cut.mp4" -/filter_complex "$OUT/_keys.filter" -map "[v]" \
  -c:v libx264 -crf 18 -r 60 "$OUT/_keys.mp4"

# 3. crossfade the tail onto the opening frames. The terminal text scrolled between
#    the two single-pane moments, so a hard wrap visibly pops; 0.3s hides it.
#    The head slice stops at 0.35 — before the keycap appears at 0.45 — so the
#    blend lands on frames that match the GIF's first frame.
ffmpeg -v error -y -i "$OUT/_keys.mp4" -i "$OUT/_keys.mp4" -filter_complex "\
[1:v]trim=0:0.35,setpts=PTS-STARTPTS[head];\
[0:v][head]xfade=transition=fade:duration=0.3:offset=6.02[v]" \
  -map "[v]" -c:v libx264 -crf 18 -r 60 "$OUT/yoke-loop.mp4"

# 4. GIF, two-pass palette. Terminal footage is mostly flat dark pixels, so 1100px
#    still lands around 1MB — worth it, the tab names stay readable.
for W in 1100 720; do
  ffmpeg -v error -y -i "$OUT/yoke-loop.mp4" \
    -vf "fps=12,scale=$W:-1:flags=lanczos,palettegen=max_colors=128:stats_mode=diff" "$OUT/_pal.png"
  ffmpeg -v error -y -i "$OUT/yoke-loop.mp4" -i "$OUT/_pal.png" \
    -lavfi "fps=12,scale=$W:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" \
    "$OUT/yoke-$W.gif"
done
rm -f "$OUT/_pal.png" "$OUT/_keys.filter"
ls -lh "$OUT"/yoke-*.gif | awk '{print $9, $5}'
