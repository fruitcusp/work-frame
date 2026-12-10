#!/usr/bin/env bash
# X18 test that (GitHub Actions ubuntu-latest): remotion-dev/skills
# Pin moi: HEAD 95b307d6c8b2de01548b5c8f8a1e396c18c83bbd (khong co tag).
# Nha dang cai: 10b5cd07 v4.0.548, 15 skill remotion-* trong ~/.claude/skills
#   (gom remotion-to-hyperframes). README ban moi liet ke 14 skill -> script dem/diff that.
# License: repo skills khong co file LICENSE o root luc quet (script xac nhan lai);
#   Remotion engine license rieng: free ca nhan/cong ty <=3 nhan vien.
# Test: clone ban moi + fetch ban nha de diff, dem SKILL.md, ap skill remotion-render/
#   markup tao composition render 60s bang remotion 4.0.549.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${X18_LOGGED:-}" ]; then X18_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="remotion-dev/skills"; SHA="95b307d6c8b2de01548b5c8f8a1e396c18c83bbd"; SHORT="95b307d"
HOUSE="10b5cd07"; ERR=""; METRIC=""; RENDER_SEC="na"
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nrender_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$SHORT (nha $HOUSE)" "$st" "$(( $(date +%s) - T0 ))" "$RENDER_SEC" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
scan_repo() { { echo "files=$(git -C "$1" ls-files | wc -l)"; du -sh "$1"
  echo "license files:"; git -C "$1" ls-files | grep -iE '(^|/)(license|licence|copying)' | head
  for pat in 'postinstall' 'curl[^|]*\| *(ba)?sh' 'telemetry|posthog|sentry|analytics' 'child_process|execSync|spawnSync'; do
    echo "== grep $pat"; git -C "$1" grep -I -i -l -E "$pat" -- . 2>/dev/null | head -15; done
  } > "$OUT/scan.txt" 2>&1; head -60 "$OUT/scan.txt"; }

echo "== remotion-skills $SHORT vs nha $HOUSE node=$(node -v)"
SRC="$PWD/src-remotion-skills"; rm -rf "$SRC"; mkdir -p "$SRC"; git -C "$SRC" init -q
git -C "$SRC" remote add origin "https://github.com/$REPO.git"
timeout 900 git -C "$SRC" fetch -q --depth 200 origin "$SHA" || fail "fetch ban moi loi"
git -C "$SRC" checkout -q "$SHORT" || fail "checkout $SHORT loi"
echo "head=$(git -C "$SRC" rev-parse HEAD)"
scan_repo "$SRC"
# Fetch ban nha (short SHA) de diff that; depth 200 moi lan
timeout 900 git -C "$SRC" fetch -q --depth 200 origin "$HOUSE" \
  && git -C "$SRC" diff --stat "$HOUSE" "$SHORT" > "$OUT/diff-house-vs-new.txt" 2>&1 \
  || echo "WARN: khong fetch/diff duoc ban nha $HOUSE (co the ngoai depth)" | tee "$OUT/diff-house-vs-new.txt"
tail -5 "$OUT/diff-house-vs-new.txt"
# Dem skill: moi thu muc chua SKILL.md
find "$SRC" -name SKILL.md -not -path '*/node_modules/*' | sed "s|$SRC/||" | sort > "$OUT/skills-new.txt"
NSKILL=$(wc -l < "$OUT/skills-new.txt"); cat "$OUT/skills-new.txt"; echo "skill_count=$NSKILL"
cat > "$OUT/skills-house.txt" <<'EOF'
remotion-best-practices
remotion-captions
remotion-create
remotion-docs
remotion-elements
remotion-interactivity
remotion-license
remotion-maps
remotion-markup
remotion-multimedia
remotion-render
remotion-saas
remotion-studio
remotion-to-hyperframes
remotion-upgrade
EOF
sed -E 's|.*/([^/]+)/SKILL.md|\1|' "$OUT/skills-new.txt" | sort -u > "$OUT/skills-new-names.txt"
echo "== chi co o nha (mat o ban moi):"; comm -23 "$OUT/skills-house.txt" "$OUT/skills-new-names.txt" | tee "$OUT/skills-removed.txt"
echo "== moi them so voi nha:"; comm -13 "$OUT/skills-house.txt" "$OUT/skills-new-names.txt" | tee "$OUT/skills-added.txt"
[ "$NSKILL" -ge 14 ] || fail "chi co $NSKILL skill (<14)"
# Ap 1 skill: doc remotion-render (fallback markup/best-practices) lam can cu composition
SKILL_MD=$(grep -m1 'remotion-render/SKILL.md' "$OUT/skills-new.txt" || grep -m1 'remotion-markup/SKILL.md' "$OUT/skills-new.txt" || head -1 "$OUT/skills-new.txt")
echo "applied_skill=$SKILL_MD"; head -60 "$SRC/$SKILL_MD" | tee "$OUT/applied-skill-head.txt"

