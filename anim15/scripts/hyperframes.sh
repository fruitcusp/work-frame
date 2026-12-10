#!/usr/bin/env bash
# anim15 test: heygen-com/hyperframes @ 50e86fe tag v0.10.32 (Apache-2.0) — ubuntu-latest.
# Cai qua npm package "hyperframes" ghim 0.10.32 (README: npx hyperframes init/render,
# Node 22+, FFmpeg). HYPERFRAMES_NO_TELEMETRY=1; CAM lenh events (khong bao gio goi).
# Project hoat hinh HTML 60s 1280x720 30fps chuyen dong lien tuc -> render MP4, do gio,
# ffprobe + trich 3 frame + frame diff.
set -u
export HYPERFRAMES_NO_TELEMETRY=1
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s)
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="heygen-com/hyperframes"; COMMIT="50e86fe"; STATUS="FAIL"; ERR=""; METRIC=""
finish() {
  local total=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "status=$STATUS";
    echo "total_seconds=$total"; echo "metric=$METRIC"; echo "error=$ERR";
    echo "license=Apache-2.0"; } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = "PASS" ] && exit 0 || exit 1
}
echo "== hyperframes test $(date -u +%FT%TZ) =="
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; }
ffmpeg -version | head -1

# --- Node >= 22 (README yeu cau); thieu thi tai ban 22 chinh thuc vao /tmp ---
NODE_MAJOR=$(node -v 2>/dev/null | sed 's/v\([0-9]*\).*/\1/')
if [ "${NODE_MAJOR:-0}" -lt 22 ]; then
  echo "node hien tai: $(node -v 2>/dev/null || echo none) -> tai Node 22"
  timeout 600 curl -fsSL -o /tmp/node.tar.xz https://nodejs.org/dist/v22.14.0/node-v22.14.0-linux-x64.tar.xz \
    || { ERR="tai Node 22 loi"; finish; }
  tar -xJf /tmp/node.tar.xz -C /tmp && export PATH="/tmp/node-v22.14.0-linux-x64/bin:$PATH"
fi
node --version; npm --version

# --- clone ghim commit de doi chieu README/package.json (khong build tu source) ---
rm -rf "$PWD/repo"
timeout 900 git clone --filter=blob:none --no-checkout https://github.com/heygen-com/hyperframes.git "$PWD/repo" \
  || echo "WARN clone doi chieu loi (van tiep tuc bang npm pinned)"
if [ -d "$PWD/repo/.git" ]; then
  git -C "$PWD/repo" checkout -q "$COMMIT" && echo "HEAD: $(git -C "$PWD/repo" rev-parse HEAD)"
  grep -m1 '"version"' "$PWD/repo/package.json" 2>/dev/null || true
  grep -m3 -i "npx hyperframes" "$PWD/repo/README.md" 2>/dev/null || true
fi

HF="npx --yes hyperframes@0.10.32"
timeout 600 $HF --version || timeout 600 $HF --help | head -30

# --- scaffold project ---
rm -rf "$PWD/proj"
timeout 600 $HF init "$PWD/proj" --example blank --non-interactive --skip-skills \
  || { ERR="hyperframes init loi"; finish; }
ls -la "$PWD/proj"

# GSAP tai ve local (tranh phu thuoc CDN luc render)
timeout 300 curl -fsSL -o "$PWD/proj/gsap.min.js" \
  https://cdn.jsdelivr.net/npm/gsap@3.12.5/dist/gsap.min.js \
  || { ERR="tai gsap loi"; finish; }

