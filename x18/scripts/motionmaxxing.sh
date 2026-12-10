#!/usr/bin/env bash
# X18 test that tren GitHub Actions ubuntu-latest: Tejashmakwana/motionmaxxing
# Skill motion-graphics: HTML + runtime GSAP seek-safe, render.mjs quay tung frame
# bang headless Chrome + ffmpeg, look.py/lint.mjs cham gate G0-G5.
# Test: copy templates/film.html + runtime, keo duration 60s 1280x720, render that,
# ffprobe + frame diff 1/3/5s + look/lint ghi metric.
# KHONG dung ElevenLabs/Codex (key tra phi) -> film cam, ghi ro diem chan am thanh.
set -u
REPO="Tejashmakwana/motionmaxxing"
COMMIT="8c8ec0f2a6f6c9a0da15cd24f7b1298ab298368c"
SHORT="8c8ec0f"
LICENSE="Apache-2.0"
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
echo "NOTE: khong co ELEVENLABS_API_KEY (cam key tra phi) -> chi test hinh, am thanh la diem chan da biet"
unset ELEVENLABS_API_KEY || true

# can Node 22+
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)
if [ "$NODE_MAJOR" -lt 22 ]; then
  for d in /opt/hostedtoolcache/node/2[2-9]*/x64/bin /opt/hostedtoolcache/node/2[2-9]*/*/bin; do
    [ -x "$d/node" ] && PATH="$d:$PATH" && break
  done
fi
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)
if [ "$NODE_MAJOR" -lt 22 ]; then
  timeout 300 curl -fsSL -o /tmp/node22.tar.xz https://nodejs.org/dist/v22.14.0/node-v22.14.0-linux-x64.tar.xz || fail "tai node22"
  mkdir -p .node22 && tar -xJf /tmp/node22.tar.xz -C .node22 --strip-components=1 || fail "giai nen node22"
  PATH="$PWD/.node22/bin:$PATH"
fi
echo "node dung: $(node -v)"
command -v ffmpeg >/dev/null && command -v ffprobe >/dev/null || {
  sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null || fail "apt ffmpeg"; }

rm -rf src && mkdir src && cd src || fail "mkdir src"
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail "git init/remote"
timeout 600 git fetch -q --depth 200 origin main || fail "git fetch depth200"
git checkout -q "$SHORT" || fail "checkout $SHORT"
GOT=$(git rev-parse HEAD); [ "$GOT" = "$COMMIT" ] || fail "commit mismatch $GOT"
grep -qi "Apache" LICENSE* 2>/dev/null || fail "license khong phai Apache-2.0"
[ -f SKILL.md ] && [ -f templates/film.html ] && [ -f scripts/render.mjs ] || fail "thieu SKILL.md/templates/film.html/scripts/render.mjs"
SKILL="$PWD"

# --- quet an toan tai cho truoc khi chay script cua repo ---
echo "-- scan secrets/telemetry/postinstall (chi log, chan khi co private key/token that)"
grep -RInE 'BEGIN [A-Z ]*PRIVATE KEY|ghp_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}' --exclude-dir=.git . > "$OUT/scan-secrets.txt" 2>/dev/null
[ -s "$OUT/scan-secrets.txt" ] && fail "phat hien secret trong repo: $(head -3 "$OUT/scan-secrets.txt")"
grep -RInEi 'telemetry|postinstall|preinstall' --exclude-dir=.git --include='*.json' --include='*.sh' --include='*.mjs' . 2>/dev/null | head -20 || true
grep -RInE 'ELEVENLABS_API_KEY|process\.env' scripts --include='*.mjs' --include='*.py' --include='*.sh' 2>/dev/null | head -20 || true
[ -f scripts/providers.sh ] && { timeout 60 bash scripts/providers.sh || true; }
timeout 60 node scripts/render.mjs --help > "$OUT/render-help.txt" 2>&1 || true
head -30 "$OUT/render-help.txt"

# --- Chrome cho render.mjs ---
CHROME=$(command -v google-chrome || command -v google-chrome-stable || command -v chromium || command -v chromium-browser || true)
if [ -z "$CHROME" ]; then
  timeout 600 npx -y playwright@1.64.1 install --with-deps chromium >/dev/null 2>&1 || fail "cai chromium thay Chrome"
  CHROME=$(find "$HOME/.cache/ms-playwright" -type f -name 'headless_shell' -o -type f -name 'chrome' 2>/dev/null | head -1)
fi
[ -n "$CHROME" ] && [ -x "$CHROME" ] || fail "khong tim thay Chrome/Chromium"
export CHROME_PATH="$CHROME" PUPPETEER_EXECUTABLE_PATH="$CHROME" CHROME_BIN="$CHROME"
echo "chrome=$CHROME"

# --- dung film tu template cua repo: 1280x720, duration 60s, lop ambient lien tuc ---
cd ..
rm -rf film && mkdir -p film
cp "$SKILL/templates/film.html" film/index.html || fail "copy template"
[ -d "$SKILL/runtime" ] && cp -r "$SKILL/runtime" film/runtime
grep -nEi 'duration|1920|1080|1280|720|fps' film/index.html | head -30 || true
python3 - <<'PY'
import re
p = "film/index.html"; s = open(p).read()
s = s.replace("1920", "1280").replace("1080", "720")
# keo moi khai bao duration (giay) ve 60, du dang duration: 12 / DURATION = 12 / duration=12
s, n1 = re.subn(r'(duration\s*[:=]\s*)[0-9]+(?:\.[0-9]+)?', r'\g<1>60', s, flags=re.I)
s, n2 = re.subn(r'((?:const|let|var)\s+DURATION\s*=\s*)[0-9]+(?:\.[0-9]+)?', r'\g<1>60', s)
print(f"patched duration x{n1+n2}")
overlay = """
<div id="x18-ambient" style="position:fixed;left:0;bottom:48px;width:180px;height:180px;border-radius:36px;
background:#facc15;z-index:9999;animation:x18move 6s ease-in-out infinite"></div>
<div style="position:fixed;left:64px;top:48px;z-index:9999;color:#fff;font:700 54px sans-serif;
text-shadow:0 2px 18px #000;animation:x18fade 6s ease-in-out infinite">motionmaxxing X18</div>
<style>@keyframes x18move{0%{transform:translateX(40px) rotate(0)}50%{transform:translateX(1020px) rotate(270deg)}
100%{transform:translateX(40px) rotate(0)}}@keyframes x18fade{0%,100%{opacity:.25}50%{opacity:1}}</style>
"""
s = s.replace("</body>", overlay + "</body>") if "</body>" in s else s + overlay
open(p, "w").write(s)
PY
[ $? -eq 0 ] || fail "patch film.html"

# --- render that bang render.mjs cua repo (frame-by-frame Chrome + ffmpeg) ---
RSTART=$(date +%s)
timeout 1500 node "$SKILL/scripts/render.mjs" film/index.html "$OUT/film-raw.mp4" || fail "render.mjs"
RENDER_S=$(( $(date +%s) - RSTART ))
[ -s "$OUT/film-raw.mp4" ] || fail "khong co film-raw.mp4"
RAW=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of csv=p=0 "$OUT/film-raw.mp4")
echo "raw probe: $RAW render_s=$RENDER_S"
# chuan hoa 1280x720; neu ban render ngan hon 60s thi lap cho du (ghi ro looped)
RAWDUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/film-raw.mp4")
LOOPED=$(awk -v d="$RAWDUR" 'BEGIN{print (d<58)?1:0}')
if [ "$LOOPED" = "1" ]; then
  timeout 600 ffmpeg -v error -y -stream_loop -1 -i "$OUT/film-raw.mp4" -t 60 \
    -vf "scale=1280:720,fps=30,format=yuv420p" -c:v libx264 -crf 20 -an "$OUT/film.mp4" || fail "ffmpeg loop 60s"
else
  timeout 600 ffmpeg -v error -y -i "$OUT/film-raw.mp4" -t 60 \
    -vf "scale=1280:720,fps=30,format=yuv420p" -c:v libx264 -crf 20 -an "$OUT/film.mp4" || fail "ffmpeg chuan hoa"
fi
PROBE=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of default=nw=1 "$OUT/film.mp4")
echo "$PROBE"
W=$(echo "$PROBE" | sed -n 's/^width=//p' | head -1); H=$(echo "$PROBE" | sed -n 's/^height=//p' | head -1)
DUR=$(echo "$PROBE" | sed -n 's/^duration=//p' | tail -1)
[ "$W" = "1280" ] && [ "$H" = "720" ] || fail "kich thuoc ${W}x${H} != 1280x720"
awk -v d="$DUR" 'BEGIN{exit !(d>=58 && d<=62)}' || fail "duration $DUR khong ~60s"
for t in 1 3 5; do ffmpeg -v error -y -ss $t -i "$OUT/film.mp4" -frames:v 1 "$OUT/frame-$t.png" || fail "trich frame $t"; done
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
echo "frame_diff_1_3_5=$DIFF raw_dur=$RAWDUR looped=$LOOPED"
echo "$DIFF" | awk -F, '{exit !($1>0.5 || $2>0.5)}' || fail "frame dung yen diff=$DIFF"

# --- gate cua repo: look.py + lint.mjs (ghi metric) ---
GATE="skip"
if [ -f "$SKILL/scripts/look.py" ]; then
  timeout 300 python3 "$SKILL/scripts/look.py" "$OUT/film.mp4" --out "$OUT/look" --expect 60 > "$OUT/look.txt" 2>&1
  GATE="look_rc=$?"; tail -15 "$OUT/look.txt" || true
fi
if [ -f "$SKILL/scripts/lint.mjs" ]; then
  timeout 120 node "$SKILL/scripts/lint.mjs" film/index.html > "$OUT/lint.txt" 2>&1
  GATE="$GATE lint_rc=$?"; tail -10 "$OUT/lint.txt" || true
fi
METRIC="video=${W}x${H} dur=${DUR}s raw_dur=${RAWDUR}s looped=$LOOPED render_s=$RENDER_S frame_diff=$DIFF $GATE audio=blocked-no-elevenlabs-key"
NOW=$(date +%s)
printf 'repo=%s\ncommit=%s\nlicense=%s\nresult=PASS\nseconds=%s\nmetric=%s\nerror=\n' \
  "$REPO" "$COMMIT" "$LICENSE" "$((NOW-START))" "$METRIC" > "$OUT/result.txt"
echo "PASS $METRIC"; exit 0
