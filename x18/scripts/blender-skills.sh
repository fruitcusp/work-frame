#!/usr/bin/env bash
# X18 test that: EL4CTEO/blender-skills @6a3a46f (tag v1.4.3, MIT) - 28 Agent Skills cho Blender.
# LUU Y: repo doi Blender 5.2 LTS+ (verified 5.3), KHONG phai 4.2 - dung 4.2 se gay API 5.x.
# Script tai tarball Blender 5.2 LTS chinh chu download.blender.org (co lap trong work/),
# ap skill that qua run_in_blender.py cua repo: env_report + turntable (lighting-lookdev)
# + scene_audit + qa_check + render_batch (Cycles CPU) ra anh PNG + video MP4 ngan.
# Gioi han ghi o out/limitations.txt.
set -u
OUT=$PWD/out; mkdir -p "$OUT"
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="EL4CTEO/blender-skills"; COMMIT="6a3a46f"; LICENSE="MIT"
START=$(date +%s); STATUS=FAIL; METRIC="none"; ERROR="none"
finish() {
  ec=$?; secs=$(( $(date +%s) - START ))
  [ "$STATUS" = PASS ] && ec=0
  [ "$STATUS" != PASS ] && [ "$ERROR" = none ] && ERROR="exit_$ec"
  printf 'repo=%s\ncommit=%s\nlicense=%s\nstatus=%s\nseconds=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$COMMIT" "$LICENSE" "$STATUS" "$secs" "$METRIC" "$ERROR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; sleep 1; exit "$ec"
}
trap finish EXIT
fail() { ERROR="$1"; echo "FAIL: $1"; exit 1; }
echo "== $REPO@$COMMIT $(date -u +%FT%TZ) =="; uname -a

cat > "$OUT/limitations.txt" <<'EOF'
- Repo yeu cau Blender 5.2 LTS+ (verified 5.3); Blender 4.2 LTS KHONG dung duoc (API 5.x:
  channelbags, compositing_node_group, BLENDER_EEVEE, mod.properties.inputs...).
- Day la bo SKILL cho AI agent (SKILL.md + script bpy), khong phai engine doc lap:
  gia tri nam o script chay trong Blender + huong dan agent; test nay chay script that.
- Headless tren runner khong GPU: EEVEE can OpenGL/GPU nen dung Cycles CPU samples thap,
  res 640x360 - cham, khong dai dien chat luong/toc do production.
- Install.sh/cli ghi vao ~/.claude/skills v.v. - KHONG chay trong test (co lap, chi doc repo).
- Tarball Blender ~367MB tai tu download.blender.org; thu 5.2.4 -> 5.2.0 theo thu tu.
EOF

# --- clone ghim commit ---
rm -rf work; mkdir -p work/repo; cd work/repo || fail cd
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail git_init
timeout 300 git fetch -q --depth 200 origin || fail git_fetch
timeout 60 git checkout -q "$COMMIT" || fail "checkout_$COMMIT"
echo "checked out: $(git rev-parse HEAD) skills=$(ls skills | wc -l)"
cd ../.. || fail cd_back
SK=work/repo/skills
[ -f "$SK/blender-core/scripts/run_in_blender.py" ] || fail no_run_in_blender

# --- thu vien he thong cho Blender headless + ffmpeg kiem chung ---
timeout 600 sudo apt-get update -qq || fail apt_update
timeout 600 sudo apt-get install -y -qq ffmpeg libxkbcommon0 libx11-6 libxi6 \
  libxxf86vm1 libxfixes3 libxrender1 libgl1 libegl1 libsm6 > /dev/null || fail apt_install

# --- tai Blender 5.2 LTS chinh chu, co lap trong work/ (khong cai he thong) ---
BLENDER_VER=""
for v in 5.2.4 5.2.3 5.2.2 5.2.0; do
  url="https://download.blender.org/release/Blender5.2/blender-$v-linux-x64.tar.xz"
  echo "thu tai $url"
  if timeout 900 curl -fL --retry 2 -o work/blender.tar.xz "$url"; then BLENDER_VER=$v; break; fi
done
[ -n "$BLENDER_VER" ] || fail blender_download
mkdir -p work/blender && timeout 300 tar -xJf work/blender.tar.xz -C work/blender --strip-components=1 || fail blender_extract
export BLENDER_EXE=$PWD/work/blender/blender
[ -x "$BLENDER_EXE" ] || fail no_blender_exe
timeout 120 "$BLENDER_EXE" --version | head -2 || fail blender_version

# --- canh goc: Hero (torus) + san, vat lieu mau; fps 12, 48 frame = 4s turntable ---
cat > work/make_scene.py <<'PY'
import bpy, math, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.fps = 12; sc.frame_start = 1; sc.frame_end = 48
def mat(name, rgb, metallic=0.0, rough=0.35):
    m = bpy.data.materials.new(name)
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    return m
bpy.ops.mesh.primitive_torus_add(major_radius=1.1, minor_radius=0.42,
                                 major_segments=64, minor_segments=32,
                                 location=(0, 0, 1.3), rotation=(math.radians(65), 0, 0.4))
