#!/usr/bin/env bash
# Test that tren GitHub Actions ubuntu-latest: xinntao/Real-ESRGAN @ a4abfb2 v0.3.0 (BSD-3)
# Python 3.10 (uv neu python he thong khac), weights chinh chu x4plus + anime_6B,
# anh test 256px tu tao, inference --fp32 CPU, kiem output x4 = 1024px.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s); REPO="xinntao/Real-ESRGAN"; COMMIT="a4abfb2"
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS=FAIL; METRIC=""; ERR=""
finish() {
  local secs=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "result=$STATUS";
    echo "seconds=$secs"; echo "metric=$METRIC"; echo "error=$ERR";
  } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = PASS ] && exit 0 || exit 1
}
trap finish EXIT
echo "== $REPO@$COMMIT system python=$(python3 -V 2>&1) =="

timeout 300 git clone --depth 1 "https://github.com/$REPO.git" src || { ERR="clone fail"; exit 1; }
cd src || exit 1
timeout 300 git fetch --depth 200 origin && git checkout -q "$COMMIT" || { ERR="checkout $COMMIT fail"; exit 1; }
echo "HEAD=$(git rev-parse HEAD)"; echo "-- requirements.txt --"; cat requirements.txt

# Python 3.10: dung san neu dung, khong thi uv cai ban 3.10 (chi tren runner)
PYBIN=""
if python3 -c 'import sys; exit(0 if sys.version_info[:2]==(3,10) else 1)'; then
  python3 -m venv /tmp/venv310 && PYBIN=/tmp/venv310/bin/python
else
  timeout 300 python3 -m pip install -q uv || { ERR="pip uv fail"; exit 1; }
  timeout 600 python3 -m uv python install 3.10 || { ERR="uv python 3.10 fail"; exit 1; }
  # --seed: nap san pip/setuptools/wheel vao venv (uv venv mac dinh KHONG co pip,
  # log run2 chet o "$PYBIN -m pip" -> No module named pip).
  timeout 300 python3 -m uv venv --seed --python 3.10 /tmp/venv310 || { ERR="uv venv fail"; exit 1; }
  PYBIN=/tmp/venv310/bin/python
fi
"$PYBIN" -V
# Dam bao pip ton tai trong venv truoc moi pip install ben duoi; thieu thi sua
# bang uv pip (duong uv) hoac ensurepip (duong venv thuong), khong nuot loi.
if ! "$PYBIN" -m pip --version; then
  echo "WARN venv thieu pip -> cai pip vao venv"
  timeout 300 python3 -m uv pip install --python "$PYBIN" pip setuptools wheel \
    || timeout 300 "$PYBIN" -m ensurepip --upgrade \
    || { ERR="khong cai duoc pip vao venv"; exit 1; }
fi
"$PYBIN" -m pip --version || { ERR="venv van khong co pip"; exit 1; }
timeout 300 "$PYBIN" -m pip install -q --upgrade pip setuptools wheel \
  || { ERR="upgrade pip/setuptools/wheel fail"; exit 1; }

# Torch CPU truoc (tranh wheel CUDA nang tu PyPI), pin tuong thich basicsr cu:
# torchvision 0.16 con transforms.functional_tensor ma basicsr 1.4.2 can.
timeout 900 "$PYBIN" -m pip install "torch==2.1.2+cpu" "torchvision==0.16.2+cpu" \
  --index-url https://download.pytorch.org/whl/cpu || { ERR="torch cpu install fail/timeout"; exit 1; }

# Thu requirements goc cua repo truoc, ghi loi that neu fail
if ! timeout 900 "$PYBIN" -m pip install -r requirements.txt; then
  echo "WARN requirements goc FAIL (deps cu) -> thu pin tuong thich, bo facexlib/gfpgan (chi can --face_enhance)"
  timeout 900 "$PYBIN" -m pip install "basicsr==1.4.2" "numpy==1.26.4" "opencv-python-headless" \
    "Pillow" "tqdm" "pyyaml" "requests" || { ERR="pin tuong thich cung fail"; exit 1; }
fi
# basicsr co the keo numpy moi gay vo -> ghim lai
"$PYBIN" -m pip install -q "numpy==1.26.4" || true
timeout 300 "$PYBIN" -m pip install -e . --no-build-isolation || timeout 300 "$PYBIN" setup.py develop \
  || echo "WARN setup develop loi, thu chay inference truc tiep tu source (PYTHONPATH=.)"
export PYTHONPATH="$PWD:${PYTHONPATH:-}"

# Weights chinh chu tu GitHub releases cua repo
mkdir -p weights
timeout 600 curl -fL -o weights/RealESRGAN_x4plus.pth \
  https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth \
  || { ERR="tai weights x4plus fail"; exit 1; }
timeout 600 curl -fL -o weights/RealESRGAN_x4plus_anime_6B.pth \
  https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.2.4/RealESRGAN_x4plus_anime_6B.pth \
  || { ERR="tai weights anime_6B fail"; exit 1; }
ls -lh weights/; sha256sum weights/*.pth

# Anh test 256x256 tu tao (gradient + hinh + chu)
"$PYBIN" - "$OUT/input.png" <<'PY'
import sys
from PIL import Image, ImageDraw
im = Image.new("RGB", (256, 256))
px = im.load()
for y in range(256):
    for x in range(256):
        px[x, y] = (x, y, (x + y) // 2)
d = ImageDraw.Draw(im)
d.ellipse([30, 30, 130, 130], fill=(255, 220, 0), outline=(0, 0, 0), width=3)
d.rectangle([140, 140, 230, 220], fill=(20, 160, 255), outline=(255, 255, 255), width=3)
d.text((20, 225), "Real-ESRGAN 256px test", fill=(255, 255, 255))
im.save(sys.argv[1]); print("input", im.size)
PY

run_model() {  # $1=model $2=outdir
  local start; start=$(date +%s)
  timeout 900 "$PYBIN" inference_realesrgan.py -n "$1" -i "$OUT/input.png" -o "$2" --fp32 --suffix out \
    || return 1
  echo "$1 inference_seconds=$(( $(date +%s) - start ))"
}
mkdir -p "$OUT/x4plus" "$OUT/anime"
run_model RealESRGAN_x4plus "$OUT/x4plus" || { ERR="inference x4plus fail/timeout"; exit 1; }
run_model RealESRGAN_x4plus_anime_6B "$OUT/anime" || { ERR="inference anime_6B fail/timeout"; exit 1; }
ls -lh "$OUT/x4plus" "$OUT/anime"
cp "$(find "$OUT/x4plus" -name '*.png' | head -1)" "$OUT/output.png"
cp "$(find "$OUT/anime" -name '*.png' | head -1)" "$OUT/output_anime.png"

"$PYBIN" - "$OUT" <<'PY' || { ERR="verify x4 fail"; exit 1; }
import os, sys
from PIL import Image
out = sys.argv[1]
for f in ("input.png", "output.png", "output_anime.png"):
    im = Image.open(os.path.join(out, f)); print(f, im.size, os.path.getsize(os.path.join(out, f)))
assert Image.open(os.path.join(out, "input.png")).size == (256, 256)
assert Image.open(os.path.join(out, "output.png")).size == (1024, 1024)
assert Image.open(os.path.join(out, "output_anime.png")).size == (1024, 1024)
PY
METRIC="input=256x256 output=1024x1024 output_anime=1024x1024 python=$("$PYBIN" -V 2>&1) fp32_cpu=1"
STATUS=PASS
