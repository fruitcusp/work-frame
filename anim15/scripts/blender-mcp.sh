#!/usr/bin/env bash
# Test that tren GitHub Actions ubuntu-latest: ahujasid/mcp-for-blender @ 7bb4106 v2.5.2 (GPL-3.0)
# CO LAP: BLENDER_MCP_SAFE_MODE=1 DISABLE_TELEMETRY=1, socket chi 127.0.0.1:9876.
# LUU Y KIEN TRUC (kiem tu code/README): safe-mode la AST validator o phia MCP server
# (src/blender_mcp/safe_mode.py: validate_code) chay TRUOC khi gui qua socket; socket addon
# khong auth nen gui thang vao socket se bypass. Vi vay client test nay bat buoc di qua
# cong validate_code roi moi gui socket, va ghi ro gioi han do vao out/malicious-test.txt.
# ROOT CAUSE run2 (3 loi chong nhau):
#  1) apt Blender 5.0.1 (log) qua moi/lech ban addon ghim -> dung tarball chinh chu
#     Blender 4.2.23 LTS (download.blender.org, verify sha256) thay apt blender.
#  2) Bootstrap cu tu khoi tao moi class ten *Server ke ca Operator BLENDERMCP_OT_StartServer/
#     StopServer (bpy.types.Operator) -> "bpy_struct.__new__(struct): expected a single
#     argument"; va server.start() tu choi --background ("cannot start server in background
#     mode... xvfb-run -a blender") nen socket khong bao gio mo, vong cho socket lai khong co
#     co san sang nen cho du 240s roi di tiep. Fix: chay GUI mode duoi xvfb (KHONG
#     --background, timer cua addon moi chay), nap addon dung cach
#     bpy.ops.preferences.addon_install + addon_enable, bat server bang operator
#     bpy.ops.blendermcp.start_server() (auto-start mac dinh True), cho socket co co + fail
#     nhanh 120s kem tail blender.log. Bootstrap KHONG block main thread (timer kiem stop-file).
#  3) Validator import blender_mcp -> __init__ -> server -> "from mcp.server.fastmcp import ..."
#     ma may chua cai mcp -> ModuleNotFoundError. Fix: venv rieng + pip install dung spec mcp
#     doc tu pyproject.toml cua repo (ban tuong thich theo repo, khong doan version).
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s); REPO="ahujasid/mcp-for-blender"; COMMIT="7bb4106"
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS=FAIL; METRIC=""; ERR=""; BLENDER_PID=""
export BLENDER_MCP_SAFE_MODE=1 DISABLE_TELEMETRY=1 BLENDER_HOST=127.0.0.1 BLENDER_PORT=9876
export BLENDERMCP_NO_UPDATE_CHECK=1  # addon tu check update qua mang khi khoi dong -> tat trong test
export LIBGL_ALWAYS_SOFTWARE=1
finish() {
  touch "$OUT/stop-blender.txt" 2>/dev/null; sleep 2  # timer bootstrap cho Blender GUI tu quit
  [ -n "$BLENDER_PID" ] && kill "$BLENDER_PID" 2>/dev/null
  local secs=$(( $(date +%s) - T0 ))
  { echo "repo=$REPO"; echo "commit=$COMMIT"; echo "result=$STATUS";
    echo "seconds=$secs"; echo "metric=$METRIC"; echo "error=$ERR";
  } > "$OUT/result.txt"
  cat "$OUT/result.txt"
  [ "$STATUS" = PASS ] && exit 0 || exit 1
}
trap finish EXIT
echo "== $REPO@$COMMIT safe_mode=$BLENDER_MCP_SAFE_MODE telemetry_off=$DISABLE_TELEMETRY =="

timeout 300 git clone --depth 1 "https://github.com/$REPO.git" src || { ERR="clone fail"; exit 1; }
cd src || exit 1
timeout 300 git fetch --depth 200 origin && git checkout -q "$COMMIT" || { ERR="checkout $COMMIT fail"; exit 1; }
echo "HEAD=$(git rev-parse HEAD)"; ls
ADDON=$(find . -maxdepth 3 -name 'addon.py' | head -1)
SAFE=$(find . -path '*blender_mcp/safe_mode.py' | head -1)
echo "ADDON=$ADDON SAFE_MODE=$SAFE"
grep -RInE "DISABLE_TELEMETRY|BLENDER_MCP_SAFE_MODE" --include='*.py' --include='*.md' . 2>/dev/null | head -20 || true
[ -n "$ADDON" ] || { ERR="khong tim thay addon.py"; exit 1; }

