#!/usr/bin/env bash
# X18 test that: pmndrs/react-postprocessing @e07ef9a (tag v3.2.2, MIT)
# GitHub Actions ubuntu-latest. Build repo ghim (pnpm theo packageManager, fallback npm),
# app React Three Fiber + EffectComposer (Bloom/Noise/Vignette/ChromaticAberration),
# screenshot + frame-seek 720 frame @12fps = video 60s, Playwright swiftshader, ffmpeg diff.
set -u
OUT=$PWD/out; mkdir -p "$OUT"
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="pmndrs/react-postprocessing"; COMMIT="e07ef9a"; LICENSE="MIT"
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
# build tu source ghim; --ignore-scripts chan script cai dat la
if timeout 300 corepack enable && timeout 300 corepack prepare pnpm@11.15.1 --activate \
   && timeout 900 pnpm install --ignore-scripts --frozen-lockfile \
   && timeout 600 pnpm build; then
  echo "build bang pnpm OK"
else
  echo "pnpm that bai, fallback npm"
  timeout 900 npm install --ignore-scripts --no-audit --no-fund || fail npm_install_repo
  timeout 600 npm run build || fail build_repo
fi
[ -s dist/index.js ] || fail no_dist
cd ../.. || fail cd_back

timeout 600 sudo apt-get update -qq || fail apt_update
timeout 600 sudo apt-get install -y -qq ffmpeg > /dev/null || fail apt_install

# --- app R3F: pin EXACT ban repo v3.2.2 da cai o buoc build (log run1: three 0.182.0,
# @types/three 0.182.0, postprocessing 6.39.4, @react-three/fiber 9.7.0, n8ao 2.0.1) ---
mkdir -p work/app/frames
cd work/app || fail cd_app
cat > package.json <<'JSON'
{"name":"x18-react-postprocessing-test","private":true,"type":"module"}
JSON
timeout 900 npm install --legacy-peer-deps --ignore-scripts --no-audit --no-fund \
  react@^19.2.0 react-dom@^19.2.0 three@0.182.0 @types/three@0.182.0 \
  @react-three/fiber@9.7.0 postprocessing@6.39.4 \
  esbuild@0.25.0 playwright@1.49.1 || fail npm_app
timeout 900 npx playwright install --with-deps chromium || fail playwright_install

cat > entry.jsx <<'JS'
import React, { useRef } from 'react';
import { createRoot } from 'react-dom/client';
import * as THREE from 'three';
import { Canvas, useFrame, useThree } from '@react-three/fiber';
import { EffectComposer, Bloom, Noise, Vignette, ChromaticAberration }
  from '../repo/dist/index.js';

