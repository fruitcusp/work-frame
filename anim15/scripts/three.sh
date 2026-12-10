#!/usr/bin/env bash
# Test that (GitHub Actions ubuntu-latest): three.js 0.187.0 scene 3D, playwright chromium WebGL swiftshader,
# chup 60 frame seek t=0..59s, ffmpeg ghep 60s 30fps 1280x720 (moi frame giu 1s).
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${ANIM15_LOGGED:-}" ]; then ANIM15_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="mrdoob/three.js"; COMMIT="ab9d9c0 (tag v0.187.0, MIT)"; ERR=""; METRIC=""; RENDER_SEC=""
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
echo "== three $COMMIT node=$(node -v)"
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; } || fail "apt ffmpeg loi"
WORK="$PWD/work-three"; rm -rf "$WORK"; mkdir -p "$WORK/frames"; cd "$WORK" || fail "cd work"
npm init -y >/dev/null
timeout 900 npm install --no-audit --no-fund three@0.187.0 playwright-core@1.63.0 || fail "npm install three/playwright-core loi"
timeout 900 npx playwright-core install --with-deps chromium || fail "playwright install chromium loi"
cat > index.html <<'EOF'
<!doctype html><meta charset="utf-8"><style>html,body{margin:0;background:#0b1026;overflow:hidden}
#label{position:fixed;top:28px;width:100%;text-align:center;color:#fff;font:800 52px sans-serif;text-shadow:0 2px 12px #000}</style>
<div id="label">THREE.JS 60s</div>
<script type="importmap">{"imports":{"three":"./node_modules/three/build/three.module.js"}}</script>
<script type="module">
import * as THREE from 'three';
const renderer = new THREE.WebGLRenderer({antialias:true});
renderer.setSize(1280,720); document.body.appendChild(renderer.domElement);
const scene = new THREE.Scene(); scene.background = new THREE.Color(0x0b1026); scene.fog = new THREE.Fog(0x0b1026, 14, 34);
const camera = new THREE.PerspectiveCamera(55, 1280/720, .1, 100);
scene.add(new THREE.AmbientLight(0xffffff,.55));
const sun = new THREE.DirectionalLight(0xffe0b3,2.4); sun.position.set(5,9,6); scene.add(sun);
const knot = new THREE.Mesh(new THREE.TorusKnotGeometry(1.55,.48,180,28), new THREE.MeshStandardMaterial({color:0xffb703,roughness:.25,metalness:.35}));
knot.position.y = 1.6; scene.add(knot);
const ball = new THREE.Mesh(new THREE.SphereGeometry(.75,40,28), new THREE.MeshStandardMaterial({color:0xef476f,roughness:.3}));
scene.add(ball);
const cubes = [];
for (let i=0;i<14;i++){ const c=new THREE.Mesh(new THREE.BoxGeometry(.55,.55,.55),
  new THREE.MeshStandardMaterial({color:new THREE.Color().setHSL(i/14,.8,.55),roughness:.4})); scene.add(c); cubes.push(c); }
const ground = new THREE.Mesh(new THREE.CircleGeometry(9,48), new THREE.MeshStandardMaterial({color:0x17301f}));
ground.rotation.x = -Math.PI/2; ground.position.y = -1.25; scene.add(ground);
window.seek = (t) => {
  knot.rotation.set(t*.45, t*.7, t*.2); knot.position.y = 1.6 + Math.sin(t*1.4)*.35;
  ball.position.set(Math.cos(t*.8)*4.2, Math.abs(Math.sin(t*2.2))*2.4-.5, Math.sin(t*.8)*4.2);
  cubes.forEach((c,i)=>{ const a=t*.55+i*(Math.PI*2/14); c.position.set(Math.cos(a)*6, Math.sin(t*1.7+i)*1.5+.6, Math.sin(a)*6);
    c.rotation.set(t+i, t*1.3+i, 0); });
  camera.position.set(Math.cos(t*.28)*10.5, 4.6+Math.sin(t*.4)*1.4, Math.sin(t*.28)*10.5);
  camera.lookAt(0,1.1,0);
  document.getElementById('label').textContent = `THREE.JS 60s  t=${t.toFixed(0)}s`;
  renderer.render(scene,camera);
};
window.seek(0); window.ready = true;
</script>
EOF
cat > capture.mjs <<'EOF'
import {chromium} from 'playwright-core';
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
const root = process.cwd();
const types = {'.html':'text/html','.js':'text/javascript','.mjs':'text/javascript','.json':'application/json'};
const srv = http.createServer((req,res)=>{ const p = path.join(root, decodeURIComponent(req.url.split('?')[0]));
  fs.readFile(p,(e,d)=>{ if(e){res.writeHead(404);res.end();} else {res.writeHead(200,{'content-type':types[path.extname(p)]||'application/octet-stream'});res.end(d);} }); });
await new Promise(r=>srv.listen(8766,r));
const browser = await chromium.launch({args:['--no-sandbox','--disable-dev-shm-usage','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
const page = await browser.newPage({viewport:{width:1280,height:720}});
const errors=[]; page.on('pageerror',e=>errors.push(String(e))); page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
await page.goto('http://127.0.0.1:8766/index.html', {waitUntil:'load', timeout:60000});
await page.waitForFunction(()=>window.ready===true, null, {timeout:60000});
for (let i=0;i<60;i++){ await page.evaluate(t=>window.seek(t), i);
  await page.screenshot({path:`frames/f${String(i).padStart(3,'0')}.png`}); }
await browser.close(); srv.close();
if (errors.length){ console.error('PAGE ERRORS:', errors.join(' | ')); process.exit(2); }
console.log('captured 60 frames');
EOF
R0=$(date +%s)
timeout 1200 node capture.mjs || fail "capture 60 frame loi/timeout"
timeout 600 ffmpeg -v error -y -framerate 1 -i frames/f%03d.png -vf "fps=30,format=yuv420p" -t 60 -c:v libx264 -preset medium -crf 18 -r 30 "$OUT/three-60s.mp4" || fail "ffmpeg ghep loi"
RENDER_SEC=$(( $(date +%s) - R0 )); echo "render_sec=$RENDER_SEC (capture60+ffmpeg, moi frame giu 1s)"
verify "$OUT/three-60s.mp4" three
METRIC="$METRIC frames_captured=60 seek=0..59s"
finish 0
