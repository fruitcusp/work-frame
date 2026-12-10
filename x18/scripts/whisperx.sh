#!/usr/bin/env bash
# X18 test that (GitHub Actions ubuntu-latest, CPU): m-bain/whisperX
# Pin: tag v3.8.6 = 3ccc17b8de34f305300f8a3fd3c9f76ba820c0d0. License: BSD-2-Clause.
# requires-python >=3.10,<3.14; torch~=2.8, faster-whisper, pyannote-audio (diarize can
#   HF token -> KHONG dung diarize). Model tiny tai tu HF khong key. Alignment wav2vec2
#   cung tai HF khong key; loi thi fallback --no_align va ghi ro.
# Run1 FAIL: transformers ban moi import torchvision (ban PyPI/CUDA, lech torch CPU
#   2.8.0+cpu -> "operator torchvision::nms does not exist") lam Wav2Vec2ForCTC
#   ModuleNotFoundError, chet ca --no_align (CLI import alignment ngay tu dau).
#   Fix: cai TRIO CPU torch+torchaudio+torchvision khop nhau truoc -> whisperx ->
#   pin transformers~=4.48.0 -> kiem import Wav2Vec2ForCTC truoc transcribe.
# Audio: giong tong hop espeak-ng, transcript chuan biet truoc -> do WER + gio CPU.
# Gioi han CPU: tiny/int8 nhanh nhung WER cao hon small/medium; espeak robot lam WER xau them.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${X18_LOGGED:-}" ]; then X18_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="m-bain/whisperX"; SHA="3ccc17b8de34f305300f8a3fd3c9f76ba820c0d0"; SHORT="3ccc17b"
ERR=""; METRIC=""; RENDER_SEC="na"
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\ntranscribe_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$SHORT (tag v3.8.6)" "$st" "$(( $(date +%s) - T0 ))" "$RENDER_SEC" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
clone_pin() { rm -rf "$2"; mkdir -p "$2"; git -C "$2" init -q
  git -C "$2" remote add origin "https://github.com/$1.git"
  timeout 900 git -C "$2" fetch -q --depth 200 origin "$SHA" || return 1
  git -C "$2" checkout -q "$SHORT" || return 1
  echo "clone $1 head=$(git -C "$2" rev-parse HEAD)"; }
scan_repo() { { echo "files=$(git -C "$1" ls-files | wc -l)"; du -sh "$1"
  git -C "$1" ls-files | grep -iE '(^|/)(license|licence|copying)' | head
  for pat in 'postinstall' 'curl[^|]*\| *(ba)?sh' 'telemetry|posthog|sentry|analytics' 'hf_token|huggingface.*token|use_auth_token'; do
    echo "== grep $pat"; git -C "$1" grep -I -i -l -E "$pat" -- . 2>/dev/null | head -15; done
  } > "$OUT/scan.txt" 2>&1; head -60 "$OUT/scan.txt"; }

echo "== whisperX v3.8.6 $SHORT python=$(python3 --version) nproc=$(nproc)"
timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg espeak-ng || fail "apt ffmpeg/espeak-ng loi"
SRC="$PWD/src-whisperx"; clone_pin "$REPO" "$SRC" || fail "clone/fetch depth200 loi"
scan_repo "$SRC"; head -3 "$SRC/LICENSE"
PYBIN=""; for c in python3.12 python3.11 python3.10 python3; do command -v "$c" >/dev/null && { PYBIN="$c"; break; }; done
"$PYBIN" -c 'import sys; sys.exit(0 if (3,10) <= sys.version_info < (3,14) else 1)' \
  || fail "python $("$PYBIN" --version) ngoai >=3.10,<3.14 cua whisperx 3.8.6"
echo "venv_python=$PYBIN $("$PYBIN" --version)"
"$PYBIN" -m venv "$PWD/venv" || fail "tao venv loi"
# shellcheck disable=SC1091
. "$PWD/venv/bin/activate"
timeout 300 pip install -q --upgrade pip || fail "pip upgrade loi"
echo "== pyproject deps (repo ghim)"; grep -iE 'torch|transformers|pyannote|faster-whisper' "$SRC/pyproject.toml" || true
I0=$(date +%s)
# 1) Trio CPU khop nhau TRUOC (torch 2.8 <-> torchvision 0.23): thieu torchvision o
#    buoc nay thi pip whisperx keo torchvision PyPI/CUDA lech torch+cpu -> nms loi (run1).
timeout 1800 pip install -q --timeout 120 --retries 5 \
  "torch~=2.8.0" "torchaudio~=2.8.0" "torchvision~=0.23.0" \
  --index-url https://download.pytorch.org/whl/cpu \
  || fail "pip torch/torchaudio/torchvision CPU loi/timeout"
