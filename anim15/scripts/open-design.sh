#!/usr/bin/env bash
# Test co lap/trich loc tren GitHub Actions ubuntu-latest: nexu-io/open-design @ 5898d2f v0.27.4 (Apache-2.0)
# Quet telemetry/postinstall -> out/scan.txt; tat telemetry bang env neu repo ho tro (ghi ro);
# KHONG cap BYOK key; cai deps pnpm --ignore-scripts; trich 1 design-system/template that
# tu repo, tao trang HTML mau tu do, screenshot Playwright.
# Vong lap sinh artifact cua repo can agent CLI hoac BYOK key; phan catalog tinh
# (design-systems/ + design-templates/) dung duoc khong can key - do la phan test nay.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s); REPO="nexu-io/open-design"; COMMIT="5898d2f"
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS=FAIL; METRIC=""; ERR=""; INSTALL_RESULT="not-run"; TELEMETRY_OFF="unknown"
finish() {
  local secs=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "result=$STATUS";
    echo "seconds=$secs"; echo "metric=$METRIC install=$INSTALL_RESULT telemetry_off=$TELEMETRY_OFF";
    echo "error=$ERR";
  } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = PASS ] && exit 0 || exit 1
}
trap finish EXIT
echo "== $REPO@$COMMIT node=$(node -v 2>&1) =="
# Khong cap key nao, ke ca ke thua tu moi truong
unset OPENAI_API_KEY ANTHROPIC_API_KEY GEMINI_API_KEY GOOGLE_API_KEY OPENROUTER_API_KEY || true

timeout 300 git clone --depth 1 "https://github.com/$REPO.git" src || { ERR="clone fail"; exit 1; }
cd src || exit 1
timeout 300 git fetch --depth 1 origin "$COMMIT" && git checkout -q FETCH_HEAD || { ERR="checkout $COMMIT fail"; exit 1; }
echo "HEAD=$(git rev-parse HEAD)"; ls

# --- Quet telemetry / postinstall / env switch (chi doc code) ---
{
  echo "== packageManager/engines =="
  grep -E '"(packageManager|engines)"' -A3 package.json | head -20 || true
  echo "== postinstall/lifecycle scripts =="
  grep -RInE '"(preinstall|install|postinstall|prepare)"' --include='package.json' . 2>/dev/null \
    | grep -v node_modules | head -50 || true
  ls scripts/postinstall.mjs 2>/dev/null && head -60 scripts/postinstall.mjs
  echo "== telemetry/analytics/tracking trong code =="
  grep -RInEi "posthog|sentry|telemetry|analytics|mixpanel|segment|amplitude|DO_NOT_TRACK|DISABLE_TELEMETRY" \
    --include='*.ts' --include='*.tsx' --include='*.js' --include='*.mjs' --include='*.json' --include='*.md' . 2>/dev/null \
    | grep -vE 'node_modules|pnpm-lock|/dist/' | head -200 || true
  echo "== env vars telemetry tim thay =="
  grep -RhoE '[A-Z][A-Z0-9_]*(TELEMETRY|ANALYTICS|TRACKING)[A-Z0-9_]*' \
    --include='*.ts' --include='*.tsx' --include='*.js' --include='*.mjs' . 2>/dev/null \
    | grep -v node_modules | sort -u | head -50 || true
  echo "== catalog =="
  ls design-systems 2>/dev/null | head -30; ls design-templates 2>/dev/null | head -30; ls templates 2>/dev/null | head -30
} > "$OUT/scan.txt" 2>&1
cat "$OUT/scan.txt"

# Tat telemetry: dat cac env pho bien + moi env repo tu dinh nghia tim duoc o tren.
export DO_NOT_TRACK=1 DISABLE_TELEMETRY=1 TELEMETRY_DISABLED=1 NEXT_TELEMETRY_DISABLED=1
if grep -qE 'process\.env\.[A-Z0-9_]*(TELEMETRY|ANALYTICS|TRACKING)|DO_NOT_TRACK|DISABLE_TELEMETRY' "$OUT/scan.txt"; then
  TELEMETRY_OFF="env-switch-found-in-code (da dat =1/0 tuong ung)"
else
  TELEMETRY_OFF="KHONG thay env switch telemetry trong code quet duoc; da dat DO_NOT_TRACK/DISABLE_TELEMETRY phong thu, khong khang dinh tat duoc"
fi
echo "telemetry_off: $TELEMETRY_OFF" >> "$OUT/scan.txt"
while read -r v; do [ -n "$v" ] && export "$v=0" && echo "export $v=0"; done <<EOF
$(grep -RhoE '[A-Z][A-Z0-9_]*(TELEMETRY|ANALYTICS|TRACKING)[A-Z0-9_]*' --include='*.ts' --include='*.tsx' --include='*.js' --include='*.mjs' . 2>/dev/null | grep -v node_modules | sort -u | head -20)
EOF