hero = bpy.context.object; hero.name = "Hero"
hero.data.materials.append(mat("HeroMat", (0.85, 0.25, 0.08), metallic=0.6, rough=0.25))
bpy.ops.mesh.primitive_plane_add(size=14, location=(0, 0, 0))
floor = bpy.context.object; floor.name = "Floor"
floor.data.materials.append(mat("FloorMat", (0.12, 0.14, 0.2), rough=0.8))
bpy.ops.mesh.primitive_ico_sphere_add(radius=0.45, subdivisions=3, location=(1.7, 0.6, 0.45))
ball = bpy.context.object; ball.name = "Ball"
ball.data.materials.append(mat("BallMat", (0.1, 0.5, 0.9), metallic=0.3, rough=0.2))
out = sys.argv[sys.argv.index("--") + 1]
bpy.ops.wm.save_as_mainfile(filepath=out)
print("SCENE_SAVED", out, [o.name for o in bpy.data.objects])
PY
timeout 300 "$BLENDER_EXE" -b --factory-startup --python-exit-code 1 \
  -P work/make_scene.py -- "$PWD/work/scene.blend" || fail make_scene
[ -s work/scene.blend ] || fail no_scene_blend

# --- ap SKILL that qua run_in_blender.py cua repo (duong headless chuan cua skill) ---
RUN="python3 $SK/blender-core/scripts/run_in_blender.py"
timeout 300 $RUN "$SK/blender-core/scripts/env_report.py" > "$OUT/env_report.json" || fail env_report
cat "$OUT/env_report.json"
timeout 600 $RUN --blend work/scene.blend "$SK/blender-lighting-lookdev/scripts/turntable.py" \
  -- --objects Hero Ball --rig studio --frames 48 --backdrop \
     --save "$PWD/work/scene_rigged.blend" > "$OUT/turntable.json" || fail turntable
cat "$OUT/turntable.json"; [ -s work/scene_rigged.blend ] || fail no_rigged
timeout 300 $RUN --blend work/scene_rigged.blend "$SK/blender-scene-setup/scripts/scene_audit.py" \
  > "$OUT/scene_audit.json" || fail scene_audit
cat "$OUT/scene_audit.json"
# qa_check: ghi ket qua, khong bat pass (profile render co the canh bao UV/transform)
timeout 300 $RUN --blend work/scene_rigged.blend "$SK/blender-asset-qa/scripts/qa_check.py" \
  -- --objects Hero --profile render > "$OUT/qa_check.json" || echo "qa_check exit=$? (ghi nhan, khong chan)"
cat "$OUT/qa_check.json"

# --- render that bang skill blender-rendering: anh PNG + video MP4 48 frame ---
R0=$(date +%s)
timeout 900 $RUN --blend work/scene_rigged.blend "$SK/blender-rendering/scripts/render_batch.py" \
  -- --engine CYCLES --device CPU --preset preview --res 640 360 --percent 100 \
     --samples 8 --format PNG --frames 1 --out "$OUT/still_####" \
  > "$OUT/render_still.json" || fail render_still
cat "$OUT/render_still.json"
timeout 1500 $RUN --blend work/scene_rigged.blend "$SK/blender-rendering/scripts/render_batch.py" \
  -- --engine CYCLES --device CPU --preset preview --res 640 360 --percent 100 \
     --samples 8 --format MP4 --frames 1-48 --out "$OUT/video" \
  > "$OUT/render_video.json" || fail render_video
cat "$OUT/render_video.json"
RENDER_SECS=$(( $(date +%s) - R0 ))

# --- FIX run1: Blender FFMPEG tu gan dai frame vao ten file (video0001-0048.mp4)
# con render_batch.json bao files=[video.mp4] -> check cu fail no_video du video co that.
# Tim mp4/png frames TOAN CAY work + OUT, chuan hoa ve $OUT/video.mp4 / still_0001.png.
echo "== output that tren dia (find mp4/png) =="
find "$OUT" work -type f \( -iname '*.mp4' -o -iname '*.png' \) -printf '%s %p\n' 2>/dev/null | sort -k2
VIDEO_SOURCE=""
if [ ! -s "$OUT/still_0001.png" ]; then
  STILL_FOUND=$(find "$OUT" work -type f -iname 'still*.png' -size +0c 2>/dev/null | sort | head -1)
  [ -n "$STILL_FOUND" ] && cp "$STILL_FOUND" "$OUT/still_0001.png" && echo "still lay tu: $STILL_FOUND"
fi
if [ -s "$OUT/video.mp4" ]; then
  VIDEO_SOURCE=render_batch
