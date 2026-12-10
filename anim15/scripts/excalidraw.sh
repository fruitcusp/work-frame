#!/usr/bin/env bash
# Test that tren GitHub Actions ubuntu-latest: excalidraw/excalidraw @ 02fbf77 (MIT)
# Build app (tat Sentry/tracking) -> serve -> Playwright inject scene so do hoat hinh
# qua localStorage -> screenshot; export PNG/SVG bang @excalidraw/utils build tu repo
# (fallback: screenshot harness dung chinh utils export neu build app loi/qua nang).
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s); REPO="excalidraw/excalidraw"; COMMIT="02fbf77"
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS=FAIL; METRIC=""; ERR=""; FALLBACK=0; SERVER_PID=""
finish() {
  [ -n "$SERVER_PID" ] && kill "$SERVER_PID" 2>/dev/null
  local secs=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "result=$STATUS";
    echo "seconds=$secs"; echo "metric=$METRIC fallback=$FALLBACK"; echo "error=$ERR";
  } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = PASS ] && exit 0 || exit 1
}
trap finish EXIT
echo "== $REPO@$COMMIT node=$(node -v 2>&1) python=$(python3 -V 2>&1) =="

timeout 300 git clone --depth 1 "https://github.com/$REPO.git" src || { ERR="clone fail"; exit 1; }
cd src || exit 1
timeout 300 git fetch --depth 200 origin && git checkout -q "$COMMIT" || { ERR="checkout $COMMIT fail"; exit 1; }
echo "HEAD=$(git rev-parse HEAD)"
grep -m1 '"packageManager"' package.json || true
echo "-- env sentry/tracking trong code --"
grep -RInE "VITE_APP_(DISABLE_SENTRY|ENABLE_TRACKING|DISABLE_TRACKING)" \
  --include='*.json' --include='*.ts' --include='*.tsx' --include='*.js' --include='*.mts' . 2>/dev/null \
  | grep -v node_modules | head -20 || true
export VITE_APP_DISABLE_SENTRY=true VITE_APP_ENABLE_TRACKING=false VITE_APP_DISABLE_TRACKING=true
export CI=true COREPACK_ENABLE_DOWNLOAD_PROMPT=0
# packageManager ghim pnpm@11.28.12 (log run2: yarn bi corepack chan ngay).
# Kich hoat dung ban pnpm do, khong dung yarn o bat ky buoc nao.
corepack enable || { ERR="corepack enable fail"; exit 1; }
timeout 300 corepack prepare pnpm@11.28.12 --activate || { ERR="corepack prepare pnpm@11.28.12 fail"; exit 1; }
echo "pnpm=$(pnpm -v 2>&1)"
timeout 1200 pnpm install --frozen-lockfile || { ERR="pnpm install fail/timeout"; exit 1; }

# Script build:app:docker (tat Sentry: VITE_APP_DISABLE_SENTRY=true) nam o
# excalidraw-app/package.json theo log run2; van kiem ca root de khong doan.
# In ra dang "<root|app>:<script>" roi goi dung pnpm tuong ung.
python3 - <<'PY' > /tmp/buildcmd.txt
import json, os
def scripts(p):
    try:
        return json.load(open(p)).get("scripts", {})
    except Exception:
        return {}
root = scripts("package.json")
app = scripts(os.path.join("excalidraw-app", "package.json"))
for scope, s in (("root", root), ("app", app)):
    if "build:app:docker" in s:
        print(f"{scope}:build:app:docker"); raise SystemExit
for scope, s in (("root", root), ("app", app)):
    if "build" in s:
        print(f"{scope}:build"); raise SystemExit
print("")
PY
BUILD_SPEC=$(cat /tmp/buildcmd.txt)
BUILD_SCOPE="${BUILD_SPEC%%:*}"; BUILD_CMD="${BUILD_SPEC#*:}"
[ "$BUILD_SPEC" = "$BUILD_CMD" ] && BUILD_CMD=""
echo "build_cmd=pnpm scope=$BUILD_SCOPE script=$BUILD_CMD (Sentry off)"
run_build() {
  if [ "$BUILD_SCOPE" = "app" ]; then
    timeout 900 pnpm --dir excalidraw-app run "$BUILD_CMD"
  else
    timeout 900 pnpm run "$BUILD_CMD"
  fi
}
if [ -z "$BUILD_CMD" ] || ! run_build; then
  echo "WARN build app loi/qua nang -> FALLBACK packages/utils"; FALLBACK=1
