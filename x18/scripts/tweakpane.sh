#!/usr/bin/env bash
# X18 test that: cocopon/tweakpane @50a18c3 (v4.0.5 monorepo, MIT)
# GitHub Actions ubuntu-latest. Build @tweakpane/core + tweakpane tu repo ghim,
# trang dieu khien tham so (slider/mau/checkbox/list/button/monitor) dieu khien canvas,
# Playwright tuong tac that (go so, click checkbox/button, doi list) chung minh UI song:
# params doi + readout DOM doi + screenshot truoc/sau khac nhau (ffmpeg diff).
set -u
OUT=$PWD/out; mkdir -p "$OUT"
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="cocopon/tweakpane"; COMMIT="50a18c3"; LICENSE="MIT"
START=$(date +%s); STATUS=FAIL; METRIC="none"; ERROR="none"
finish() {
  ec=$?; secs=$(( $(date +%s) - START ))
  [ "$STATUS" = PASS ] && ec=0
  [ "$STATUS" != PASS ] && [ "$ERROR" = none ] && ERROR="exit_$ec"
  printf 'repo=%s\ncommit=%s\nlicense=%s\nstatus=%s\nseconds=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$COMMIT" "$LICENSE" "$STATUS" "$secs" "$METRIC" "$ERROR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; sleep 1; exit "$ec"
}
trap finish EXIT
fail() { ERROR="$1"; echo "FAIL: $1"; exit 1; }
echo "== $REPO@$COMMIT $(date -u +%FT%TZ) =="; uname -a; node --version; npm --version

# --- clone ghim commit ---
rm -rf work; mkdir -p work/repo; cd work/repo || fail cd
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail git_init
timeout 300 git fetch -q --depth 200 origin || fail git_fetch
timeout 60 git checkout -q "$COMMIT" || fail "checkout_$COMMIT"
echo "checked out: $(git rev-parse HEAD)"
# --ignore-scripts: chan native build cua devDep canvas (khong can cho build lib)
timeout 900 npm ci --ignore-scripts --no-audit --no-fund || fail npm_ci
timeout 600 npm run setup:core || fail build_core
cd packages/tweakpane || fail cd_pkg
timeout 600 npm run main:build:dev || fail build_tweakpane
timeout 600 npm run main:build:prod || fail build_tweakpane_prod
# Run1 FAIL no_dist: rollup cua packages/tweakpane xuat bundle ESM vao
# docs/assets/tweakpane.js (dev) + docs/assets/tweakpane.min.js (prod),
# KHONG co dist/ trong repo (dist chi co trong goi npm da publish).
# Docs template cua repo import truc tiep assets/tweakpane.js dang module,
# nen dung dung file build do cho trang test. Van do dist/ lam du phong.
ls -la docs/assets/ dist/ 2>&1 || true
BUNDLE=""
for cand in docs/assets/tweakpane.min.js docs/assets/tweakpane.js \
            dist/tweakpane.min.js dist/tweakpane.js; do
  if [ -s "$cand" ]; then BUNDLE="$PWD/$cand"; break; fi
done
if [ -z "$BUNDLE" ]; then
  echo "khong tim thay bundle, cac file .js da build:"
  find . -path ./node_modules -prune -o -name '*.js' -size +10k -print 2>/dev/null | head -20
  fail no_bundle
fi
echo "bundle=$BUNDLE bytes=$(stat -c%s "$BUNDLE")"
grep -q 'Pane' "$BUNDLE" || fail bundle_no_pane_export
cd ../../.. || fail cd_back

timeout 600 sudo apt-get update -qq || fail apt_update
timeout 600 sudo apt-get install -y -qq ffmpeg > /dev/null || fail apt_install

