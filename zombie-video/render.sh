#!/usr/bin/env bash
# Zombie video 60s vertical 720x1280 via HyperFrames v0.10.32 on GitHub 6h machine.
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
echo "== zombie-video hyperframes $(date -u +%FT%TZ) =="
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
 #root{position:relative;width:720px;height:1280px;overflow:hidden;background:linear-gradient(#070b26,#1b2450 45%,#24351f 78%,#101a0d);font-family:Arial,sans-serif}
 .clip{position:absolute}
 #moon{width:150px;height:150px;border-radius:50%;background:#f4f1d6;right:70px;top:70px;box-shadow:0 0 80px #fff8c9}
 #moon:after{content:"";position:absolute;width:34px;height:34px;border-radius:50%;background:#ddd8b8;left:28px;top:42px;box-shadow:52px 34px 0 -6px #ddd8b8}
 .cloud{background:#2a335e;border-radius:60px;opacity:.9}
 #cloud1{width:340px;height:78px;left:-360px;top:130px}
 #cloud2{width:260px;height:62px;left:-300px;top:280px}
 .star{color:#fff;font-size:22px}
 #hill{left:-120px;right:-120px;bottom:0;height:430px;background:radial-gradient(ellipse at 50% 0,#334d28,#16240f 72%);border-radius:50% 50% 0 0}
 .tomb{color:#9aa3ad;font-size:110px;text-shadow:0 6px 0 #4c545c}
 .tree{color:#0b1208;font-size:230px;line-height:1}
 .fog{left:-200px;width:1120px;height:90px;border-radius:50%;background:rgba(220,230,220,.28);filter:blur(18px)}
 #fog1{bottom:250px}#fog2{bottom:110px}#fog3{bottom:390px}
 .bat{font-size:52px;color:#05070f}
 #zombie{left:110px;top:300px;width:500px;height:760px}
 #caption{left:0;right:0;top:120px;text-align:center;color:#d8ffb0;font-size:64px;font-weight:900;letter-spacing:2px;text-shadow:0 4px 0 #123d12,0 0 28px #57ff57;opacity:0}
 #sub{left:0;right:0;bottom:64px;text-align:center;color:#fff;font-size:40px;font-weight:700;text-shadow:0 3px 8px #000;opacity:0}
</style></head><body>
<div id="root" data-composition-id="main" data-start="0" data-duration="60" data-width="720" data-height="1280" data-fps="30">
 <div id="moon" class="clip" data-start="0" data-duration="60" data-track-index="0"></div>
 <div class="clip star" style="left:70px;top:90px" data-start="0" data-duration="60" data-track-index="0">✦</div>
 <div class="clip star" style="left:220px;top:180px" data-start="0" data-duration="60" data-track-index="0">✦</div>
 <div class="clip star" style="left:430px;top:70px" data-start="0" data-duration="60" data-track-index="0">✦</div>
 <div id="cloud1" class="clip cloud" data-start="0" data-duration="60" data-track-index="1"></div>
 <div id="cloud2" class="clip cloud" data-start="0" data-duration="60" data-track-index="1"></div>
 <div class="clip bat" id="bat1" style="left:-90px;top:210px" data-start="0" data-duration="60" data-track-index="2">🦇</div>
 <div class="clip bat" id="bat2" style="left:760px;top:330px" data-start="0" data-duration="60" data-track-index="2">🦇</div>
 <div id="hill" class="clip" data-start="0" data-duration="60" data-track-index="3"></div>
 <div class="clip tree" style="left:-38px;bottom:300px" data-start="0" data-duration="60" data-track-index="4">🌳</div>
 <div class="clip tree" style="right:-58px;bottom:330px;transform:scaleX(-1)" data-start="0" data-duration="60" data-track-index="4">🌳</div>
 <div class="clip tomb" id="tomb1" style="left:38px;bottom:180px" data-start="0" data-duration="60" data-track-index="5">🪦</div>
 <div class="clip tomb" id="tomb2" style="right:42px;bottom:150px;font-size:88px" data-start="0" data-duration="60" data-track-index="5">🪦</div>
 <div class="clip tomb" id="tomb3" style="left:150px;bottom:70px;font-size:72px" data-start="0" data-duration="60" data-track-index="5">🪦</div>
 <div id="fog3" class="clip fog" data-start="0" data-duration="60" data-track-index="6"></div>
 <div id="caption" class="clip" data-start="0" data-duration="60" data-track-index="9">ZOMBIE!</div>
 <div id="zombie" class="clip" data-start="0" data-duration="60" data-track-index="8">
  <svg viewBox="0 0 500 760" width="500" height="760">
   <!-- legs shuffling -->
   <g id="legL"><path d="M205 520 L185 690 L150 690 L172 520 Z" fill="#33415c" stroke="#141c2c" stroke-width="6"/><ellipse cx="155" cy="700" rx="48" ry="18" fill="#222"/></g>
   <g id="legR"><path d="M295 520 L322 690 L356 690 L330 520 Z" fill="#2b3850" stroke="#141c2c" stroke-width="6"/><ellipse cx="355" cy="700" rx="48" ry="18" fill="#222"/></g>
   <!-- arms reaching toward camera: big hands -->
   <g id="armL">
     <path d="M170 300 Q70 330 42 430 L105 455 Q130 385 190 355 Z" fill="#6f9e57" stroke="#33512a" stroke-width="6"/>
     <g id="handL"><circle cx="66" cy="468" r="48" fill="#84b968" stroke="#33512a" stroke-width="6"/>
     <path d="M28 438 l-22-34 M52 428 l-8-44 M82 430 l8-44 M108 448 l30-30" stroke="#84b968" stroke-width="17" stroke-linecap="round"/>
     <path d="M28 438 l-22-34 M52 428 l-8-44 M82 430 l8-44 M108 448 l30-30" stroke="#33512a" stroke-width="3" stroke-linecap="round" fill="none"/></g>
   </g>
   <g id="armR">
     <path d="M330 300 Q430 330 458 430 L395 455 Q370 385 310 355 Z" fill="#6f9e57" stroke="#33512a" stroke-width="6"/>
     <g id="handR"><circle cx="434" cy="468" r="48" fill="#84b968" stroke="#33512a" stroke-width="6"/>
     <path d="M472 438 l22-34 M448 428 l8-44 M418 430 l-8-44 M392 448 l-30-30" stroke="#84b968" stroke-width="17" stroke-linecap="round"/></g>
   </g>
   <!-- torso torn shirt -->
   <path id="torso" d="M160 270 L340 270 L365 540 L300 505 L262 548 L220 500 L175 542 L138 520 Z" fill="#5b4a68" stroke="#2d2338" stroke-width="7"/>
   <path d="M205 330 l42 34 l-48 12 Z M300 410 l-38 30 l44 8 Z" fill="#84b968" stroke="#33512a" stroke-width="4"/>
   <path d="M235 275 l18 70 l20-70" fill="none" stroke="#2d2338" stroke-width="8"/>
   <!-- head -->
   <g id="head">
     <rect x="228" y="218" width="46" height="62" fill="#6f9e57"/>
     <ellipse cx="250" cy="150" rx="96" ry="112" fill="#8fbf6f" stroke="#33512a" stroke-width="7"/>
     <path d="M168 92 q30-62 82-58 q66-4 88 58 q-34-30-58-8 q-12-38-44-34 q-34 2-40 36 q-16-16-28 6Z" fill="#26301f"/>
     <circle cx="205" cy="148" r="25" fill="#f7f3c9"/><circle cx="298" cy="148" r="25" fill="#f7f3c9"/>
     <circle id="pupilL" cx="205" cy="152" r="10" fill="#7a1010"/><circle id="pupilR" cx="298" cy="152" r="10" fill="#7a1010"/>
     <path d="M172 118 q30-16 58-2 M272 116 q30-14 56 2" stroke="#26301f" stroke-width="10" fill="none" stroke-linecap="round"/>
     <path d="M250 160 l-14 38 q16 10 30 0" fill="none" stroke="#4d703c" stroke-width="6"/>
     <g id="jaw"><path d="M196 226 q54 34 108 0 l-10 42 q-44 20-88 0 Z" fill="#4d1f24" stroke="#26301f" stroke-width="5"/>
     <path d="M210 232 l10 20 l12-18 l12 20 l12-18 l12 18 l10-20" fill="#eee8c8"/></g>
     <path d="M318 196 q22 18 6 42" stroke="#7a1010" stroke-width="8" fill="none" stroke-linecap="round"/>
     <circle cx="182" cy="198" r="13" fill="#5d8a48"/><circle cx="322" cy="104" r="10" fill="#5d8a48"/>
   </g>
  </svg>
 </div>
 <div id="fog1" class="clip fog" data-start="0" data-duration="60" data-track-index="10"></div>
 <div id="fog2" class="clip fog" data-start="0" data-duration="60" data-track-index="10"></div>
 <div id="sub" class="clip" data-start="0" data-duration="60" data-track-index="11">Nó đang tiến lại gần…</div>
</div>
<script src="gsap.min.js"></script>
<script>
 const tl = gsap.timeline({paused:true});
 // ambience whole minute
 tl.fromTo("#cloud1",{x:0},{x:1250,duration:60,ease:"none"},0);
 tl.fromTo("#cloud2",{x:0},{x:1180,duration:60,ease:"none"},0);
 tl.fromTo("#moon",{y:0},{y:-46,duration:60,ease:"none"},0);
 for(let i=0;i<6;i++){
   tl.fromTo("#bat1",{x:i%2?850:-80,y:0},{x:i%2?-80:850,y:i%2?60:-50,duration:10,ease:"sine.inOut"},i*10);
   tl.fromTo("#bat2",{x:i%2?-850:80,y:0},{x:i%2?80:-850,y:i%2?-60:50,duration:10,ease:"sine.inOut"},i*10);
 }
 for(let i=0;i<12;i++){
   tl.fromTo("#fog1",{x:i%2?130:-130},{x:i%2?-130:130,duration:5,ease:"sine.inOut"},i*5);
   tl.fromTo("#fog2",{x:i%2?-110:110},{x:i%2?110:-110,duration:5,ease:"sine.inOut"},i*5);
   tl.fromTo("#fog3",{x:i%2?90:-90},{x:i%2?-90:90,duration:5,ease:"sine.inOut"},i*5);
 }
 // captions in acts
 tl.fromTo("#caption",{opacity:0,scale:.6},{opacity:1,scale:1,duration:.7,ease:"back.out(2)"},1);
 tl.to("#caption",{opacity:0,duration:.6},6);
 tl.call(()=>{document.getElementById("caption").textContent="GRAAAH!";},null,20);
 tl.fromTo("#caption",{opacity:0,scale:.6},{opacity:1,scale:1,duration:.7,ease:"back.out(2)"},20.1);
 tl.to("#caption",{opacity:0,duration:.6},26);
 tl.call(()=>{document.getElementById("caption").textContent="CHẠY ĐI!";},null,44);
 tl.fromTo("#caption",{opacity:0,scale:.6},{opacity:1,scale:1.15,duration:.7,ease:"back.out(2)"},44.1);
 tl.to("#caption",{opacity:0,duration:.6},51);
 tl.fromTo("#sub",{opacity:0},{opacity:1,duration:1},8);
 tl.to("#sub",{opacity:0,duration:1},18);
 tl.call(()=>{document.getElementById("sub").textContent="Càng lúc càng gần…";},null,30);
 tl.fromTo("#sub",{opacity:0},{opacity:1,duration:1},30.1);
 tl.to("#sub",{opacity:0,duration:1},42);
 // zombie approaches camera: scale up + descend, 4 surges with pauses/shudders
 tl.fromTo("#zombie",{scale:.52,y:-150,x:0,rotation:0,transformOrigin:"50% 88%"},{scale:.72,y:-88,x:-26,rotation:-2,duration:15,ease:"none"},0);
 tl.to("#zombie",{scale:.92,y:-30,x:24,rotation:2,duration:15,ease:"none"},15);
 tl.to("#zombie",{scale:1.14,y:38,x:-20,rotation:-2.5,duration:15,ease:"none"},30);
 tl.to("#zombie",{scale:1.42,y:128,x:14,rotation:2,duration:13,ease:"power1.in"},45);
 tl.to("#zombie",{scale:1.55,y:168,x:0,rotation:0,duration:2,ease:"power2.in"},58);
 // shuffling legs: alternate drag steps whole minute (1.25s cycle)
 for(let i=0;i<48;i++){const t=i*1.25, a=i%2;
   tl.fromTo("#legL",{rotation:a?13:-13,y:a?0:-16,transformOrigin:"205px 525px"},{rotation:a?-13:13,y:a?-16:0,transformOrigin:"205px 525px",duration:1.25,ease:"sine.inOut"},t);
   tl.fromTo("#legR",{rotation:a?-13:13,y:a?-16:0,transformOrigin:"300px 525px"},{rotation:a?13:-13,y:a?0:-16,transformOrigin:"300px 525px",duration:1.25,ease:"sine.inOut"},t);
 }
 // body bob + sway layered via torso/head groups
 for(let i=0;i<48;i++){const t=i*1.25,a=i%2;
   tl.fromTo("#torso",{rotation:a?2.4:-2.4,transformOrigin:"250px 540px"},{rotation:a?-2.4:2.4,transformOrigin:"250px 540px",duration:1.25,ease:"sine.inOut"},t);
 }
 // head lolling, faster near end
 for(let i=0;i<30;i++){const t=i*2,a=i%2;
   tl.fromTo("#head",{rotation:a?13:-15,x:a?8:-10,transformOrigin:"250px 245px"},{rotation:a?-15:13,x:a?-10:8,transformOrigin:"250px 245px",duration:2,ease:"sine.inOut"},t);
 }
 // jaw chomping
 for(let i=0;i<40;i++){const t=2+i*1.45;
   tl.fromTo("#jaw",{y:0},{y:15,duration:.55,ease:"sine.out"},t);
   tl.to("#jaw",{y:0,duration:.5,ease:"sine.in"},t+.62);
 }
 // arms reaching / clawing alternately, hands grow toward camera
 for(let i=0;i<30;i++){const t=i*2,a=i%2;
   tl.fromTo("#armL",{rotation:a?-10:7,scale:a?1.14:.94,transformOrigin:"175px 320px"},{rotation:a?7:-10,scale:a?.94:1.14,transformOrigin:"175px 320px",duration:2,ease:"sine.inOut"},t);
   tl.fromTo("#armR",{rotation:a?10:-7,scale:a?.94:1.14,transformOrigin:"325px 320px"},{rotation:a?-7:10,scale:a?1.14:.94,transformOrigin:"325px 320px",duration:2,ease:"sine.inOut"},t);
 }
 // pupils dart
 for(let i=0;i<15;i++){const t=3+i*4;
   tl.to("#pupilL,#pupilR",{x:i%3-1?11:-11,y:i%2?5:-4,duration:.5},t);
 }
 // lunge shudders at 20s, 44s, 57s (scale pulse on hands)
 [20,44,57].forEach(t=>{
   tl.to("#handL,#handR",{scale:1.35,transformOrigin:"50% 50%",duration:.45,ease:"power2.out"},t);
   tl.to("#handL,#handR",{scale:1,duration:.6,ease:"sine.inOut"},t+.55);
 });
 window.__timelines=window.__timelines||{}; window.__timelines["main"]=tl;
</script></body></html>
HTMLEOF
cp "$PWD/proj/index.html" "$OUT/index.html"
timeout 300 $HF lint "$PWD/proj" || echo "WARN lint exit=$?"
T_RENDER=$(date +%s); RENDER_OK=0
for q in standard draft; do
  echo "render quality=$q"
  if timeout 1500 $HF render "$PWD/proj" --fps 30 --quality "$q" -o "$OUT/zombie.mp4"; then RENDER_OK=1; QUALITY="$q"; break; fi
  echo "WARN render $q loi"
done
RENDER_S=$(( $(date +%s) - T_RENDER ))
[ "$RENDER_OK" -eq 1 ] && [ -s "$OUT/zombie.mp4" ] || { ERR="render loi"; METRIC="render_s=$RENDER_S"; finish; }
echo "render xong ${RENDER_S}s quality=$QUALITY"
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames -show_entries format=duration,size -of default=noprint_wrappers=1 "$OUT/zombie.mp4" | tee "$OUT/ffprobe.txt"
for spec in "3 frame-start" "20 frame-mid1" "40 frame-mid2" "57 frame-end"; do set -- $spec; ffmpeg -y -v error -ss "$1" -i "$OUT/zombie.mp4" -frames:v 1 "$OUT/$2.png"; done
cp -f "$OUT/zombie.mp4" "$OUT/cat.mp4"; cp -f "$OUT/frame-mid1.png" "$OUT/frame-jump.png"
python3 -m pip install -q pillow 2>/dev/null || true
python3 - "$OUT" <<'PYEOF' | tee "$OUT/framediff.txt"
import sys
from PIL import Image, ImageChops
out=sys.argv[1]
def load(n): return Image.open(f"{out}/{n}").convert("RGB")
a,b,c,d=[load(n) for n in ("frame-start.png","frame-mid1.png","frame-mid2.png","frame-end.png")]
def mad(x,y):
 dd=ImageChops.difference(x,y).convert("L"); h=dd.histogram(); n=x.width*x.height
 return sum(i*h[i] for i in range(256))/n
print(f"diff start-mid1={mad(a,b):.2f} mid1-mid2={mad(b,c):.2f} mid2-end={mad(c,d):.2f} start-end={mad(a,d):.2f} (0-255)")
PYEOF
DUR=$(grep -oP 'duration=\K[0-9.]+' "$OUT/ffprobe.txt" | head -1)
W=$(grep -oP '^width=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
H=$(grep -oP '^height=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
METRIC="render_s=$RENDER_S quality=$QUALITY duration=$DUR size=${W}x${H} $(cat "$OUT/framediff.txt") video_bytes=$(wc -c < "$OUT/zombie.mp4")"
python3 -c "import sys; d=float('${DUR:-0}'); sys.exit(0 if 59<=d<=61 and '${W:-0}'=='720' and '${H:-0}'=='1280' else 1)" && STATUS="PASS" || ERR="duration/size khong dat duration=$DUR ${W}x${H}"
ls -lh "$OUT"
finish
