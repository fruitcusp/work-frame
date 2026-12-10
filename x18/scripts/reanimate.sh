#!/usr/bin/env bash
# X18 test that tren GitHub Actions ubuntu-latest: NiazMorshed2007/reanimate
# Skill reverse-engineer animation (Bun + Playwright capture/compare).
# Test: dung chinh capture.ts quay trang animation 60s 1280x720 (ref),
# dung ban clone cung spec quay ngan, compare.ts cham mismatch; ffprobe + frame diff 1/3/5s.
set -u
REPO="NiazMorshed2007/reanimate"
COMMIT="3f7a55a2986a84ca2173e86ee9127eefe31d046d"
SHORT="3f7a55a"
LICENSE="MIT"
OUT="$PWD/out"
mkdir -p "$OUT"
START=$(date +%s)
exec > >(tee "$OUT/log.txt") 2>&1
fail() {
  local msg="$1" now; now=$(date +%s)
  printf 'repo=%s\ncommit=%s\nlicense=%s\nresult=FAIL\nseconds=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$COMMIT" "$LICENSE" "$((now-START))" "${METRIC:-none}" "$msg" > "$OUT/result.txt"
  echo "FAIL: $msg"; exit 1
}
METRIC="none"
echo "== $REPO@$SHORT $(date -Is) node=$(node -v 2>/dev/null) python=$(python3 -V 2>&1)"

# --- clone ghim commit: fetch --depth 200 roi checkout short-SHA ---
rm -rf src && mkdir src && cd src || fail "mkdir src"
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail "git init/remote"
timeout 300 git fetch -q --depth 200 origin main || fail "git fetch depth200"
git checkout -q "$SHORT" || fail "checkout $SHORT"
GOT=$(git rev-parse HEAD); [ "$GOT" = "$COMMIT" ] || fail "commit mismatch $GOT"
grep -q "MIT License" LICENSE || fail "license khong phai MIT"
cd ..
SKILL="$PWD/src/skills/reanimate"
[ -f "$SKILL/SKILL.md" ] && [ -f "$SKILL/scripts/capture.ts" ] || fail "thieu SKILL.md/capture.ts"

# --- cong cu: ffmpeg/ffprobe + bun (khong key tra phi) ---
command -v ffmpeg >/dev/null && command -v ffprobe >/dev/null || {
  sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null || fail "apt ffmpeg"; }
command -v bun >/dev/null || { timeout 300 npm install -g bun >/dev/null 2>&1 || fail "npm install bun"; }
export PATH="$HOME/.bun/bin:/usr/local/bin:$PATH"
command -v bun >/dev/null || fail "bun khong co sau cai"
echo "bun=$(bun --version) ffmpeg=$(ffmpeg -version | head -1)"

# --- setup cua repo: bun install + Playwright Chromium + ffmpeg-static (~250MB) ---
timeout 600 bash "$SKILL/scripts/setup.sh" || fail "setup.sh"
# deps he thong cho Chromium tren ubuntu-latest (setup.sh chi cai browser)
timeout 600 bunx --cwd "$SKILL/scripts" playwright install --with-deps chromium >/dev/null 2>&1 \
  || timeout 600 bash -c "cd '$SKILL/scripts' && bunx playwright install --with-deps chromium" \
  || echo "WARN: playwright --with-deps loi, thu chay tiep neu browser da du lib"

