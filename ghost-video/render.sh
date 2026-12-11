#!/usr/bin/env bash
# Video ma 60s 1080x1920 30fps — HyperFrames 0.10.32 (telemetry OFF, cam events).
# Canh: dem trang, nha hoang cua so chop, suong troi, ma luot, jumpscare + "DUNG NHIN LAI".
# Audio synth bang python stdlib (drone/gio/chuong/tim dap/sting), loudnorm -16 LUFS.
set -u
export HYPERFRAMES_NO_TELEMETRY=1
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s)
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS="FAIL"; ERR=""; METRIC=""
finish() {
  local total=$(( $(date +%s) - T0 ))
  { echo "engine=hyperframes@0.10.32"; echo "status=$STATUS";
    echo "total_seconds=$total"; echo "metric=$METRIC"; echo "error=$ERR"; } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = "PASS" ] && exit 0 || exit 1
}
echo "== ghost video $(date -u +%FT%TZ) =="
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; }
node --version; ffmpeg -version | head -1
HF="npx --yes hyperframes@0.10.32"
timeout 600 $HF --version || true
rm -rf "$PWD/proj"
timeout 600 $HF init "$PWD/proj" --example blank --non-interactive --skip-skills \
  || { ERR="hyperframes init loi"; finish; }
timeout 300 curl -fsSL -o "$PWD/proj/gsap.min.js" \
  https://cdn.jsdelivr.net/npm/gsap@3.12.5/dist/gsap.min.js \
  || { ERR="tai gsap loi"; finish; }

