#!/usr/bin/env bash
# anim15 test: Nutlope/hallmark @ 04977e1 v2.0.0 (MIT) — GitHub Actions ubuntu-latest.
# Brief chung (doi dau unslop): landing tieng Viet cho tiem ca phe rang xay
# "Ca Phe Ben Cang" o Ha Long: gioi thieu hat rang tai tiem, dat ban, mua hat mang ve.
# Trang viet tay ap "The Floor" 16 rule cua SKILL.md (ghi ro tung rule trong comment HTML).
# Kiem may: node skills/hallmark/scripts/sloplint.mjs <page> --render (lenh chuan trong SKILL.md).
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s)
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="Nutlope/hallmark"; COMMIT="04977e1"; STATUS="FAIL"; ERR=""; METRIC=""
finish() {
  local total=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "status=$STATUS";
    echo "total_seconds=$total"; echo "metric=$METRIC"; echo "error=$ERR";
    echo "license=MIT"; } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = "PASS" ] && exit 0 || exit 1
}
echo "== hallmark test $(date -u +%FT%TZ) =="; node --version; python3 --version

# --- clone ghim commit (partial clone de checkout duoc commit cu) ---
rm -rf "$PWD/repo"
timeout 600 git clone --filter=blob:none --no-checkout https://github.com/Nutlope/hallmark.git "$PWD/repo" \
  || { ERR="git clone loi"; finish; }
git -C "$PWD/repo" checkout -q "$COMMIT" || { ERR="checkout $COMMIT loi"; finish; }
echo "HEAD: $(git -C "$PWD/repo" rev-parse HEAD)"
SKILL="$PWD/repo/skills/hallmark/SKILL.md"
[ -f "$SKILL" ] || SKILL=$(find "$PWD/repo" -name SKILL.md -path '*hallmark*' | head -1)
echo "SKILL.md: $SKILL"
head -n 120 "$SKILL" > "$OUT/skill-head.txt" 2>/dev/null || echo "khong doc duoc SKILL.md" > "$OUT/skill-head.txt"
cat "$OUT/skill-head.txt"
SLOPLINT=$(find "$PWD/repo" -name sloplint.mjs | head -1)
echo "sloplint: $SLOPLINT"
[ -n "$SLOPLINT" ] && grep -n "stamp" "$SLOPLINT" | head -5 || true

# --- trang HTML ap The Floor (rule ghi trong comment) ---
cat > "$OUT/page.html" <<'HTMLEOF'
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Cà Phê Bến Cảng — hạt rang tại tiệm, Hạ Long</title>
<!--
  Brief: landing tieng Viet, tiem ca phe rang xay "Ca Phe Ben Cang" Ha Long.
  Ap Hallmark The Floor: (48) mau/font chi qua token :root; (10a) khong transition:all,
  khong animate width/height/top/left; (38i) khong 1 tu italic trong heading;
  (34) overflow-x:clip html+body, khong 100vw; (50) minmax(0,1fr), overflow-wrap;
  (26a) focus-visible tuc thi; (27,62) prefers-reduced-motion, noi dung hien khi tat JS;
  (46a) khong so lieu/testimonial bia; (54,67) khong eyebrow, khong tracked capitals;
  (63) khong middle-dot meta, khong mui ten dinh link; (2a,4,30a) khong gradient tim-xanh,
  khong card trong card, khong emoji icon; (44b) hero thay het o 1280x800;
  (58) hero: 1 headline + 1 cau + action; (44d) container cap + can giua; (20) stamp dong dau CSS.
