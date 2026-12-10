#!/usr/bin/env bash
# X18 test that tren GitHub Actions ubuntu-latest: Leonxlnx/cinetic
# Skill dao dien + kit Remotion. Test: new-film scaffold cua repo, viet film
# 60s 1280x720 (beat moi 6s, chuyen dong lien tuc), render bang frames.mjs
# --final --muted, ffprobe + frame diff 1/3/5s + frames.mjs check (ghi metric).
# Khong dung sfx/music/logos/assets fetch (dich vu ngoai, mot so can API key).
set -u
REPO="Leonxlnx/cinetic"
COMMIT="95252313ff821e8c450455e13bdf013acb557369"
SHORT="9525231"
LICENSE="MIT (Remotion engine: free ca nhan/cong ty <=3 nguoi)"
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

# cinetic can Node 22+: tim trong hostedtoolcache cua runner, khong co thi tai ban ghim
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)
if [ "$NODE_MAJOR" -lt 22 ]; then
  for d in /opt/hostedtoolcache/node/2[2-9]*/x64/bin /opt/hostedtoolcache/node/2[2-9]*/*/bin; do
    [ -x "$d/node" ] && PATH="$d:$PATH" && break
  done
fi
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)
if [ "$NODE_MAJOR" -lt 22 ]; then
  echo "Node <22, tai Node v22.14.0 ghim tu nodejs.org"
  timeout 300 curl -fsSL -o /tmp/node22.tar.xz https://nodejs.org/dist/v22.14.0/node-v22.14.0-linux-x64.tar.xz || fail "tai node22"
  mkdir -p .node22 && tar -xJf /tmp/node22.tar.xz -C .node22 --strip-components=1 || fail "giai nen node22"
  PATH="$PWD/.node22/bin:$PATH"
fi
echo "node dung: $(node -v) npm $(npm -v)"
command -v ffmpeg >/dev/null && command -v ffprobe >/dev/null || {
  sudo apt-get update -qq && sudo apt-get install -y -qq ffmpeg >/dev/null || fail "apt ffmpeg"; }

rm -rf src && mkdir src && cd src || fail "mkdir src"
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail "git init/remote"
timeout 300 git fetch -q --depth 200 origin main || fail "git fetch depth200"
git checkout -q "$SHORT" || fail "checkout $SHORT"
GOT=$(git rev-parse HEAD); [ "$GOT" = "$COMMIT" ] || fail "commit mismatch $GOT"
grep -q "MIT License" LICENSE || fail "license khong phai MIT"
cd ..
KIT="$PWD/src/skills/cinetic/kit"
[ -f "$KIT/scripts/new-film.mjs" ] && [ -f "$KIT/scripts/frames.mjs" ] || fail "thieu kit scripts"

# --- scaffold film bang chinh new-film.mjs (tu npm install deps Remotion) ---
rm -rf film
timeout 900 node "$KIT/scripts/new-film.mjs" "$PWD/film" --name "X18 Probe" || fail "new-film scaffold+install"
cd film || fail "cd film"
# thu vien motion: truy van catalog cua repo (khong render reel)
timeout 120 node scripts/frames.mjs library camera --json > "$OUT/library.json" 2>"$OUT/library.err" \
  && echo "library query ok bytes=$(wc -c < "$OUT/library.json")" || echo "WARN library query loi: $(head -c 200 "$OUT/library.err")"

# --- film 60s: 1800 frame @30fps, composition 1280x720, 10 beat x 6s ---
python3 - <<'PY'
import re
p = "src/films.ts"; s = open(p).read()
s = s.replace("main: { component: Film, duration, fps: 30 }",
              "main: { component: Film, duration, fps: 30, width: 1280, height: 720 }")
open(p, "w").write(s)
assert "width: 1280" in s, "khong sua duoc films.ts"
PY
[ $? -eq 0 ] || fail "sua films.ts 1280x720"
cat > src/films/main/Film.tsx <<'TSX'
import React from 'react';
import { AbsoluteFill, interpolate, useCurrentFrame } from 'remotion';
import { fonts, Ground } from '../../kit';

const BEATS = [
  ['A story first', '#2563eb'], ['One world', '#7c3aed'], ['Joins carry it', '#db2777'],
  ['Always in motion', '#0891b2'], ['Type is an event', '#ea580c'], ['The real product', '#16a34a'],
  ['One thing at a time', '#4f46e5'], ['Sound with picture', '#be185d'],
  ['The turn', '#0f766e'], ['Payoff', '#b45309'],
] as const;
export const JOINS = BEATS.map((_, i) => i * 180).filter((f) => f > 0);

export const Film: React.FC = () => {
  const f = useCurrentFrame();
  const beat = Math.min(9, Math.floor(f / 180));
  const local = f - beat * 180;
  const [text, color] = BEATS[beat];
  const rise = interpolate(local, [0, 45, 150, 180], [140, 0, 0, -60], { extrapolateRight: 'clamp' });
  const fade = interpolate(local, [0, 30, 155, 180], [0, 1, 1, 0], { extrapolateRight: 'clamp' });
  const bar = interpolate(f, [0, 1800], [0, 1120]);
  const ballX = 80 + 1050 * (0.5 - 0.5 * Math.cos((f / 180) * Math.PI));
  const spin = f * 2;
  return (
    <AbsoluteFill>
      <Ground color="#0b1020" />
      <div style={{ position: 'absolute', left: 90, top: 240 + rise, opacity: fade,
        fontFamily: fonts.inter, fontWeight: 540, fontSize: 96, letterSpacing: '-0.025em', color: '#fff' }}>
        {text}
      </div>
      <div style={{ position: 'absolute', left: 94, top: 380 + rise, opacity: fade,
        fontFamily: fonts.inter, fontSize: 34, color }}>
        beat {beat + 1} / 10 - cinetic X18
      </div>
      <div style={{ position: 'absolute', left: ballX, top: 520, width: 72, height: 72, borderRadius: 18,
        background: color, transform: `rotate(${spin}deg)` }} />
      <div style={{ position: 'absolute', left: 80, bottom: 56, width: bar, height: 10, borderRadius: 5, background: color }} />
    </AbsoluteFill>
  );
};
export const duration = 1800;
TSX
timeout 300 npx tsc --noEmit || fail "tsc --noEmit"

# --- render final 1280x720 (scale=1 theo composition), tat tieng, CPU GL ---
export CINETIC_GL=swangle CINETIC_CONCURRENCY=4
RSTART=$(date +%s)
timeout 1500 node scripts/frames.mjs render --film main --final --muted --out "$OUT/film.mp4" || fail "frames render"
RENDER_S=$(( $(date +%s) - RSTART ))
[ -s "$OUT/film.mp4" ] || fail "khong co film.mp4"
timeout 300 node scripts/frames.mjs check "$OUT/film.mp4" --film main --silent > "$OUT/check.txt" 2>&1; CRC=$?
tail -20 "$OUT/check.txt" || true
cd ..
PROBE=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height,avg_frame_rate -show_entries format=duration -of default=nw=1 "$OUT/film.mp4")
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
echo "frame_diff_1_3_5=$DIFF render_seconds=$RENDER_S check_rc=$CRC"
echo "$DIFF" | awk -F, '{exit !($1>0.5 && $2>0.5)}' || fail "frame dung yen diff=$DIFF"
METRIC="video=${W}x${H} dur=${DUR}s render_s=$RENDER_S frame_diff=$DIFF check_rc=$CRC"
NOW=$(date +%s)
printf 'repo=%s\ncommit=%s\nlicense=%s\nresult=PASS\nseconds=%s\nmetric=%s\nerror=\n' \
  "$REPO" "$COMMIT" "$LICENSE" "$((NOW-START))" "$METRIC" > "$OUT/result.txt"
echo "PASS $METRIC"; exit 0