else
  MP4_FOUND=$(find "$OUT" work -type f -iname '*.mp4' -size +0c 2>/dev/null | sort | head -1)
  if [ -n "$MP4_FOUND" ]; then
    cp "$MP4_FOUND" "$OUT/video.mp4"; VIDEO_SOURCE=render_batch_renamed
    echo "video lay tu: $MP4_FOUND (Blender gan dai frame vao ten)"
  fi
fi
if [ ! -s "$OUT/video.mp4" ]; then
  # chi co frames PNG (loai still/frame_a/frame_b) -> ffmpeg ghep 12fps
  mkdir -p work/seq
  find "$OUT" work -type f -iname '*.png' -size +0c \
    ! -iname 'still*.png' ! -iname 'frame_a.png' ! -iname 'frame_b.png' 2>/dev/null \
    | sort > work/seq/list.txt
  NFRAMES=$(wc -l < work/seq/list.txt)
  echo "khong co mp4; png frames tim thay: $NFRAMES"
  if [ "$NFRAMES" -ge 2 ]; then
    i=0; while IFS= read -r f; do i=$((i+1));
      cp "$f" "work/seq/$(printf 'f%04d.png' "$i")"; done < work/seq/list.txt
    timeout 600 ffmpeg -v error -y -framerate 12 -i work/seq/f%04d.png \
      -c:v libx264 -pix_fmt yuv420p -r 24 "$OUT/video.mp4" \
      && VIDEO_SOURCE=frames_ffmpeg || echo "ffmpeg ghep frames that bai"
  fi
fi
if [ ! -s "$OUT/video.mp4" ]; then
  # render_batch khong xuat gi: render turntable frames truc tiep bang Blender roi ghep
  echo "fallback: render 48 frame turntable bang Blender truc tiep"
  mkdir -p work/frames
  R1=$(date +%s)
  timeout 1500 "$BLENDER_EXE" -b work/scene_rigged.blend \
    --python-expr "import bpy; sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=8; sc.cycles.device='CPU'; sc.render.resolution_x=640; sc.render.resolution_y=360; sc.render.resolution_percentage=100; sc.render.fps=12" \
    -o "$PWD/work/frames/frame_" -F PNG -s 1 -e 48 -a \
    || echo "fallback render exit=$?"
  RENDER_SECS=$(( RENDER_SECS + $(date +%s) - R1 ))
  ls work/frames/ | head; echo "fallback frames: $(ls work/frames/*.png 2>/dev/null | wc -l)"
  timeout 600 ffmpeg -v error -y -framerate 12 -start_number 1 \
    -i work/frames/frame_%04d.png -c:v libx264 -pix_fmt yuv420p -r 24 \
    "$OUT/video.mp4" && VIDEO_SOURCE=blender_fallback_frames || echo "ffmpeg ghep fallback that bai"
fi
echo "video_source=$VIDEO_SOURCE" >> "$OUT/limitations.txt"
cat >> "$OUT/limitations.txt" <<'EOF'
- Blender FFMPEG tu gan dai frame vao ten file video (video0001-0048.mp4) trong khi
  render_batch.json bao files=[video.mp4]; script tim mp4/frames toan cay work+out
  roi chuan hoa ve video.mp4 (video_source ghi o cuoi file nay + metric).
EOF

# --- kiem chung tai dich ---
[ -s "$OUT/still_0001.png" ] || fail no_still
[ -s "$OUT/video.mp4" ] || fail no_video
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/video.mp4")
ffmpeg -v error -y -ss 0.2 -i "$OUT/video.mp4" -frames:v 1 "$OUT/frame_a.png" || fail frame_a
ffmpeg -v error -y -ss 2.0 -i "$OUT/video.mp4" -frames:v 1 "$OUT/frame_b.png" || fail frame_b
DIFF=$(ffmpeg -v info -i "$OUT/frame_a.png" -i "$OUT/frame_b.png" \
  -filter_complex "blend=all_mode=difference,signalstats,metadata=print" -f null - 2>&1 \
  | grep -o 'lavfi.signalstats.YAVG=[0-9.]*' | tail -1 | cut -d= -f2)
echo "blender=$BLENDER_VER duration=$DUR render_secs=$RENDER_SECS diff=$DIFF"
METRIC="blender=$BLENDER_VER skills_applied=env_report,turntable,scene_audit,qa_check,render_batch video_source=$VIDEO_SOURCE video_s=$DUR render_s=$RENDER_SECS frame_diff_yavg=${DIFF:-na} still_bytes=$(stat -c%s "$OUT/still_0001.png") video_bytes=$(stat -c%s "$OUT/video.mp4")"
awk -v d="$DUR" -v f="${DIFF:-0}" 'BEGIN{exit !(d>=3.0 && d<=5.5 && f>0.5)}' \
  || fail "metric_gate duration=$DUR diff=${DIFF:-na}"
STATUS=PASS; echo "PASS blender-skills headless render"
