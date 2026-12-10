#!/usr/bin/env bash
# X18 test that: Alchemist0823/three.quarks @9d0445c (tag v0.18.0, MIT)
# GitHub Actions ubuntu-latest. Build quarks.core + three.quarks tu repo ghim,
# scene hat three.js (2 he hat: dai phun cone + cau hat quay), frame-seek xac dinh
# 720 frame @12fps = video 60s, Playwright + Chromium swiftshader, ffmpeg ghep + diff.
set -u
OUT=$PWD/out; mkdir -p "$OUT"
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="Alchemist0823/three.quarks"; COMMIT="9d0445c"; LICENSE="MIT"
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
# --ignore-scripts: chan prepare/husky cua workspace chay luc cai
timeout 900 npm ci --ignore-scripts --no-audit --no-fund || fail npm_ci
timeout 600 npm run build --workspace=quarks.core --workspace=three.quarks || fail build
[ -s packages/three.quarks/dist/three.quarks.esm.js ] || fail no_dist
cd ../.. || fail cd_back

timeout 600 sudo apt-get update -qq || fail apt_update
timeout 600 sudo apt-get install -y -qq ffmpeg > /dev/null || fail apt_install

# --- app test: three dung ban devDep cua repo (0.187.0, peer >=0.182) ---
mkdir -p work/app/frames
cd work/app || fail cd_app
cat > package.json <<'JSON'
{"name":"x18-three-quarks-test","private":true,"type":"module"}
JSON
timeout 900 npm install --ignore-scripts --no-audit --no-fund \
  three@0.187.0 esbuild@0.25.0 playwright@1.49.1 || fail npm_app
timeout 900 npx playwright install --with-deps chromium || fail playwright_install

cat > entry.js <<'JS'
import * as THREE from 'three';
import {
  BatchedRenderer, ParticleSystem, ConstantValue, IntervalValue, ConstantColor,
  ConeEmitter, SphereEmitter, RenderMode, ColorOverLife, Gradient,
  Vector3 as QVector3,
} from '../repo/packages/three.quarks/dist/three.quarks.esm.js';

const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
renderer.setSize(854, 480); renderer.setPixelRatio(1);
document.body.style.margin = '0'; document.body.appendChild(renderer.domElement);
const scene = new THREE.Scene(); scene.background = new THREE.Color(0x05070f);
const camera = new THREE.PerspectiveCamera(55, 854 / 480, 0.1, 100);

// texture hat mem tu canvas, khong tai asset ngoai
const c = document.createElement('canvas'); c.width = c.height = 64;
const g = c.getContext('2d');
const grad = g.createRadialGradient(32, 32, 0, 32, 32, 32);
grad.addColorStop(0, 'rgba(255,255,255,1)'); grad.addColorStop(0.4, 'rgba(255,255,255,0.6)');
grad.addColorStop(1, 'rgba(255,255,255,0)');
g.fillStyle = grad; g.fillRect(0, 0, 64, 64);
const tex = new THREE.CanvasTexture(c);

const batch = new BatchedRenderer(); scene.add(batch);
const fountain = new ParticleSystem({
  duration: 3, looping: true, worldSpace: true,
  startLife: new IntervalValue(1.6, 2.6), startSpeed: new IntervalValue(3.2, 4.6),
  startSize: new IntervalValue(0.12, 0.3),
  startColor: new ConstantColor(new THREE.Vector4(1, 0.75, 0.3, 1)),
  maxParticle: 3000, emissionOverTime: new ConstantValue(260),
  shape: new ConeEmitter({ radius: 0.35, angle: 0.32 }),
  material: new THREE.MeshBasicMaterial({ map: tex, transparent: true,
    depthWrite: false, blending: THREE.AdditiveBlending }),
  renderMode: RenderMode.BillBoard,
  behaviors: [new ColorOverLife(new Gradient(
    [[new QVector3(1, 0.85, 0.4), 0], [new QVector3(1, 0.25, 0.05), 0.6],
     [new QVector3(0.3, 0.05, 0.4), 1]],
    [[1, 0], [0.9, 0.7], [0, 1]]))],
});
fountain.emitter.position.set(-1.6, -1.8, 0);
scene.add(fountain.emitter); batch.addSystem(fountain);

