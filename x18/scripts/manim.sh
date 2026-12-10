#!/usr/bin/env bash
# X18 test that: ManimCommunity/manim @637c86f (HEAD 11/12/2026, pyproject 0.22.1, MIT)
# GitHub Actions ubuntu-latest. Render hoat hinh toan 60s (tong run_time+wait = 60s,
# ghi ro tung canh duoi day, KHONG loop ngan), do gio render + ffprobe + frame-diff.
set -u
OUT=$PWD/out; mkdir -p "$OUT"
exec > >(tee -a "$OUT/log.txt") 2>&1
REPO="ManimCommunity/manim"; COMMIT="637c86f"; LICENSE="MIT"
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
echo "== $REPO@$COMMIT $(date -u +%FT%TZ) =="; uname -a; python3 --version

# --- clone ghim commit: fetch --depth 200 + checkout short-SHA ---
rm -rf work; mkdir -p work/repo; cd work/repo || fail cd
git init -q . && git remote add origin "https://github.com/$REPO.git" || fail git_init
# fetch retry + sau dan: HEAD tien qua 200 commit thi checkout short-SHA hut
ok=0; for d in 200 1000 0; do
  if [ "$d" = 0 ]; then timeout 900 git fetch -q --unshallow origin 2>/dev/null || timeout 900 git fetch -q origin
  else timeout 300 git fetch -q --depth "$d" origin; fi \
    && timeout 60 git checkout -q "$COMMIT" && { ok=1; break; }
  echo "WARN: fetch/checkout depth=$d chua duoc, thu sau hon"; sleep 5
done; [ "$ok" = 1 ] || fail "checkout_$COMMIT"
echo "checked out: $(git rev-parse HEAD)"
cd ../.. || fail cd_back

# --- system deps: cairo/pango (manimpango/pycairo build) + ffmpeg + venv/font;
#     KHONG LaTeX (dung Text/Pango). apt retry 3 lan (run1 chet vi apt tam thoi),
#     lock-timeout cho dpkg ban, noninteractive tranh treo prompt. ---
export DEBIAN_FRONTEND=noninteractive
apt_retry() { local n=1; while [ "$n" -le 3 ]; do
    timeout 600 sudo -E apt-get -o DPkg::Lock::Timeout=300 "$@" && return 0
    echo "WARN: apt-get $1 lan $n loi, thu lai sau 15s"; sleep 15; n=$((n+1)); done; return 1; }
apt_retry update -qq || fail apt_update
apt_retry install -y -qq ffmpeg libcairo2-dev libpango1.0-dev pkg-config \
  python3-venv python3-dev build-essential fonts-dejavu-core || fail apt_install
command -v ffmpeg ffprobe pkg-config > /dev/null || fail no_ffmpeg_pkgconfig
pkg-config --modversion cairo pangocairo || fail cairo_pango_pkgconfig

# --- cai tu repo da ghim (khong PyPI) vao venv co lap; pip co timeout+retries ---
timeout 120 python3 -m venv work/venv || fail venv
timeout 300 work/venv/bin/pip install -q --disable-pip-version-check --timeout 120 --retries 5 \
  --upgrade pip || fail pip_upgrade
timeout 1200 work/venv/bin/pip install -q --disable-pip-version-check --timeout 120 --retries 5 \
  ./work/repo || fail pip_install
work/venv/bin/python -c "import manim; print('manim', manim.__version__)" || fail import_manim

# --- canh 60s: 6 title + 4 axes + 6 plot sin + 12 dot chay + 8 sin->cos
#     + 6 dien tich tich phan + 12 vong Fourier quay + 6 ket = 60s ---
cat > work/scene.py <<'PY'
import numpy as np
from manim import *

