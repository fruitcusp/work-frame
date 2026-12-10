#!/usr/bin/env bash
# Test that tren GitHub Actions ubuntu-latest: Comfy-Org/ComfyUI @ 9088485 v0.48.1 (GPL-3.0)
# Server --cpu --offline --listen 127.0.0.1, CAM custom_nodes la + partner nodes,
# workflow khong can model diffusion: LoadImage -> ImageScale -> SaveImage qua API /prompt.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s); REPO="Comfy-Org/ComfyUI"; COMMIT="9088485"
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS=FAIL; METRIC=""; ERR=""; SERVER_PID=""
finish() {
  [ -n "$SERVER_PID" ] && kill "$SERVER_PID" 2>/dev/null
  local secs=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "result=$STATUS";
    echo "seconds=$secs"; echo "metric=$METRIC"; echo "error=$ERR";
  } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = PASS ] && exit 0 || exit 1
}
trap finish EXIT
echo "== $REPO@$COMMIT python=$(python3 -V 2>&1) =="

timeout 300 git clone --depth 1 "https://github.com/$REPO.git" src || { ERR="clone fail"; exit 1; }
cd src || exit 1
timeout 300 git fetch --depth 1 origin "$COMMIT" && git checkout -q FETCH_HEAD || { ERR="checkout $COMMIT fail"; exit 1; }
echo "HEAD=$(git rev-parse HEAD)"; echo "-- requirements.txt --"; cat requirements.txt
echo "-- custom_nodes (khong cai them gi) --"; ls -la custom_nodes/ 2>/dev/null || true
# Kiem flag that cua ban nay truoc khi dung
python3 main.py --help > /tmp/comfy-help.txt 2>&1 || true
grep -E -- "--offline|--disable-partner-nodes|--disable-all-custom-nodes|--cpu" /tmp/comfy-help.txt | head -10 || true

python3 -m venv /tmp/venv-comfy || { ERR="venv fail"; exit 1; }
PY=/tmp/venv-comfy/bin/python
"$PY" -m pip install -q --upgrade pip || true
# Torch CPU, timeout cung 20 phut
timeout 1200 "$PY" -m pip install torch torchvision --index-url https://download.pytorch.org/whl/cpu \
  || { ERR="torch cpu install fail/timeout 1200s"; exit 1; }
timeout 900 "$PY" -m pip install -r requirements.txt || { ERR="requirements fail/timeout"; exit 1; }
"$PY" -c "import torch; print('torch', torch.__version__, 'cuda', torch.cuda.is_available())"

# Anh input tu tao 256px vao input/ cua ComfyUI
mkdir -p input output
"$PY" - <<'PY'
from PIL import Image, ImageDraw
im = Image.new("RGB", (256, 256), (30, 30, 90)); d = ImageDraw.Draw(im)
d.ellipse([40, 40, 160, 160], fill=(255, 200, 40))
d.rectangle([130, 130, 230, 220], fill=(40, 200, 160))
d.text((16, 232), "ComfyUI anim15 test", fill=(255, 255, 255))
im.save("input/anim15_input.png"); print("input ok")
PY

"$PY" main.py --help > /tmp/comfy-help.txt 2>&1 || true  # doc lai flag sau khi co torch
grep -E -- "--offline|--disable-partner-nodes|--disable-all-custom-nodes" /tmp/comfy-help.txt | head -5 || true
EXTRA=""
grep -q -- "--disable-all-custom-nodes" /tmp/comfy-help.txt && EXTRA="$EXTRA --disable-all-custom-nodes"
grep -q -- "--disable-partner-nodes" /tmp/comfy-help.txt && EXTRA="$EXTRA --disable-partner-nodes"
echo "server flags: --cpu --offline --listen 127.0.0.1 --port 8188$EXTRA"
# shellcheck disable=SC2086
timeout 1500 "$PY" main.py --cpu --offline --listen 127.0.0.1 --port 8188 $EXTRA \
  > "$OUT/server.log" 2>&1 &