cat > "$PWD/proj/index.html" <<'HTMLEOF'
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=1080, height=1920">
<style>
  html,body{margin:0;padding:0;background:#000;overflow:hidden}
  #root{position:relative;width:1080px;height:1920px;overflow:hidden;
    background:linear-gradient(#050914 0%,#0b1230 45%,#16204a 70%,#0a0f22 100%);
    font-family:Georgia,'Times New Roman',serif}
  .clip{position:absolute}
  .star{background:#dfe8ff;border-radius:50%}
  #moon{width:230px;height:230px;border-radius:50%;left:730px;top:130px;
    background:radial-gradient(circle at 38% 35%,#fffbe8,#e8e0b8 55%,#b8ad82);
    box-shadow:0 0 90px 45px rgba(240,230,180,.35)}
  #moonshadow{width:210px;height:210px;border-radius:50%;left:800px;top:105px;background:#0b1230;opacity:.55}
  .cloud{background:rgba(16,22,48,.88);border-radius:120px;filter:blur(6px)}
  #cloud1{width:760px;height:150px;left:-500px;top:210px}
  #cloud2{width:560px;height:120px;left:900px;top:430px}
  /* nha hoang */
  #house{left:240px;top:760px;width:600px;height:760px}
  #roof{left:-40px;top:0;width:680px;height:300px;background:#0d0d18;
    clip-path:polygon(50% 0,100% 100%,0 100%)}
  #tower{left:430px;top:-150px;width:190px;height:430px;background:#111122}
  #towerroof{left:405px;top:-330px;width:240px;height:200px;background:#0d0d18;
    clip-path:polygon(50% 0,100% 100%,0 100%)}
  #walls{left:30px;top:270px;width:540px;height:490px;background:#181830}
  .win{width:92px;height:140px;background:#0a0a14;border:6px solid #26264a;border-radius:46px 46px 4px 4px}
  #win1{left:90px;top:360px} #win2{left:390px;top:360px}
  #win3{left:465px;top:-90px;width:80px;height:120px}
  .winlight{inset:0;background:radial-gradient(circle at 50% 60%,#ffd76a,#b8641e 75%);opacity:0}
  #door{left:235px;top:540px;width:120px;height:220px;background:#08080f;border-radius:60px 60px 0 0;
    border:5px solid #26264a;transform-origin:left center}
  /* cay chet */
  #tree{left:60px;top:980px;width:26px;height:560px;background:#07070f;border-radius:12px;transform-origin:bottom center}
  .branch{height:16px;background:#07070f;border-radius:8px;transform-origin:left center}
  #br1{left:70px;top:1080px;width:300px;transform:rotate(-38deg)}
  #br2{left:70px;top:1180px;width:240px;transform:rotate(24deg)}
  #br3{left:65px;top:990px;width:210px;transform:rotate(-62deg)}
  #ground{left:0;right:0;bottom:0;height:430px;background:linear-gradient(#101736,#05070f)}
  .tomb{width:96px;height:150px;background:#2a2f4a;border-radius:48px 48px 6px 6px;opacity:.9}
  #tomb1{left:110px;top:1560px;transform:rotate(-6deg)}
  #tomb2{left:860px;top:1600px;transform:rotate(5deg)}
  #tomb3{left:720px;top:1500px;width:76px;height:120px;transform:rotate(-3deg)}
  .fog{background:rgba(210,222,245,.34);border-radius:50%;filter:blur(38px)}
  #fog1{width:1200px;height:230px;left:-700px;top:1420px}
  #fog2{width:1000px;height:200px;left:800px;top:1620px}
  #fog3{width:900px;height:180px;left:-500px;top:1180px;opacity:.6}
  .bat{color:#05070f;font-size:64px;font-weight:900}
  /* con ma */
  #ghost{left:390px;top:820px;width:300px;height:430px;opacity:0;filter:drop-shadow(0 0 42px rgba(190,220,255,.75))}
  #gbody{inset:0;background:linear-gradient(rgba(245,250,255,.96),rgba(196,216,245,.82));
    border-radius:150px 150px 26px 26px}
  .gtail{bottom:-34px;width:74px;height:64px;background:rgba(196,216,245,.82);
    clip-path:polygon(0 0,100% 0,50% 100%)}
  #gt1{left:6px}#gt2{left:82px}#gt3{left:158px}#gt4{left:226px}
  .geye{top:150px;width:44px;height:74px;background:#05070f;border-radius:50%}
  #ge1{left:78px}#ge2{left:178px}
  .gpupil{top:178px;width:16px;height:16px;background:#ff2a2a;border-radius:50%;opacity:0;
    box-shadow:0 0 18px 6px rgba(255,40,40,.8)}
  #gp1{left:92px}#gp2{left:192px}
  #gmouth{left:122px;top:252px;width:56px;height:92px;background:#05070f;border-radius:50%}
  .garm{top:230px;width:130px;height:44px;background:rgba(230,242,255,.9);border-radius:22px}
  #ga1{left:-104px;transform:rotate(28deg)} #ga2{left:274px;transform:rotate(-28deg)}
  #title{left:0;right:0;top:300px;text-align:center;color:#e8ecff;font-size:150px;font-weight:900;
    letter-spacing:22px;text-shadow:0 0 44px rgba(150,180,255,.85);opacity:0}
  #warn{left:0;right:0;bottom:210px;text-align:center;color:#ffdfdf;font-size:96px;font-weight:900;
    letter-spacing:8px;text-shadow:0 0 38px rgba(255,30,30,.95);opacity:0}
  #black{inset:0;background:#000;opacity:0}
  #vignette{inset:0;background:radial-gradient(circle at 50% 46%,transparent 42%,rgba(0,0,0,.72) 100%)}
</style>
</head>
<body>
<div id="root" data-composition-id="main" data-start="0" data-duration="60"
     data-width="1080" data-height="1920" data-fps="30">
  <div id="stars" class="clip" data-start="0" data-duration="60" data-track-index="0"></div>
  <div id="moon" class="clip" data-start="0" data-duration="60" data-track-index="1"></div>
  <div id="moonshadow" class="clip" data-start="0" data-duration="60" data-track-index="1"></div>
  <div id="cloud1" class="clip cloud" data-start="0" data-duration="60" data-track-index="2"></div>
  <div id="cloud2" class="clip cloud" data-start="0" data-duration="60" data-track-index="2"></div>
  <div id="house" class="clip" data-start="0" data-duration="60" data-track-index="3">
    <div id="towerroof" class="clip"></div><div id="tower" class="clip"></div>
    <div id="roof" class="clip"></div><div id="walls" class="clip"></div>
    <div id="win1" class="clip win"><div class="clip winlight" id="wl1"></div></div>
    <div id="win2" class="clip win"><div class="clip winlight" id="wl2"></div></div>
    <div id="win3" class="clip win"><div class="clip winlight" id="wl3"></div></div>
    <div id="door" class="clip"></div>
  </div>
  <div id="tree" class="clip" data-start="0" data-duration="60" data-track-index="4"></div>
  <div id="br1" class="clip branch" data-start="0" data-duration="60" data-track-index="4"></div>
  <div id="br2" class="clip branch" data-start="0" data-duration="60" data-track-index="4"></div>
  <div id="br3" class="clip branch" data-start="0" data-duration="60" data-track-index="4"></div>
  <div id="ground" class="clip" data-start="0" data-duration="60" data-track-index="5"></div>
  <div id="tomb1" class="clip tomb" data-start="0" data-duration="60" data-track-index="6"></div>
  <div id="tomb2" class="clip tomb" data-start="0" data-duration="60" data-track-index="6"></div>
  <div id="tomb3" class="clip tomb" data-start="0" data-duration="60" data-track-index="6"></div>
  <div id="bat1" class="clip bat" data-start="0" data-duration="60" data-track-index="7" style="left:-120px;top:520px">⌒⌒</div>
  <div id="bat2" class="clip bat" data-start="0" data-duration="60" data-track-index="7" style="left:1120px;top:660px">⌒⌒</div>
  <div id="fog3" class="clip fog" data-start="0" data-duration="60" data-track-index="8"></div>
  <div id="ghost" class="clip" data-start="0" data-duration="60" data-track-index="9">
    <div id="gbody" class="clip"></div>
    <div id="gt1" class="clip gtail"></div><div id="gt2" class="clip gtail"></div>
    <div id="gt3" class="clip gtail"></div><div id="gt4" class="clip gtail"></div>
    <div id="ga1" class="clip garm"></div><div id="ga2" class="clip garm"></div>
    <div id="ge1" class="clip geye"></div><div id="ge2" class="clip geye"></div>
    <div id="gp1" class="clip gpupil"></div><div id="gp2" class="clip gpupil"></div>
    <div id="gmouth" class="clip"></div>
  </div>
  <div id="fog1" class="clip fog" data-start="0" data-duration="60" data-track-index="10"></div>
  <div id="fog2" class="clip fog" data-start="0" data-duration="60" data-track-index="10"></div>
  <div id="title" class="clip" data-start="0" data-duration="60" data-track-index="11">NHÀ MA</div>
  <div id="warn" class="clip" data-start="0" data-duration="60" data-track-index="12">ĐỪNG NHÌN LẠI</div>
  <div id="vignette" class="clip" data-start="0" data-duration="60" data-track-index="13"></div>
  <div id="black" class="clip" data-start="0" data-duration="60" data-track-index="14"></div>
</div>
<script src="gsap.min.js"></script>
<script>
  // sao xac dinh (khong random luc seek)
  const stars = document.getElementById("stars");
  let seed = 42;
  const rnd = () => { seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648; };
  for (let i = 0; i < 130; i++) {
    const s = document.createElement("div");
    s.className = "clip star";
    const sz = 3 + Math.floor(rnd() * 5);
    s.style.cssText = `left:${Math.floor(rnd()*1060)}px;top:${Math.floor(rnd()*1050)}px;width:${sz}px;height:${sz}px;opacity:${0.35+rnd()*0.65}`;
    stars.appendChild(s);
  }
  const tl = gsap.timeline({ paused: true });
  // trang troi + may qua trang, sao nhap nhay
  tl.fromTo("#moon", {x:0,y:0}, {x:-190,y:110,duration:60,ease:"none"}, 0);
  tl.fromTo("#moonshadow", {x:0,y:0}, {x:-190,y:110,duration:60,ease:"none"}, 0);
  tl.fromTo("#cloud1", {x:0}, {x:1900,duration:60,ease:"none"}, 0);
  tl.fromTo("#cloud2", {x:0}, {x:-1800,duration:60,ease:"none"}, 0);
  for (let i=0;i<15;i++) tl.fromTo("#stars",{opacity:i%2?0.55:1},{opacity:i%2?1:0.55,duration:4,ease:"sine.inOut"},i*4);
  // cay rung, doi bay
  for (let i=0;i<20;i++) tl.fromTo("#tree",{rotation:i%2?1.6:-1.6},{rotation:i%2?-1.6:1.6,duration:3,ease:"sine.inOut"},i*3);
  tl.fromTo("#bat1",{x:0,y:0},{x:1350,y:-190,duration:17,ease:"none"},6);
  tl.fromTo("#bat1",{x:1350,y:-190},{x:60,y:40,duration:15,ease:"none"},31);
  tl.fromTo("#bat2",{x:0,y:0},{x:-1300,y:-140,duration:19,ease:"none"},14);
  tl.fromTo("#bat2",{x:-1300,y:-140},{x:-80,y:30,duration:14,ease:"none"},40);
  // suong troi lien tuc 2 chieu
  tl.fromTo("#fog1",{x:0},{x:1500,duration:60,ease:"none"},0);
  tl.fromTo("#fog2",{x:0},{x:-1600,duration:60,ease:"none"},0);
  tl.fromTo("#fog3",{x:0},{x:1400,duration:60,ease:"none"},0);
  // den cua so chop tat bat thuong
  const flick = (id, times) => times.forEach(([t,o,d]) =>
    tl.fromTo(id,{opacity:o===1?0:0.95},{opacity:o,duration:d,ease:"none"},t));
  flick("#wl1",[[2,1,.12],[2.4,0,.1],[3.1,1,.5],[6,0,.15],[11,1,.2],[11.5,0,.1],[18,1,2.5],[24,0,.2],[33,1,.15],[33.6,0,.1],[44,1,1.5],[48,0,.1],[49,1,.2],[50,0,.1]]);
  flick("#wl2",[[5,1,1.2],[9,0,.15],[15,1,.15],[15.6,0,.1],[26,1,3],[32,0,.2],[39,1,.2],[40,0,.1],[46,1,.8],[47.5,0,.1],[50.5,1,.15],[51.2,0,.1]]);
  flick("#wl3",[[8,1,5],[13.5,0,.3],[21,1,.2],[22,0,.1],[36,1,2],[41,0,.2],[47,1,.3],[48,0,.1]]);
  // cua keo mo dan
  tl.fromTo("#door",{rotationY:0},{rotationY:-38,duration:7,ease:"sine.inOut"},18);
  tl.fromTo("#door",{rotationY:-38},{rotationY:0,duration:0.35,ease:"power2.in"},43);
  // tieu de
  tl.fromTo("#title",{opacity:0,y:40},{opacity:1,y:0,duration:1.6,ease:"power2.out"},1);
  tl.to("#title",{opacity:0,duration:1.4},7);
  // MA: hien mo o cua so thap (8-15), luot qua san (15-30), tien gan (30-52), jumpscare (52+)
  tl.fromTo("#ghost",{opacity:0,x:210,y:-90,scale:.42},{opacity:.92,x:210,y:-120,scale:.42,duration:2.4,ease:"sine.out"},8);
  tl.to("#ghost",{opacity:0,duration:1.2},13.8);
  tl.fromTo("#ghost",{opacity:0,x:-620,y:250,scale:.72},{opacity:.96,x:-80,y:170,scale:.78,duration:7,ease:"sine.inOut"},15);
  tl.to("#ghost",{x:430,y:270,scale:.85,duration:8,ease:"sine.inOut"},22);
  tl.to("#ghost",{x:60,y:120,scale:1.05,duration:7,ease:"sine.inOut"},30);
  tl.to("#ghost",{x:-40,y:60,scale:1.35,rotation:-4,duration:6,ease:"sine.inOut"},37);
  tl.to("#ghost",{x:30,y:20,scale:1.7,rotation:4,duration:5,ease:"sine.inOut"},43);
  tl.to("#ghost",{x:0,y:-10,scale:2.05,rotation:0,duration:4,ease:"power1.in"},48);
  // nhap nhay than ma + tay vay lien tuc
  for (let i=0;i<30;i++) tl.fromTo("#gbody",{y:i%2?16:-16},{y:i%2?-16:16,duration:2,ease:"sine.inOut"},i*2);
  for (let i=0;i<20;i++) {
    tl.fromTo("#ga1",{rotation:i%2?52:8},{rotation:i%2?8:52,duration:3,ease:"sine.inOut"},i*3);
    tl.fromTo("#ga2",{rotation:i%2?-8:-52},{rotation:i%2?-52:-8,duration:3,ease:"sine.inOut"},i*3);
  }
  // mat do + mieng ha to dan
  tl.fromTo(".gpupil",{opacity:0},{opacity:1,duration:2},34);
  tl.fromTo("#gmouth",{scaleY:.55},{scaleY:1.45,duration:9,ease:"sine.inOut"},38);
  tl.fromTo(".geye",{scaleY:.8},{scaleY:1.3,duration:9,ease:"sine.inOut"},38);
  // JUMPSCARE 52s: phong to + rung + chop den
  tl.to("#ghost",{scale:3.6,y:-160,duration:.45,ease:"power3.in"},52);
  for (let i=0;i<14;i++)
    tl.fromTo("#ghost",{x:i%2?26:-26},{x:i%2?-26:26,duration:.16,ease:"none"},52.5+i*.16);
  tl.to("#ghost",{x:0,scale:3.25,duration:1.2,ease:"sine.out"},54.8);
  flick("#black",[[52.05,0.85,.07],[52.25,0,.07],[52.55,0.7,.07],[52.8,0,.1],[56.5,0.55,.09],[56.8,0,.12]]);
  tl.fromTo("#warn",{opacity:0,scale:.8},{opacity:1,scale:1,duration:.7,ease:"power2.out"},54);
  tl.to("#black",{opacity:1,duration:1.1,ease:"power1.in"},58.9);
  window.__timelines = window.__timelines || {};
  window.__timelines["main"] = tl;
</script>
</body>
</html>
HTMLEOF
cp "$PWD/proj/index.html" "$OUT/index.html"
timeout 300 $HF lint "$PWD/proj" || echo "WARN lint exit=$? (van render)"

# --- audio synth: drone + gio + chuong + tim dap + sting jumpscare ---
python3 - <<'PYEOF'
import math, random, struct, wave
sr = 44100; dur = 60; n = sr * dur
random.seed(7)
wind = 0.0; out = []
bells = [10, 25, 40]
for i in range(n):
    t = i / sr
    drone = 0.16*math.sin(2*math.pi*55*t) + 0.13*math.sin(2*math.pi*58.27*t) \
          + 0.05*math.sin(2*math.pi*110*t + 0.6*math.sin(2*math.pi*0.13*t))
    wind += 0.02 * (random.uniform(-1,1) - wind)
    gust = 0.5 + 0.5*math.sin(2*math.pi*0.07*t + 1.3)
    v = drone*(0.75+0.25*math.sin(2*math.pi*0.11*t)) + wind*0.55*gust
    for b in bells:  # chuong xa
        dt = t - b
        if 0 <= dt < 6:
            v += 0.20*math.exp(-dt*0.9)*(math.sin(2*math.pi*196*dt)
                 + 0.5*math.sin(2*math.pi*392*dt) + 0.25*math.sin(2*math.pi*587*dt))
    if t > 42:  # tim dap nhanh dan truoc jumpscare
        beat = 1.0 - (t-42)/22.0
        ph = (t % beat)
        if ph < 0.14:
            v += 0.5*math.sin(2*math.pi*52*ph)*math.exp(-ph*22)
    dt = t - 52.0  # sting jumpscare
    if 0 <= dt < 3.2:
        env = math.exp(-dt*1.15)
        v += env*(0.34*math.sin(2*math.pi*(1180-260*dt)*dt)
                  + 0.30*math.sin(2*math.pi*1244*dt) + 0.26*math.sin(2*math.pi*1318*dt)
                  + 0.35*random.uniform(-1,1)*math.exp(-dt*3.5))
    if t > 57.5:
        v *= max(0.0, (60-t)/2.5)
    out.append(max(-0.92, min(0.92, v)))
with wave.open("out/ghost-audio.wav","wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr)
    w.writeframes(b"".join(struct.pack("<h", int(x*32767)) for x in out))
print("audio synth xong", len(out), "samples")
PYEOF

# --- render hinh (do gio rieng) ---
T_RENDER=$(date +%s); RENDER_OK=0
for q in standard draft; do
  echo "render thu --quality $q"
  if timeout 1200 $HF render "$PWD/proj" --fps 30 --quality "$q" -o "$OUT/video-silent.mp4"; then
    RENDER_OK=1; QUALITY="$q"; break
  fi
  echo "WARN render quality=$q loi exit=$?"
done
RENDER_S=$(( $(date +%s) - T_RENDER ))
[ "$RENDER_OK" -eq 1 ] && [ -s "$OUT/video-silent.mp4" ] \
  || { ERR="render loi"; METRIC="render_s=$RENDER_S"; finish; }
echo "render xong ${RENDER_S}s quality=$QUALITY"

# --- ghep audio loudnorm -16 LUFS, khoa dung 60s ---
timeout 600 ffmpeg -y -v error -i "$OUT/video-silent.mp4" -i "$OUT/ghost-audio.wav" \
  -map 0:v -map 1:a -c:v copy -af loudnorm=I=-16:TP=-1.5:LRA=11 \
  -c:a aac -b:a 160k -ar 44100 -t 60 -movflags +faststart "$OUT/video-ma-60s.mp4" \
  || { ERR="mux audio loi"; METRIC="render_s=$RENDER_S"; finish; }

ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames \
  -show_entries format=duration,size -of default=noprint_wrappers=1 "$OUT/video-ma-60s.mp4" \
  | tee "$OUT/ffprobe.txt"
timeout 300 ffmpeg -i "$OUT/video-ma-60s.mp4" -af loudnorm=print_format=json -f null - 2>&1 \
  | tail -20 | tee "$OUT/loudness.txt"
timeout 300 ffmpeg -i "$OUT/video-ma-60s.mp4" -af volumedetect -f null - 2>&1 \
  | grep -E "mean_volume|max_volume" | tee -a "$OUT/loudness.txt"
for spec in "2 frame-start" "30 frame-mid" "55 frame-jump"; do
  set -- $spec
  timeout 120 ffmpeg -y -v error -ss "$1" -i "$OUT/video-ma-60s.mp4" -frames:v 1 "$OUT/$2.png"
done
timeout 300 python3 -m pip install -q pillow || true
python3 - "$OUT" <<'PYEOF' | tee "$OUT/framediff.txt"
import sys
try:
    from PIL import Image, ImageChops
except ImportError:
    print("diff=khong-do-duoc (thieu pillow)"); raise SystemExit
out = sys.argv[1]
def load(n): return Image.open(f"{out}/{n}").convert("RGB")
a,b,c = load("frame-start.png"), load("frame-mid.png"), load("frame-jump.png")
def mad(x,y):
    d = ImageChops.difference(x,y).convert("L"); h = d.histogram()
    return sum(i*h[i] for i in range(256))/(x.width*x.height)
def bright(x):
    g = x.convert("L"); h = g.histogram()
    return sum(i*h[i] for i in range(256))/(x.width*x.height)
print(f"diff start-mid={mad(a,b):.2f} mid-jump={mad(b,c):.2f} start-jump={mad(a,c):.2f} "
      f"bright start={bright(a):.1f} mid={bright(b):.1f} jump={bright(c):.1f} (0-255)")
PYEOF

DUR=$(grep -oP 'duration=\K[0-9.]+' "$OUT/ffprobe.txt" | head -1)
W=$(grep -oP '^width=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
H=$(grep -oP '^height=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
FPS=$(grep -oP 'r_frame_rate=\K[0-9/]+' "$OUT/ffprobe.txt" | head -1)
METRIC="render_s=$RENDER_S quality=$QUALITY duration=$DUR size=${W}x${H} fps=$FPS $(cat "$OUT/framediff.txt") $(grep -E 'mean_volume|max_volume' "$OUT/loudness.txt" | tr '\n' ' ') video_bytes=$(wc -c < "$OUT/video-ma-60s.mp4")"
python3 -c "
import sys
d=float('${DUR:-0}')
sys.exit(0 if 59.5 <= d <= 60.5 and '${W:-0}'=='1080' and '${H:-0}'=='1920' else 1)" \
  && STATUS="PASS" || ERR="duration/size khong dat (duration=$DUR ${W}x${H})"
rm -f "$OUT/video-silent.mp4" "$OUT/ghost-audio.wav"
ls -lh "$OUT"
finish
