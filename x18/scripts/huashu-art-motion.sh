#!/usr/bin/env bash
# X18 test that tren GitHub Actions ubuntu-latest: alchaincyf/huashu-art-motion
# Skill 36 phong cach nghe thuat + engine canvas (uv + Playwright Chromium + ffmpeg).
# LUU Y CONG TRUNG: nha da co HyperFrames+Remotion lam engine chinh; repo nay chi
# dang gia tri o style recipe/prompt/grammar - test nay chi chung minh engine chay
# that, KHONG phai de cai them engine thu ba.
# Test: render 6 scene solo khac nhau x 10s = video 60s 1280x720, ffprobe + frame
# diff 1/3/5s, chay qa.py/film_gate.py ghi metric. Khong key, khong anh AI ngoai.
set -u
REPO="alchaincyf/huashu-art-motion"
COMMIT="d67c6abf5228f6f589a9a72b56d6ca3de952ed4f"
SHORT="d67c6ab"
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
echo "== $REPO@$SHORT $(date -Is) python=$(python3 -V 2>&1)"

rm -rf src && mkdir src && cd src || fail "mkdir src"
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail "git init/remote"
timeout 600 git fetch -q --depth 200 origin main || fail "git fetch depth200"
git checkout -q "$SHORT" || fail "checkout $SHORT"
GOT=$(git rev-parse HEAD); [ "$GOT" = "$COMMIT" ] || fail "commit mismatch $GOT"
grep -qi "MIT" LICENSE || fail "license khong phai MIT"
[ -f SKILL.md ] && [ -f scripts/engine/render.py ] || fail "thieu SKILL.md/render.py"

# --- quet an toan tai cho truoc khi chay bat cu script nao cua repo ---
echo "-- scan secrets/telemetry/postinstall (chi log, chan khi co private key/token that)"
grep -RInE 'BEGIN [A-Z ]*PRIVATE KEY|ghp_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}' --exclude-dir=.git . > "$OUT/scan-secrets.txt" 2>/dev/null
[ -s "$OUT/scan-secrets.txt" ] && fail "phat hien secret trong repo: $(head -3 "$OUT/scan-secrets.txt")"
grep -RInEi 'telemetry|postinstall|preinstall' --exclude-dir=.git --include='*.json' --include='*.py' --include='*.sh' . 2>/dev/null | head -20 || true
grep -RInE 'os\.environ|getenv' scripts --include='*.py' 2>/dev/null | head -20 || true
echo "scenes: $(ls scripts/engine/scenes 2>/dev/null | head -40 | tr '\n' ' ')"
echo "style cards: $(find references -type f | wc -l) file references"

command -v ffmpeg >/dev/null && command -v ffprobe >/dev/null || {
  sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null || fail "apt ffmpeg"; }
command -v uv >/dev/null || { timeout 300 python3 -m pip install -q uv || fail "pip install uv"; }
export PATH="$HOME/.local/bin:$PATH"
timeout 600 uv run --with playwright playwright install --with-deps chromium || fail "playwright install chromium"
timeout 120 uv run --with playwright python scripts/engine/render.py --help > "$OUT/render-help.txt" 2>&1 || true
head -40 "$OUT/render-help.txt"

# --- render tung scene solo 10s; thu lan luot toi khi du 6 doan dat ---
# id scene lay tu ten file trong scripts/engine/scenes (vd 09_postimp)
IDS=$(ls scripts/engine/scenes 2>/dev/null | sed -E 's/\.[^.]+$//' | sort -u)
[ -n "$IDS" ] || IDS="09_postimp 01_cave"
echo "scene ids: $IDS"
: > "$OUT/concat.txt"; GOT_N=0; USED=""
for id in $IDS; do
  [ "$GOT_N" -ge 6 ] && break
  SEG="$OUT/seg-$id.mp4"
  echo "-- render solo $id 10s"
  if timeout 900 uv run --with playwright python scripts/engine/render.py --solo "$id" \
       --fps 30 --from 0 --to 10 --width 1280 --height 720 --out "$SEG" >>"$OUT/render.log" 2>&1 \
     && [ -s "$SEG" ]; then
    echo "file '$SEG'" >> "$OUT/concat.txt"; GOT_N=$((GOT_N+1)); USED="$USED $id"
  else
    echo "WARN scene $id loi, thu scene tiep (xem render.log)"; tail -5 "$OUT/render.log" || true
  fi
