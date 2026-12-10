#!/usr/bin/env bash
# X18 test that (GitHub Actions ubuntu-latest): Openverse API https://api.openverse.org/v1/
# Pin: API v1 (dich vu song, khong ghim deploy); repo WordPress/openverse HEAD luc quet
#   f91d693d5bbe80c8dee51dec3cf93b93d13e3c51, code MIT. Asset: license CC tung muc,
#   BAT BUOC ghi attribution tung asset (out/licenses.txt) truoc khi dung lai.
# Khong key: anonymous rate-limit thap hon; chi goi vai request. Cam key tra phi.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
if [ -z "${X18_LOGGED:-}" ]; then X18_LOGGED=1 bash "$0" "$@" 2>&1 | tee "$OUT/log.txt"; exit "${PIPESTATUS[0]}"; fi
T0=$(date +%s); REPO="openverse-api-v1 (WordPress/openverse f91d693)"; ERR=""; METRIC=""
finish() { local code=$1 st=FAIL; [ "$code" = 0 ] && st=PASS
  printf 'repo=%s\ncommit=%s\nstatus=%s\ntotal_sec=%s\nmetric=%s\nerror=%s\n' \
    "$REPO" "api-v1" "$st" "$(( $(date +%s) - T0 ))" "$METRIC" "$ERR" > "$OUT/result.txt"
  cat "$OUT/result.txt"; exit "$code"; }
fail() { ERR="$1"; echo "FAIL: $ERR"; finish 1; }

echo "== openverse api v1 (anonymous, no key)"
command -v ffmpeg >/dev/null || { timeout 600 sudo apt-get update -qq && timeout 600 sudo apt-get install -y -qq ffmpeg; } || fail "apt ffmpeg loi"
# Ghi nhan HEAD repo tai thoi diem chay (chi doc, 1 lenh ls-remote)
timeout 60 git ls-remote https://github.com/WordPress/openverse.git HEAD | tee "$OUT/repo-head.txt" || echo "WARN ls-remote loi"

timeout 900 python3 - "$OUT" <<'PY' || fail "python openverse loi (xem log)"
import json, os, sys, urllib.parse, urllib.request
OUT = sys.argv[1]
API = "https://api.openverse.org/v1"
HDR = {"User-Agent": "x18-openverse-test/1.0 (github-actions; anonymous)"}
def get_json(url):
    req = urllib.request.Request(url, headers={**HDR, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        print(url, "->", r.status, "ratelimit-remaining=", r.headers.get("X-RateLimit-Remaining"))
        return json.load(r)
def download(url, path):
    req = urllib.request.Request(url, headers=HDR)
    with urllib.request.urlopen(req, timeout=180) as r, open(path, "wb") as f:
        while True:
            chunk = r.read(1 << 16)
            if not chunk: break
            f.write(chunk)
    return os.path.getsize(path)

lines, got = [], {}
# license=cc0 de an toan nhat; van ghi attribution day du tung asset.
for kind, q in [("audio", "piano"), ("images", "mountain")]:
    url = f"{API}/{kind}/?" + urllib.parse.urlencode(
        {"q": q, "license": "cc0", "page_size": 10, "filter_dead": "true"})
    data = get_json(url)
    results = data.get("results") or []
    print(kind, "result_count=", data.get("result_count"), "returned=", len(results))
    assert results, f"khong co ket qua {kind}"
    with open(os.path.join(OUT, f"{kind}-search.json"), "w") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    ok = False
    for item in results[:6]:
        src = item.get("url")
        if not src: continue
        ext = os.path.splitext(urllib.parse.urlparse(src).path)[1][:6] or (".mp3" if kind == "audio" else ".jpg")
        path = os.path.join(OUT, f"openverse-{kind}{ext}")
        try:
            size = download(src, path)
        except Exception as e:
            print("download fail", src, e); continue
        if size < 1024:
            print("file qua nho", path, size); continue
        got[kind] = path
        lines += [f"[{kind}] file={os.path.basename(path)} bytes={size}",
                  f"  id={item.get('id')} title={item.get('title')!r} creator={item.get('creator')!r}",
                  f"  license={item.get('license')} {item.get('license_version') or ''} license_url={item.get('license_url')}",
                  f"  foreign_landing_url={item.get('foreign_landing_url')}",
                  f"  direct_url={src}",
                  f"  attribution={item.get('attribution')!r}", ""]
        ok = True; break
    assert ok, f"tai khong duoc asset {kind} nao trong 6 ket qua dau"
with open(os.path.join(OUT, "licenses.txt"), "w") as f:
    f.write("\n".join(lines))
print("\n".join(lines))
with open(os.path.join(OUT, "downloaded.txt"), "w") as f:
    for k, v in got.items(): f.write(f"{k}={v}\n")
PY
[ -s "$OUT/licenses.txt" ] || fail "licenses.txt rong"
cat "$OUT/licenses.txt"
AUDIO=$(sed -n 's/^audio=//p' "$OUT/downloaded.txt"); IMAGE=$(sed -n 's/^images=//p' "$OUT/downloaded.txt")
[ -s "$AUDIO" ] && [ -s "$IMAGE" ] || fail "thieu file audio/image da tai"
ffprobe -v error -show_entries stream=codec_name,sample_rate,channels -show_entries format=duration,size \
  -of default=nw=1 "$AUDIO" | tee "$OUT/ffprobe-audio.txt" || fail "ffprobe audio loi"
ffprobe -v error -show_entries stream=codec_name,width,height -of default=nw=1 "$IMAGE" \
  | tee "$OUT/ffprobe-image.txt" || fail "ffprobe image loi"
ADUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$AUDIO")
# Phat/kiểm giai ma that 3 giay dau (null muxer), khong chi doc header
timeout 120 ffmpeg -v error -y -i "$AUDIO" -t 3 -f null - || fail "ffmpeg giai ma audio loi"
METRIC="audio_duration=${ADUR}s audio_bytes=$(stat -c%s "$AUDIO") image_bytes=$(stat -c%s "$IMAGE") licenses=out/licenses.txt"
finish 0