# --- Node ~24 theo engines + pnpm ghim packageManager (pnpm@10.33.2) qua corepack ---
NODE_MAJOR=$(node -v | sed 's/v\([0-9]*\).*/\1/')
if [ "$NODE_MAJOR" != "24" ]; then
  echo "node $NODE_MAJOR != 24 -> tai Node 24 chinh chu tu nodejs.org"
  NODE_VER=$(python3 -c "
import json,urllib.request
idx=json.load(urllib.request.urlopen('https://nodejs.org/dist/index.json',timeout=60))
print(next(r['version'] for r in idx if r['version'].startswith('v24.')))")
  echo "NODE_VER=$NODE_VER"
  timeout 600 curl -fL -o /tmp/node.tar.xz "https://nodejs.org/dist/$NODE_VER/node-$NODE_VER-linux-x64.tar.xz" \
    && mkdir -p /tmp/node24 && tar -xJf /tmp/node.tar.xz -C /tmp/node24 --strip-components=1 \
    && export PATH="/tmp/node24/bin:$PATH" || echo "WARN tai Node24 loi, thu node san co"
fi
node -v; export COREPACK_ENABLE_DOWNLOAD_PROMPT=0 CI=true
corepack enable 2>/dev/null || true
corepack pnpm --version || true
if timeout 900 corepack pnpm install --ignore-scripts --frozen-lockfile; then
  INSTALL_RESULT="pnpm-install-ignore-scripts-ok"
else
  INSTALL_RESULT="pnpm-install-FAIL (xem log; tiep tuc trich catalog tinh khong can deps)"
  echo "WARN $INSTALL_RESULT"
fi

# --- Trich design-system + template that, dung trang HTML mau khong can key ---
timeout 300 python3 - "$OUT" <<'PY' || { ERR="khong trich duoc design-system/template (co the bat buoc key/runtime) - xem scan.txt"; exit 1; }
import html, os, re, sys
OUT = sys.argv[1]
ds_root = "design-systems"; tpl_roots = ["design-templates", "templates"]
ds = None
if os.path.isdir(ds_root):
    for name in sorted(os.listdir(ds_root)):
        p = os.path.join(ds_root, name, "DESIGN.md")
        if os.path.isfile(p): ds = (name, p); break
tpl = None
for root in tpl_roots:
    if not os.path.isdir(root): continue
    for dirpath, _, files in os.walk(root):
        for f in sorted(files):
            if f.lower().endswith((".html", ".htm")):
                tpl = os.path.join(dirpath, f); break
        if tpl: break
    if tpl: break
print("design_system:", ds); print("template_html:", tpl)
if not ds and not tpl:
    print("FAIL: khong co design-systems/*/DESIGN.md lan template HTML; catalog trong hoac doi cau truc")
    sys.exit(1)
name, colors, excerpt = "open-design", [], ""
if ds:
    name = ds[0]; text = open(ds[1], errors="replace").read()
    colors = list(dict.fromkeys(re.findall(r"#[0-9a-fA-F]{6}\b", text)))[:8]
    excerpt = text[:3000]
if not colors: colors = ["#111827", "#2563eb", "#f59e0b", "#f8fafc"]
swatches = "".join(
    f'<div style="background:{c};color:#fff;padding:28px 12px;border-radius:12px">{c}</div>' for c in colors)
page = f"""<!doctype html><meta charset="utf-8">
<title>Open Design test - {html.escape(name)}</title>
<!-- provenance: design-system={html.escape(ds[1] if ds else 'none')} template={html.escape(tpl or 'none')} repo=nexu-io/open-design@5898d2f, khong dung BYOK key -->
<body style="margin:0;font-family:system-ui,sans-serif;background:{colors[-1]};color:{colors[0]}">
<header style="padding:56px 64px;background:{colors[0]};color:#fff">
<h1 style="font-size:44px;margin:0">Design system: {html.escape(name)}</h1>
<p>Trang mau dung tu catalog tinh cua open-design (khong can BYOK key / agent CLI).</p></header>
<main style="padding:40px 64px">
<h2>Bang mau trich tu DESIGN.md</h2>
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:16px">{swatches}</div>
<h2>Trich doan DESIGN.md</h2>
<pre style="white-space:pre-wrap;background:#fff;border:1px solid #ddd;border-radius:12px;padding:20px">{html.escape(excerpt)}</pre>
</main></body>"""
open(os.path.join(OUT, "page.html"), "w").write(page)
open(os.path.join(OUT, "extracted.txt"), "w").write(
    f"design_system={ds}\ntemplate_html={tpl}\ncolors={colors}\n")
print("page.html bytes", len(page), "colors", colors)
PY

# Screenshot trang mau
timeout 600 python3 -m pip install -q playwright || { ERR="pip playwright fail"; exit 1; }
timeout 600 python3 -m playwright install --with-deps chromium || timeout 600 python3 -m playwright install chromium \
  || { ERR="playwright chromium fail"; exit 1; }
timeout 300 python3 - "$OUT" <<'PY' || { ERR="screenshot fail"; exit 1; }
import os, sys
from playwright.sync_api import sync_playwright
out = sys.argv[1]
with sync_playwright() as p:
    b = p.chromium.launch(); page = b.new_page(viewport={"width": 1280, "height": 900})
    page.goto("file://" + os.path.join(out, "page.html"), wait_until="networkidle", timeout=60000)
    page.wait_for_timeout(1000)
    page.screenshot(path=os.path.join(out, "screenshot.png")); b.close()
print("screenshot ok")
PY

python3 - "$OUT" <<'PY' || { ERR="verify output fail"; exit 1; }
import os, sys
out = sys.argv[1]
for f in ("page.html", "screenshot.png", "scan.txt"):
    p = os.path.join(out, f); print(f, os.path.getsize(p)); assert os.path.getsize(p) > 500
assert open(os.path.join(out, "screenshot.png"), "rb").read(8) == b"\x89PNG\r\n\x1a\n"
PY
METRIC="page_html=$(stat -c%s "$OUT/page.html") screenshot=$(stat -c%s "$OUT/screenshot.png") scan=$(stat -c%s "$OUT/scan.txt") byok_key=none"
STATUS=PASS
