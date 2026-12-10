#!/usr/bin/env bash
# anim15 test: airbnb/lottie-web @ bede03d v5.13.0 (MIT) — GitHub Actions ubuntu-latest.
# JSON animation tu che (khong JSON la, khong expressions/eval): 60s, 30fps, 1280x720.
# Render: playwright chromium seek tung giay chup 60 frame -> ffmpeg ghep video 60s 30fps
# (moi frame giu 1s) -> ffprobe + frame diff dau/giua/cuoi.
set -u
OUT="$PWD/out"; mkdir -p "$OUT" "$OUT/frames"
T0=$(date +%s)
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="airbnb/lottie-web"; COMMIT="bede03d"; STATUS="FAIL"; ERR=""; METRIC=""
finish() {
  local total=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "status=$STATUS";
    echo "total_seconds=$total"; echo "metric=$METRIC"; echo "error=$ERR";
    echo "license=MIT"; } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = "PASS" ] && exit 0 || exit 1
}
echo "== lottie test $(date -u +%FT%TZ) =="; python3 --version
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; }
ffmpeg -version | head -1

rm -rf "$PWD/repo"
timeout 600 git clone --filter=blob:none --no-checkout https://github.com/airbnb/lottie-web.git "$PWD/repo" \
  || { ERR="git clone loi"; finish; }
git -C "$PWD/repo" checkout -q "$COMMIT" || { ERR="checkout $COMMIT loi"; finish; }
echo "HEAD: $(git -C "$PWD/repo" rev-parse HEAD)"
PLAYER="$PWD/repo/build/player/lottie.min.js"
[ -f "$PLAYER" ] || PLAYER=$(find "$PWD/repo/build" -name 'lottie.min.js' -not -path '*/cjs/*' -not -path '*/esm/*' | head -1)
echo "player: $PLAYER ($(wc -c < "$PLAYER" 2>/dev/null) bytes)"
[ -n "$PLAYER" ] || { ERR="khong tim thay build lottie.min.js"; finish; }
cp "$PLAYER" "$PWD/lottie.min.js"

# --- tao animation JSON tu che bang python ---
cat > "$PWD/make_json.py" <<'PYEOF'
import json, math, sys
FR, DUR, W, H = 30, 60, 1280, 720
OP = FR * DUR  # 1800 frame

def kf(points):
    """points: [(frame, [x,y,...]), ...] -> keyframes lottie co easing."""
    out = []
    for i, (t, s) in enumerate(points):
        k = {"t": t, "s": s}
        if i < len(points) - 1:
            k["e"] = points[i + 1][1]
            k["i"] = {"x": [0.42], "y": [1]}
            k["o"] = {"x": [0.58], "y": [0]}
        out.append(k)
    return {"a": 1, "k": out}

def static(v):
    return {"a": 0, "k": v}

def shape_layer(name, ind, shapes, pos, rot=None, scale=None, opacity=None):
    ks = {"p": pos, "a": static([0, 0, 0]),
          "s": scale or static([100, 100, 100]),
          "r": rot or static(0), "o": opacity or static(100)}
    return {"ddd": 0, "ind": ind, "ty": 4, "nm": name, "sr": 1, "ks": ks,
            "ao": 0, "shapes": shapes, "ip": 0, "op": OP, "st": 0, "bm": 0}

def group(items):
    return {"ty": "gr", "nm": "g", "np": len(items) + 1, "cix": 2, "bm": 0,
            "it": items + [{"ty": "tr", "p": static([0, 0]), "a": static([0, 0]),
                            "s": static([100, 100]), "r": static(0), "o": static(100),
                            "sk": static(0), "sa": static(0)}]}

def ellipse(w, h):
    return {"ty": "el", "p": static([0, 0]), "s": static([w, h])}

def rect(w, h, r=0):
    return {"ty": "rc", "p": static([0, 0]), "s": static([w, h]), "r": static(r)}

def fill(rgb):
    return {"ty": "fl", "c": static([c / 255 for c in rgb] + [1]), "o": static(100), "r": 1, "bm": 0}

layers = []
# nen troi doi mau theo thoi gian (opacity cua lop troi dem phu len)
layers.append(shape_layer("sky-day", 1, [group([rect(W, H), fill((120, 190, 235))])],
                          static([W / 2, H / 2, 0])))
layers.append(shape_layer("sky-dusk", 2, [group([rect(W, H), fill((45, 55, 110))])],
                          static([W / 2, H / 2, 0]),
                          opacity=kf([(0, [0]), (900, [0]), (1500, [85]), (OP, [85])])))
