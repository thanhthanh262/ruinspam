P=vn.thanh.chandauso
adb install -g build/app/outputs/flutter-apk/app-debug.apk
adb shell cmd role add-role-holder android.app.role.CALL_SCREENING $P
adb shell appops set $P SYSTEM_ALERT_WINDOW allow
adb push /tmp/ruinspam.db /data/local/tmp/r.db; adb shell chmod 644 /data/local/tmp/r.db
adb shell run-as $P mkdir -p databases; adb shell run-as $P cp /data/local/tmp/r.db databases/ruinspam.db
adb shell run-as $P ls -la databases
adb shell settings put global stay_on_while_plugged_in 3; adb shell input keyevent 82; adb shell input keyevent 3
pip install --quiet --break-system-packages pillow
adb shell wm size 1080x2340; adb shell wm density 420; sleep 5
python3 -c "
import sqlite3
d=sqlite3.connect('/tmp/ruinspam.db')
d.execute(\"INSERT INTO community_kinds(so,so_nguoi_bao,loai) VALUES('0240000503',4,'ngan_hang')\")
d.execute(\"INSERT INTO callers(so,ten,loai) VALUES('0240000504','Chú Ba sửa điện',NULL)\")
d.commit()"
adb push /tmp/ruinspam.db /data/local/tmp/r.db; adb shell chmod 644 /data/local/tmp/r.db; adb shell run-as $P cp /data/local/tmp/r.db databases/ruinspam.db
for n in 0240000501 0240000502 0240000503 0240000504; do
  echo "=== GOI $n"
  [ $n = 0240000504 ] && adb shell settings put system font_scale 1.5 && sleep 3
  adb emu gsm call $n; sleep 6
  adb shell dumpsys notification --noredact | grep -E "pkg=$P|android.title=|android.text=" | grep -A2 "pkg=$P" | sort -u
  adb shell dumpsys window windows | grep -E "Window #.*$P" | head -3
  adb exec-out screencap -p > /tmp/s.png; python3 -c "
from PIL import Image
i=Image.open('/tmp/s.png').convert('RGB');i.thumbnail((400,900));i.save('/tmp/s.jpg',quality=60)" || pip install --quiet --break-system-packages pillow
  [ -f /tmp/s.jpg ] || python3 -c "
from PIL import Image
i=Image.open('/tmp/s.png').convert('RGB');i.thumbnail((400,900));i.save('/tmp/s.jpg',quality=60)"
  echo "ANH $n $(base64 -w0 /tmp/s.jpg)"; rm -f /tmp/s.jpg
  adb emu gsm cancel $n; sleep 4
done
adb logcat -d | grep -iE "BlockScreening|CallerOverlay" | tail -15
true