# --- composition 60s: mat troi theo cung, bong nay, hinh quay, may troi, troi toi dan,
#     thanh tien trinh, chu theo moc 10s. Timeline paused + window.__timelines (contract HF). ---
cat > "$PWD/proj/index.html" <<'HTMLEOF'
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=1280, height=720">
<style>
  html,body{margin:0;padding:0;background:#000;overflow:hidden}
  #root{position:relative;width:1280px;height:720px;overflow:hidden;background:#78beeb;font-family:Arial,sans-serif}
  .clip{position:absolute}
  #dusk{inset:0;background:#2d376e;opacity:0}
  #sun{width:150px;height:150px;border-radius:50%;background:#facd3c;left:60px;top:470px}
  .cloud{background:#fff;border-radius:60px;opacity:.92}
  #cloud1{width:300px;height:90px;left:-320px;top:90px}
  #cloud2{width:220px;height:70px;left:-260px;top:190px}
  #ground{left:0;right:0;bottom:0;height:180px;background:#469b50}
  #sea{left:0;right:0;bottom:0;height:80px;background:#236eb4;transform-origin:bottom}
  #ball{width:110px;height:110px;border-radius:50%;background:#d73737;left:95px;top:505px;
        background-image:radial-gradient(circle at 35% 35%, #ff8a7a, #d73737 60%)}
  #spinner{width:130px;height:130px;border-radius:16px;background:#f08c23;left:575px;top:265px}
  #bar-wrap{left:90px;top:48px;width:1100px;height:26px;border-radius:13px;background:rgba(0,0,0,.25)}
  #bar{left:0;top:0;width:1100px;height:26px;border-radius:13px;background:#1e1e1e;transform-origin:left;transform:scaleX(0)}
  #caption{left:0;right:0;bottom:200px;text-align:center;color:#fff;font-size:44px;font-weight:700;
           text-shadow:0 2px 10px rgba(0,0,0,.45);opacity:0}
</style>
</head>
<body>
<div id="root" data-composition-id="main" data-start="0" data-duration="60"
     data-width="1280" data-height="720" data-fps="30">
  <div id="dusk" class="clip" data-start="0" data-duration="60" data-track-index="0"></div>
  <div id="sun" class="clip" data-start="0" data-duration="60" data-track-index="1"></div>
  <div id="cloud1" class="clip cloud" data-start="0" data-duration="60" data-track-index="2"></div>
  <div id="cloud2" class="clip cloud" data-start="0" data-duration="60" data-track-index="2"></div>
  <div id="ground" class="clip" data-start="0" data-duration="60" data-track-index="3"></div>
  <div id="sea" class="clip" data-start="0" data-duration="60" data-track-index="4"></div>
  <div id="spinner" class="clip" data-start="0" data-duration="60" data-track-index="5"></div>
  <div id="ball" class="clip" data-start="0" data-duration="60" data-track-index="6"></div>
  <div id="bar-wrap" class="clip" data-start="0" data-duration="60" data-track-index="7">
    <div id="bar"></div>
  </div>
  <div id="caption" class="clip" data-start="0" data-duration="60" data-track-index="8"></div>
</div>
<script src="gsap.min.js"></script>
<script>
  const tl = gsap.timeline({ paused: true });
  // troi toi dan o nua sau
  tl.fromTo("#dusk", {opacity: 0}, {opacity: 0.85, duration: 20, ease: "none"}, 35);
  // mat troi theo cung tron 60s (12 chang 5s)
  for (let i = 0; i < 12; i++) {
    const x0 = i * (1040 / 12), x1 = (i + 1) * (1040 / 12);
    const y0 = -Math.sin(i / 12 * Math.PI) * 380, y1 = -Math.sin((i + 1) / 12 * Math.PI) * 380;
    tl.fromTo("#sun", {x: x0, y: y0}, {x: x1, y: y1, duration: 5, ease: "sine.inOut"}, i * 5);
  }
  tl.fromTo("#cloud1", {x: 0}, {x: 1750, duration: 60, ease: "none"}, 0);
  tl.fromTo("#cloud2", {x: 0}, {x: 1150, duration: 60, ease: "none"}, 0);
  // song bien nhap nho lien tuc
  for (let i = 0; i < 20; i++) {
    tl.fromTo("#sea", {scaleY: i % 2 ? 1.25 : 0.85},
      {scaleY: i % 2 ? 0.85 : 1.25, duration: 3, ease: "sine.inOut"}, i * 3);
  }
  // hinh vuong quay 2 vong + phong to thu nho
  tl.fromTo("#spinner", {rotation: 0}, {rotation: 720, duration: 60, ease: "none"}, 0);
  tl.fromTo("#spinner", {scale: 0.6}, {scale: 1.3, duration: 30, ease: "sine.inOut"}, 0);
  tl.fromTo("#spinner", {scale: 1.3}, {scale: 0.6, duration: 30, ease: "sine.inOut"}, 30);
  // bong nay qua lai: 12 chang, xen ke cao thap, quay theo
  for (let i = 0; i < 12; i++) {
    const x0 = i * (980 / 12), x1 = (i + 1) * (980 / 12);
    const y0 = i % 2 ? -260 : 0, y1 = (i + 1) % 2 ? -260 : 0;
    tl.fromTo("#ball", {x: x0, y: y0}, {x: x1, y: y1, duration: 5, ease: "sine.inOut"}, i * 5);
  }
  tl.fromTo("#ball", {rotation: 0}, {rotation: 1080, duration: 60, ease: "none"}, 0);
  tl.fromTo("#bar", {scaleX: 0}, {scaleX: 1, duration: 60, ease: "none"}, 0);
  // chu theo moc 10 giay
  const lines = ["Giây 0 — mặt trời mọc", "Giây 10 — bóng nảy qua đồng cỏ",
    "Giây 20 — hình vuông quay đều", "Giây 30 — giữa trưa, nắng nhất",
    "Giây 40 — trời bắt đầu tối", "Giây 50 — hoàng hôn buông xuống"];
  lines.forEach((txt, i) => {
    tl.call(() => { document.getElementById("caption").textContent = txt; }, null, i * 10);
    tl.fromTo("#caption", {opacity: 0, y: 24}, {opacity: 1, y: 0, duration: 0.8}, i * 10);
    tl.to("#caption", {opacity: 0, duration: 0.8}, i * 10 + 9);
  });
  window.__timelines = window.__timelines || {};
  window.__timelines["main"] = tl;
</script>
</body>
</html>
HTMLEOF
cp "$PWD/proj/index.html" "$OUT/index.html"

timeout 300 $HF lint "$PWD/proj" || echo "WARN lint exit=$? (van render)"
timeout 300 $HF check "$PWD/proj" || echo "WARN check exit=$? (van render)"

# --- render (do gio rieng) ---
T_RENDER=$(date +%s)
RENDER_OK=0
for q in standard draft; do
  echo "render thu --quality $q"
  if timeout 1200 $HF render "$PWD/proj" --fps 30 --quality "$q" -o "$OUT/hyperframes-60s.mp4"; then
    RENDER_OK=1; QUALITY="$q"; break
  fi
  echo "WARN render quality=$q loi exit=$?"
done
if [ "$RENDER_OK" -ne 1 ]; then
  echo "render thu khong --quality"
  timeout 1200 $HF render "$PWD/proj" --fps 30 -o "$OUT/hyperframes-60s.mp4" \
    && { RENDER_OK=1; QUALITY="default"; }
fi
RENDER_S=$(( $(date +%s) - T_RENDER ))
[ "$RENDER_OK" -eq 1 ] && [ -s "$OUT/hyperframes-60s.mp4" ] \
  || { ERR="render loi (xem log)"; METRIC="render_s=$RENDER_S"; finish; }
echo "render xong trong ${RENDER_S}s quality=${QUALITY:-?}"

ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames \
  -show_entries format=duration,size -of default=noprint_wrappers=1 "$OUT/hyperframes-60s.mp4" \
  | tee "$OUT/ffprobe.txt"
for spec in "1 frame-start" "30 frame-mid" "59 frame-end"; do
  set -- $spec
  timeout 120 ffmpeg -y -v error -ss "$1" -i "$OUT/hyperframes-60s.mp4" -frames:v 1 "$OUT/$2.png"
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
a, b, c = load("frame-start.png"), load("frame-mid.png"), load("frame-end.png")
def mad(x, y):
    d = ImageChops.difference(x, y).convert("L")
    h = d.histogram(); n = x.width * x.height
    return sum(i * h[i] for i in range(256)) / n
print(f"diff start-mid={mad(a,b):.2f} mid-end={mad(b,c):.2f} start-end={mad(a,c):.2f} (0-255)")
PYEOF

DUR=$(grep -oP 'duration=\K[0-9.]+' "$OUT/ffprobe.txt" | head -1)
W=$(grep -oP '^width=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
H=$(grep -oP '^height=\K[0-9]+' "$OUT/ffprobe.txt" | head -1)
METRIC="render_s=$RENDER_S quality=${QUALITY:-?} duration=$DUR size=${W}x${H} $(cat "$OUT/framediff.txt") video_bytes=$(wc -c < "$OUT/hyperframes-60s.mp4")"
python3 -c "
import sys
d=float('${DUR:-0}')
sys.exit(0 if 59 <= d <= 61 and '${W:-0}'=='1280' and '${H:-0}'=='720' else 1)" \
  && STATUS="PASS" || ERR="duration/size khong dat (duration=$DUR ${W}x${H})"
ls -lh "$OUT"
finish