-->
<style>
/* Hallmark · v2.0.0 · genre: editorial · theme: custom · job: dat ban va mua hat · signature: bang me rang viet tay trong hero */
/* critique: hero du headline, mot cau, hai action; khong so lieu bia; mot mau nhan duy nhat */
:root{
  --paper:#f6f1e7; --ink:#2b2118; --ink-soft:#5c4c3a; --accent:#9a4a1f;
  --accent-ink:#fff8f0; --line:#d8cbb6; --panel:#efe6d4;
  --font-display:Georgia,"Times New Roman",serif;
  --font-body:-apple-system,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;
  --space-1:8px; --space-2:16px; --space-3:24px; --space-4:40px; --space-5:64px;
  --radius:10px; --measure:1120px;
}
*{box-sizing:border-box}
html,body{overflow-x:clip}
body{margin:0;background:var(--paper);color:var(--ink);font-family:var(--font-body);line-height:1.55}
.wrap{max-width:var(--measure);margin:0 auto;padding:0 var(--space-3)}
header{border-bottom:1px solid var(--line)}
nav{display:flex;align-items:center;justify-content:space-between;padding:var(--space-2) 0;gap:var(--space-3)}
.wordmark{font-family:var(--font-display);font-size:22px;color:var(--ink);text-decoration:none}
nav .links{display:flex;gap:var(--space-3)}
nav a{color:var(--ink-soft);text-decoration:none;font-size:15px}
a:focus-visible,button:focus-visible{outline:3px solid var(--accent);outline-offset:2px}
.hero{display:grid;grid-template-columns:minmax(0,7fr) minmax(0,5fr);gap:var(--space-4);
  align-items:center;padding:var(--space-5) 0 var(--space-4)}
h1{font-family:var(--font-display);font-weight:500;font-size:52px;line-height:1.12;margin:0 0 var(--space-2);
  overflow-wrap:break-word;min-width:0}
.lede{font-size:19px;color:var(--ink-soft);margin:0 0 var(--space-3);max-width:34em}
.actions{display:flex;gap:var(--space-2);flex-wrap:wrap}
.btn{display:inline-block;padding:12px 22px;border-radius:var(--radius);font-size:16px;text-decoration:none;
  transition:background-color .18s ease,color .18s ease}
.btn-primary{background:var(--accent);color:var(--accent-ink);border:1px solid var(--accent)}
.btn-quiet{background:transparent;color:var(--ink);border:1px solid var(--line)}
.board{background:var(--panel);border:1px solid var(--line);border-radius:var(--radius);padding:var(--space-3)}
.board h2{font-family:var(--font-display);font-weight:500;font-size:22px;margin:0 0 var(--space-2)}
.board table{width:100%;border-collapse:collapse;font-size:15px}
.board th,.board td{text-align:left;padding:8px 0;border-top:1px solid var(--line);font-weight:400}
.board td:last-child{text-align:right;color:var(--ink-soft)}
section{padding:var(--space-4) 0;border-top:1px solid var(--line)}
h2.sec{font-family:var(--font-display);font-weight:500;font-size:32px;margin:0 0 var(--space-2)}
.cols{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:var(--space-3)}
.cols h3{font-size:17px;font-weight:600;margin:0 0 var(--space-1)}
.cols p{margin:0;color:var(--ink-soft);font-size:15px}
footer{border-top:1px solid var(--line);padding:var(--space-3) 0;color:var(--ink-soft);font-size:14px}
@media (max-width:820px){.hero,.cols{grid-template-columns:minmax(0,1fr)}h1{font-size:38px}}
@media (prefers-reduced-motion:reduce){*{transition:none;animation:none}}
</style>
</head>
<body>
<header><div class="wrap"><nav>
  <a class="wordmark" href="#">Cà Phê Bến Cảng</a>
  <div class="links"><a href="#hat">Hạt rang</a><a href="#dat-ban">Đặt bàn</a><a href="#dia-chi">Địa chỉ</a></div>