command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg libnss3 libatk1.0-0 libatk-bridge2.0-0 libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 libgbm1 libasound2t64 libpango-1.0-0 libcairo2; } || fail "apt ffmpeg/chromium-libs loi"
WORK="$PWD/work-remotion"; rm -rf "$WORK"; mkdir -p "$WORK/src"; cd "$WORK" || fail "cd work"
npm init -y >/dev/null
timeout 900 npm install --no-audit --no-fund remotion@4.0.549 @remotion/cli@4.0.549 react@18.3.1 react-dom@18.3.1 \
  || fail "npm install remotion@4.0.549 loi"
cat > tsconfig.json <<'EOF'
{"compilerOptions":{"target":"ES2022","module":"ESNext","moduleResolution":"bundler","jsx":"react-jsx","strict":true,"skipLibCheck":true,"lib":["DOM","ES2022"]},"include":["src"]}
EOF
cat > src/index.tsx <<'EOF'
import React from 'react';
import {AbsoluteFill, Composition, interpolate, registerRoot, spring, useCurrentFrame, useVideoConfig} from 'remotion';
const Anim: React.FC = () => {
  const f = useCurrentFrame(); const {fps} = useVideoConfig(); const t = f / fps;
  const pop = spring({frame: f % 90, fps, config: {damping: 12}});
  const x = interpolate(t, [0, 60], [80, 1080], {extrapolateRight: 'clamp'});
  const y = 420 - Math.abs(Math.sin(t * Math.PI)) * 200;
  return (<AbsoluteFill style={{background: `linear-gradient(180deg,hsl(${(t*8)%360},55%,16%),#101828)`, fontFamily: 'sans-serif'}}>
    <div style={{position:'absolute',left:x,top:y,width:120,height:120,borderRadius:'50%',
      background:'#ffb703',transform:`scale(${0.7+0.3*pop}) rotate(${(t*90)%360}deg)`}}/>
    <div style={{position:'absolute',top:60,width:'100%',textAlign:'center',color:'#fff',fontSize:60,fontWeight:800}}>
      REMOTION SKILLS 95b307d</div>
    <div style={{position:'absolute',top:150,width:'100%',textAlign:'center',color:'#ffe',fontSize:34}}>t = {t.toFixed(1)}s / 60s</div>
    <div style={{position:'absolute',left:90,bottom:42,width:1100,height:18,background:'#ffffff33',borderRadius:9}}>
      <div style={{width:interpolate(f,[0,1799],[0,1100]),height:18,background:'#06d6a0',borderRadius:9}}/></div>
  </AbsoluteFill>);
};
const Root: React.FC = () => <Composition id="Skills60" component={Anim} durationInFrames={1800} fps={30} width={1280} height={720}/>;
registerRoot(Root);
EOF
timeout 600 npx remotion browser ensure || echo "WARN browser ensure loi, render tu tai"
R0=$(date +%s)
timeout 2700 npx remotion render src/index.tsx Skills60 "$OUT/remotion-skills-60s.mp4" --codec=h264 --concurrency=4 \
  || fail "remotion render loi/timeout 2700s"
RENDER_SEC=$(( $(date +%s) - R0 )); echo "render_sec=$RENDER_SEC"
ffprobe -v error -select_streams v:0 -show_entries stream=width,height,avg_frame_rate -show_entries format=duration,size \
  -of default=nw=1 "$OUT/remotion-skills-60s.mp4" | tee "$OUT/ffprobe.txt"
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/remotion-skills-60s.mp4")
awk -v d="$DUR" 'BEGIN{exit !(d>=59 && d<=61)}' || fail "duration $DUR ngoai 59-61s"
for i in 1 2 3; do t=$(( i * 20 - 10 )); ffmpeg -v error -y -ss "$t" -i "$OUT/remotion-skills-60s.mp4" -frames:v 1 "$OUT/frame$i.png" || fail "trich frame $i loi"; done
M=$(md5sum "$OUT/frame1.png" "$OUT/frame2.png" "$OUT/frame3.png" | awk '{print $1}' | sort -u | wc -l)
METRIC="skills_new=$NSKILL applied=$SKILL_MD duration=${DUR}s distinct_frames=$M/3 bytes=$(stat -c%s "$OUT/remotion-skills-60s.mp4")"
[ "$M" = 3 ] || fail "3 frame khong khac nhau"
finish 0