mkdir -p work/app
cd work/app || fail cd_app
cat > package.json <<'JSON'
{"name":"x18-tweakpane-test","private":true,"type":"module"}
JSON
timeout 900 npm install --ignore-scripts --no-audit --no-fund playwright@1.49.1 || fail npm_app
timeout 900 npx playwright install --with-deps chromium || fail playwright_install
cp "$BUNDLE" ./tweakpane.js || fail cp_bundle
ls -la ./tweakpane.js

cat > index.html <<'HTML'
<!doctype html><meta charset="utf-8"><title>tweakpane x18</title>
<body style="margin:0;background:#111;color:#eee;font-family:sans-serif">
<div id="readout" style="padding:10px;font-size:18px">readout: init</div>
<canvas id="cv" width="640" height="400" style="display:block;background:#181c28"></canvas>
<div id="pane" style="position:absolute;top:10px;right:10px;width:300px"></div>
<script type="module">
import { Pane } from './tweakpane.js';
const params = { speed: 1, radius: 40, color: '#ff5533', spinning: true,
                 shape: 'circle', bursts: 0 };
window.__params = params;
const readout = document.getElementById('readout');
function show() {
  readout.textContent = 'readout: speed=' + params.speed + ' radius=' + params.radius
    + ' color=' + params.color + ' spinning=' + params.spinning
    + ' shape=' + params.shape + ' bursts=' + params.bursts;
}
const pane = new Pane({ container: document.getElementById('pane'), title: 'X18 controls' });
pane.addBinding(params, 'speed', { min: 0, max: 4, step: 0.1, label: 'Speed' })
  .on('change', show);
pane.addBinding(params, 'radius', { min: 10, max: 110, step: 1, label: 'Radius' })
  .on('change', show);
pane.addBinding(params, 'color', { label: 'Color' }).on('change', show);
pane.addBinding(params, 'spinning', { label: 'Spinning' }).on('change', show);
pane.addBinding(params, 'shape', { options: { Circle: 'circle', Square: 'square' },
  label: 'Shape' }).on('change', show);
pane.addButton({ title: 'Burst' }).on('click', () => { params.bursts++; show(); });
const fps = { value: 60 };
pane.addBinding(fps, 'value', { readonly: true, label: 'FPS monitor', interval: 200 });
show();
const ctx = document.getElementById('cv').getContext('2d');
let angle = 0, last = performance.now(), frames = 0, fpsT = last;
function draw(now) {
  const dt = (now - last) / 1000; last = now;
  if (params.spinning) angle += dt * params.speed * 1.6;
  frames++;
  if (now - fpsT > 500) { fps.value = Math.round(frames * 1000 / (now - fpsT));
    frames = 0; fpsT = now; }
  ctx.clearRect(0, 0, 640, 400);
  ctx.save(); ctx.translate(320, 200); ctx.rotate(angle);
  ctx.fillStyle = params.color;
  for (let i = 0; i < 6; i++) {
    ctx.save(); ctx.rotate(i * Math.PI / 3); ctx.translate(150, 0);
    if (params.shape === 'circle') {
      ctx.beginPath(); ctx.arc(0, 0, params.radius, 0, Math.PI * 2); ctx.fill();
    } else {
      ctx.fillRect(-params.radius, -params.radius, params.radius * 2, params.radius * 2);
    }
    ctx.restore();
  }
  ctx.restore();
  requestAnimationFrame(draw);
}
requestAnimationFrame(draw);
window.__ready = true;
</script>
</body>
HTML

cat > interact.mjs <<'JS'
import { chromium } from 'playwright';
import { createServer } from 'node:http';
import { readFile, writeFile } from 'node:fs/promises';
import { extname, join } from 'node:path';
const types = { '.html': 'text/html', '.js': 'text/javascript' };
const srv = createServer(async (req, res) => {
  const p = req.url === '/' ? 'index.html' : req.url.slice(1);
  try { const b = await readFile(join(process.cwd(), p));
    res.writeHead(200, { 'content-type': types[extname(p)] || 'application/octet-stream' });
    res.end(b);
  } catch { res.writeHead(404); res.end(); }
});
await new Promise(r => srv.listen(0, '127.0.0.1', r));
const browser = await chromium.launch({ args: ['--no-sandbox'] });
const page = await browser.newPage({ viewport: { width: 1000, height: 560 } });
page.on('pageerror', e => { console.error('PAGEERROR', e.message); process.exitCode = 2; });
await page.goto(`http://127.0.0.1:${srv.address().port}/`);
await page.waitForFunction(() => window.__ready === true, null, { timeout: 30000 });
await page.waitForTimeout(600);
const before = await page.evaluate(() => ({ ...window.__params }));
await page.screenshot({ path: process.env.OUT + '/before.png' });

