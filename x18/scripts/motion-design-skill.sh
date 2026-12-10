#!/usr/bin/env bash
# X18 test that tren GitHub Actions ubuntu-latest: LottieFiles/motion-design-skill
# Repo skill/chu thuan (markdown, khong runtime). Test: ap nguyen tac skill
# (easing decelerate vao, stagger, 3 lop primary/secondary/ambient) dung trang
# animation HTML that, screenshot Playwright tai 1/3/5s + diff chung minh chuyen dong.
# KHONG dung Creator MCP (dich vu ngoai/key) - chi skill markdown.
set -u
REPO="LottieFiles/motion-design-skill"
COMMIT="d77a9fc8cb371cab1ba5420df5bfd232cd14c9bb"
SHORT="d77a9fc"
LICENSE="MIT"
OUT="$PWD/out"
mkdir -p "$OUT"
START=$(date +%s)
exec > >(tee "$OUT/log.txt") 2>&1
fail() {
  local msg="$1" now; now=$(date +%s)
  printf 'repo=%s\ncommit=%s\nlicense=%s\nresult=FAIL\nseconds=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$COMMIT" "$LICENSE" "$((now-START))" "${METRIC:-none}" "$msg" > "$OUT/result.txt"
  echo "FAIL: $msg"; exit 1
}
METRIC="none"
echo "== $REPO@$SHORT $(date -Is) node=$(node -v 2>/dev/null)"

rm -rf src && mkdir src && cd src || fail "mkdir src"
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail "git init/remote"
timeout 300 git fetch -q --depth 200 origin main || fail "git fetch depth200"
git checkout -q "$SHORT" || fail "checkout $SHORT"
GOT=$(git rev-parse HEAD); [ "$GOT" = "$COMMIT" ] || fail "commit mismatch $GOT"
grep -q "MIT License" LICENSE || fail "license khong phai MIT"
cd ..
SKILL="$PWD/src/skills/motion-design"
[ -f "$SKILL/SKILL.md" ] || fail "thieu SKILL.md"
NFILES=$(find "$SKILL" -name '*.md' | wc -l)
# skill phai that su chua bang timing/easing + stagger + checklist (noi dung ap dung ben duoi)
grep -qi "easing" "$SKILL/SKILL.md" || fail "SKILL.md khong co easing"
grep -rqi "stagger" "$SKILL" || fail "skill khong co stagger"
grep -rqi "cubic-bezier" "$SKILL" && BEZIER=$(grep -rhoE 'cubic-bezier\([0-9., ]+\)' "$SKILL" | head -1) || BEZIER="cubic-bezier(0.16,1,0.3,1)"
echo "skill_md_files=$NFILES bezier_from_skill=$BEZIER"
[ "$NFILES" -ge 15 ] || fail "skill chi co $NFILES file md"

command -v ffmpeg >/dev/null || { sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null || fail "apt ffmpeg"; }

# --- san pham that: trang animation ap skill (entrance decelerate, stagger 90ms,
#     primary hero + secondary cards + ambient pulse, chu ky 6s) ---
cat > "$OUT/index.html" <<HTML
<!doctype html><meta charset="utf-8"><title>Motion Design X18</title>
<style>
body{margin:0;width:1280px;height:720px;background:#101828;color:#fff;font-family:sans-serif;overflow:hidden}
.glow{position:absolute;inset:0;background:radial-gradient(circle at 30% 30%,#1d4ed866,transparent 60%);animation:pulse 6s ease-in-out infinite}
h1{position:absolute;left:90px;top:80px;font-size:72px;animation:enter 6s $BEZIER infinite}
.sub{position:absolute;left:94px;top:190px;font-size:28px;color:#cbd5e1;animation:enter 6s $BEZIER .09s infinite}
.card{position:absolute;top:320px;width:320px;height:210px;border-radius:26px;padding:24px;font-size:30px;animation:enter 6s $BEZIER infinite}
.c1{left:90px;background:#2563eb;animation-delay:.18s}.c2{left:480px;background:#7c3aed;animation-delay:.27s}
.c3{left:870px;background:#db2777;animation-delay:.36s}
@keyframes enter{0%{transform:translateY(90px) scale(.96);opacity:0}22%{transform:none;opacity:1}82%{transform:none;opacity:1}100%{transform:translateY(-30px);opacity:0}}
@keyframes pulse{0%,100%{opacity:.45}50%{opacity:1}}
</style>
<div class="glow"></div><h1>Motion with intent</h1><div class="sub">Easing - stagger - three layers</div>
<div class="card c1">Primary</div><div class="card c2">Secondary</div><div class="card c3">Ambient</div>
HTML

# --- Playwright screenshot 1/3/5s trong chu ky 6s ---
mkdir -p pw && cd pw || fail "mkdir pw"
[ -f package.json ] || npm init -y >/dev/null 2>&1
timeout 300 npm install --no-audit --no-fund playwright@1.64.1 >/dev/null 2>&1 || fail "npm playwright"
timeout 600 npx playwright install --with-deps chromium >/dev/null 2>&1 || fail "playwright install chromium"
cat > shot.mjs <<'JS'
import { chromium } from "playwright";
const out = process.argv[2];
const b = await chromium.launch();
const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
await p.goto("file://" + out + "/index.html");
let prev = 0;
for (const t of [1000, 3000, 5000]) {
  await p.waitForTimeout(t - prev); prev = t;
  await p.screenshot({ path: `${out}/shot-${t/1000}s.png` });
  console.log("shot", t);
}
await b.close();
JS
timeout 120 node shot.mjs "$OUT" || fail "screenshot playwright"
cd ..
for t in 1 3 5; do [ -s "$OUT/shot-${t}s.png" ] || fail "thieu shot-${t}s.png"; done
DIFF=$(python3 - "$OUT" <<'PY'
import subprocess,sys
def sig(p):
    r=subprocess.run(["ffmpeg","-v","error","-i",p,"-vf","scale=64:36,format=gray","-f","rawvideo","-"],capture_output=True)
    return r.stdout
a,b,c=(sig(f"{sys.argv[1]}/shot-{t}s.png") for t in (1,3,5))
def d(x,y): return sum(abs(p-q) for p,q in zip(x,y))/max(1,len(x))
print(f"{d(a,b):.2f},{d(b,c):.2f},{d(a,c):.2f}")
PY
) || fail "frame diff"
echo "shot_diff_1_3_5=$DIFF"
echo "$DIFF" | awk -F, '{exit !($1>0.5 || $2>0.5)}' || fail "anh dung yen diff=$DIFF"
METRIC="skill_md=$NFILES bezier=$BEZIER shots=1280x720 diff=$DIFF"
NOW=$(date +%s)
printf 'repo=%s\ncommit=%s\nlicense=%s\nresult=PASS\nseconds=%s\nmetric=%s\nerror=\n' \
  "$REPO" "$COMMIT" "$LICENSE" "$((NOW-START))" "$METRIC" > "$OUT/result.txt"
echo "PASS $METRIC"; exit 0