SERVER_PID=$!
READY=0
for i in $(seq 1 90); do
  if curl -sf http://127.0.0.1:8188/system_stats -o "$OUT/system_stats.json"; then READY=1; break; fi
  kill -0 "$SERVER_PID" 2>/dev/null || break
  sleep 2
done
[ "$READY" = 1 ] || { tail -60 "$OUT/server.log"; ERR="server khong len /system_stats sau 180s"; exit 1; }
echo "system_stats:"; head -c 1000 "$OUT/system_stats.json"; echo
curl -sf http://127.0.0.1:8188/object_info/ImageScale | head -c 1500; echo

# Screenshot UI bang Playwright
timeout 600 "$PY" -m pip install -q playwright || { ERR="pip playwright fail"; exit 1; }
timeout 600 "$PY" -m playwright install --with-deps chromium || timeout 600 "$PY" -m playwright install chromium \
  || { ERR="playwright chromium fail"; exit 1; }
timeout 300 "$PY" - "$OUT/ui.png" <<'PY' || { ERR="screenshot UI fail"; exit 1; }
import sys
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    b = p.chromium.launch(); page = b.new_page(viewport={"width": 1400, "height": 900})
    page.goto("http://127.0.0.1:8188/", wait_until="networkidle", timeout=120000)
    page.wait_for_timeout(6000)
    page.screenshot(path=sys.argv[1]); b.close()
print("ui screenshot ok")
PY

# Workflow API khong model: LoadImage -> ImageScale 512 -> SaveImage
timeout 600 "$PY" - "$OUT" <<'PY' || { tail -60 "$OUT/server.log"; ERR="workflow /prompt fail"; exit 1; }
import json, os, shutil, sys, time, urllib.request
OUT = sys.argv[1]
wf = {
  "1": {"class_type": "LoadImage", "inputs": {"image": "anim15_input.png"}},
  "2": {"class_type": "ImageScale", "inputs": {"image": ["1", 0], "upscale_method": "lanczos",
        "width": 512, "height": 512, "crop": "disabled"}},
  "3": {"class_type": "SaveImage", "inputs": {"images": ["2", 0], "filename_prefix": "anim15_test"}},
}
req = urllib.request.Request("http://127.0.0.1:8188/prompt",
        data=json.dumps({"prompt": wf, "client_id": "anim15"}).encode(),
        headers={"Content-Type": "application/json"})
resp = json.load(urllib.request.urlopen(req, timeout=60))
print("prompt resp:", resp); pid = resp["prompt_id"]
deadline = time.time() + 300
while time.time() < deadline:
    hist = json.load(urllib.request.urlopen(f"http://127.0.0.1:8188/history/{pid}", timeout=30))
    if pid in hist:
        outs = hist[pid].get("outputs", {})
        print("history outputs:", json.dumps(outs)[:1500])
        for node in outs.values():
            for img in node.get("images", []):
                src = os.path.join("output", img.get("subfolder", ""), img["filename"])
                if os.path.exists(src):
                    shutil.copy(src, os.path.join(OUT, "output.png")); print("copied", src); sys.exit(0)
        raise SystemExit("history co nhung khong co anh output")
    time.sleep(2)
raise SystemExit("timeout cho history")
PY

"$PY" - "$OUT" <<'PY' || { ERR="verify output fail"; exit 1; }
import os, sys
from PIL import Image
out = sys.argv[1]
for f in ("ui.png", "output.png"):
    p = os.path.join(out, f); im = Image.open(p)
    print(f, im.size, os.path.getsize(p)); assert os.path.getsize(p) > 5000
assert Image.open(os.path.join(out, "output.png")).size == (512, 512)
PY
METRIC="ui_png=$(stat -c%s "$OUT/ui.png") output=512x512 output_png=$(stat -c%s "$OUT/output.png") flags=--cpu,--offline$EXTRA"
STATUS=PASS
