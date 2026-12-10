#!/usr/bin/env bash
# X18 test that (GitHub Actions ubuntu-latest): FFmpeg/FFmpeg
# Pin: tag n9.1 peeled 74e4393595cf2b5857f0da925c4e0dd74ea306e5 (HEAD luc quet 70effa3).
# License: LGPL-2.1+ mac dinh; --enable-gpl (vd libx264) -> GPL-2+. Script build KHONG gpl,
#   dung encoder native mpeg4/aac de giu LGPL; ban apt ghi version rieng de so.
# Nha: ffmpeg-skill PASS 08/12 (FFmpeg 8.0.1 tren 6h) - day la test engine goc n9.1.
# Test: build source neu kip timeout, filter tao video 60s + loudnorm 2 pass + do lai.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${X18_LOGGED:-}" ]; then X18_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="FFmpeg/FFmpeg"; SHA="74e4393595cf2b5857f0da925c4e0dd74ea306e5"; SHORT="74e4393"
ERR=""; METRIC=""; RENDER_SEC="na"; BUILD="unknown"
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nrender_sec=%s\nbuild=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$SHORT (tag n9.1)" "$st" "$(( $(date +%s) - T0 ))" "$RENDER_SEC" "$BUILD" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
scan_repo() { { echo "files=$(git -C "$1" ls-files | wc -l)"; du -sh "$1"
  git -C "$1" ls-files | grep -iE '(^|/)(license|copying)' | head
  for pat in 'curl[^|]*\| *(ba)?sh' 'telemetry|posthog|sentry|analytics'; do
    echo "== grep $pat"; git -C "$1" grep -I -i -l -E "$pat" -- . 2>/dev/null | head -15; done
  } > "$OUT/scan.txt" 2>&1; head -40 "$OUT/scan.txt"; }

echo "== FFmpeg n9.1 $SHORT nproc=$(nproc)"
timeout 600 sudo apt-get update -qq && timeout 900 sudo apt-get install -y -qq \
  ffmpeg nasm yasm pkg-config build-essential libfreetype-dev libfontconfig1-dev \
  libharfbuzz-dev libfribidi-dev fonts-dejavu-core \
  || fail "apt deps loi"
# Run1: configure co libfreetype+libfontconfig ma van KHONG co drawtext.
# Goc: drawtext_filter_deps="libfreetype libharfbuzz" (tu 2023, glyph shaping),
# thieu harfbuzz thi filter bi loai am tham. Kiem pkg-config truoc configure.
{ for m in freetype2 fontconfig harfbuzz fribidi; do
    printf '%s=' "$m"; pkg-config --modversion "$m" || echo MISSING
  done; } | tee "$OUT/pkg-config.txt"
grep -q MISSING "$OUT/pkg-config.txt" && fail "pkg-config thieu module (xem pkg-config.txt)"
echo "apt_ffmpeg:"; ffmpeg -version | head -2 | tee "$OUT/apt-version.txt"
SRC="$PWD/src-ffmpeg"; rm -rf "$SRC"; mkdir -p "$SRC"; git -C "$SRC" init -q
git -C "$SRC" remote add origin "https://github.com/$REPO.git"
timeout 1800 git -C "$SRC" fetch -q --depth 200 origin "$SHA" || fail "fetch depth200 loi/timeout"
git -C "$SRC" checkout -q "$SHORT" || fail "checkout $SHORT loi"
echo "head=$(git -C "$SRC" rev-parse HEAD)"; scan_repo "$SRC"; head -8 "$SRC/LICENSE.md"

FF="ffmpeg"; FP="ffprobe"
B0=$(date +%s)
if ( cd "$SRC" && timeout 600 ./configure --prefix="$PWD/../ffmpeg-install" --disable-doc --disable-ffplay \
       --pkg-config=pkg-config \
       --enable-libfreetype --enable-libfontconfig --enable-libharfbuzz --enable-libfribidi \
       > "$OUT/configure.log" 2>&1 \
     && timeout 2700 make -j"$(nproc)" > "$OUT/make.log" 2>&1 \
     && timeout 300 make install >> "$OUT/make.log" 2>&1 ); then
  BUILD="source-n9.1-lgpl build_sec=$(( $(date +%s) - B0 ))"
  FF="$PWD/ffmpeg-install/bin/ffmpeg"; FP="$PWD/ffmpeg-install/bin/ffprobe"
else
  BUILD="fallback-apt (build source loi/timeout, xem configure.log/make.log) build_sec=$(( $(date +%s) - B0 ))"
  echo "WARN: $BUILD"; tail -20 "$OUT/configure.log" 2>/dev/null; tail -20 "$OUT/make.log" 2>/dev/null
fi
echo "build=$BUILD"; "$FF" -version | head -3 | tee "$OUT/used-version.txt"
"$FF" -hide_banner -filters 2>/dev/null | grep -E ' (loudnorm|drawtext|hue|testsrc2) ' | tee "$OUT/filters.txt"
# Cong drawtext sau build: co thi dung, van thieu thi bo drawtext khoi chain
# (ghi ro o log + metric) nhung GIU build source, van video 60s + loudnorm that.
if "$FF" -hide_banner -filters 2>/dev/null | grep -qw drawtext; then
  DRAWTEXT=yes; echo "drawtext=co"
