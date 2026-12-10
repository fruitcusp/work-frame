#!/usr/bin/env bash
# Test that (GitHub Actions ubuntu-latest): papercraft v0.7.0 MIT (skill + template popup-3d three.js).
# three.js local thay CDN jsdelivr trong importmap. Serve local, playwright chromium mo template
# countryside co san, dung hook window.__papercraft (restart/step/steer - API capture cua harness,
# khong can thao tac UI), chup 60 frame moi giay 1 frame, ffmpeg ghep 60s 30fps 1280x720.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${ANIM15_LOGGED:-}" ]; then ANIM15_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="xikhar/papercraft"; COMMIT="30e9aaf (tag v0.7.0, MIT)"; ERR=""; METRIC=""; RENDER_SEC=""
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nrender_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$COMMIT" "$st" "$(( $(date +%s) - T0 ))" "${RENDER_SEC:-na}" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
verify() { local f=$1 p=$2 info dur w h
  [ -s "$f" ] || fail "khong co file $f"
  info=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,avg_frame_rate,nb_frames -show_entries format=duration -of default=nw=1 "$f")
  echo "$info" | tee "$OUT/ffprobe.txt"
  dur=$(echo "$info" | sed -n 's/duration=//p'); w=$(echo "$info" | sed -n 's/width=//p'); h=$(echo "$info" | sed -n 's/height=//p')
  METRIC="duration=${dur}s ${w}x${h} bytes=$(stat -c%s "$f")"
  awk -v d="$dur" 'BEGIN{exit !(d>=59 && d<=61)}' || fail "duration $dur ngoai 59-61s"
  [ "$w" = 1280 ] && [ "$h" = 720 ] || fail "size ${w}x${h} != 1280x720"
  local i t; for i in 1 2 3; do t=$(( i * 20 - 10 ))
    ffmpeg -v error -y -ss "$t" -i "$f" -frames:v 1 "$OUT/${p}-frame${i}.png" || fail "trich frame $i loi"; done
  local m diff; m=$(md5sum "$OUT/${p}-frame1.png" "$OUT/${p}-frame2.png" "$OUT/${p}-frame3.png" | awk '{print $1}' | sort -u | wc -l)
  diff=$(ffmpeg -v info -i "$OUT/${p}-frame1.png" -i "$OUT/${p}-frame3.png" -filter_complex "[0][1]blend=all_mode=difference,signalstats,metadata=print:key=lavfi.signalstats.YAVG" -frames:v 1 -f null - 2>&1 | sed -n 's/.*YAVG=//p' | head -1)
  METRIC="$METRIC distinct_frames=$m/3 frame_diff_YAVG=${diff:-na}"
  [ "$m" = 3 ] || fail "3 frame khong khac nhau (tinh?)"
  awk -v d="${diff:-0}" 'BEGIN{exit !(d>0.5)}' || fail "frame_diff YAVG=$diff qua nho"
}
echo "== papercraft $COMMIT node=$(node -v)"
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; } || fail "apt ffmpeg loi"
WORK="$PWD/work-papercraft"; rm -rf "$WORK"; mkdir -p "$WORK/frames"; cd "$WORK" || fail "cd work"
timeout 600 git clone -q --filter=blob:none --no-checkout https://github.com/xikhar/papercraft.git repo || fail "clone loi"
timeout 600 git -C repo fetch -q --depth 200 origin || fail "fetch commit 30e9aaf loi"
git -C repo checkout -q 30e9aaf || fail "checkout loi"
HEAD=$(git -C repo rev-parse HEAD); echo "HEAD=$HEAD"
case "$HEAD" in 30e9aaf*) ;; *) fail "HEAD $HEAD khong khop 30e9aaf";; esac
npm init -y >/dev/null
timeout 900 npm install --no-audit --no-fund three@0.187.0 playwright-core@1.63.0 || fail "npm install three/playwright-core loi"
timeout 900 npx playwright-core install --with-deps chromium || fail "playwright install chromium loi"
# three.js local thay CDN: sua importmap trong ban clone tren runner (khong sua repo goc)
IDX="repo/skills/papercraft/assets/templates/popup-3d/index.html"
[ -f "$IDX" ] || fail "khong thay $IDX"
grep -o 'https://cdn[^"]*' "$IDX" || echo "WARN: khong thay CDN three trong index.html"
sed -i 's|https://cdn.jsdelivr.net/npm/three@0.187.0/build/three.module.js|/node_modules/three/build/three.module.js|' "$IDX"
grep -o '"three": *"[^"]*"' "$IDX"
# Serve WORK root: /repo/skills/papercraft/assets/templates/popup-3d/ + /node_modules/three/...
# importmap "papercraft/": "../../" -> .../assets/ (chua lib/, examples/) dung nhu README.
timeout 3000 python3 -m http.server 8767 --bind 127.0.0.1 >/dev/null 2>&1 &
SRV=$!; trap 'kill $SRV 2>/dev/null' EXIT
sleep 2; curl -sf -o /dev/null "http://127.0.0.1:8767/$IDX" || fail "serve local khong len"
cat > capture.mjs <<'EOF'
import {chromium} from 'playwright-core';
const browser = await chromium.launch({args:['--no-sandbox','--disable-dev-shm-usage','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
// run2 FAIL: screenshot 1280x720 timeout 30s tren swiftshader (scene 425 pieces).
// Ha viewport 640x360 + deviceScaleFactor 0.5 (screenshot thuc 320x180, renderer
// pixelRatio theo devicePixelRatio cung giam), ffmpeg upscale len 1280x720 o duoi.
const page = await browser.newPage({viewport:{width:640,height:360}, deviceScaleFactor:0.5});
page.setDefaultTimeout(180000); page.setDefaultNavigationTimeout(180000);
const errors=[]; page.on('pageerror',e=>errors.push(String(e))); page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
await page.goto('http://127.0.0.1:8767/repo/skills/papercraft/assets/templates/popup-3d/index.html?capture&size=640x360',
  {waitUntil:'load', timeout:180000});
await page.waitForFunction(()=>window.__papercraft && window.__papercraft.ready===true, null, {timeout:300000});
console.log('pieces=', await page.evaluate(()=>window.__papercraft.pieces), 'buildMs=', await page.evaluate(()=>window.__papercraft.buildMs),
  'devicePixelRatio=', await page.evaluate(()=>window.devicePixelRatio),
  'canvas=', await page.evaluate(()=>{const c=document.querySelector('canvas');
    return c?`${c.width}x${c.height} css=${c.clientWidth}x${c.clientHeight}`:'none';}),
  'inner=', await page.evaluate(()=>`${innerWidth}x${innerHeight}`));
await page.evaluate(()=>window.__papercraft.restart());
const dirs=[[1,0],[0,-1],[-1,0],[0,1],[1,-1],[-1,1]];
const capT0 = Date.now();
for (let i=0;i<60;i++){
  const fT0 = Date.now();
  if (i%10===0) await page.evaluate(d=>window.__papercraft.steer(d[0],d[1]), dirs[(i/10)%dirs.length]);
  const t = await page.evaluate(()=>window.__papercraft.step(1,30)); // tien dung 1s tren fixed clock, render
  const stepMs = Date.now()-fT0;
  await page.screenshot({path:`frames/f${String(i).padStart(3,'0')}.png`, timeout:180000});
  console.log('frame',i,'/59 t=',t,'stepMs=',stepMs,'shotMs=',Date.now()-fT0-stepMs,
    'elapsed_s=',Math.round((Date.now()-capT0)/1000));
}
await browser.close();
if (errors.length){ console.error('PAGE ERRORS:', errors.join(' | ')); process.exit(2); }
console.log('captured 60 frames');
EOF
R0=$(date +%s)
timeout 2400 node capture.mjs || fail "capture 60 frame loi/timeout (build scene nang tren swiftshader?)"
kill $SRV 2>/dev/null; trap - EXIT
timeout 600 ffmpeg -v error -y -framerate 1 -i frames/f%03d.png -vf "scale=1280:720,fps=30,format=yuv420p" -t 60 -c:v libx264 -preset medium -crf 18 -r 30 "$OUT/papercraft-60s.mp4" || fail "ffmpeg ghep loi"
RENDER_SEC=$(( $(date +%s) - R0 )); echo "render_sec=$RENDER_SEC (capture60+ffmpeg, moi frame giu 1s)"
verify "$OUT/papercraft-60s.mp4" papercraft
METRIC="$METRIC frames_captured=60 step=1s/frame hook=__papercraft.steer+step scene=templates/popup-3d(countryside)"
finish 0