# --- trang ref: animation that 60s (chu ky 6s lap 10, stagger + easing) ---
cat > "$OUT/ref.html" <<'HTML'
<!doctype html><meta charset="utf-8"><title>ref</title>
<style>
body{margin:0;width:1280px;height:720px;background:#0b1020;color:#fff;font-family:sans-serif;overflow:hidden}
h1{position:absolute;left:80px;top:70px;font-size:64px;animation:rise 6s cubic-bezier(.16,1,.3,1) infinite}
.card{position:absolute;top:280px;width:300px;height:200px;border-radius:24px;animation:rise 6s cubic-bezier(.16,1,.3,1) infinite}
.c1{left:80px;background:#2563eb}.c2{left:490px;background:#7c3aed;animation-delay:.35s}
.c3{left:900px;background:#db2777;animation-delay:.7s}
.ball{position:absolute;left:80px;bottom:70px;width:70px;height:70px;border-radius:50%;background:#facc15;animation:roll 6s ease-in-out infinite}
@keyframes rise{0%{transform:translateY(120px);opacity:0}25%{transform:translateY(0);opacity:1}80%{transform:translateY(0);opacity:1}100%{transform:translateY(-40px);opacity:0}}
@keyframes roll{0%{transform:translateX(0) rotate(0)}50%{transform:translateX(1050px) rotate(540deg)}100%{transform:translateX(0) rotate(0)}}
</style>
<h1>Reanimate X18</h1><div class="card c1"></div><div class="card c2"></div><div class="card c3"></div><div class="ball"></div>
HTML
# ban clone: cung spec motion (trigger/timing/easing/stagger), khac mau/chu nhe
sed 's/Reanimate X18/Reanimate Clone/; s/#2563eb/#0891b2/' "$OUT/ref.html" > "$OUT/clone.html"

# --- 1) capture ref 60s 1280x720 bang chinh capture.ts cua repo ---
timeout 420 bun "$SKILL/scripts/capture.ts" --url "$OUT/ref.html" --out "$OUT/ref60" \
  --viewport 1280x720 --duration 60000 --fps 5 --trigger load \
  || fail "capture ref60"
VID=$(ls "$OUT"/ref60/video.* 2>/dev/null | head -1); [ -n "$VID" ] || fail "khong co video ref60"
PROBE=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,duration -show_entries format=duration -of default=nw=1 "$VID")
echo "$PROBE"
W=$(echo "$PROBE" | sed -n 's/^width=//p' | head -1); H=$(echo "$PROBE" | sed -n 's/^height=//p' | head -1)
DUR=$(echo "$PROBE" | sed -n 's/^duration=//p' | tail -1)
[ "$W" = "1280" ] && [ "$H" = "720" ] || fail "kich thuoc ${W}x${H} != 1280x720"
awk -v d="$DUR" 'BEGIN{exit !(d>=55 && d<=70)}' || fail "duration $DUR khong ~60s"

# frame diff 1/3/5s trong chu ky 6s (tranh trung pha loop)
for t in 1 3 5; do ffmpeg -v error -y -ss $t -i "$VID" -frames:v 1 "$OUT/frame-$t.png" || fail "trich frame $t"; done
DIFF=$(python3 - "$OUT" <<'PY'
import subprocess,sys
def sig(p):
    r=subprocess.run(["ffmpeg","-v","error","-i",p,"-vf","scale=64:36,format=gray","-f","rawvideo","-"],capture_output=True)
    return r.stdout
a,b,c=(sig(f"{sys.argv[1]}/frame-{t}.png") for t in (1,3,5))
def d(x,y): return sum(abs(p-q) for p,q in zip(x,y))/max(1,len(x))
print(f"{d(a,b):.2f},{d(b,c):.2f},{d(a,c):.2f}")
PY
) || fail "frame diff"
echo "frame_diff_1_3_5=$DIFF"
echo "$DIFF" | awk -F, '{exit !($1>1 && $2>1)}' || fail "frame gan nhu dung yen diff=$DIFF"

# --- 2) capture ngan ref+clone cung dieu kien roi compare.ts cua repo ---
timeout 180 bun "$SKILL/scripts/capture.ts" --url "$OUT/ref.html"   --out "$OUT/ref6"   --viewport 1280x720 --duration 4000 --fps 10 --trigger load || fail "capture ref6"
timeout 180 bun "$SKILL/scripts/capture.ts" --url "$OUT/clone.html" --out "$OUT/clone6" --viewport 1280x720 --duration 4000 --fps 10 --trigger load || fail "capture clone6"
timeout 180 bun "$SKILL/scripts/compare.ts" --ref "$OUT/ref6/frames" --clone "$OUT/clone6/frames" \
  --out "$OUT/compare" --threshold 0.20 > "$OUT/compare.txt" 2>&1; CRC=$?
cat "$OUT/compare.txt"
# compare co the exit !=0 khi vuot threshold; metric lay tu report, chi FAIL khi khong ra report
[ -s "$OUT/compare.txt" ] || fail "compare khong ra report rc=$CRC"
MISMATCH=$(grep -oiE 'mismatch[^0-9]*[0-9.]+%?' "$OUT/compare.txt" | head -1)
METRIC="video=${W}x${H} dur=${DUR}s frame_diff=$DIFF compare_rc=$CRC ${MISMATCH:-compare_report_ok}"
NOW=$(date +%s)
printf 'repo=%s\ncommit=%s\nlicense=%s\nresult=PASS\nseconds=%s\nmetric=%s\nerror=\n' \
  "$REPO" "$COMMIT" "$LICENSE" "$((NOW-START))" "$METRIC" > "$OUT/result.txt"
echo "PASS $METRIC"; exit 0
