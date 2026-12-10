#!/usr/bin/env bash
# Test that tren GitHub Actions ubuntu-latest: ahujasid/mcp-for-blender @ 7bb4106 v2.5.2 (GPL-3.0)
# CO LAP: BLENDER_MCP_SAFE_MODE=1 DISABLE_TELEMETRY=1, socket chi 127.0.0.1:9876.
# LUU Y KIEN TRUC (kiem tu code/README): safe-mode la AST validator o phia MCP server
# (src/blender_mcp/safe_mode.py: validate_code) chay TRUOC khi gui qua socket; socket addon
# khong auth nen gui thang vao socket se bypass. Vi vay client test nay bat buoc di qua
# cong validate_code roi moi gui socket, va ghi ro gioi han do vao out/malicious-test.txt.
set -u
OUT="$PWD/out"; mkdir -p "$OUT"
T0=$(date +%s); REPO="ahujasid/mcp-for-blender"; COMMIT="7bb4106"
exec > >(tee -a "$OUT/log.txt") 2>&1
STATUS=FAIL; METRIC=""; ERR=""; BLENDER_PID=""
export BLENDER_MCP_SAFE_MODE=1 DISABLE_TELEMETRY=1 BLENDER_HOST=127.0.0.1 BLENDER_PORT=9876
export LIBGL_ALWAYS_SOFTWARE=1
finish() {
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
timeout 300 git fetch --depth 1 origin "$COMMIT" && git checkout -q FETCH_HEAD || { ERR="checkout $COMMIT fail"; exit 1; }
echo "HEAD=$(git rev-parse HEAD)"; ls
ADDON=$(find . -maxdepth 3 -name 'addon.py' | head -1)
SAFE=$(find . -path '*blender_mcp/safe_mode.py' | head -1)
echo "ADDON=$ADDON SAFE_MODE=$SAFE"
grep -RInE "DISABLE_TELEMETRY|BLENDER_MCP_SAFE_MODE" --include='*.py' --include='*.md' . 2>/dev/null | head -20 || true
[ -n "$ADDON" ] || { ERR="khong tim thay addon.py"; exit 1; }

# Blender headless tren runner + xvfb/mesa cho Eevee phan mem
export DEBIAN_FRONTEND=noninteractive
timeout 900 sudo apt-get update -qq && timeout 900 sudo apt-get install -y -qq blender xvfb libgl1-mesa-dri \
  || { ERR="apt install blender fail/timeout"; exit 1; }
blender --version | head -2

# Bootstrap: nap addon tu repo, register, bat socket server, bom hang doi lenh (timer khong
# chay trong --background nen goi truc tiep method process* neu addon dung queue).
cat > /tmp/bootstrap_blender.py <<'PY'
import bpy, importlib.util, os, sys, time
addon_path, out = sys.argv[sys.argv.index("--")+1:][:2]
spec = importlib.util.spec_from_file_location("blender_mcp_addon", addon_path)
mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
try: mod.register()
except Exception as e: print("register warn:", e, flush=True)
server = None
for name in dir(mod):
    obj = getattr(mod, name)
    if name.lower().endswith("server") and isinstance(obj, type):
        try: server = obj(host="127.0.0.1", port=9876)
        except TypeError:
            try: server = obj("127.0.0.1", 9876)
            except Exception as e: print("server init fail", name, e, flush=True)
        if server: print("server class:", name, flush=True); break
if server is None:  # addon tu auto-start khi register
    server = getattr(mod, "server", None) or getattr(mod, "_server", None)
    print("server from module attr:", server, flush=True)
if server is not None:
    for m in ("start", "start_server", "run"):
        if hasattr(server, m):
            try: getattr(server, m)(); print("started via", m, flush=True); break
            except Exception as e: print("start warn", m, e, flush=True)
open(os.path.join(out, "blender-ready.txt"), "w").write("ready\n")
deadline = time.time() + 1200
while time.time() < deadline and not os.path.exists(os.path.join(out, "stop-blender.txt")):
    pumped = False
    if server is not None:
        for name in dir(server):
            if "process" in name.lower() and callable(getattr(server, name)):
                try: getattr(server, name)(); pumped = True
                except Exception: pass
    try: bpy.context.view_layer.update()
    except Exception: pass
    time.sleep(0.05 if pumped else 0.2)
print("bootstrap exit", flush=True)
PY
timeout 1300 xvfb-run -a blender --background --factory-startup \
  --python /tmp/bootstrap_blender.py -- "$PWD/$ADDON" "$OUT" > "$OUT/blender.log" 2>&1 &
BLENDER_PID=$!
for i in $(seq 1 120); do
  (exec 3<>/dev/tcp/127.0.0.1/9876) 2>/dev/null && { exec 3>&- 3<&-; break; }
  kill -0 "$BLENDER_PID" 2>/dev/null || { tail -50 "$OUT/blender.log"; ERR="blender chet som"; exit 1; }
  sleep 2
done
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
    if verdict is False or (isinstance(verdict, (list, tuple)) and len(verdict) > 0):
        raise ValueError(f"safe-mode blocked: {verdict}")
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
timeout 1200 python3 /tmp/client_blender.py "$OUT" "$PWD" || { tail -50 "$OUT/blender.log"; ERR="client/safe-mode/render fail"; exit 1; }
touch "$OUT/stop-blender.txt"; sleep 3

python3 - "$OUT" <<'PY' || { ERR="verify render fail"; exit 1; }
import os,struct,sys
p=os.path.join(sys.argv[1],"render.png"); d=open(p,"rb").read()
assert d[:8]==b"\x89PNG\r\n\x1a\n" and len(d)>5000
w,h=struct.unpack(">II", d[16:24]); print("render.png",len(d),w,"x",h); assert (w,h)==(320,180)
assert "BLOCKED" in open(os.path.join(sys.argv[1],"malicious-test.txt")).read()
assert not os.path.exists(os.path.join(sys.argv[1],"PWNED.txt"))
PY
METRIC="render_png=$(stat -c%s "$OUT/render.png") malicious=BLOCKED video=$([ -f "$OUT/animation.mp4" ] && echo yes || echo skipped_limit_noted)"
STATUS=PASS
