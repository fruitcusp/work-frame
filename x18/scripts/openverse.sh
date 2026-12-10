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

timeout 2700 python3 - "$OUT" <<'PY' || fail "python openverse loi (xem log)"
import json, os, random, sys, time, urllib.error, urllib.parse, urllib.request
OUT = sys.argv[1]
API = "https://api.openverse.org/v1"
# Khong key (anonymous). UA ro rang de API biet client test tu dong.
HDR = {"User-Agent": "x18-openverse-test/1.1 (GitHub Actions CI; anonymous no-key; "
                     "WordPress/openverse API v1 smoke test)"}
RETRY_CODES = {408, 425, 429, 500, 502, 503, 504}  # run1 chet 504 o images

def backoff(attempt, retry_after=None):
    wait = min(60, int(retry_after)) if str(retry_after or "").isdigit() \
        else min(60, 5 * (2 ** (attempt - 1))) + random.uniform(0, 2)
    print(f"  retry sau {wait:.0f}s (lan {attempt}/5)", flush=True)
    time.sleep(wait)

def get_json(url):
    """GET JSON, retry toi da 5 lan backoff khi 5xx/429/timeout, timeout 90s/lan."""
    last = None
    for attempt in range(1, 6):
        req = urllib.request.Request(url, headers={**HDR, "Accept": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                print(url, "->", r.status, "attempt=", attempt,
                      "ratelimit-remaining=", r.headers.get("X-RateLimit-Remaining"), flush=True)
                return json.load(r)
        except urllib.error.HTTPError as e:
            last = e
            print(f"  HTTP {e.code} {e.reason} attempt={attempt}/5 {url}", flush=True)
            if e.code not in RETRY_CODES or attempt == 5:
                raise
            backoff(attempt, e.headers.get("Retry-After") if e.headers else None)
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            last = e
            print(f"  loi mang {e!r} attempt={attempt}/5 {url}", flush=True)
            if attempt == 5:
                raise
            backoff(attempt)
    raise last

def download(url, path):
    """Tai file, cung retry 5 lan backoff, timeout 180s/lan."""
    last = None
    for attempt in range(1, 6):
        req = urllib.request.Request(url, headers=HDR)
        try:
            with urllib.request.urlopen(req, timeout=180) as r, open(path, "wb") as f:
                while True:
                    chunk = r.read(1 << 16)
                    if not chunk: break
                    f.write(chunk)
            return os.path.getsize(path)
        except urllib.error.HTTPError as e:
            last = e
            print(f"  download HTTP {e.code} attempt={attempt}/5 {url}", flush=True)
            if e.code not in RETRY_CODES or attempt == 5:
                raise
            backoff(attempt, e.headers.get("Retry-After") if e.headers else None)
        except (urllib.error.URLError, TimeoutError, ConnectionError) as e:
            last = e
            print(f"  download loi mang {e!r} attempt={attempt}/5 {url}", flush=True)
            if attempt == 5:
                raise
            backoff(attempt)
    raise last

lines, got, used_query = [], {}, {}
# license=cc0 de an toan nhat; van ghi attribution day du tung asset.
# Query du phong: query chinh loi/het ket qua/tai hong thi sang query tiep.
QUERIES = {"audio": ["piano", "guitar", "ambient", "music"],
           "images": ["mountain", "forest", "ocean", "landscape"]}
for kind, queries in QUERIES.items():
    ok = False
    for q in queries:
        url = f"{API}/{kind}/?" + urllib.parse.urlencode(
            {"q": q, "license": "cc0", "page_size": 5, "filter_dead": "true"})
        try:
            data = get_json(url)
        except Exception as e:
            print(f"{kind} q={q!r} search hong sau retry: {e!r} -> query du phong", flush=True)
            continue
        results = data.get("results") or []
        print(kind, "q=", q, "result_count=", data.get("result_count"),
              "returned=", len(results), flush=True)
        if not results:
            continue
        with open(os.path.join(OUT, f"{kind}-search.json"), "w") as f:
            json.dump(data, f, ensure_ascii=False, indent=1)
        for item in results:
            src = item.get("url")
            if not src: continue
            ext = os.path.splitext(urllib.parse.urlparse(src).path)[1][:6] or (".mp3" if kind == "audio" else ".jpg")
            path = os.path.join(OUT, f"openverse-{kind}{ext}")
            try:
                size = download(src, path)
            except Exception as e:
                print("download fail", src, e, flush=True); continue
            if size < 1024:
                print("file qua nho", path, size, flush=True); continue
            got[kind] = path; used_query[kind] = q
            lines += [f"[{kind}] file={os.path.basename(path)} bytes={size} query={q!r}",
                      f"  id={item.get('id')} title={item.get('title')!r} creator={item.get('creator')!r}",
                      f"  license={item.get('license')} {item.get('license_version') or ''} license_url={item.get('license_url')}",
                      f"  foreign_landing_url={item.get('foreign_landing_url')}",
                      f"  direct_url={src}",
                      f"  attribution={item.get('attribution')!r}", ""]
            ok = True; break
        if ok:
            break
        print(f"{kind} q={q!r} tai khong duoc asset nao -> query du phong", flush=True)
    assert ok, f"khong tai duoc asset {kind} o moi query {queries}"
with open(os.path.join(OUT, "licenses.txt"), "w") as f:
    f.write("\n".join(lines))
print("\n".join(lines))
with open(os.path.join(OUT, "downloaded.txt"), "w") as f:
    for k, v in got.items(): f.write(f"{k}={v}\n")
with open(os.path.join(OUT, "summary.txt"), "w") as f:
    f.write(" ".join(f"{k}_query={v}" for k, v in sorted(used_query.items())) + "\n")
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
METRIC="$(cat "$OUT/summary.txt" 2>/dev/null)audio_duration=${ADUR}s audio_bytes=$(stat -c%s "$AUDIO") image_bytes=$(stat -c%s "$IMAGE") licenses=out/licenses.txt"
finish 0
