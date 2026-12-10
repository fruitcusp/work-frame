#!/usr/bin/env bash
# anim15 test: danielgatis/rembg @ df5c92f (MIT) — chay tren GitHub Actions ubuntu-latest.
# Model: u2net (chinh) + birefnet-general-lite (ten dung trong repo; khong co "birefnet-lite").
# CAM model bria-rmbg (license thuong mai) — script khong dung.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s)
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="danielgatis/rembg"; COMMIT="df5c92f"; STATUS="FAIL"; ERR=""; METRIC=""
finish() {
  local total=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "status=$STATUS";
    echo "total_seconds=$total"; echo "metric=$METRIC"; echo "error=$ERR";
    echo "license=MIT (code); model weights co license rieng, xem README repo";
  } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = "PASS" ] && exit 0 || exit 1
}
echo "== rembg test $(date -u +%FT%TZ) =="; python3 --version; uname -a

# --- chon python 3.11..3.13 (pyproject: python >=3.11,<3.14) ---
PY=""
for c in python3.12 python3.13 python3.11 python3; do
  if command -v "$c" >/dev/null 2>&1; then
    v=$("$c" -c 'import sys;print(sys.version_info[1])' 2>/dev/null || echo 99)
    if [ "$v" -ge 11 ] && [ "$v" -le 13 ]; then PY="$c"; break; fi
  fi
done
[ -n "$PY" ] || { ERR="khong co python 3.11-3.13"; finish; }
echo "python dung: $PY ($($PY --version))"

timeout 300 "$PY" -m venv "$PWD/venv" || { ERR="venv fail"; finish; }
# shellcheck disable=SC1091
. "$PWD/venv/bin/activate"
timeout 300 python -m pip install -q --upgrade pip || echo "WARN pip upgrade fail"

# --- cai tu git pinned; loi thi fallback PyPI va ghi ro ---
INSTALL_SRC="git@$COMMIT"
if ! timeout 1200 pip install "rembg[cpu,cli] @ git+https://github.com/danielgatis/rembg.git@$COMMIT"; then
  echo "WARN: cai tu git pinned loi, fallback pip rembg[cpu,cli] (PyPI, khong ghim commit)"
  INSTALL_SRC="pypi-fallback"
  timeout 1200 pip install "rembg[cpu,cli]" || { ERR="pip install rembg loi ca git lan PyPI"; finish; }
fi
pip show rembg | head -5
rembg --help | head -20 || true

cat > "$PWD/run_rembg.py" <<'PYEOF'
import json, time, sys
from PIL import Image, ImageDraw

OUT = sys.argv[1]
# --- anh dau vao tu tao: nguoi ro net tren nen phong canh 1024x1024 ---
img = Image.new("RGB", (1024, 1024), (135, 190, 225))
d = ImageDraw.Draw(img)
for y in range(700):  # bau troi gradient
    d.line([(0, y), (1024, y)], fill=(110 + y // 8, 175, 225 - y // 12))
d.ellipse([760, 70, 900, 210], fill=(250, 215, 90))            # mat troi
d.rectangle([0, 700, 1024, 1024], fill=(80, 160, 80))          # co
d.rectangle([60, 430, 100, 720], fill=(110, 75, 45))           # than cay
d.ellipse([0, 250, 230, 520], fill=(45, 130, 60))              # tan cay
d.ellipse([820, 300, 1040, 560], fill=(45, 130, 60))
# nguoi dung giua khung: dau, toc, ao do, quan xanh, tay cam bong vang
d.ellipse([452, 210, 572, 330], fill=(240, 195, 160))          # dau
d.pieslice([447, 195, 577, 320], 180, 360, fill=(40, 30, 25))  # toc
d.rectangle([432, 330, 592, 590], fill=(205, 45, 45))          # ao
d.rectangle([442, 590, 502, 880], fill=(35, 60, 140))          # chan trai
d.rectangle([522, 590, 582, 880], fill=(35, 60, 140))          # chan phai
d.line([(440, 370), (330, 520)], fill=(240, 195, 160), width=42)   # tay trai
d.line([(584, 370), (700, 500)], fill=(240, 195, 160), width=42)   # tay phai
d.ellipse([650, 440, 790, 580], fill=(245, 180, 30), outline=(160, 110, 10), width=6)  # bong
d.ellipse([420, 880, 515, 915], fill=(30, 30, 30))             # giay
d.ellipse([515, 880, 610, 915], fill=(30, 30, 30))
img.save(f"{OUT}/input.png")
print("input.png saved", img.size)

from rembg import remove, new_session

def run(model, outfile):
    t = time.time(); session = new_session(model); t_dl = time.time() - t
    t = time.time(); out = remove(img, session=session); t_inf = time.time() - t
    out.save(f"{OUT}/{outfile}")
    alpha = out.split()[-1]
    hist = alpha.histogram(); total = out.width * out.height
    a0 = hist[0] / total * 100; apos = (total - hist[0]) / total * 100
    full = hist[255] / total * 100
    print(f"MODEL {model}: download+load={t_dl:.2f}s infer={t_inf:.2f}s "
          f"alpha0={a0:.2f}% alpha>0={apos:.2f}% alpha255={full:.2f}% size={out.size} mode={out.mode}")
    return dict(model=model, download_load_s=round(t_dl, 2), infer_s=round(t_inf, 2),
                alpha0_pct=round(a0, 2), alpha_pos_pct=round(apos, 2), alpha255_pct=round(full, 2))

res = [run("u2net", "output.png")]
try:
    res.append(run("birefnet-general-lite", "output-birefnet-general-lite.png"))
except Exception as e:  # model phu loi khong lam hong test chinh
    print("WARN birefnet-general-lite loi:", repr(e))
    res.append(dict(model="birefnet-general-lite", error=repr(e)))
json.dump(res, open(f"{OUT}/metrics.json", "w"), indent=2)
u = res[0]
ok = 5 < u["alpha0_pct"] < 95 and u["alpha_pos_pct"] > 5
print("VERDICT", "PASS" if ok else "FAIL", json.dumps(res))
sys.exit(0 if ok else 1)
PYEOF

if timeout 1200 python "$PWD/run_rembg.py" "$OUT"; then
  STATUS="PASS"
else
  ERR="run_rembg.py exit != 0 (xem log)"
fi
METRIC="install=$INSTALL_SRC; $(cat "$OUT/metrics.json" 2>/dev/null | tr -d '\n' | cut -c1-400)"
ls -lh "$OUT"
finish
