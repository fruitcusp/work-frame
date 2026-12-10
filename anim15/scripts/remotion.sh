#!/usr/bin/env bash
# Test that (GitHub Actions ubuntu-latest): Remotion 4.0.549 render hoat hinh 60s 1280x720 30fps.
# License rieng Remotion: free cho ca nhan / cong ty <=3 nhan vien (ngoai pham vi phai mua license).
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${ANIM15_LOGGED:-}" ]; then ANIM15_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="remotion-dev/remotion"; COMMIT="de61676 (tag v4.0.549)"; ERR=""; METRIC=""; RENDER_SEC=""
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nrender_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$COMMIT" "$st" "$(( $(date +%s) - T0 ))" "${RENDER_SEC:-na}" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
probe() { ffprobe -v error -select_streams v:0 -show_entries stream=width,height,avg_frame_rate,nb_frames -show_entries format=duration -of default=nw=1 "$1"; }
verify() { # $1=file $2=prefix ; PASS criteria: 59-61s, 1280x720, 3 frame khac nhau
  local f=$1 p=$2 info dur w h
  [ -s "$f" ] || fail "khong co file $f"
  info=$(probe "$f"); echo "$info" | tee "$OUT/ffprobe.txt"
  dur=$(echo "$info" | sed -n 's/duration=//p'); w=$(echo "$info" | sed -n 's/width=//p'); h=$(echo "$info" | sed -n 's/height=//p')
  METRIC="duration=${dur}s ${w}x${h} bytes=$(stat -c%s "$f")"
  awk -v d="$dur" 'BEGIN{exit !(d>=59 && d<=61)}' || fail "duration $dur ngoai 59-61s"
  [ "$w" = 1280 ] && [ "$h" = 720 ] || fail "size ${w}x${h} != 1280x720"
  local i t; for i in 1 2 3; do t=$(( i * 20 - 10 ))
    ffmpeg -v error -y -ss "$t" -i "$f" -frames:v 1 "$OUT/${p}-frame${i}.png" || fail "trich frame $i loi"; done
  local m; m=$(md5sum "$OUT/${p}-frame1.png" "$OUT/${p}-frame2.png" "$OUT/${p}-frame3.png" | awk '{print $1}' | sort -u | wc -l)
  METRIC="$METRIC distinct_frames=$m/3"; [ "$m" = 3 ] || fail "3 frame khong khac nhau (tinh?)"
}
echo "== remotion $COMMIT node=$(node -v) npm=$(npm -v)"
if ! command -v ffmpeg >/dev/null; then
  timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg libnss3 libatk1.0-0 libatk-bridge2.0-0 libcups2 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 libgbm1 libasound2t64 libpango-1.0-0 libcairo2 || fail "apt ffmpeg/chromium-libs loi"
fi
WORK="$PWD/work-remotion"; rm -rf "$WORK"; mkdir -p "$WORK/src"; cd "$WORK" || fail "cd work"
npm init -y >/dev/null
timeout 900 npm install --no-audit --no-fund remotion@4.0.549 @remotion/cli@4.0.549 react@18.3.1 react-dom@18.3.1 || fail "npm install remotion@4.0.549 loi"
cat > tsconfig.json <<'EOF'
{"compilerOptions":{"target":"ES2022","module":"ESNext","moduleResolution":"bundler","jsx":"react-jsx","strict":true,"skipLibCheck":true,"lib":["DOM","ES2022"]},"include":["src"]}
EOF
cat > src/index.tsx <<'EOF'
import React from 'react';
import {AbsoluteFill, Composition, interpolate, registerRoot, useCurrentFrame} from 'remotion';
const Anim: React.FC = () => {
  const f = useCurrentFrame(); const t = f / 30;
  const x = 140 + (1000 * (0.5 - 0.5 * Math.cos(t * Math.PI / 6)));       // nhan vat di ngang qua lai
  const y = 470 - Math.abs(Math.sin(t * Math.PI * 1.5)) * 190;           // nhay lien tuc
  const rot = (t * 90) % 360, hue = (t * 12) % 360;
  const stars = Array.from({length: 60}, (_, i) => ({x: (i * 173) % 1280, y: (i * 97) % 560, s: 2 + (i % 4)}));
  return (<AbsoluteFill style={{background: `linear-gradient(180deg,hsl(${220 + hue / 4},60%,14%),hsl(${hue},55%,26%))`, fontFamily: 'sans-serif'}}>
    {stars.map((s, i) => <div key={i} style={{position:'absolute',left:s.x,top:(s.y + t * 18) % 620,width:s.s,height:s.s,borderRadius:'50%',background:'#fff',opacity:.75}}/>)}
    <div style={{position:'absolute',left:0,right:0,bottom:0,height:110,background:'#17301f'}}/>
    <div style={{position:'absolute',left:x,top:y,width:110,height:110,borderRadius:'50%',background:'#ffb703',border:'8px solid #fff3'}}>
      <div style={{position:'absolute',left:26,top:34,width:16,height:22,borderRadius:'50%',background:'#222'}}/>
      <div style={{position:'absolute',left:64,top:34,width:16,height:22,borderRadius:'50%',background:'#222'}}/>
      <div style={{position:'absolute',left:34,top:66,width:42,height:20,borderBottom:'7px solid #222',borderRadius:'50%'}}/>
    </div>
    <div style={{position:'absolute',left:1080,top:120,width:90,height:90,background:'#ef476f',transform:`rotate(${rot}deg)`}}/>
    <div style={{position:'absolute',top:56,width:'100%',textAlign:'center',color:'#fff',fontSize:64,fontWeight:800}}>REMOTION 60s</div>
    <div style={{position:'absolute',top:140,width:'100%',textAlign:'center',color:'#ffe',fontSize:34}}>t = {t.toFixed(1)}s / 60s</div>
    <div style={{position:'absolute',left:90,bottom:42,width:1100,height:18,background:'#ffffff33',borderRadius:9}}>
      <div style={{width:interpolate(f,[0,1799],[0,1100]),height:18,background:'#06d6a0',borderRadius:9}}/></div>
  </AbsoluteFill>);
};
const Root: React.FC = () => <Composition id="Anim60" component={Anim} durationInFrames={1800} fps={30} width={1280} height={720}/>;
registerRoot(Root);
EOF
timeout 600 npx remotion browser ensure || echo "WARN: browser ensure loi, render se tu tai browser"
R0=$(date +%s)
timeout 2700 npx remotion render src/index.tsx Anim60 "$OUT/remotion-60s.mp4" --codec=h264 --concurrency=4 || fail "remotion render loi/timeout 2700s"
RENDER_SEC=$(( $(date +%s) - R0 )); echo "render_sec=$RENDER_SEC"
verify "$OUT/remotion-60s.mp4" remotion
finish 0