else
  DRAWTEXT=missing_no_drawtext
  echo "WARN drawtext VAN THIEU sau build ($BUILD) -> bo drawtext khoi filter chain, giu build nay"
fi
"$FF" -hide_banner -filters 2>/dev/null | grep -qw loudnorm || fail "thieu filter loudnorm"

# --- Video 60s bang filter: testsrc2 + hue xoay + drawtext gio (neu co) + sine ---
FONT=$(fc-match -f '%{file}' DejaVuSans 2>/dev/null || echo /usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf)
VF="hue=h='t*30'"
if [ "$DRAWTEXT" = yes ] && [ -s "$FONT" ]; then
  VF="$VF,drawtext=fontfile=$FONT:text='FFmpeg n9.1 %{pts\\:hms}':fontsize=48:fontcolor=white:borderw=2:x=40:y=40"
elif [ "$DRAWTEXT" = yes ]; then
  DRAWTEXT=missing_font_no_drawtext
  echo "WARN khong thay font $FONT -> bo drawtext khoi filter chain"
fi
echo "vf=$VF"
R0=$(date +%s)
timeout 900 "$FF" -v error -y \
  -f lavfi -i "testsrc2=size=1280x720:rate=30:duration=60" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=60" \
  -vf "$VF" \
  -af "volume=0.25" -c:v mpeg4 -q:v 4 -pix_fmt yuv420p -c:a aac -shortest "$OUT/raw-60s.mp4" \
  || fail "tao video filter 60s loi"
# --- Loudnorm 2 pass: do truoc, ap measured, do lai ---
timeout 300 "$FF" -i "$OUT/raw-60s.mp4" -vn -af loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json -f null - \
  2> "$OUT/loudnorm-pass1.log" || fail "loudnorm pass1 loi"
sed -n '/^{/,$p' "$OUT/loudnorm-pass1.log" > "$OUT/loudnorm-pass1.json"; cat "$OUT/loudnorm-pass1.json"
MEAS=$(python3 - "$OUT/loudnorm-pass1.json" <<'PY'
import json, sys
t=open(sys.argv[1]).read(); m=json.JSONDecoder().raw_decode(t[t.index('{'):])[0]
print(":".join([f"measured_I={m['input_i']}", f"measured_TP={m['input_tp']}",
                f"measured_LRA={m['input_lra']}", f"measured_thresh={m['input_thresh']}",
                f"offset={m['target_offset']}", "linear=true"]))
PY
) || fail "parse loudnorm json loi"
timeout 900 "$FF" -v error -y -i "$OUT/raw-60s.mp4" -c:v copy \
  -af "loudnorm=I=-16:TP=-1.5:LRA=11:$MEAS" -c:a aac -ar 48000 "$OUT/ffmpeg-60s.mp4" \
  || fail "loudnorm pass2 loi"
RENDER_SEC=$(( $(date +%s) - R0 )); echo "render_sec=$RENDER_SEC"
timeout 300 "$FF" -i "$OUT/ffmpeg-60s.mp4" -vn -af loudnorm=I=-16:TP=-1.5:LRA=11:print_format=json -f null - \
  2> "$OUT/loudnorm-verify.log" || fail "loudnorm verify loi"
sed -n '/^{/,$p' "$OUT/loudnorm-verify.log" > "$OUT/loudnorm-verify.json"; cat "$OUT/loudnorm-verify.json"
"$FP" -v error -show_entries stream=codec_name,width,height,avg_frame_rate,sample_rate \
  -show_entries format=duration,size -of default=nw=1 "$OUT/ffmpeg-60s.mp4" | tee "$OUT/ffprobe.txt"
DUR=$("$FP" -v error -show_entries format=duration -of csv=p=0 "$OUT/ffmpeg-60s.mp4")
awk -v d="$DUR" 'BEGIN{exit !(d>=59 && d<=61)}' || fail "duration $DUR ngoai 59-61s"
for i in 1 2 3; do t=$(( i * 20 - 10 )); "$FF" -v error -y -ss "$t" -i "$OUT/ffmpeg-60s.mp4" -frames:v 1 "$OUT/frame$i.png" || fail "trich frame $i loi"; done
M=$(md5sum "$OUT/frame1.png" "$OUT/frame2.png" "$OUT/frame3.png" | awk '{print $1}' | sort -u | wc -l)
LUFS=$(python3 -c "import json;print(json.load(open('$OUT/loudnorm-verify.json'))['input_i'])")
METRIC="drawtext=$DRAWTEXT duration=${DUR}s distinct_frames=$M/3 loudness_after=${LUFS}LUFS(target-16) bytes=$(stat -c%s "$OUT/ffmpeg-60s.mp4")"
[ "$M" = 3 ] || fail "3 frame khong khac nhau"
awk -v l="$LUFS" 'BEGIN{exit !(l>=-18 && l<=-14)}' || fail "loudness $LUFS ngoai -18..-14 LUFS"
finish 0