done
[ "$GOT_N" -ge 1 ] || fail "khong render duoc scene nao"
# neu it hon 6 doan: lap lai cac doan da co cho du 60s (ghi ro trong metric)
LOOPED=0
while [ "$GOT_N" -lt 6 ]; do
  head -n "$GOT_N" "$OUT/concat.txt" >> "$OUT/concat.txt.tmp" 2>/dev/null || break
  cat "$OUT/concat.txt.tmp" >> "$OUT/concat.txt"; rm -f "$OUT/concat.txt.tmp"
  GOT_N=$(wc -l < "$OUT/concat.txt"); LOOPED=1
done
head -6 "$OUT/concat.txt" > "$OUT/concat6.txt"
timeout 600 ffmpeg -v error -y -f concat -safe 0 -i "$OUT/concat6.txt" \
  -vf "scale=1280:720,fps=30,format=yuv420p" -c:v libx264 -crf 20 -an -t 60 "$OUT/film.mp4" \
  || fail "ffmpeg concat 60s"
cd ..
PROBE=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -show_entries format=duration -of default=nw=1 "$OUT/film.mp4")
echo "$PROBE"
W=$(echo "$PROBE" | sed -n 's/^width=//p' | head -1); H=$(echo "$PROBE" | sed -n 's/^height=//p' | head -1)
DUR=$(echo "$PROBE" | sed -n 's/^duration=//p' | tail -1)
[ "$W" = "1280" ] && [ "$H" = "720" ] || fail "kich thuoc ${W}x${H} != 1280x720"
awk -v d="$DUR" 'BEGIN{exit !(d>=58 && d<=62)}' || fail "duration $DUR khong ~60s"
for t in 1 3 5; do ffmpeg -v error -y -ss $t -i "$OUT/film.mp4" -frames:v 1 "$OUT/frame-$t.png" || fail "trich frame $t"; done
DIFF=$(python3 - "$OUT" <<'PY'
import subprocess,sys
def sig(p):
    r=subprocess.run(["ffmpeg","-v","error","-i",p,"-vf","scale=64:36,format=gray","-f","rawvideo","-"],capture_output=True)
    return r.stdout
a,b,c=(sig(f"{sys.argv[1]}/frame-{t}.png") for t in (1,3,5))
def d(x,y): return sum(abs(p-q) for p,q in zip(x,y))/max(1,len(x))
print(f"{d(a,b):.2f},{d(b,c):.2f},{d(a,c):.2f}")
PY
) || fail "frame diff"
echo "frame_diff_1_3_5=$DIFF scenes_used=$USED looped=$LOOPED"
echo "$DIFF" | awk -F, '{exit !($1>0.5 || $2>0.5)}' || fail "frame dung yen diff=$DIFF"

# --- QA cua repo (ghi metric, khong lam cong PASS/FAIL vi CLI co the doi) ---
QA="skip"
if [ -f src/scripts/qa.py ]; then
  timeout 300 uv run --with playwright python src/scripts/qa.py "$OUT/film.mp4" > "$OUT/qa.txt" 2>&1; QA="qa_rc=$?"
  tail -15 "$OUT/qa.txt" || true
fi
METRIC="video=${W}x${H} dur=${DUR}s scenes=$USED looped=$LOOPED frame_diff=$DIFF $QA verdict=adapt-style-only"
NOW=$(date +%s)
printf 'repo=%s\ncommit=%s\nlicense=%s\nresult=PASS\nseconds=%s\nmetric=%s\nerror=\n' \
  "$REPO" "$COMMIT" "$LICENSE" "$((NOW-START))" "$METRIC" > "$OUT/result.txt"
echo "PASS $METRIC"; exit 0