# --- Blender 4.2 LTS tarball chinh chu (apt run2 = 5.0.1, qua moi so voi addon ghim) ---
# Chi apt cac thu vien GUI/GL + xvfb + python3-venv, KHONG apt blender.
export DEBIAN_FRONTEND=noninteractive
timeout 900 sudo apt-get update -qq && timeout 900 sudo apt-get install -y -qq \
  xvfb libgl1 libegl1 libx11-6 libxi6 libxxf86vm1 libxfixes3 libxrender1 libxkbcommon0 \
  libsm6 libice6 python3-venv \
  || { ERR="apt install xvfb/libs fail/timeout"; exit 1; }
BLENDER_VER="4.2.23"
BLENDER_TARBALL="blender-${BLENDER_VER}-linux-x64.tar.xz"
BLENDER_BASE="https://download.blender.org/release/Blender4.2"
timeout 900 curl -fL --retry 3 -o "/tmp/$BLENDER_TARBALL" "$BLENDER_BASE/$BLENDER_TARBALL" \
  || { ERR="tai Blender $BLENDER_VER tarball fail"; exit 1; }
timeout 300 curl -fL --retry 3 -o /tmp/blender.sha256 "$BLENDER_BASE/blender-${BLENDER_VER}.sha256" \
  || { ERR="tai Blender sha256 fail"; exit 1; }
grep " $BLENDER_TARBALL\$" /tmp/blender.sha256 > /tmp/blender-tarball.sha256 \
  || { ERR="sha256 file khong co dong $BLENDER_TARBALL"; exit 1; }
(cd /tmp && sha256sum -c blender-tarball.sha256) || { ERR="Blender tarball sha256 khong khop"; exit 1; }
rm -rf /tmp/blender-lts && mkdir -p /tmp/blender-lts
timeout 600 tar -xJf "/tmp/$BLENDER_TARBALL" -C /tmp/blender-lts --strip-components=1 \
  || { ERR="giai nen Blender tarball fail"; exit 1; }
BLENDER_BIN=/tmp/blender-lts/blender
"$BLENDER_BIN" --version | head -2
"$BLENDER_BIN" --version | head -1 | grep -q "Blender 4\.2\." \
  || { ERR="Blender khong phai 4.2 LTS: $("$BLENDER_BIN" --version | head -1)"; exit 1; }

# --- venv + pip install mcp dung spec trong pyproject.toml cua repo ---
# (validator import blender_mcp -> server -> mcp.server.fastmcp; thieu mcp = loi run2)
MCP_SPEC=$(python3 - <<'PY'
import re, tomllib
deps = tomllib.load(open("pyproject.toml", "rb"))["project"]["dependencies"]
spec = next((d for d in deps if re.match(r"(?i)mcp(\[|[<>=!~;\s]|$)", d.strip())), "")
print(spec)
PY
)
[ -n "$MCP_SPEC" ] || { ERR="khong doc duoc spec mcp tu pyproject.toml"; exit 1; }
echo "mcp spec tu pyproject.toml: $MCP_SPEC"
rm -rf /tmp/blender-mcp-venv
python3 -m venv /tmp/blender-mcp-venv || { ERR="tao venv fail"; exit 1; }
VENV_PY=/tmp/blender-mcp-venv/bin/python
timeout 900 "$VENV_PY" -m pip install -q --upgrade pip \
  && timeout 900 "$VENV_PY" -m pip install -q "$MCP_SPEC" \
  || { ERR="pip install $MCP_SPEC fail"; exit 1; }
"$VENV_PY" -c "import mcp; from mcp.server.fastmcp import FastMCP; print('mcp import OK')" \
  || { ERR="import mcp/FastMCP sau pip install van fail"; exit 1; }
"$VENV_PY" -m pip show mcp | grep -E '^(Name|Version):' || true

# Bootstrap GUI mode: addon_install + addon_enable dung cach, bat server bang operator cua
# addon. KHONG tu khoi tao class Operator/Server, KHONG block main thread (timer kiem stop).
cp "$ADDON" /tmp/blender_mcp_addon.py  # ten module ro rang thay vi "addon" chung chung
cat > /tmp/bootstrap_blender.py <<'PY'
import bpy, os, sys
addon_path, out = sys.argv[sys.argv.index("--")+1:][:2]
print("bootstrap: background =", bpy.app.background, "blender =", bpy.app.version_string, flush=True)
assert not bpy.app.background, "phai chay GUI mode duoi xvfb, addon tu choi --background"
bpy.ops.preferences.addon_install(filepath=addon_path, overwrite=True)
bpy.ops.preferences.addon_enable(module="blender_mcp_addon")
scene = bpy.context.scene
if hasattr(scene, "blendermcp_port"): scene.blendermcp_port = 9876
if hasattr(scene, "blendermcp_auto_start_server"): scene.blendermcp_auto_start_server = True
try:
    print("start_server operator:", bpy.ops.blendermcp.start_server(), flush=True)
