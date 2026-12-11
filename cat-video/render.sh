#!/usr/bin/env bash
# Cat video 15s vertical 720x1280 via HyperFrames v0.10.32 on GitHub 6h machine.
set -u
export HYPERFRAMES_NO_TELEMETRY=1
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s)
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS="FAIL"; ERR=""; METRIC=""
finish() {
  local total=$(( $(date +%s) - T0 ))
  { echo "status=$STATUS"; echo "total_seconds=$total"; echo "metric=$METRIC"; echo "error=$ERR"; } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = "PASS" ] && exit 0 || exit 1
}
echo "== cat-video hyperframes $(date -u +%FT%TZ) =="
command -v ffmpeg >/dev/null || { sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg; }
node --version; ffmpeg -version | head -1
HF="npx --yes hyperframes@0.10.32"
timeout 600 $HF --version || true
rm -rf "$PWD/proj"
timeout 600 $HF init "$PWD/proj" --example blank --non-interactive --skip-skills || { ERR="init loi"; finish; }
timeout 300 curl -fsSL -o "$PWD/proj/gsap.min.js" https://cdn.jsdelivr.net/npm/gsap@3.12.5/dist/gsap.min.js || { ERR="tai gsap loi"; finish; }
cat > "$PWD/proj/index.html" <<'HTMLEOF'
<!DOCTYPE html>
<html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=720, height=1280">
<style>
 html,body{margin:0;padding:0;background:#000;overflow:hidden}
 #root{position:relative;width:720px;height:1280px;overflow:hidden;background:linear-gradient(#7ec8f7,#dff6ff 55%,#b8ecb0);font-family:Arial,sans-serif}
 .clip{position:absolute}
 #sun{width:130px;height:130px;border-radius:50%;background:#ffd93c;left:40px;top:70px;box-shadow:0 0 60px #ffe98a}
 .cloud{background:#fff;border-radius:60px;opacity:.95}
 #cloud1{width:260px;height:80px;left:-280px;top:150px}
 #cloud2{width:190px;height:62px;left:-220px;top:300px}
 #ground{left:0;right:0;bottom:0;height:330px;background:linear-gradient(#5fbf5a,#2f8f3e);border-radius:50% 50% 0 0/60px 60px 0 0}
 #path{left:0;right:0;bottom:70px;height:90px;background:#f2d492;opacity:.9}
 .flower{font-size:44px}
 #ball{width:92px;height:92px;border-radius:50%;left:470px;top:1010px;background:radial-gradient(circle at 35% 35%,#ff9d9d,#e63946 65%);border:6px solid #fff;box-sizing:border-box}
 #cat{left:10px;top:820px;width:320px;height:280px}
 #caption{left:0;right:0;top:430px;text-align:center;color:#17365d;font-size:58px;font-weight:800;text-shadow:0 3px 0 #fff;opacity:0}
 #heart{left:520px;top:650px;font-size:76px;opacity:0}
</style></head><body>
<div id="root" data-composition-id="main" data-start="0" data-duration="15" data-width="720" data-height="1280" data-fps="30">
 <div id="sun" class="clip" data-start="0" data-duration="15" data-track-index="0"></div>
 <div id="cloud1" class="clip cloud" data-start="0" data-duration="15" data-track-index="1"></div>
 <div id="cloud2" class="clip cloud" data-start="0" data-duration="15" data-track-index="1"></div>
 <div id="ground" class="clip" data-start="0" data-duration="15" data-track-index="2"></div>
 <div id="path" class="clip" data-start="0" data-duration="15" data-track-index="3"></div>
 <div class="clip flower" style="left:50px;top:1080px" data-start="0" data-duration="15" data-track-index="4">🌸</div>
 <div class="clip flower" style="left:610px;top:1150px" data-start="0" data-duration="15" data-track-index="4">🌼</div>
 <div class="clip flower" style="left:130px;top:1190px" data-start="0" data-duration="15" data-track-index="4">🌷</div>
 <div id="ball" class="clip" data-start="0" data-duration="15" data-track-index="5"></div>
 <div id="caption" class="clip" data-start="0" data-duration="15" data-track-index="6">Mèo con đi chơi</div>
 <div id="heart" class="clip" data-start="0" data-duration="15" data-track-index="7">❤️</div>
 <div id="cat" class="clip" data-start="0" data-duration="15" data-track-index="8">
  <svg viewBox="0 0 340 300" width="320" height="280">
   <path id="tail" d="M70 190 Q5 170 18 85 Q24 45 58 55 Q35 105 82 145 Z" fill="#f59e42" stroke="#c96a12" stroke-width="5"/>
   <g id="leg-back1"><rect x="105" y="205" width="30" height="78" rx="15" fill="#e8892e"/></g>
   <g id="leg-back2"><rect x="215" y="205" width="30" height="78" rx="15" fill="#e8892e"/></g>
   <ellipse cx="175" cy="180" rx="105" ry="68" fill="#f7a94b" stroke="#c96a12" stroke-width="5"/>
   <path d="M130 125 q12 28 0 55 M175 118 q12 30 0 60 M220 125 q12 28 0 55" stroke="#c96a12" stroke-width="9" fill="none" stroke-linecap="round"/>
   <g id="leg-front1"><rect x="135" y="210" width="32" height="80" rx="16" fill="#ffb35c" stroke="#c96a12" stroke-width="4"/></g>
   <g id="leg-front2"><rect x="240" y="210" width="32" height="80" rx="16" fill="#ffb35c" stroke="#c96a12" stroke-width="4"/></g>
   <g id="head">
    <polygon points="218,78 232,18 272,62" fill="#f7a94b" stroke="#c96a12" stroke-width="5"/>
    <polygon points="292,62 326,20 330,84" fill="#f7a94b" stroke="#c96a12" stroke-width="5"/>
    <polygon points="232,66 238,36 258,60" fill="#ffb6c1"/>
    <polygon points="304,58 320,36 322,72" fill="#ffb6c1"/>
    <circle cx="272" cy="112" r="66" fill="#ffb35c" stroke="#c96a12" stroke-width="5"/>
    <path d="M240 58 q8 18 0 34 M272 50 q8 18 0 34 M304 58 q8 18 0 34" stroke="#c96a12" stroke-width="7" fill="none" stroke-linecap="round"/>
    <ellipse id="eye1" cx="246" cy="108" rx="9" ry="13" fill="#222"/>
    <ellipse id="eye2" cx="298" cy="108" rx="9" ry="13" fill="#222"/>
    <circle cx="249" cy="103" r="3" fill="#fff"/><circle cx="301" cy="103" r="3" fill="#fff"/>
    <polygon points="264,130 282,130 273,142" fill="#e75480"/>
    <path d="M273 142 q-4 14 -20 10 M273 142 q4 14 20 10" stroke="#8a4b12" stroke-width="4" fill="none" stroke-linecap="round"/>
    <path d="M205 128 L160 118 M207 142 L164 146 M338 128 L306 122 M336 144 L306 144" stroke="#fff" stroke-width="4" stroke-linecap="round"/>
    <circle cx="224" cy="138" r="12" fill="#ffb6c1" opacity=".75"/>
    <circle cx="320" cy="138" r="12" fill="#ffb6c1" opacity=".75"/>
   </g>
  </svg>
 </div>
</div>
<script src="gsap.min.js"></script>
<script>
 const tl = gsap.timeline({paused:true});
 tl.fromTo("#sun",{x:0,y:0},{x:430,y:90,duration:15,ease:"none"},0);
 tl.fromTo("#cloud1",{x:0},{x:1050,duration:15,ease:"none"},0);
 tl.fromTo("#cloud2",{x:0},{x:980,duration:15,ease:"none"},0);
 tl.fromTo("#caption",{opacity:0,y:30},{opacity:1,y:0,duration:.8},.4);
 tl.to("#caption",{opacity:0,duration:.7},4.2);
 // tail wag whole time
 for(let i=0;i<30;i++) tl.fromTo("#tail",{rotation:i%2?16:-14,transformOrigin:"75px 185px"},{rotation:i%2?-14:16,transformOrigin:"75px 185px",duration:.5,ease:"sine.inOut"},i*.5);
 // legs walk 0-5s and 8-10s
 function walk(t0,steps){for(let i=0;i<steps;i++){const t=t0+i*.42;
   tl.fromTo("#leg-front1,#leg-back2",{rotation:i%2?26:-26,transformOrigin:"50% 0%"},{rotation:i%2?-26:26,transformOrigin:"50% 0%",duration:.42,ease:"sine.inOut"},t);
   tl.fromTo("#leg-front2,#leg-back1",{rotation:i%2?-26:26,transformOrigin:"50% 0%"},{rotation:i%2?26:-26,transformOrigin:"50% 0%",duration:.42,ease:"sine.inOut"},t);}}
 walk(0,12); walk(8.2,5);
 // cat walks in, bobbing
 tl.fromTo("#cat",{x:-190,y:0},{x:70,y:0,duration:5,ease:"none"},0);
 for(let i=0;i<12;i++) tl.fromTo("#cat",{y:i%2?0:-14},{y:i%2?-14:0,duration:.42,ease:"sine.inOut"},i*.42);
 // crouch then jump over ball 5-7.2s
 tl.to("#cat",{y:22,scaleY:.88,transformOrigin:"50% 100%",duration:.5,ease:"power2.out"},5);
 tl.to("#cat",{x:250,y:-330,rotation:-10,scaleY:1.05,duration:1,ease:"power2.out"},5.5);
 tl.to("#cat",{x:330,y:0,rotation:0,scaleY:.9,duration:.9,ease:"power2.in"},6.5);
 tl.to("#cat",{scaleY:1,y:-24,duration:.35,ease:"sine.out"},7.4);
 tl.to("#cat",{y:0,duration:.35,ease:"bounce.out"},7.75);
 // legs tucked during jump
 tl.to("#leg-front1,#leg-front2",{rotation:-38,transformOrigin:"50% 0%",duration:.4},5.5);
 tl.to("#leg-back1,#leg-back2",{rotation:34,transformOrigin:"50% 0%",duration:.4},5.5);
 tl.to("#leg-front1,#leg-front2,#leg-back1,#leg-back2",{rotation:0,duration:.4},7.1);
 // ball gets nudged and rolls away
 tl.fromTo("#ball",{x:0,rotation:0},{x:95,rotation:300,duration:1.6,ease:"power2.out"},6.7);
 // small walk back toward centre, sit, wave paw, head tilt, blink, heart
 tl.to("#cat",{x:210,duration:2.1,ease:"none"},8.2);
 for(let i=0;i<5;i++) tl.fromTo("#cat",{y:i%2?0:-12},{y:i%2?-12:0,duration:.42,ease:"sine.inOut"},8.2+i*.42);
 tl.to("#cat",{y:0,duration:.3},10.3);
 tl.fromTo("#leg-front2",{rotation:0,transformOrigin:"50% 0%"},{rotation:-115,transformOrigin:"50% 0%",duration:.6,ease:"back.out(2)"},10.6);
 for(let i=0;i<6;i++) tl.fromTo("#leg-front2",{rotation:i%2?-95:-135,transformOrigin:"50% 0%"},{rotation:i%2?-135:-95,transformOrigin:"50% 0%",duration:.42,ease:"sine.inOut"},11.2+i*.42);
 tl.fromTo("#head",{rotation:0,transformOrigin:"272px 150px"},{rotation:-9,transformOrigin:"272px 150px",duration:.7,ease:"sine.inOut"},10.6);
 tl.to("#head",{rotation:7,duration:.7,ease:"sine.inOut"},11.6);
 tl.to("#head",{rotation:0,duration:.7},12.6);
 [3,9,12.8].forEach(t=>{tl.to("#eye1,#eye2",{scaleY:.12,transformOrigin:"50% 50%",duration:.09},t);tl.to("#eye1,#eye2",{scaleY:1,duration:.12},t+.14);});
 tl.call(()=>{document.getElementById("caption").textContent="Meo meo! 🐱";},null,11);
 tl.fromTo("#caption",{opacity:0,scale:.7},{opacity:1,scale:1,duration:.6,ease:"back.out(2)"},11);
 tl.fromTo("#heart",{opacity:0,y:30,scale:.5},{opacity:1,y:-70,scale:1.25,duration:1.4,ease:"sine.out"},11.4);
 tl.to("#heart",{opacity:0,y:-130,duration:1},13.2);
 window.__timelines=window.__timelines||{}; window.__timelines["main"]=tl;
</script></body></html>
HTMLEOF
cp "$PWD/proj/index.html" "$OUT/index.html"
timeout 300 $HF lint "$PWD/proj" || echo "WARN lint exit=$?"
T_RENDER=$(date +%s); RENDER_OK=0
for q in standard draft; do
  echo "render quality=$q"
  if timeout 900 $HF render "$PWD/proj" --fps 30 --quality "$q" -o "$OUT/cat.mp4"; then RENDER_OK=1; QUALITY="$q"; break; fi
  echo "WARN render $q loi"
done
RENDER_S=$(( $(date +%s) - T_RENDER ))
[ "$RENDER_OK" -eq 1 ] && [ -s "$OUT/cat.mp4" ] || { ERR="render loi"; METRIC="render_s=$RENDER_S"; finish; }
echo "render xong ${RENDER_S}s quality=$QUALITY"
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames -show_entries format=duration,size -of default=noprint_wrappers=1 "$OUT/cat.mp4" | tee "$OUT/ffprobe.txt"
for spec in "1 frame-start" "6 frame-jump" "13 frame-end"; do set -- $spec; ffmpeg -y -v error -ss "$1" -i "$OUT/cat.mp4" -frames:v 1 "$OUT/$2.png"; done
python3 -m pip install -q pillow 2>/dev/null || true
python3 - "$OUT" <<'PYEOF' | tee "$OUT/framediff.txt"
import sys
from PIL import Image, ImageChops
out=sys.argv[1]
def load(n): return Image.open(f"{out}/{n}").convert("RGB")
a,b,c=load("frame-start.png"),load("frame-jump.png"),load("frame-end.png")
def mad(x,y):
 d=ImageChops.difference(x,y).convert("L"); h=d.histogram(); n=x.width*x.height
 return sum(i*h[i] for i in range(256))/n
print(f"diff start-jump={mad(a,b):.2f} jump-end={mad(b,c):.2f} start-end={mad(a,c):.2f} (0-255)")
PYEOF
DUR=$(grep -oP 'duration=\K[0-9.]+' "$OUT/ffprobe.txt" | head -1)
W=$(grep -oP '^width=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
H=$(grep -oP '^height=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
METRIC="render_s=$RENDER_S quality=$QUALITY duration=$DUR size=${W}x${H} $(cat "$OUT/framediff.txt") video_bytes=$(wc -c < "$OUT/cat.mp4")"
python3 -c "import sys; d=float('${DUR:-0}'); sys.exit(0 if 14<=d<=16 and '${W:-0}'=='720' and '${H:-0}'=='1280' else 1)" && STATUS="PASS" || ERR="duration/size khong dat duration=$DUR ${W}x${H}"
ls -lh "$OUT"
finish
