"""Nghe kịch bản thử, chụp màn hình và gọi giả vào máy giả lập."""
import base64, io, subprocess, sys, time
from PIL import Image
os_, dev = sys.argv[1:3]
shots = {}
def run(*a):
    r = subprocess.run(a, capture_output=True, timeout=25)
    if r.returncode or r.stderr: print("  host", a[-4:], r.returncode, r.stderr[-300:], flush=True)
    return r.stdout
adb = lambda *a: run("adb", "-s", dev, *a)
def shot(name):
    if os_ == "android":
        data = adb("exec-out", "screencap", "-p")
    else:
        run("xcrun", "simctl", "io", dev, "screenshot", "--type=png", "/tmp/s.png")
        data = open("/tmp/s.png", "rb").read()
    try:
        im = Image.open(io.BytesIO(data)).convert("RGB")
    except Exception as e:
        return print("  host anh hong", name, e, flush=True)
    im.thumbnail((900, 1400))
    b = io.BytesIO(); im.save(b, "JPEG", quality=72); shots[name] = 1
    s = base64.b64encode(b.getvalue()).decode(); print("@@ANH", name)
    for i in range(0, len(s), 4000): print("@@B", s[i:i+4000])
    sys.stdout.flush()
for line in sys.stdin:
    print(line, end="", flush=True)
    if "@@" not in line: continue
    cmd, _, arg = line.split("@@", 1)[1].strip().partition("|")
    if cmd == "SHOT": shot(arg)
    elif cmd == "ROLE":
        pkg = "vn.thanh.chandauso"
        time.sleep(4); shot("03-hop-thoai-quyen")
        print(adb("shell", "cmd", "role", "add-role-holder", "android.app.role.CALL_SCREENING", pkg))
        adb("shell", "pm", "grant", pkg, "android.permission.POST_NOTIFICATIONS")
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
    elif cmd == "CALL":
        adb("emu", "gsm", "call", arg); time.sleep(4)
        shot(f"goi-{arg}-{len(shots)}")
        adb("emu", "gsm", "cancel", arg)
    elif cmd == "SHARE":
        adb("shell", "am", "start", "-n", "vn.thanh.chandauso/.MainActivity", "-a", "android.intent.action.SEND",
            "-t", "text/plain", "--es", "android.intent.extra.TEXT", arg)
    elif cmd == "LINK":
        adb("shell", "am", "start", "-n", "vn.thanh.chandauso/.MainActivity", "-a", "android.intent.action.VIEW", "-d", arg)
