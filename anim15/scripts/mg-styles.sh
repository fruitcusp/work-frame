#!/usr/bin/env bash
# Test that (GitHub Actions ubuntu-latest): mg-styles-15 MIT, demo 01-flat-vector (10s goc).
# Sparse clone (repo ~575MB, 420MB video - KHONG keo het), render that bang harness/render.mjs
# (puppeteer-core + Chrome, window.renderAt(t)), do rieng demo goc, loop/concat du 60s 1280x720 30fps.
# Luu y: bang README danh so style 01 = demos/05-cel-boil; script nay chon thu muc demo 01-flat-vector
# (vi du render chuan trong README).
# ROOT CAUSE run2 (NetworkError + cho 300s): demo index.html top-level
#   await Promise.all([document.fonts.load("700 ... 'Fredoka'"),
#                      document.fonts.load("700 ... 'Resource Han Rounded'")])
# qua /assets/fonts/fonts.css, nhung FILE FONT khong co trong repo (assets/fonts/README:
# Fredoka -> assets/fonts/latin/fredoka/Fredoka-VF.ttf,
# Resource Han Rounded -> assets/fonts/cjk/resourcehanrounded/ResourceHanRoundedCN-{Bold,Heavy}.ttf).
# Thieu file -> fonts.load() reject NetworkError -> module chet truoc window.renderAt/__ready
# -> harness waitForFunction cho du 300000ms. Khong phai CDN, khong phai sparse thieu thu muc
# (assets/harness/demo da co; cues.json nam trong demo). Fix: the font he thong vao dung
# duong dan fonts.css tro toi (DejaVu Sans Bold -> Fredoka, Noto Sans CJK Bold -> Resource Han
# Rounded; ghi ro font_substitution vao metric), probe __ready 60s truoc harness (fail nhanh
# kem URL loi), neu ban copy-file khong load duoc thi ghi lai fonts.css bang @font-face local()
# roi probe lai. Demo/harness code goc khong sua.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${ANIM15_LOGGED:-}" ]; then ANIM15_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="Vincentwei1021/mg-styles-15"; COMMIT="16afcb7 (MIT)"; ERR=""; METRIC=""; RENDER_SEC=""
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
  METRIC="$METRIC final_duration=${dur}s ${w}x${h} bytes=$(stat -c%s "$f")"
  awk -v d="$dur" 'BEGIN{exit !(d>=59 && d<=61)}' || fail "duration $dur ngoai 59-61s"
  [ "$w" = 1280 ] && [ "$h" = 720 ] || fail "size ${w}x${h} != 1280x720"
  local i t; for i in 1 2 3; do t=$(( i * 20 - 10 ))
    ffmpeg -v error -y -ss "$t" -i "$f" -frames:v 1 "$OUT/${p}-frame${i}.png" || fail "trich frame $i loi"; done
  local m; m=$(md5sum "$OUT/${p}-frame1.png" "$OUT/${p}-frame2.png" "$OUT/${p}-frame3.png" | awk '{print $1}' | sort -u | wc -l)
  METRIC="$METRIC distinct_frames=$m/3"; [ "$m" = 3 ] || fail "3 frame khong khac nhau (tinh?)"
}
echo "== mg-styles $COMMIT node=$(node -v)"
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; } || fail "apt ffmpeg loi"
WORK="$PWD/work-mg-styles"; rm -rf "$WORK"; mkdir -p "$WORK"; cd "$WORK" || fail "cd work"
timeout 900 git clone -q --filter=blob:none --no-checkout https://github.com/Vincentwei1021/mg-styles-15.git repo || fail "clone loi"
timeout 900 git -C repo fetch -q --depth 200 origin || fail "fetch commit 16afcb7 loi"
git -C repo sparse-checkout init --cone || fail "sparse init loi"
git -C repo sparse-checkout set demos/01-flat-vector harness assets || fail "sparse set loi"
git -C repo checkout -q 16afcb7 || fail "checkout loi"
HEAD=$(git -C repo rev-parse HEAD); echo "HEAD=$HEAD sparse_size=$(du -sh repo | cut -f1)"
case "$HEAD" in 16afcb7*) ;; *) fail "HEAD $HEAD khong khop 16afcb7";; esac
cd repo || fail "cd repo"
# --- The font he thong vao dung duong dan thieu (xem ROOT CAUSE o dau file) ---
find_font() { find /usr/share/fonts -name "$1" 2>/dev/null | head -1; }
LATIN_FONT=$(find_font 'DejaVuSans-Bold.ttf'); CJK_FONT=$(find_font 'NotoSansCJK-Bold.ttc')
if [ -z "$LATIN_FONT" ] || [ -z "$CJK_FONT" ]; then
  timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq fonts-dejavu-core fonts-noto-cjk \
    || fail "apt cai font thay the loi"
  LATIN_FONT=$(find_font 'DejaVuSans-Bold.ttf'); CJK_FONT=$(find_font 'NotoSansCJK-Bold.ttc')