const orb = new ParticleSystem({
  duration: 2, looping: true, worldSpace: true,
  startLife: new IntervalValue(0.8, 1.8), startSpeed: new IntervalValue(0.4, 1.2),
  startSize: new IntervalValue(0.08, 0.2),
  startColor: new ConstantColor(new THREE.Vector4(0.35, 0.8, 1, 1)),
  maxParticle: 2000, emissionOverTime: new ConstantValue(200),
  shape: new SphereEmitter({ radius: 0.25, thickness: 1 }),
  material: new THREE.MeshBasicMaterial({ map: tex, transparent: true,
    depthWrite: false, blending: THREE.AdditiveBlending }),
  renderMode: RenderMode.BillBoard,
  behaviors: [new ColorOverLife(new Gradient(
    [[new QVector3(0.4, 0.9, 1), 0], [new QVector3(0.2, 0.2, 1), 1]],
    [[1, 0], [0, 1]]))],
});
scene.add(orb.emitter); batch.addSystem(orb);

const ground = new THREE.Mesh(new THREE.CircleGeometry(4.5, 48),
  new THREE.MeshBasicMaterial({ color: 0x10182e }));
ground.rotation.x = -Math.PI / 2; ground.position.y = -1.85; scene.add(ground);

// frame-seek xac dinh: mo phong buoc co dinh 1/60 tu moc truoc den t (chi tien)
let simT = 0;
window.__seek = (t) => {
  while (simT < t - 1e-9) { batch.update(1 / 60); simT += 1 / 60; }
  orb.emitter.position.set(1.9 * Math.cos(t * 0.9), 0.4 + 0.9 * Math.sin(t * 1.7),
                           1.2 * Math.sin(t * 0.9));
  fountain.emitter.rotation.z = 0.35 * Math.sin(t * 0.6);
  camera.position.set(6.5 * Math.sin(t * 0.25), 2.2 + 0.6 * Math.sin(t * 0.4),
                      6.5 * Math.cos(t * 0.25));
  camera.lookAt(0, 0.2, 0);
  renderer.render(scene, camera);
  return simT;
};
window.__ready = true;
JS
cat > build.mjs <<'JS'
import { build } from 'esbuild';
await build({ entryPoints: ['entry.js'], bundle: true, outfile: 'bundle.js',
  format: 'iife', alias: { three: './node_modules/three/build/three.module.js' } });
JS
timeout 300 node build.mjs || fail esbuild
cat > index.html <<'HTML'
<!doctype html><meta charset="utf-8"><title>three.quarks x18</title>
<body><script src="bundle.js"></script></body>
HTML

cat > capture.mjs <<'JS'
import { chromium } from 'playwright';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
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
const browser = await chromium.launch({ args: ['--no-sandbox',
  '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage({ viewport: { width: 854, height: 480 } });
page.on('pageerror', e => { console.error('PAGEERROR', e.message); process.exitCode = 2; });
await page.goto(`http://127.0.0.1:${srv.address().port}/`);
await page.waitForFunction(() => window.__ready === true, null, { timeout: 30000 });
const FPS = 12, N = 60 * FPS;
for (let i = 0; i < N; i++) {
  await page.evaluate(t => window.__seek(t), i / FPS);
  await page.screenshot({ path: `frames/f${String(i).padStart(4, '0')}.jpg`,
    type: 'jpeg', quality: 82 });
  if (i % 120 === 0) console.log('frame', i, '/', N);
}
await browser.close(); srv.close();
console.log('CAPTURE_OK', N);
JS
R0=$(date +%s)
timeout 1500 node capture.mjs || fail capture
CAP_SECS=$(( $(date +%s) - R0 ))
cd ../.. || fail cd_back2
ls work/app/frames/*.jpg | wc -l

timeout 600 ffmpeg -v error -y -framerate 12 -i work/app/frames/f%04d.jpg \
  -c:v libx264 -pix_fmt yuv420p -r 24 "$OUT/video.mp4" || fail ffmpeg_mux
cp work/app/frames/f0060.jpg "$OUT/frame_5s.jpg"
cp work/app/frames/f0600.jpg "$OUT/frame_50s.jpg"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/video.mp4")
DIFF=$(ffmpeg -v info -i "$OUT/frame_5s.jpg" -i "$OUT/frame_50s.jpg" \
  -filter_complex "blend=all_mode=difference,signalstats,metadata=print" -f null - 2>&1 \
  | grep -o 'lavfi.signalstats.YAVG=[0-9.]*' | tail -1 | cut -d= -f2)
echo "duration=$DUR capture_secs=$CAP_SECS diff=$DIFF"
METRIC="duration_s=$DUR capture_s=$CAP_SECS frames=720@12fps frame_diff_yavg=${DIFF:-na} bytes=$(stat -c%s "$OUT/video.mp4")"
awk -v d="$DUR" -v f="${DIFF:-0}" 'BEGIN{exit !(d>=58.5 && d<=61.5 && f>1.0)}' \
  || fail "metric_gate duration=$DUR diff=${DIFF:-na}"
STATUS=PASS; echo "PASS three.quarks 60s"