// thoi gian seek toan cuc: __seek(t) dat __T roi invalidate (frameloop=demand)
window.__T = 0;
function Rig() {
  const invalidate = useThree(s => s.invalidate);
  window.__invalidate = invalidate;
  return null;
}
function Scene() {
  const knot = useRef(), ring = useRef(), balls = useRef(), light = useRef();
  useFrame(() => {
    const t = window.__T;
    if (knot.current) { knot.current.rotation.set(t * 0.5, t * 0.8, 0);
      knot.current.position.y = 0.3 * Math.sin(t * 1.3); }
    if (ring.current) ring.current.rotation.set(Math.PI / 2.4, 0, t * 0.7);
    if (balls.current) balls.current.rotation.y = t * 0.9;
    if (light.current) light.current.position.set(
      4 * Math.cos(t * 1.1), 2.5, 4 * Math.sin(t * 1.1));
  });
  const cols = ['#ff5533', '#33ccff', '#ffee44', '#66ff88', '#ff44cc', '#8844ff'];
  return (<>
    <color attach="background" args={['#070912']} />
    <ambientLight intensity={0.35} />
    <pointLight ref={light} intensity={60} color="#ffffff" />
    <mesh ref={knot}>
      <torusKnotGeometry args={[1.05, 0.34, 180, 28]} />
      <meshStandardMaterial color="#d84818" metalness={0.65} roughness={0.22}
        emissive="#521200" emissiveIntensity={0.7} />
    </mesh>
    <mesh ref={ring}>
      <torusGeometry args={[2.15, 0.07, 16, 120]} />
      <meshStandardMaterial color="#22aaff" emissive="#0a4a88"
        emissiveIntensity={1.6} metalness={0.4} roughness={0.3} />
    </mesh>
    <group ref={balls}>
      {cols.map((col, i) => {
        const a = i / cols.length * Math.PI * 2;
        return (<mesh key={i} position={[2.9 * Math.cos(a), 0.7 * Math.sin(a * 2), 2.9 * Math.sin(a)]}>
          <sphereGeometry args={[0.3, 32, 32]} />
          <meshStandardMaterial color={col} emissive={col} emissiveIntensity={1.1}
            roughness={0.25} />
        </mesh>);
      })}
    </group>
    <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, -1.9, 0]}>
      <circleGeometry args={[5, 48]} />
      <meshStandardMaterial color="#121a30" roughness={0.85} />
    </mesh>
  </>);
}
function App() {
  return (
    <Canvas frameloop="demand" dpr={1}
      gl={{ antialias: false, preserveDrawingBuffer: true }}
      camera={{ position: [0, 1.6, 7.2], fov: 52 }}
      onCreated={() => { window.__ready = true; }}>
      <Rig />
      <Scene />
      <EffectComposer multisampling={0}>
        <Bloom intensity={1.15} luminanceThreshold={0.22} luminanceSmoothing={0.25} mipmapBlur />
        <ChromaticAberration offset={new THREE.Vector2(0.0016, 0.0016)} />
        <Noise opacity={0.07} />
        <Vignette darkness={0.62} offset={0.28} />
      </EffectComposer>
    </Canvas>
  );
}
const el = document.createElement('div');
el.style.cssText = 'width:854px;height:480px';
document.body.style.margin = '0'; document.body.appendChild(el);
createRoot(el).render(<App />);
window.__seek = async (t) => {
  window.__T = t;
  if (window.__invalidate) window.__invalidate();
  await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
  return t;
};
JS
cat > build.mjs <<'JS'
import { build } from 'esbuild';
import { resolve } from 'node:path';
import { existsSync } from 'node:fs';
const nm = p => `./node_modules/${p}`;
// FIX run1: alias three -> FILE three.module.js khien esbuild noi subpath thanh
// three.module.js/examples/jsm/postprocessing/Pass.js (n8ao import) -> resolve fail.
// Plugin: 'three' exact -> three.module.js; 'three/examples/jsm/*' va 'three/addons/*'
// -> node_modules/three/examples/jsm/*; subpath three khac -> node_modules/<path>.
// Ap cho MOI importer (ke ca n8ao trong repo/node_modules) nen chi 1 ban three,
// N8AO giu nguyen trong bundle (khong can bo khoi EffectComposer).
const threePlugin = {
  name: 'three-resolve',
  setup(b) {
    b.onResolve({ filter: /^three($|\/)/ }, args => {
      if (args.path === 'three')
        return { path: resolve('node_modules/three/build/three.module.js') };
      const sub = args.path
        .replace(/^three\/addons\//, 'three/examples/jsm/')
        .replace(/^three\//, '');
      const base = resolve('node_modules/three', sub);
      for (const cand of [base, base + '.js', resolve(base, 'index.js')])
        if (existsSync(cand)) return { path: cand };
      return { path: base };
    });
  },
};
await build({ entryPoints: ['entry.jsx'], bundle: true, outfile: 'bundle.js',
  format: 'iife', jsx: 'automatic', define: { 'process.env.NODE_ENV': '"production"' },
  plugins: [threePlugin],
  alias: {
    react: nm('react'), 'react-dom': nm('react-dom'),
    'react/jsx-runtime': nm('react/jsx-runtime.js'),
    '@react-three/fiber': nm('@react-three/fiber'),
    postprocessing: nm('postprocessing'),
  } });
console.log('ESBUILD_OK');
JS
timeout 300 node build.mjs || fail esbuild
cat > index.html <<'HTML'
<!doctype html><meta charset="utf-8"><title>react-postprocessing x18</title>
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
await page.evaluate(() => window.__seek(3));
await page.screenshot({ path: process.env.OUT + '/screenshot.png' });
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
OUT="$OUT" timeout 1500 node capture.mjs || fail capture
CAP_SECS=$(( $(date +%s) - R0 ))
cd ../.. || fail cd_back2
[ -s "$OUT/screenshot.png" ] || fail no_screenshot

timeout 600 ffmpeg -v error -y -framerate 12 -i work/app/frames/f%04d.jpg \
  -c:v libx264 -pix_fmt yuv420p -r 24 "$OUT/video.mp4" || fail ffmpeg_mux
cp work/app/frames/f0060.jpg "$OUT/frame_5s.jpg"
cp work/app/frames/f0600.jpg "$OUT/frame_50s.jpg"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/video.mp4")
DIFF=$(ffmpeg -v info -i "$OUT/frame_5s.jpg" -i "$OUT/frame_50s.jpg" \
  -filter_complex "blend=all_mode=difference,signalstats,metadata=print" -f null - 2>&1 \
  | grep -o 'lavfi.signalstats.YAVG=[0-9.]*' | tail -1 | cut -d= -f2)
echo "duration=$DUR capture_secs=$CAP_SECS diff=$DIFF"
METRIC="duration_s=$DUR capture_s=$CAP_SECS frames=720@12fps effects=Bloom,ChromaticAberration,Noise,Vignette frame_diff_yavg=${DIFF:-na} screenshot_bytes=$(stat -c%s "$OUT/screenshot.png") bytes=$(stat -c%s "$OUT/video.mp4")"
awk -v d="$DUR" -v f="${DIFF:-0}" 'BEGIN{exit !(d>=58.5 && d<=61.5 && f>1.0)}' \
  || fail "metric_gate duration=$DUR diff=${DIFF:-na}"
STATUS=PASS; echo "PASS react-postprocessing 60s"
