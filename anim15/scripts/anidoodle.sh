#!/usr/bin/env bash
# Test that (GitHub Actions ubuntu-latest): anidoodle v0.10.2 Apache-2.0.
# QUET skills/engine truoc (out/scan.txt), scaffold film 60s 1280x720 30fps theo README, render MP4.
# Backend mac dinh cua tools/render.mjs (playwright; repo con co remotion/hyperframes adapter).
# Neu 60s khong render duoc: render ban 15s lam bang chung toi da kha thi, result ghi FAIL phan 60s.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${ANIM15_LOGGED:-}" ]; then ANIM15_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="alexgreensh/anidoodle"; COMMIT="4c782c8 (tag v0.10.2, Apache-2.0)"; ERR=""; METRIC=""; RENDER_SEC=""
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nrender_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$COMMIT" "$st" "$(( $(date +%s) - T0 ))" "${RENDER_SEC:-na}" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
verify() { local f=$1 p=$2 info dur w h
  [ -s "$f" ] || return 1
  info=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,avg_frame_rate,nb_frames -show_entries format=duration -of default=nw=1 "$f") || return 1
  echo "$info" | tee "$OUT/ffprobe.txt"
  dur=$(echo "$info" | sed -n 's/duration=//p'); w=$(echo "$info" | sed -n 's/width=//p'); h=$(echo "$info" | sed -n 's/height=//p')
  METRIC="duration=${dur}s ${w}x${h} bytes=$(stat -c%s "$f")"
  awk -v d="$dur" 'BEGIN{exit !(d>=59 && d<=61)}' || return 2
  local i t; for i in 1 2 3; do t=$(( i * 20 - 10 ))
    ffmpeg -v error -y -ss "$t" -i "$f" -frames:v 1 "$OUT/${p}-frame${i}.png" || return 3; done
  local m; m=$(md5sum "$OUT/${p}-frame1.png" "$OUT/${p}-frame2.png" "$OUT/${p}-frame3.png" | awk '{print $1}' | sort -u | wc -l)
  METRIC="$METRIC distinct_frames=$m/3"; [ "$m" = 3 ] || return 4
}
echo "== anidoodle $COMMIT node=$(node -v)"
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; } || fail "apt ffmpeg loi"
WORK="$PWD/work-anidoodle"; rm -rf "$WORK"; mkdir -p "$WORK"; cd "$WORK" || fail "cd work"
timeout 600 git clone -q --filter=blob:none --no-checkout https://github.com/alexgreensh/anidoodle.git repo || fail "clone loi"
timeout 600 git -C repo fetch -q --depth 1 origin 4c782c8 || fail "fetch commit 4c782c8 loi"
git -C repo checkout -q FETCH_HEAD || fail "checkout loi"
HEAD=$(git -C repo rev-parse HEAD); echo "HEAD=$HEAD"
case "$HEAD" in 4c782c8*) ;; *) fail "HEAD $HEAD khong khop 4c782c8";; esac

echo "== SCAN skills/engine truoc khi cai/chay (chi grep, khong chay code repo)"
{ echo "scan repo=$REPO commit=$HEAD date=$(date -u +%FT%TZ)"
  for pat in 'telemetry|analytics|posthog|sentry' '"postinstall"|"preinstall"|"prepare"' 'eval\(|new Function' 'curl |wget ' 'fetch\(|https?://' 'child_process|execSync|spawn\('; do
    echo; echo "--- pattern: $pat"
    grep -RInEI --exclude-dir=.git --exclude='*.md' --exclude='*.json' -e "$pat" repo/skills repo/engine 2>/dev/null | head -n 120
    echo "count=$(grep -RInEI --exclude-dir=.git --exclude='*.md' -e "$pat" repo/skills 2>/dev/null | wc -l)"
  done
  echo; echo "--- package.json (scripts+deps) trong repo:"
  find repo -name package.json -not -path '*/node_modules/*' | head -20 | while read -r p; do echo "== $p"; cat "$p"; done
} > "$OUT/scan.txt" 2>&1
wc -l "$OUT/scan.txt"; grep -E '^---|^count=|postinstall' "$OUT/scan.txt" | head -40
# Chi dung cung neu co postinstall la trong engine package (npm install se chay no)
if grep -q '"postinstall"' repo/skills/anidoodle/engine/package.json 2>/dev/null; then
  fail "engine package.json co postinstall - xem out/scan.txt, can Sếp duyet truoc khi npm install"; fi

build_and_render() { # $1=duration $2=out.mp4 $3=timeout_render
  local dur=$1 out=$2 tmo=$3 dir="$WORK/art$1"
  rm -rf "$dir"
  timeout 300 node repo/skills/anidoodle/engine/tools/scaffold.mjs "$dir" --film intro --size 1280x720 --duration "$dur" --fps 30 || return 1
  ( cd "$dir" && timeout 900 npm install --no-audit --no-fund && timeout 900 npx playwright-core install --with-deps chromium ) || return 2
  local r0; r0=$(date +%s)
  ( cd "$dir" && timeout "$tmo" node tools/render.mjs intro --out "$out" ) || return 3
  RENDER_SEC=$(( $(date +%s) - r0 )); echo "render_sec(duration=${dur}s)=$RENDER_SEC"
}
# README: scaffold --film intro --duration 60 ; cd art && npm install && npx playwright-core install chromium
#         node tools/render.mjs intro --out out/intro.mp4
if build_and_render 60 "$OUT/anidoodle-60s.mp4" 2700; then
  if verify "$OUT/anidoodle-60s.mp4" anidoodle; then finish 0; fi
  ERR="render 60s xong nhung verify fail (metric: $METRIC)"
else
  ERR="render 60s loi/timeout 2700s (xem log)"
fi
echo "WARN: $ERR -- thu ban 15s lam bang chung toi da kha thi"
if build_and_render 15 "$OUT/anidoodle-max.mp4" 1200 && [ -s "$OUT/anidoodle-max.mp4" ]; then
  ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/anidoodle-max.mp4" > "$OUT/ffprobe-max.txt" 2>&1 || true
  METRIC="max_feasible=15s file=out/anidoodle-max.mp4 duration=$(cat "$OUT/ffprobe-max.txt") limit: 60s khong dat trong timeout/nguon luc runner"
else
  METRIC="max_feasible=none (15s cung loi) limit: xem log"
fi
fail "$ERR"