// 1) go so vao o Speed (input sau label Speed)
const speedInput = page.locator(
  'xpath=//*[normalize-space(text())="Speed"]/following::input[1]').first();
await speedInput.click();
await page.keyboard.press('Control+A');
await page.keyboard.type('2.5');
await page.keyboard.press('Enter');
await page.waitForTimeout(300);

// 2) click checkbox Spinning (input checkbox sau label, click vao hang chua no)
const spinBox = page.locator(
  'xpath=//*[normalize-space(text())="Spinning"]/following::input[@type="checkbox"][1]').first();
await spinBox.evaluate(el=>{el.scrollIntoView(); el.click();});
await page.waitForTimeout(300);

// 3) doi list Shape -> Square
const shapeSel = page.locator(
  'xpath=//*[normalize-space(text())="Shape"]/following::select[1]').first();
if (await shapeSel.count()) await shapeSel.selectOption('square');
await page.waitForTimeout(300);

// 4) click nut Burst 2 lan
const burst = page.locator('button', { hasText: 'Burst' }).first();
await burst.click(); await page.waitForTimeout(200); await burst.click();
await page.waitForTimeout(800);

const after = await page.evaluate(() => ({ ...window.__params }));
const readout = await page.textContent('#readout');
await page.screenshot({ path: process.env.OUT + '/after.png' });
await writeFile(process.env.OUT + '/interaction.json',
  JSON.stringify({ before, after, readout }, null, 2));
console.log('BEFORE', JSON.stringify(before));
console.log('AFTER', JSON.stringify(after));
console.log('READOUT', readout);
await browser.close(); srv.close();
const ok = Math.abs(after.speed - 2.5) < 0.051 && after.spinning === false
  && after.shape === 'square' && after.bursts >= 2
  && readout.includes('speed=2.5') && readout.includes('bursts=2');
console.log(ok ? 'INTERACT_OK' : 'INTERACT_MISMATCH');
process.exit(ok ? 0 : 3);
JS
OUT="$OUT" timeout 600 node interact.mjs || fail interact
cat "$OUT/interaction.json"
cd ../.. || fail cd_back2

# --- kiem chung: screenshot truoc/sau phai khac nhau ro ---
[ -s "$OUT/before.png" ] && [ -s "$OUT/after.png" ] || fail no_screenshots
DIFF=$(ffmpeg -v info -i "$OUT/before.png" -i "$OUT/after.png" \
  -filter_complex "blend=all_mode=difference,signalstats,metadata=print" -f null - 2>&1 \
  | grep -o 'lavfi.signalstats.YAVG=[0-9.]*' | tail -1 | cut -d= -f2)
echo "screenshot_diff_yavg=$DIFF"
METRIC="bundle=$(basename "$BUNDLE") bundle_bytes=$(stat -c%s "$BUNDLE") interactions=speed:1->2.5,spinning:true->false,shape:circle->square,bursts:0->2 screenshot_diff_yavg=${DIFF:-na} before_bytes=$(stat -c%s "$OUT/before.png") after_bytes=$(stat -c%s "$OUT/after.png")"
awk -v f="${DIFF:-0}" 'BEGIN{exit !(f>0.5)}' || fail "metric_gate diff=${DIFF:-na}"
STATUS=PASS; echo "PASS tweakpane UI song"