# 2) whisperx==3.8.6 (torch/torchvision da thoa pin ~=2.8/0.23 nen khong bi thay ban CUDA)
timeout 1800 pip install -q --timeout 120 --retries 5 "whisperx==3.8.6" \
  || fail "pip whisperx==3.8.6 loi/timeout"
# 3) Pin transformers ban tuong thich whisperx 3.8.6 (ban moi lech -> Wav2Vec2ForCTC loi)
timeout 900 pip install -q --timeout 120 --retries 5 "transformers~=4.48.0" \
  || fail "pip pin transformers~=4.48.0 loi/timeout"
echo "install_sec=$(( $(date +%s) - I0 ))"
pip list 2>/dev/null | grep -iE '^(torch|torchaudio|torchvision|transformers|whisperx|pyannote|faster-whisper) ' || true
pip check || echo "WARN: pip check co xung dot metadata (van kiem import that o duoi)"
# Kiem import TRUOC transcribe: loi o day thi --no_align cung chet, dung som cho ro.
python3 - <<'PY' || fail "import Wav2Vec2ForCTC/whisperx loi sau khi pin transformers~=4.48 + torchvision CPU"
import torch, torchvision, transformers, whisperx
from transformers import Wav2Vec2ForCTC, Wav2Vec2Processor
print("torch", torch.__version__, "cuda", torch.cuda.is_available(),
      "| torchvision", torchvision.__version__,
      "| transformers", transformers.__version__,
      "| Wav2Vec2ForCTC OK")
PY

# --- Audio giong tong hop + transcript chuan ---
cat > "$OUT/reference.txt" <<'EOF'
The quick brown fox jumps over the lazy dog near the river bank. Every morning the farmers walk to the market and sell fresh vegetables, eggs, and warm bread to their neighbours. Learning a new language takes patience, daily practice, and a good teacher who explains things clearly. The old lighthouse stands on the hill above the harbour and guides the fishing boats safely home at night.
EOF
timeout 300 espeak-ng -v en -s 145 -w "$OUT/speech.wav" -f "$OUT/reference.txt" || fail "espeak-ng tao audio loi"
ffprobe -v error -show_entries format=duration,size -of default=nw=1 "$OUT/speech.wav" | tee "$OUT/ffprobe.txt"
ADUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$OUT/speech.wav")

R0=$(date +%s); ALIGN="yes"
timeout 2700 whisperx "$OUT/speech.wav" --model tiny --device cpu --compute_type int8 \
  --language en --batch_size 4 --output_dir "$OUT" --output_format all \
  || { echo "WARN: whisperx co align loi, thu --no_align"; ALIGN="no(fallback)"
       timeout 2700 whisperx "$OUT/speech.wav" --model tiny --device cpu --compute_type int8 \
         --language en --batch_size 4 --no_align --output_dir "$OUT" --output_format all \
         || fail "whisperx transcribe loi ca 2 duong"; }
RENDER_SEC=$(( $(date +%s) - R0 )); echo "transcribe_sec=$RENDER_SEC align=$ALIGN"
ls -la "$OUT"
[ -s "$OUT/speech.txt" ] || fail "khong co speech.txt"
cat "$OUT/speech.txt"
WER=$(python3 - "$OUT/reference.txt" "$OUT/speech.txt" <<'PY'
import re, sys
def words(p): return re.findall(r"[a-z0-9']+", open(p).read().lower())
ref, hyp = words(sys.argv[1]), words(sys.argv[2])
d = [[0]*(len(hyp)+1) for _ in range(len(ref)+1)]
for i in range(len(ref)+1): d[i][0] = i
for j in range(len(hyp)+1): d[0][j] = j
for i in range(1, len(ref)+1):
    for j in range(1, len(hyp)+1):
        d[i][j] = min(d[i-1][j]+1, d[i][j-1]+1, d[i-1][j-1]+(ref[i-1] != hyp[j-1]))
print(f"{d[-1][-1]/max(len(ref),1):.3f} ref_words={len(ref)} hyp_words={len(hyp)}")
PY
)
echo "WER=$WER"
WERNUM=$(echo "$WER" | awk '{print $1}')
METRIC="audio=${ADUR}s model=tiny cpu/int8 align=$ALIGN WER=$WER rtf=$(awk -v a="$ADUR" -v s="$RENDER_SEC" 'BEGIN{printf "%.2f", s/a}')"
awk -v w="$WERNUM" 'BEGIN{exit !(w<0.60)}' || fail "WER $WERNUM >= 0.60 (tiny+espeak qua xau)"
finish 0
