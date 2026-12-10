#!/usr/bin/env bash
# anim15 test: heydamir/unslop @ 8091f22 (CC BY 4.0) — GitHub Actions ubuntu-latest.
# Credit bat buoc: unslop by Damir Sokolovsky (@heydamir), CC BY 4.0 — ghi trong trang + result.
# Brief chung (doi dau hallmark): landing tieng Viet tiem ca phe rang xay "Ca Phe Ben Cang" Ha Long.
# Trang viet tay ap unslop: 1 phan tu sang duy nhat, chrome yen, 9 pass (spacing 4px, mau,
# icon, copy, type, layout, details, visuals, motion) + checklist references/signs.md.
# Repo khong co linter cham diem (scripts chi snapshot/story) nen script tu grep checklist
# may-kiem-duoc vao lint.txt, va thu chay scripts/snapshot.mjs neu co.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s)
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="heydamir/unslop"; COMMIT="8091f22"; STATUS="FAIL"; ERR=""; METRIC=""
finish() {
  local total=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "status=$STATUS";
    echo "total_seconds=$total"; echo "metric=$METRIC"; echo "error=$ERR";
    echo "credit=unslop by Damir Sokolovsky (@heydamir), CC BY 4.0, https://github.com/heydamir/unslop";
  } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = "PASS" ] && exit 0 || exit 1
}
echo "== unslop test $(date -u +%FT%TZ) =="; node --version; python3 --version

rm -rf "$PWD/repo"
timeout 600 git clone --filter=blob:none --no-checkout https://github.com/heydamir/unslop.git "$PWD/repo" \
  || { ERR="git clone loi"; finish; }
git -C "$PWD/repo" checkout -q "$COMMIT" || { ERR="checkout $COMMIT loi"; finish; }
echo "HEAD: $(git -C "$PWD/repo" rev-parse HEAD)"
SKILL="$PWD/repo/skills/unslop/SKILL.md"
[ -f "$SKILL" ] || SKILL=$(find "$PWD/repo" -name SKILL.md -path '*unslop*' | head -1)
echo "SKILL.md: $SKILL"
{ head -n 120 "$SKILL"; echo; echo "=== references/signs.md (dau) ===";
  head -n 60 "$(dirname "$SKILL")/references/signs.md" 2>/dev/null || echo "(khong co signs.md)";
} > "$OUT/skill-head.txt"
cat "$OUT/skill-head.txt"
ls -R "$(dirname "$SKILL")" | head -40

# --- trang HTML ap unslop (rule ghi trong comment) ---
cat > "$OUT/page.html" <<'HTMLEOF'
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Cà Phê Bến Cảng — hạt rang tại tiệm, Hạ Long</title>
<!--
  Brief: landing tieng Viet, tiem ca phe rang xay "Ca Phe Ben Cang" Ha Long.
  Ap unslop: huong di 5 dong — san pham: tiem rang hat nho gan cang; tinh cach: am, thang,
  it loi; the gioi: go, giay kraft, mui hat rang; khoanh khac: bang me rang viet tay;
  dau an: ngay rang ghi tren tung tui.
  9 pass: (1) spacing luoi 4px; (2) mau: nen trung tinh am + 1 accent, khong gradient,
  khong glow; (3) icon: khong emoji, khong icon trang tri; (4) copy: cau thang, khong
  dau cham than, khong hype; (5) type: heading weight 500, nhan sentence case khong
  tracked caps; (6) layout: 1 y moi man hinh, hero ngan; (7) details: hairline mo,
  so lieu tabular; (8) visuals: 1 phan tu sang duy nhat la bang me rang; (9) motion:
  tinh, chi transition mau nut, co reduced-motion.
  Credit: unslop by Damir Sokolovsky (@heydamir), CC BY 4.0.