fi
[ -n "$LATIN_FONT" ] || fail "khong tim thay DejaVuSans-Bold.ttf sau apt"
[ -n "$CJK_FONT" ] || { echo "WARN: thieu NotoSansCJK-Bold.ttc, dung DejaVu cho CJK (chu Han se tofu)"; CJK_FONT="$LATIN_FONT"; }
mkdir -p assets/fonts/latin/fredoka assets/fonts/cjk/resourcehanrounded
cp "$LATIN_FONT" assets/fonts/latin/fredoka/Fredoka-VF.ttf || fail "copy font Fredoka thay the loi"
cp "$CJK_FONT" assets/fonts/cjk/resourcehanrounded/ResourceHanRoundedCN-Bold.ttf || fail "copy font CJK Bold thay the loi"
cp "$CJK_FONT" assets/fonts/cjk/resourcehanrounded/ResourceHanRoundedCN-Heavy.ttf || fail "copy font CJK Heavy thay the loi"
echo "font_substitution: Fredoka<-$LATIN_FONT ResourceHanRounded<-$CJK_FONT (font goc khong co trong repo)"
ls -l assets/fonts/latin/fredoka/Fredoka-VF.ttf assets/fonts/cjk/resourcehanrounded/
timeout 900 npm install --no-audit --no-fund --ignore-scripts || fail "npm install loi (deps: puppeteer-core/d3/three/...)"
# Chrome cho puppeteer-core: uu tien Chrome san tren runner, khong co thi tai chromium qua playwright-core
CHROME=$(command -v google-chrome || command -v google-chrome-stable || command -v chromium-browser || command -v chromium || true)
if [ -z "$CHROME" ]; then
  timeout 900 npm install --no-save --no-audit --no-fund playwright-core@1.63.0 || fail "cai playwright-core loi"
  timeout 900 npx playwright-core install --with-deps chromium || fail "tai chromium loi"
  CHROME=$(node -e "import('playwright-core').then(m=>console.log(m.chromium.executablePath()))")
