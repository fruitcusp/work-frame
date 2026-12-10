#!/usr/bin/env bash
# X18 test that (GitHub Actions ubuntu-latest): storytold/effectcraft
# Pin: HEAD 92b60146a0c2fc2cf2110975a1e831242121f78f (release tag v0.26.0=c9339144, nightly tags exist)
# License: MIT OR Apache-2.0 (Cargo.toml workspace.package + README); brand assets separate.
# README: Rust 1.95+, alpha, no telemetry/no network unless asked, pure-Rust codecs (no FFmpeg).
#   cargo run --release -p effectcraft-cli -- render --out intro.mp4   # render demo headless
# Canh bao: alpha, breadth> maturity; build Rust release lon, co the lau/het RAM tren runner.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${X18_LOGGED:-}" ]; then X18_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="storytold/effectcraft"; SHA="92b60146a0c2fc2cf2110975a1e831242121f78f"; SHORT="92b6014"
ERR=""; METRIC=""; RENDER_SEC="na"
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nrender_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$SHORT" "$st" "$(( $(date +%s) - T0 ))" "$RENDER_SEC" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
clone_pin() { rm -rf "$2"; mkdir -p "$2"; git -C "$2" init -q
  git -C "$2" remote add origin "https://github.com/$1.git"
  timeout 900 git -C "$2" fetch -q --depth 200 origin "$SHA" || return 1
  git -C "$2" checkout -q "$SHORT" || return 1
  echo "clone $1 head=$(git -C "$2" rev-parse HEAD)"; }
scan_repo() { { echo "files=$(git -C "$1" ls-files | wc -l)"; du -sh "$1"
  git -C "$1" ls-files | grep -iE '(^|/)(license|licence|copying|attribution)' | head
  for pat in 'postinstall' 'curl[^|]*\| *(ba)?sh' 'wget[^|]*\| *(ba)?sh' 'telemetry|posthog|sentry|analytics' 'build\.rs'; do
    echo "== grep $pat"; git -C "$1" grep -I -i -l -E "$pat" -- . 2>/dev/null | head -15; done
  } > "$OUT/scan.txt" 2>&1; head -60 "$OUT/scan.txt"; }

echo "== effectcraft $SHORT"
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg pkg-config libssl-dev; } || fail "apt ffmpeg loi"
SRC="$PWD/src-effectcraft"; clone_pin "$REPO" "$SRC" || fail "clone/fetch depth200 loi"
scan_repo "$SRC"
grep -q 'license = "MIT OR Apache-2.0"' "$SRC/Cargo.toml" || echo "WARN: license line khac ky vong"
command -v cargo >/dev/null || fail "runner khong co cargo"
rustc --version; cargo --version
# Can Rust >=1.95 (edition 2024). Neu thieu, nang stable qua rustup (khong key).
RV=$(rustc --version | sed -E 's/rustc ([0-9]+\.[0-9]+).*/\1/')
awk -v v="$RV" 'BEGIN{split(v,a,"."); exit !(a[1]>1 || (a[1]==1 && a[2]>=95))}' || {
  echo "rust $RV < 1.95, rustup update stable"; timeout 900 rustup update stable || fail "rustup update loi"; rustc --version; }
cd "$SRC" || fail "cd src"
B0=$(date +%s)
timeout 3600 cargo build --release -p effectcraft-cli || fail "cargo build effectcraft-cli loi/timeout 3600s"
echo "build_sec=$(( $(date +%s) - B0 ))"
BIN="$SRC/target/release/effectcraft-cli"; [ -x "$BIN" ] || fail "khong co binary effectcraft-cli"
timeout 60 "$BIN" --help > "$OUT/cli-help.txt" 2>&1; head -40 "$OUT/cli-help.txt"
R0=$(date +%s)
timeout 1800 "$BIN" render --out "$OUT/demo.mp4" || fail "effectcraft-cli render demo loi/timeout 1800s"
RENDER_SEC=$(( $(date +%s) - R0 )); echo "render_sec=$RENDER_SEC"
[ -s "$OUT/demo.mp4" ] || fail "demo.mp4 rong/khong co"
ffprobe -v error -show_entries stream=codec_name,width,height,avg_frame_rate -show_entries format=duration,size \
  -of default=nw=1 "$OUT/demo.mp4" | tee "$OUT/ffprobe-demo.txt"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/demo.mp4")
METRIC="demo_duration=${DUR}s bytes=$(stat -c%s "$OUT/demo.mp4")"
# Muc tieu ~60s: demo ngan hon thi lap (stream_loop) bang ffmpeg thanh ban 60s, ghi ro la lap.
if awk -v d="$DUR" 'BEGIN{exit !(d>=59 && d<=61)}'; then cp "$OUT/demo.mp4" "$OUT/effectcraft-60s.mp4"; METRIC="$METRIC looped=no"
else timeout 600 ffmpeg -v error -y -stream_loop -1 -i "$OUT/demo.mp4" -t 60 -c:v libx264 -pix_fmt yuv420p -an "$OUT/effectcraft-60s.mp4" \
  || fail "ffmpeg lap demo thanh 60s loi"; METRIC="$METRIC looped=yes(demo<60s)"; fi
FD=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/effectcraft-60s.mp4")
awk -v d="$FD" 'BEGIN{exit !(d>=59 && d<=61)}' || fail "ban 60s duration=$FD ngoai 59-61"
for i in 1 2 3; do t=$(( i * 20 - 10 )); ffmpeg -v error -y -ss "$t" -i "$OUT/effectcraft-60s.mp4" -frames:v 1 "$OUT/frame$i.png" || fail "trich frame $i loi"; done
M=$(md5sum "$OUT/frame1.png" "$OUT/frame2.png" "$OUT/frame3.png" | awk '{print $1}' | sort -u | wc -l)
METRIC="$METRIC final_duration=${FD}s distinct_frames=$M/3"
[ "$M" -ge 2 ] || fail "frame khong doi (tinh/den?) distinct=$M"
finish 0