-->
<style>
:root{
  --bg:#f4efe6; --surface:#fbf8f1; --ink:#292019; --ink-2:#6b5b4a;
  --accent:#8f3f16; --accent-ink:#fdf6ec; --hairline:rgba(41,32,25,.12);
  --font:-apple-system,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;
  --serif:Georgia,"Times New Roman",serif;
}
*{box-sizing:border-box}
html,body{overflow-x:clip}
body{margin:0;background:var(--bg);color:var(--ink);font-family:var(--font);line-height:1.55}
.wrap{max-width:1080px;margin:0 auto;padding:0 24px}
header{border-bottom:1px solid var(--hairline)}
nav{display:flex;justify-content:space-between;align-items:center;padding:16px 0;gap:24px}
.wordmark{font-family:var(--serif);font-size:20px;color:var(--ink);text-decoration:none}
nav .links{display:flex;gap:24px}
nav a{color:var(--ink-2);text-decoration:none;font-size:15px}
a:focus-visible{outline:2px solid var(--accent);outline-offset:3px}
.hero{display:grid;grid-template-columns:minmax(0,7fr) minmax(0,5fr);gap:40px;align-items:center;padding:64px 0 48px}
h1{font-family:var(--serif);font-weight:500;font-size:48px;line-height:1.14;margin:0 0 16px;overflow-wrap:break-word;min-width:0}
.lede{font-size:18px;color:var(--ink-2);margin:0 0 24px;max-width:32em}
.actions{display:flex;gap:12px;flex-wrap:wrap}
.btn{display:inline-block;padding:12px 20px;border-radius:8px;font-size:16px;text-decoration:none;transition:background-color .18s ease}
.btn-primary{background:var(--accent);color:var(--accent-ink)}
.btn-quiet{color:var(--ink);border:1px solid var(--hairline);background:var(--surface)}
.board{background:#2e2119;color:#f3e7d3;border-radius:12px;padding:24px}
.board h2{font-family:var(--serif);font-weight:500;font-size:22px;margin:0 0 16px}
.board table{width:100%;border-collapse:collapse;font-size:15px;font-variant-numeric:tabular-nums}
.board th,.board td{text-align:left;padding:8px 0;border-top:1px solid rgba(243,231,211,.18);font-weight:400}
.board td:last-child{text-align:right;color:#cbb694}
section{padding:40px 0;border-top:1px solid var(--hairline)}
h2.sec{font-family:var(--serif);font-weight:500;font-size:30px;margin:0 0 16px}
.cols{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:24px}
.cols h3{font-size:16px;font-weight:600;margin:0 0 8px}
.cols p{margin:0;color:var(--ink-2);font-size:15px}
footer{border-top:1px solid var(--hairline);padding:24px 0;color:var(--ink-2);font-size:14px}
@media (max-width:820px){.hero,.cols{grid-template-columns:minmax(0,1fr)}h1{font-size:36px}}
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
<footer><div class="wrap" id="dia-chi">
  Cà Phê Bến Cảng, đường ven cảng, Hạ Long. Mở cửa 6 giờ đến 22 giờ hằng ngày.
  <br>Trang thử nghiệm áp dụng unslop by Damir Sokolovsky (@heydamir), CC BY 4.0.
</div></footer>
</body>
</html>
HTMLEOF
echo "page.html: $(wc -c < "$OUT/page.html") bytes"

# --- kiem may theo signs.md: grep cac dau hieu slop, phai bang 0 ---
{
  echo "unslop checklist may-kiem (theo references/signs.md) — ky vong 0 cho tung muc"
  for pat in "linear-gradient" "radial-gradient" "box-shadow" "text-transform:uppercase" \
             "letter-spacing" "animate-pulse" "backdrop-filter" "!important"; do
    echo "$pat: $(grep -c "$pat" "$OUT/page.html" || true)"
  done
  echo "dau cham than trong copy: $(grep -o '!' "$OUT/page.html" | wc -l) (gom <!DOCTYPE va comment)"
  echo "emoji: $(python3 -c "
import re,sys
t=open('$OUT/page.html',encoding='utf-8').read()
print(len(re.findall(r'[\U0001F300-\U0001FAFF\u2600-\u27BF]',t)))")"
  echo "heading weight 800/900: $(grep -cE 'font-weight:(800|900)' "$OUT/page.html" || true)"
} > "$OUT/lint.txt"
# thu cong cu cua repo neu co (snapshot.mjs chi chup/luu, khong cham diem)
SNAP="$(dirname "$SKILL")/scripts/snapshot.mjs"
if [ -f "$SNAP" ]; then
  echo "### thu node $SNAP file://$OUT/page.html (cong cu repo, loi khong tinh FAIL)" >> "$OUT/lint.txt"
  timeout 300 node "$SNAP" "file://$OUT/page.html" "$OUT/snapshot-copy.html" >> "$OUT/lint.txt" 2>&1
  echo "snapshot.mjs exit=$?" >> "$OUT/lint.txt"
else
  echo "repo khong co scripts/snapshot.mjs o commit nay" >> "$OUT/lint.txt"
fi
cat "$OUT/lint.txt"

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

METRIC="checklist=$(grep -c ': 0' "$OUT/lint.txt" || true) muc bang 0; page_bytes=$(wc -c < "$OUT/page.html") screenshot_bytes=$(wc -c < "$OUT/screenshot.png")"
if [ -s "$OUT/page.html" ] && [ -s "$OUT/screenshot.png" ] && [ -s "$OUT/lint.txt" ]; then
  STATUS="PASS"
else
  ERR="thieu artifact"
fi
ls -lh "$OUT"
finish