fi
echo "MG_CHROME=$CHROME"; "$CHROME" --version || true
export MG_CHROME="$CHROME"
export MG_GPU_ARGS="--use-angle=swiftshader --enable-unsafe-swiftshader --no-sandbox --disable-dev-shm-usage"
# --- Probe nhanh 60s: demo phai dat window.__ready + renderAt, log moi request loi.
# Tranh harness cho mu 300s nhu run2; probe fail thi thu fonts.css local() roi probe lai. ---
cat > mg-probe.mjs <<'EOF'
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
import puppeteer from 'puppeteer-core';
const root = process.cwd();
const MIME = {'.html':'text/html','.js':'text/javascript','.mjs':'text/javascript','.json':'application/json','.css':'text/css','.ttf':'font/ttf','.ttc':'font/collection','.png':'image/png','.jpg':'image/jpeg','.svg':'image/svg+xml'};
const server = http.createServer((req, res) => {
  let p = decodeURIComponent(new URL(req.url, 'http://127.0.0.1').pathname);
  if (p.endsWith('/')) p += 'index.html';
  const file = path.join(root, p);
  if (!file.startsWith(root) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    console.log('[probe 404]', p); res.writeHead(404); return res.end('not found');
  }
  res.writeHead(200, {'content-type': MIME[path.extname(file)] || 'application/octet-stream'});
  fs.createReadStream(file).pipe(res);
});
await new Promise(r => server.listen(0, '127.0.0.1', r));
const port = server.address().port;
let browser;
try {
  browser = await puppeteer.launch({executablePath: process.env.MG_CHROME, headless: true,
    args: (process.env.MG_GPU_ARGS || '').split(/\s+/).filter(Boolean)});
  const page = await browser.newPage();
  page.on('pageerror', e => console.log('[probe pageerror]', String(e)));
  page.on('requestfailed', r => console.log('[probe requestfailed]', r.url(), r.failure()?.errorText));
  page.on('response', r => { if (r.status() >= 400) console.log('[probe http', r.status() + ']', r.url()); });
  await page.goto(`http://127.0.0.1:${port}/demos/01-flat-vector/`, {waitUntil: 'domcontentloaded', timeout: 60000});
  await page.waitForFunction(() => window.__ready === true && typeof window.renderAt === 'function',
    {timeout: 60000, polling: 250});
  console.log('[probe OK] __ready=true renderAt=function DEMO=' +
    await page.evaluate(() => JSON.stringify(window.DEMO || {})));
} finally { if (browser) await browser.close().catch(() => {}); server.close(); }
EOF
if ! timeout 120 node mg-probe.mjs; then
  echo "WARN: probe lan 1 fail (font copy-file co the bi format() hint/TTC chan) -> ghi fonts.css local() + probe lai"
  cat > assets/fonts/fonts.css <<'EOF'
/* Test-only substitution: upstream font files are not in the repo (see script header). */
@font-face { font-family: 'Fredoka'; font-weight: 100 900; src: local('DejaVu Sans Bold'), local('DejaVu Sans'); }
@font-face { font-family: 'Resource Han Rounded'; font-weight: 100 900;
  src: local('Noto Sans CJK SC Bold'), local('Noto Sans CJK SC'), local('Noto Sans CJK JP Bold'), local('DejaVu Sans Bold'); }
EOF
  timeout 120 node mg-probe.mjs || fail "probe __ready fail ca 2 cach font (xem [probe ...] o tren)"
fi
rm -f mg-probe.mjs
R0=$(date +%s)
# --noaudio: bo audio.py (can python deps + samples); chi test hinh. --w/--h co the bi window.DEMO ghi de.
timeout 1200 node harness/render.mjs demos/01-flat-vector --noaudio --w 1280 --h 720 --fps 30 --workers 1 --out "$OUT/mg-demo-original.mp4" || fail "harness/render.mjs loi/timeout 1200s"
RENDER_SEC=$(( $(date +%s) - R0 )); echo "render_sec(demo goc)=$RENDER_SEC"
[ -s "$OUT/mg-demo-original.mp4" ] || fail "khong co demo goc"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/mg-demo-original.mp4")
echo "demo_original_duration=${DUR}s"; ffprobe -v error -select_streams v:0 -show_entries stream=width,height,avg_frame_rate -of default=nw=1 "$OUT/mg-demo-original.mp4"
LOOPS=$(awk -v d="$DUR" 'BEGIN{ n=int(60/d); if (n*d<60) n++; print n-1 }')
METRIC="demo=01-flat-vector demo_duration=${DUR}s loops=$LOOPS (stream_loop, cat dung 60s) audio=none(--noaudio) font_substitution=Fredoka:DejaVuSansBold,ResourceHanRounded:NotoSansCJK"
timeout 600 ffmpeg -v error -y -stream_loop "$LOOPS" -i "$OUT/mg-demo-original.mp4" -t 60 \
  -vf "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,fps=30,format=yuv420p" \
  -c:v libx264 -preset medium -crf 18 -r 30 -an "$OUT/mg-styles-60s.mp4" || fail "ffmpeg loop 60s loi"
verify "$OUT/mg-styles-60s.mp4" mg-styles
finish 0
