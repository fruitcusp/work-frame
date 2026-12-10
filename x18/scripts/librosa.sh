#!/usr/bin/env bash
# X18 test that (GitHub Actions ubuntu-latest): librosa/librosa
# Pin: tag 0.11.0 = af8c839fb15317fa2712ea66e7a22da6a9267b32 (HEAD luc quet 684ed31 dev)
# License: ISC. Deps nang: numpy/scipy/numba/scikit-learn/soundfile/soxr...
# Test: audio tu tao 60s (click 120 BPM + hop am), phan tich tempo/chroma/mel, PNG + so do.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${X18_LOGGED:-}" ]; then X18_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="librosa/librosa"; SHA="af8c839fb15317fa2712ea66e7a22da6a9267b32"; SHORT="af8c839"
ERR=""; METRIC=""
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "$SHORT (tag 0.11.0)" "$st" "$(( $(date +%s) - T0 ))" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }
clone_pin() { rm -rf "$2"; mkdir -p "$2"; git -C "$2" init -q
  git -C "$2" remote add origin "https://github.com/$1.git"
  timeout 900 git -C "$2" fetch -q --depth 200 origin "$SHA" || return 1
  git -C "$2" checkout -q "$SHORT" || return 1
  echo "clone $1 head=$(git -C "$2" rev-parse HEAD)"; }
scan_repo() { { echo "files=$(git -C "$1" ls-files | wc -l)"; du -sh "$1"
  git -C "$1" ls-files | grep -iE '(^|/)(license|licence|copying)' | head
  for pat in 'postinstall' 'curl[^|]*\| *(ba)?sh' 'telemetry|posthog|sentry|analytics' 'setup\.py' 'subprocess|os\.system'; do
    echo "== grep $pat"; git -C "$1" grep -I -i -l -E "$pat" -- . 2>/dev/null | head -15; done
  } > "$OUT/scan.txt" 2>&1; head -60 "$OUT/scan.txt"; }

echo "== librosa 0.11.0 $SHORT python=$(python3 --version)"
SRC="$PWD/src-librosa"; clone_pin "$REPO" "$SRC" || fail "clone/fetch depth200 loi"
scan_repo "$SRC"; head -3 "$SRC/LICENSE.md"
python3 -m venv "$PWD/venv" || fail "tao venv loi"
# shellcheck disable=SC1091
. "$PWD/venv/bin/activate"
timeout 300 pip install -q --upgrade pip || fail "pip upgrade loi"
I0=$(date +%s)
timeout 1800 pip install -q "librosa==0.11.0" matplotlib soundfile || fail "pip install librosa==0.11.0 loi/timeout"
echo "install_sec=$(( $(date +%s) - I0 ))"
timeout 900 python3 - "$OUT" <<'PY' || fail "phan tich librosa loi (xem log)"
import json, sys, time
import numpy as np, soundfile as sf
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
import librosa, librosa.display
OUT = sys.argv[1]; sr = 22050; dur = 60.0; bpm_true = 120.0
t = np.arange(int(sr * dur)) / sr
# Hop am C-E-G doi mau moi 15s + click dung 120 BPM (2 click/giay)
y = np.zeros_like(t)
for i, (f1, f2, f3) in enumerate([(261.63,329.63,392.0),(220.0,261.63,329.63),
                                   (174.61,220.0,261.63),(196.0,246.94,293.66)]):
    m = (t >= i*15) & (t < (i+1)*15)
    y[m] = 0.25*(np.sin(2*np.pi*f1*t[m]) + np.sin(2*np.pi*f2*t[m]) + np.sin(2*np.pi*f3*t[m]))
click = librosa.clicks(times=np.arange(0, dur, 60.0/bpm_true), sr=sr, length=len(y))
y = (y + 0.8*click).astype(np.float32)
wav = f"{OUT}/synthetic-60s.wav"; sf.write(wav, y, sr)
t0 = time.time()
yy, srr = librosa.load(wav, sr=sr, mono=True)
tempo, beats = librosa.beat.beat_track(y=yy, sr=srr, units="time")
tempo = float(np.atleast_1d(tempo)[0])
chroma = librosa.feature.chroma_cqt(y=yy, sr=srr)
mel = librosa.feature.melspectrogram(y=yy, sr=srr, n_mels=128)
cent = librosa.feature.spectral_centroid(y=yy, sr=srr)
rms = librosa.feature.rms(y=yy)
analysis_sec = time.time() - t0
fig, ax = plt.subplots(3, 1, figsize=(12, 9), sharex=True)
librosa.display.waveshow(yy, sr=srr, ax=ax[0]); ax[0].set(title=f"waveform 60s, tempo est {tempo:.1f} BPM (true 120)")
img = librosa.display.specshow(librosa.power_to_db(mel, ref=np.max), sr=srr, x_axis="time", y_axis="mel", ax=ax[1])
fig.colorbar(img, ax=ax[1], format="%+2.0f dB"); ax[1].set(title="mel spectrogram")
img2 = librosa.display.specshow(chroma, sr=srr, x_axis="time", y_axis="chroma", ax=ax[2])
fig.colorbar(img2, ax=ax[2]); ax[2].set(title="chroma CQT")
fig.tight_layout(); fig.savefig(f"{OUT}/librosa-analysis.png", dpi=110)
metrics = {"librosa_version": librosa.__version__, "sr": srr, "duration_sec": round(len(yy)/srr, 2),
           "tempo_est_bpm": round(tempo, 2), "tempo_true_bpm": bpm_true, "n_beats": int(len(beats)),
           "chroma_shape": list(chroma.shape), "mel_shape": list(mel.shape),
           "chroma_mean_per_pitch": [round(float(x), 4) for x in chroma.mean(axis=1)],
           "spectral_centroid_mean_hz": round(float(cent.mean()), 1),
           "rms_mean": round(float(rms.mean()), 4), "analysis_sec": round(analysis_sec, 2)}
json.dump(metrics, open(f"{OUT}/metrics.json", "w"), indent=1)
print(json.dumps(metrics, indent=1))
assert abs(len(yy)/srr - 60) < 1, "duration sai"
assert 100 <= tempo <= 140, f"tempo {tempo} lech xa 120"
assert chroma.shape[0] == 12 and mel.shape[0] == 128
PY
[ -s "$OUT/librosa-analysis.png" ] && [ -s "$OUT/metrics.json" ] || fail "thieu PNG/metrics"
METRIC="$(python3 -c "import json;m=json.load(open('$OUT/metrics.json'));print(f\"tempo={m['tempo_est_bpm']}bpm(true120) beats={m['n_beats']} chroma={m['chroma_shape']} mel={m['mel_shape']} analysis_sec={m['analysis_sec']} png_bytes=$(stat -c%s "$OUT/librosa-analysis.png")\")")"
finish 0