# mat troi di theo cung tron tu trai sang phai, ha dan
sun_pts = []
for i in range(13):
    t = i * (OP // 12)
    x = 120 + i * (1040 / 12)
    y = 520 - math.sin(i / 12 * math.pi) * 380
    sun_pts.append((t, [round(x, 1), round(y, 1), 0]))
layers.append(shape_layer("sun", 3, [group([ellipse(150, 150), fill((250, 205, 60))])],
                          kf(sun_pts)))
# may troi ngang
for j, (cy, sp, cw) in enumerate([(130, 1.0, 300), (220, 0.6, 220)]):
    pts = [(0, [-200, cy, 0]), (OP, [round(-200 + 1700 * sp), cy, 0])]
    layers.append(shape_layer(f"cloud{j}", 4 + j,
                              [group([ellipse(cw, 90), fill((255, 255, 255))])], kf(pts)))
# mat dat + song bien nhap nho (scale Y)
layers.append(shape_layer("ground", 6, [group([rect(W, 180), fill((70, 155, 80))])],
                          static([W / 2, H - 90, 0])))
wave_pts = [(i * 150, [100, 100 + (28 if i % 2 else -10), 100]) for i in range(13)]
layers.append(shape_layer("sea", 7, [group([rect(W, 90), fill((35, 110, 180))])],
                          static([W / 2, H - 45, 0]), scale=kf(wave_pts)))
# bong nay qua lai + quay
ball_pts = []
for i in range(13):
    t = i * (OP // 12)
    x = 150 + i * (980 / 12)
    y = 560 if i % 2 == 0 else 300
    ball_pts.append((t, [round(x, 1), y, 0]))
layers.append(shape_layer("ball", 8, [group([ellipse(110, 110), fill((215, 55, 55))])],
                          kf(ball_pts), rot=kf([(0, [0]), (OP, [1080])])))
# hinh vuong quay tai cho, lon dan
layers.append(shape_layer("spinner", 9, [group([rect(130, 130, 16), fill((240, 140, 35))])],
                          static([640, 330, 0]),
                          rot=kf([(0, [0]), (OP, [720])]),
                          scale=kf([(0, [60, 60, 100]), (900, [130, 130, 100]), (OP, [60, 60, 100])])))
# thanh tien trinh chay het chieu ngang trong 60s (scale X tu trai: anchor lech)
bar = shape_layer("progress", 10, [group([rect(1100, 26, 13), fill((30, 30, 30))])],
                  static([90, 60, 0]), scale=kf([(0, [1, 100, 100]), (OP, [100, 100, 100])]))
bar["ks"]["a"] = static([-550, 0, 0])
layers.append(bar)

anim = {"v": "5.13.0", "fr": FR, "ip": 0, "op": OP, "w": W, "h": H,
        "nm": "anim15-lottie-60s", "ddd": 0, "assets": [], "layers": layers}
json.dump(anim, open(sys.argv[1], "w"))
print("animation.json:", len(layers), "layers, op", OP, "fr", FR)
PYEOF
python3 "$PWD/make_json.py" "$PWD/animation.json" || { ERR="make_json loi"; finish; }
cp "$PWD/animation.json" "$OUT/animation.json"

# Nhung animationData thang vao HTML: fetch() tren file:// bi CORS chan (origin null)
# -> promise reject, __ready khong bao gio true (run2 FAIL). Khong fetch nua.
cat > "$PWD/make_html.py" <<'PYEOF'
import json, sys
data = open(sys.argv[1]).read()
json.loads(data)  # validate truoc khi nhung
data = data.replace("</", "<\\/")  # tranh dong the script som neu JSON co chuoi la
html = """<!DOCTYPE html><html><head><meta charset="utf-8">
<style>html,body{margin:0;padding:0;background:#000}#stage{width:1280px;height:720px}</style>
</head><body><div id="stage"></div>
<script src="lottie.min.js"></script>
<script>
window.__ready = false; window.__error = null;
window.onerror = function (msg, src, line, col, err) {
  window.__error = String(msg);
  console.error('window.onerror:', msg, src, line, col, err && err.stack);
};
console.log('typeof lottie =', typeof lottie);
window.__animData = __ANIM_JSON__;
function init() {
  try {
    if (typeof lottie === 'undefined') throw new Error('lottie UMD khong load (typeof undefined)');
    window.anim = lottie.loadAnimation({container: document.getElementById('stage'),
      renderer: 'svg', loop: false, autoplay: false, animationData: window.__animData});
    window.anim.addEventListener('DOMLoaded', function () {
      window.__domLoaded = true;
      console.log('anim DOMLoaded, totalFrames =', window.anim.totalFrames);
    });
    window.anim.addEventListener('data_failed', function () {
      window.__error = 'data_failed'; console.error('anim data_failed');
    });
    // __ready ngay khi animation tao xong, khong cho rieng DOMLoaded
    window.__ready = true;
    console.log('__ready set, totalFrames =', window.anim.totalFrames);
  } catch (e) {
    window.__error = String(e && e.stack || e);
    console.error('init loi:', window.__error);
  }
}
if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
else init();
</script></body></html>
"""
open(sys.argv[2], "w").write(html.replace("__ANIM_JSON__", data))
print("index.html: animationData nhung truc tiep,", len(data), "bytes JSON")
PYEOF
python3 "$PWD/make_html.py" "$PWD/animation.json" "$PWD/index.html" || { ERR="make_html loi"; finish; }

timeout 600 python3 -m pip install -q playwright pillow || { ERR="pip playwright/pillow loi"; finish; }
timeout 900 python3 -m playwright install --with-deps chromium || { ERR="playwright install loi"; finish; }

cat > "$PWD/render_frames.py" <<'PYEOF'
import os, sys, time
from playwright.sync_api import sync_playwright
work, out = sys.argv[1], sys.argv[2]
t0 = time.time()
with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={"width": 1280, "height": 720})
    pg.on("console", lambda m: print(f"[console.{m.type}] {m.text}", flush=True))
    pg.on("pageerror", lambda e: print(f"[pageerror] {e}", flush=True))
    pg.goto("file://" + os.path.join(work, "index.html"))
    try:
        pg.wait_for_function("window.__ready === true", timeout=60000)
    except Exception:
        print("DIAG:", pg.evaluate(
            "({ready: window.__ready, error: window.__error,"
            " typeofLottie: typeof lottie, readyState: document.readyState,"
            " hasAnim: !!window.anim})"), flush=True)
        raise
    try:  # cho DOMLoaded toi da 10s cho frame dau chac chan co hinh, khong treo neu khong ban
        pg.wait_for_function("window.__domLoaded === true", timeout=10000)
    except Exception:
        print("WARN: DOMLoaded chua ban sau 10s, van seek tiep", flush=True)
    total = pg.evaluate("window.anim.totalFrames")
    print("totalFrames:", total, flush=True)
    for sec in range(60):
        pg.evaluate(f"window.anim.goToAndStop({sec * 30}, true)")
        pg.wait_for_timeout(60)
        pg.screenshot(path=os.path.join(out, "frames", f"frame_{sec:03d}.png"),
                      timeout=60000)
        if sec % 10 == 0 or sec == 59:
            print(f"frame {sec}/59 t={time.time()-t0:.1f}s", flush=True)
    b.close()
print(f"60 frames in {time.time()-t0:.1f}s")
PYEOF
T_RENDER=$(date +%s)
timeout 900 python3 "$PWD/render_frames.py" "$PWD" "$OUT" || { ERR="render frames loi"; finish; }
RENDER_S=$(( $(date +%s) - T_RENDER ))
ls "$OUT/frames" | wc -l
cp "$OUT/frames/frame_000.png" "$OUT/frame-start.png"
cp "$OUT/frames/frame_030.png" "$OUT/frame-mid.png"
cp "$OUT/frames/frame_059.png" "$OUT/frame-end.png"

# moi frame giu 1s -> video 60s, 30fps
timeout 900 ffmpeg -y -framerate 1 -i "$OUT/frames/frame_%03d.png" \
  -vf "fps=30,format=yuv420p" -c:v libx264 -preset medium -crf 20 -r 30 -t 60 \
  "$OUT/lottie-60s.mp4" || { ERR="ffmpeg ghep loi"; finish; }
ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames \
  -show_entries format=duration,size -of default=noprint_wrappers=1 "$OUT/lottie-60s.mp4" \
  | tee "$OUT/ffprobe.txt"

python3 - "$OUT" <<'PYEOF' | tee "$OUT/framediff.txt"
import sys
from PIL import Image, ImageChops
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
DIFF=$(cat "$OUT/framediff.txt")
METRIC="render_frames_s=$RENDER_S duration=$DUR $DIFF video_bytes=$(wc -c < "$OUT/lottie-60s.mp4")"
python3 -c "
import re,sys
d=float('$DUR'); diffs=[float(x) for x in re.findall(r'=(?:[0-9.]+)', '''$DIFF'''.replace('=','='))]
vals=[float(x.split('=')[1]) for x in '''$DIFF'''.split() if '=' in x and x.split('=')[1].replace('.','').isdigit()]
sys.exit(0 if 59 <= d <= 61 and vals and min(vals) > 2 else 1)" \
  && STATUS="PASS" || ERR="duration/diff khong dat (duration=$DUR)"
ls -lh "$OUT"
finish