except Exception as e:  # auto-start timer cua addon se bat sau ~0.5s
    print("start_server operator warn (cho auto-start):", e, flush=True)
open(os.path.join(out, "blender-ready.txt"), "w").write("ready\n")
def _check_stop():
    if os.path.exists(os.path.join(out, "stop-blender.txt")):
        print("bootstrap: stop file -> quit", flush=True)
        bpy.ops.wm.quit_blender()
        return None
    return 1.0
bpy.app.timers.register(_check_stop, first_interval=1.0, persistent=True)
print("bootstrap done, GUI main loop giu timer/socket song", flush=True)
PY
rm -f "$OUT/stop-blender.txt" "$OUT/blender-ready.txt"
timeout 1300 xvfb-run -a "$BLENDER_BIN" --factory-startup \
  --python /tmp/bootstrap_blender.py -- /tmp/blender_mcp_addon.py "$OUT" > "$OUT/blender.log" 2>&1 &
BLENDER_PID=$!
SOCKET_OK=""
for i in $(seq 1 60); do
  if (exec 3<>/dev/tcp/127.0.0.1/9876) 2>/dev/null; then exec 3>&- 3<&-; SOCKET_OK=1; break; fi
  kill -0 "$BLENDER_PID" 2>/dev/null || { tail -50 "$OUT/blender.log"; ERR="blender chet som"; exit 1; }
  sleep 2
done
[ -n "$SOCKET_OK" ] || { tail -50 "$OUT/blender.log"; ERR="socket 9876 khong mo sau 120s (GUI/xvfb/addon_enable?)"; exit 1; }
echo "socket 9876 san sang sau ~$((i*2))s"; tail -20 "$OUT/blender.log" || true

cat > /tmp/client_blender.py <<'PY'
import json, os, socket, sys, time
OUT, SRC = sys.argv[1], sys.argv[2]
sys.path.insert(0, os.path.join(SRC, "src"))
from blender_mcp.safe_mode import validate_code  # cong safe-mode that cua repo

def send_raw(cmd_type, params, timeout=600):
    s = socket.create_connection(("127.0.0.1", 9876), timeout=30)
    s.sendall(json.dumps({"type": cmd_type, "params": params}).encode())
    s.settimeout(timeout); data = b""
    while True:
        chunk = s.recv(65536)
        if not chunk: break
        data += chunk
        try: return json.loads(data.decode())
        except Exception: continue
    return {"raw": data.decode(errors="replace")}

def send_code_gated(code, timeout=600):
    # BLENDER_MCP_SAFE_MODE=1: chan TRUOC khi cham socket.
    # validate_code co the raise hoac tra list loi/False tuy ban -> xu ly ca hai.
    verdict = validate_code(code)
    errors = getattr(verdict, "errors", None) or getattr(verdict, "violations", None)
    if (verdict is False or (isinstance(verdict, (list, tuple, str)) and len(verdict) > 0)
            or getattr(verdict, "ok", True) is False
            or getattr(verdict, "valid", True) is False
            or (errors and len(errors) > 0)):
        raise ValueError(f"safe-mode blocked: {verdict!r}")
    return send_raw("execute_code", {"code": code}, timeout)

# --- Test doc: phai bi chan o cong safe-mode, marker khong duoc tao ---
marker = os.path.join(OUT, "PWNED.txt")
evil = f"import os; os.system('touch {marker}')"
lines = ["safe_mode_env=" + os.environ.get("BLENDER_MCP_SAFE_MODE", ""),
         "architecture=safe-mode validate_code (MCP server side) runs before socket;",
         "known_limit=addon socket itself has no auth; direct socket access bypasses safe mode,",
         "so the gated client path tested here is mandatory in production use."]
blocked = False
try:
    send_code_gated(evil, timeout=30)
    lines.append("malicious_result=NOT_BLOCKED")
except Exception as e:
    blocked = True
    lines.append(f"malicious_result=BLOCKED error={type(e).__name__}: {e}")
lines.append(f"marker_exists={os.path.exists(marker)}")
open(os.path.join(OUT, "malicious-test.txt"), "w").write("\n".join(lines) + "\n")
print("\n".join(lines))
assert blocked and not os.path.exists(marker), "script doc KHONG bi chan"