</nav></div></header>
<main class="wrap">
  <div class="hero">
    <div>
      <h1>Hạt rang ngay tại tiệm, pha khi bạn gọi.</h1>
      <p class="lede">Tiệm nhỏ gần bến cảng Hạ Long, rang từng mẻ nhỏ mỗi sáng và bán hạt mang về theo tuần.</p>
      <div class="actions">
        <a class="btn btn-primary" href="#dat-ban">Đặt bàn cuối tuần</a>
        <a class="btn btn-quiet" href="#hat">Xem mẻ rang tuần này</a>
      </div>
    </div>
    <div class="board" aria-label="Bảng mẻ rang trong tuần">
      <h2>Mẻ rang tuần này</h2>
      <table>
        <tr><th scope="row">Robusta Đắk Lắk</th><td>rang vừa</td></tr>
        <tr><th scope="row">Arabica Cầu Đất</th><td>rang nhạt</td></tr>
        <tr><th scope="row">Blend Bến Cảng</th><td>rang đậm</td></tr>
        <tr><th scope="row">Liberica Quảng Trị</th><td>sắp hết</td></tr>
      </table>
    </div>
  </div>
  <section id="hat">
    <h2 class="sec">Rang ít, bán hết trong tuần</h2>
    <div class="cols">
      <div><h3>Mẻ nhỏ mỗi sáng</h3><p>Máy rang 5 kg chạy từ sáu giờ, hạt nguội rồi mới đóng túi giấy kraft.</p></div>
      <div><h3>Xay theo cách pha</h3><p>Bạn nói pha phin, espresso hay pour over, tiệm xay đúng độ và ghi ngày rang trên túi.</p></div>
      <div><h3>Đổi hạt khi chưa hợp</h3><p>Tuần đầu chưa hợp vị, mang túi còn nguyên tới đổi loại khác cùng giá.</p></div>
    </div>
  </section>
  <section id="dat-ban">
    <h2 class="sec">Đặt bàn nhìn ra cảng</h2>
    <p class="lede">Bàn ngoài hiên chỉ có sáu chỗ. Gọi trước một ngày để tiệm giữ bàn và chuẩn bị hạt bạn thích.</p>
    <a class="btn btn-primary" href="#dia-chi">Xem địa chỉ và giờ mở cửa</a>
  </section>
</main>
<footer><div class="wrap" id="dia-chi">Cà Phê Bến Cảng, đường ven cảng, Hạ Long. Mở cửa 6 giờ đến 22 giờ hằng ngày.</div></footer>
</body>
</html>
HTMLEOF
echo "page.html: $(wc -c < "$OUT/page.html") bytes"

# --- sloplint: --render truoc, loi thi chay ban thuong, ghi ca hai vao lint.txt ---
LINT_EXIT="khong-co-sloplint"
if [ -n "$SLOPLINT" ]; then
  { echo "### node $SLOPLINT page.html --render"; } > "$OUT/lint.txt"
  timeout 600 node "$SLOPLINT" "$OUT/page.html" --render >> "$OUT/lint.txt" 2>&1
  LINT_EXIT=$?
  echo "sloplint --render exit=$LINT_EXIT"
  if [ "$LINT_EXIT" -ne 0 ]; then
    { echo; echo "### fallback: node $SLOPLINT page.html (khong --render)"; } >> "$OUT/lint.txt"
    timeout 300 node "$SLOPLINT" "$OUT/page.html" >> "$OUT/lint.txt" 2>&1
    echo "sloplint thuong exit=$?" | tee -a "$OUT/lint.txt"
  fi
else
  echo "khong tim thay sloplint.mjs trong repo" > "$OUT/lint.txt"
fi
cat "$OUT/lint.txt"
FAIL_N=$(grep -ci "FAIL" "$OUT/lint.txt" || true)
REFLEX_N=$(grep -ci "REFLEX" "$OUT/lint.txt" || true)

# --- screenshot playwright chromium ---
timeout 600 python3 -m pip install -q playwright || { ERR="pip playwright loi"; finish; }
timeout 900 python3 -m playwright install --with-deps chromium || { ERR="playwright install chromium loi"; finish; }
cat > "$PWD/shot.py" <<'PYEOF'
import sys
from playwright.sync_api import sync_playwright
page, shot = sys.argv[1], sys.argv[2]
with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={"width": 1280, "height": 800})
    pg.goto("file://" + page)
    pg.wait_for_timeout(600)
    print("title:", pg.title())
    pg.screenshot(path=shot, full_page=True)
    b.close()
print("screenshot ok")
PYEOF
timeout 300 python3 "$PWD/shot.py" "$OUT/page.html" "$OUT/screenshot.png" \
  || { ERR="screenshot loi"; finish; }

METRIC="sloplint_exit=$LINT_EXIT fail_lines=$FAIL_N reflex_lines=$REFLEX_N page_bytes=$(wc -c < "$OUT/page.html") screenshot_bytes=$(wc -c < "$OUT/screenshot.png")"
# PASS = clone dung commit + trang + screenshot + sloplint da chay that (ket qua lint nam trong metric/lint.txt)
if [ -s "$OUT/page.html" ] && [ -s "$OUT/screenshot.png" ] && [ -n "$SLOPLINT" ]; then
  STATUS="PASS"
else
  ERR="thieu artifact hoac sloplint"
fi
ls -lh "$OUT"
finish