fi
[ -f excalidraw-app/build/index.html ] || { echo "WARN khong co excalidraw-app/build"; FALLBACK=1; }

# Build @excalidraw/utils tu repo de export (build:packages neu co, roi utils rieng)
if python3 -c 'import json,sys; sys.exit(0 if "build:packages" in json.load(open("package.json")).get("scripts",{}) else 1)'; then
  timeout 600 pnpm run build:packages || echo "WARN build:packages loi"
else
  echo "WARN root khong co script build:packages, bo qua"
fi
if [ -d packages/utils ]; then
  (cd packages/utils && timeout 300 pnpm run build) || echo "WARN utils build loi"
fi
echo "-- utils dist --"; find packages/utils/dist -name '*.js' 2>/dev/null | head -20
UTILS_JS=$(find packages/utils/dist -name '*.js' 2>/dev/null | grep -E '/(index|excalidraw-utils)[^/]*\.js$' | head -1)
[ -z "$UTILS_JS" ] && UTILS_JS=$(find packages/utils/dist -name '*.js' 2>/dev/null | head -1)
echo "UTILS_JS=$UTILS_JS"

# Playwright (chi tren runner)
timeout 600 python3 -m pip install -q playwright || { ERR="pip playwright fail"; exit 1; }
timeout 600 python3 -m playwright install --with-deps chromium || timeout 600 python3 -m playwright install chromium \
  || { ERR="playwright chromium install fail"; exit 1; }

# Thu muc serve: build app that, hoac harness fallback
if [ "$FALLBACK" = 0 ]; then SERVE_DIR="$PWD/excalidraw-app/build"; else
  SERVE_DIR="$PWD/harness"; mkdir -p "$SERVE_DIR"
  cat > "$SERVE_DIR/index.html" <<'HTML'
<!doctype html><meta charset="utf-8"><title>Excalidraw utils harness (fallback)</title>
<body style="font-family:sans-serif"><h1>Excalidraw scene (fallback harness)</h1><div id="app"></div></body>
HTML
fi
UTILS_URL="/utils-dist/index.js"
if [ -n "$UTILS_JS" ]; then
  mkdir -p "$SERVE_DIR/utils-dist"; cp -r packages/utils/dist/. "$SERVE_DIR/utils-dist/"
  UTILS_URL="/utils-dist/${UTILS_JS#packages/utils/dist/}"
fi
echo "UTILS_URL=$UTILS_URL"
python3 -m http.server 4173 --directory "$SERVE_DIR" >/tmp/serve.log 2>&1 &
SERVER_PID=$!
for i in $(seq 1 30); do curl -sf http://127.0.0.1:4173/ >/dev/null && break; sleep 1; done

cat > /tmp/test_excalidraw.py <<'PY'
import json, base64, sys, os
from playwright.sync_api import sync_playwright
OUT, UTILS_URL, FALLBACK = sys.argv[1], sys.argv[2], sys.argv[3] == "1"
def el(id_, type_, x, y, w, h, idx, **kw):
    d = dict(id=id_, type=type_, x=x, y=y, width=w, height=h, angle=0,
             strokeColor="#1e1e1e", backgroundColor="transparent", fillStyle="solid",
             strokeWidth=2, strokeStyle="solid", roughness=1, opacity=100, groupIds=[],
             frameId=None, roundness={"type": 3}, seed=12345, version=1, versionNonce=999,
             isDeleted=False, boundElements=None, updated=1, link=None, locked=False,
             index=idx, customData=None)
    d.update(kw); return d