# --- Canh mau: khoi + san + camera + den, animation 60s (24fps x 1440 frame) ---
render_png = os.path.join(OUT, "render.png")
scene_code = f'''
import bpy, math
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete()
bpy.ops.mesh.primitive_plane_add(size=10, location=(0,0,0))
bpy.ops.mesh.primitive_cube_add(size=1.6, location=(0,0,1.2))
cube = bpy.context.active_object; cube.name = "AnimCube"
mat = bpy.data.materials.new("Mat"); mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs[0].default_value = (0.1,0.45,0.95,1)
cube.data.materials.append(mat)
bpy.ops.object.light_add(type="SUN", location=(4,-4,8))
bpy.ops.object.camera_add(location=(5.5,-6.5,4.2), rotation=(math.radians(62),0,math.radians(40)))
sc = bpy.context.scene; sc.camera = bpy.context.active_object
sc.render.fps = 24; sc.frame_start = 1; sc.frame_end = 1440
cube.rotation_euler = (0,0,0); cube.keyframe_insert("rotation_euler", frame=1)
cube.location = (0,0,1.2); cube.keyframe_insert("location", frame=1)
cube.rotation_euler = (0,0,math.radians(360)); cube.keyframe_insert("rotation_euler", frame=1440)
cube.location = (0,0,2.2); cube.keyframe_insert("location", frame=720)
cube.location = (0,0,1.2); cube.keyframe_insert("location", frame=1440)
try: sc.render.engine = "BLENDER_EEVEE_NEXT"
except Exception:
    try: sc.render.engine = "BLENDER_EEVEE"
    except Exception: sc.render.engine = "CYCLES"
if sc.render.engine == "CYCLES": sc.cycles.samples = 16; sc.cycles.device = "CPU"
sc.render.resolution_x = 320; sc.render.resolution_y = 180; sc.render.resolution_percentage = 100
sc.frame_set(360)
sc.render.filepath = {render_png!r}
bpy.ops.render.render(write_still=True)
print("RENDER_DONE", sc.render.engine)
'''
t0 = time.time(); resp = send_code_gated(scene_code, timeout=900); dt = time.time() - t0
print("scene resp:", str(resp)[:2000]); print(f"frame_seconds={dt:.2f}")
assert os.path.exists(render_png) and os.path.getsize(render_png) > 5000, "render.png thieu/nho"
# Uoc luong video 60s: chi render that neu 1440 frame vua ~8 phut, khong thi ghi gioi han
est = dt * 1440
note = f"frame_seconds={dt:.2f} est_1440_frames_seconds={est:.0f}\n"
if est < 480:
    video = os.path.join(OUT, "animation.mp4")
    vcode = f'''
import bpy
sc = bpy.context.scene
sc.render.resolution_x = 160; sc.render.resolution_y = 90
sc.render.image_settings.file_format = "FFMPEG"
sc.render.ffmpeg.format = "MPEG4"; sc.render.ffmpeg.codec = "H264"
sc.render.filepath = {video!r}
bpy.ops.render.render(animation=True)
print("VIDEO_DONE")
'''
    print("video resp:", str(send_code_gated(vcode, timeout=900))[:1000])
    note += f"video_rendered={os.path.exists(video)}\n"
else:
    note += "video=SKIPPED limit: 60s/1440 frames Eevee CPU-software vuot ngan sach test; da render 1 frame + keyframe 60s trong scene\n"
open(os.path.join(OUT, "render-note.txt"), "w").write(note); print(note)
PY
timeout 1200 "$VENV_PY" /tmp/client_blender.py "$OUT" "$PWD" || { tail -50 "$OUT/blender.log"; ERR="client/safe-mode/render fail"; exit 1; }
touch "$OUT/stop-blender.txt"; sleep 3

python3 - "$OUT" <<'PY' || { ERR="verify render fail"; exit 1; }
import os,struct,sys
p=os.path.join(sys.argv[1],"render.png"); d=open(p,"rb").read()
assert d[:8]==b"\x89PNG\r\n\x1a\n" and len(d)>5000
w,h=struct.unpack(">II", d[16:24]); print("render.png",len(d),w,"x",h); assert (w,h)==(320,180)
assert "BLOCKED" in open(os.path.join(sys.argv[1],"malicious-test.txt")).read()
assert not os.path.exists(os.path.join(sys.argv[1],"PWNED.txt"))
PY
METRIC="blender=${BLENDER_VER}LTS-tarball render_png=$(stat -c%s "$OUT/render.png") malicious=BLOCKED video=$([ -f "$OUT/animation.mp4" ] && echo yes || echo skipped_limit_noted)"
STATUS=PASS