class Math60(Scene):
    def construct(self):
        title = Text("Song sin va tich phan", font_size=44).to_edge(UP)
        self.play(Write(title), run_time=4); self.wait(2)                    # 6
        axes = Axes(x_range=[0, 2 * PI, PI / 2], y_range=[-1.5, 1.5, 0.5],
                    x_length=10, y_length=4.5).shift(DOWN * 0.4)
        self.play(Create(axes), run_time=4)                                  # 10
        sin_c = axes.plot(lambda x: np.sin(x), x_range=[0, 2 * PI], color=BLUE)
        label = Text("y = sin(x)", font_size=32, color=BLUE).next_to(axes, UP).shift(LEFT * 3)
        self.play(Create(sin_c), FadeIn(label), run_time=6)                  # 16
        dot = Dot(color=YELLOW).move_to(sin_c.get_start())
        trail = TracedPath(dot.get_center, stroke_color=YELLOW, stroke_width=3)
        self.add(trail)
        self.play(MoveAlongPath(dot, sin_c), run_time=12, rate_func=linear)  # 28
        cos_c = axes.plot(lambda x: np.cos(x), x_range=[0, 2 * PI], color=RED)
        label2 = Text("y = cos(x)", font_size=32, color=RED).move_to(label)
        self.play(Transform(sin_c, cos_c), Transform(label, label2),
                  dot.animate.move_to(cos_c.get_start()), run_time=8)        # 36
        area = axes.get_area(cos_c, x_range=[0, PI / 2], color=GREEN, opacity=0.5)
        alabel = Text("dien tich = 1", font_size=32, color=GREEN).next_to(axes, DOWN)
        self.play(FadeIn(area), FadeIn(alabel), run_time=6)                 # 42
        self.play(FadeOut(VGroup(axes, sin_c, dot, trail, area, label, alabel)),
                  run_time=2)                                                # 44
        # vong Fourier: 3 vong tron quay lien tuc 10s bang ValueTracker
        tracker = ValueTracker(0)
        def make():
            t = tracker.get_value(); pts = [np.array([0.0, 0.0, 0.0])]
            g = VGroup()
            for i, (r, w) in enumerate([(1.6, 1), (0.8, 3), (0.4, 5)]):
                c = pts[-1]
                g.add(Circle(radius=r, color=[BLUE, TEAL, YELLOW][i],
                             stroke_width=2).move_to(c))
                nxt = c + r * np.array([np.cos(w * t), np.sin(w * t), 0])
                g.add(Line(c, nxt, color=WHITE, stroke_width=2)); pts.append(nxt)
            g.add(Dot(pts[-1], color=RED, radius=0.07))
            return g.shift(DOWN * 0.3)
        fourier = always_redraw(make)
        flabel = Text("Fourier: 3 vong tron", font_size=32).next_to(title, DOWN)
        self.add(fourier)
        self.play(FadeIn(flabel), tracker.animate.set_value(4 * PI),
                  run_time=10, rate_func=linear)                             # 54
        end = Text("Manim 60 giay - xong", font_size=40, color=GREEN)
        self.play(FadeOut(fourier), FadeOut(flabel), FadeOut(title),
                  FadeIn(end), run_time=4); self.wait(2)                     # 60
PY

# --- render that 60s 960x540@24, do gio; don media cu tranh nhat mp4 ton ---
rm -rf "$OUT/media" "$OUT/video.mp4"
R0=$(date +%s)
timeout 1500 work/venv/bin/manim render --format=mp4 --media_dir "$OUT/media" \
  -r 960,540 --fps 24 --verbosity WARNING work/scene.py Math60 || fail render
RENDER_SECS=$(( $(date +%s) - R0 ))
MP4=$(find "$OUT/media" -name 'Math60.mp4' -size +0c | head -1)
[ -n "$MP4" ] && [ -s "$MP4" ] || fail no_mp4
cp "$MP4" "$OUT/video.mp4"; echo "mp4=$MP4 -> $OUT/video.mp4"

# --- kiem chung tai dich: ffprobe duration + frame-diff t=5 vs t=50 ---
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/video.mp4")
[ -n "$DUR" ] || fail ffprobe_duration_rong
ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate \
  -of default=nw=1 "$OUT/video.mp4"
ffmpeg -v error -y -ss 5  -i "$OUT/video.mp4" -frames:v 1 "$OUT/frame_5s.png"  || fail frame5
ffmpeg -v error -y -ss 50 -i "$OUT/video.mp4" -frames:v 1 "$OUT/frame_50s.png" || fail frame50
DIFF=$(ffmpeg -v info -i "$OUT/frame_5s.png" -i "$OUT/frame_50s.png" \
  -filter_complex "blend=all_mode=difference,signalstats,metadata=print" -f null - 2>&1 \
  | grep -o 'lavfi.signalstats.YAVG=[0-9.]*' | tail -1 | cut -d= -f2)
echo "duration=$DUR render_secs=$RENDER_SECS frame_diff_yavg=$DIFF size=$(stat -c%s "$OUT/video.mp4")"
METRIC="duration_s=$DUR render_s=$RENDER_SECS frame_diff_yavg=${DIFF:-na} res=960x540 fps=24 bytes=$(stat -c%s "$OUT/video.mp4")"
awk -v d="$DUR" -v f="${DIFF:-0}" 'BEGIN{exit !(d>=58.5 && d<=61.5 && f>1.0)}' \
  || fail "metric_gate duration=$DUR diff=${DIFF:-na}"
STATUS=PASS; echo "PASS manim 60s"