elements = [
  el("frame1","rectangle",80,120,220,140,"a0",backgroundColor="#a5d8ff"),
  el("frame2","ellipse",420,120,220,140,"a1",backgroundColor="#b2f2bb"),
  el("frame3","diamond",760,110,200,160,"a2",backgroundColor="#ffec99"),
  el("arr1","arrow",305,190,110,0,"a3",points=[[0,0],[110,0]],lastCommittedPoint=None,
     startBinding=None,endBinding=None,startArrowhead=None,endArrowhead="arrow",roundness={"type":2}),
  el("arr2","arrow",645,190,110,0,"a4",points=[[0,0],[110,0]],lastCommittedPoint=None,
     startBinding=None,endBinding=None,startArrowhead=None,endArrowhead="arrow",roundness={"type":2}),
  el("txt1","text",110,175,160,25,"a5",text="Frame 1: Ve",originalText="Frame 1: Ve",
     fontSize=20,fontFamily=1,textAlign="left",verticalAlign="top",baseline=18,
     containerId=None,lineHeight=1.25),
  el("txt2","text",450,175,170,25,"a6",text="Frame 2: Chuyen dong",originalText="Frame 2: Chuyen dong",
     fontSize=20,fontFamily=1,textAlign="left",verticalAlign="top",baseline=18,
     containerId=None,lineHeight=1.25),
  el("title","text",80,50,520,32,"a7",text="So do hoat hinh - Excalidraw test",
     originalText="So do hoat hinh - Excalidraw test",fontSize=28,fontFamily=1,
     textAlign="left",verticalAlign="top",baseline=24,containerId=None,lineHeight=1.25),
]
app_state = {"viewBackgroundColor":"#ffffff","gridSize":None,"exportBackground":True,
             "exportWithDarkMode":False,"exportEmbedScene":False}
with sync_playwright() as p:
    b = p.chromium.launch(); page = b.new_page(viewport={"width":1280,"height":800})
    page.goto("http://127.0.0.1:4173/", wait_until="networkidle", timeout=120000)
    if not FALLBACK:
        page.evaluate("""([els, st]) => {
          localStorage.setItem('excalidraw', JSON.stringify(els));
          localStorage.setItem('excalidraw-state', JSON.stringify(st));
        }""", [elements, app_state])
        page.reload(wait_until="networkidle", timeout=120000)
        page.wait_for_selector("canvas", timeout=60000)
        page.wait_for_timeout(4000)
    # Export bang @excalidraw/utils build tu repo (cung origin /utils-dist)
    res = page.evaluate("""async ([url, els, st]) => {
      const m = await import(url);
      const api = m.exportToSvg ? m : (m.default || m);
      if (!api.exportToSvg || !api.exportToBlob) throw new Error('utils thieu exportToSvg/exportToBlob: '+Object.keys(m));
      const svgEl = await api.exportToSvg({elements: els, appState: st, files: {}, exportPadding: 16});
      const svg = new XMLSerializer().serializeToString(svgEl);
      const blob = await api.exportToBlob({elements: els, appState: st, files: {}, mimeType: 'image/png', exportPadding: 16});
      const buf = new Uint8Array(await blob.arrayBuffer());
      let bin=''; for (let i=0;i<buf.length;i+=8192) bin += String.fromCharCode.apply(null, buf.subarray(i,i+8192));
      return {svg, png_b64: btoa(bin)};
    }""", [UTILS_URL, elements, app_state])
    open(os.path.join(OUT,"scene.svg"),"w").write(res["svg"])
    open(os.path.join(OUT,"scene.png"),"wb").write(base64.b64decode(res["png_b64"]))
    if FALLBACK:
        page.evaluate("(svg)=>{document.getElementById('app').innerHTML=svg}", res["svg"])
        page.wait_for_timeout(1000)
    page.screenshot(path=os.path.join(OUT,"screenshot.png"))
    b.close()
print("export ok svg_bytes=", len(res["svg"]))
PY
timeout 300 python3 /tmp/test_excalidraw.py "$OUT" "$UTILS_URL" "$FALLBACK" || { ERR="playwright/export fail (utils=$UTILS_URL)"; exit 1; }

python3 - "$OUT" <<'PY' || { ERR="verify output fail"; exit 1; }
import os,sys
out=sys.argv[1]
for f in ("scene.png","screenshot.png"):
    p=os.path.join(out,f); d=open(p,"rb").read()
    assert d[:8]==b"\x89PNG\r\n\x1a\n" and len(d)>5000, (f,len(d)); print(f,len(d))
svg=open(os.path.join(out,"scene.svg")).read()
assert "<svg" in svg and len(svg)>1000, len(svg); print("scene.svg",len(svg))
PY
METRIC="scene_png=$(stat -c%s "$OUT/scene.png") scene_svg=$(stat -c%s "$OUT/scene.svg") screenshot=$(stat -c%s "$OUT/screenshot.png") build_cmd=$BUILD_CMD"
STATUS=PASS
