"""Chặn những thay đổi phá ràng buộc sản phẩm. CI chạy mỗi lần đẩy code.

Báo lỗi nghĩa là thay đổi này cần Thanh quyết định, không phải cần nới script.
"""
import json
import pathlib
import re
import sys

QUYEN_DUOC_PHEP = {"INTERNET", "POST_NOTIFICATIONS", "SYSTEM_ALERT_WINDOW"}


def kiem(root):
    doc = lambda p: (root / p).read_text(encoding="utf-8")
    loi = []

    for f in sorted((root / "android/app/src").glob("*/AndroidManifest.xml")):
        for q in re.findall(r'<uses-permission[^>]*?android:name="([^"]+)"', f.read_text(encoding="utf-8")):
            if q.removeprefix("android.permission.") not in QUYEN_DUOC_PHEP:
                loi.append(f"{f.relative_to(root)}: quyền mới {q}")

    for goi in re.findall(r"^  ((?:firebase|cloud)_\w+):", doc("pubspec.yaml"), re.M):
        loi.append(f"pubspec.yaml: {goi}. App gọi Firebase qua REST, không dùng SDK")

    if "functions" in json.loads(doc("firebase.json")):
        loi.append("firebase.json: có mục functions. Dự án không dùng Cloud Functions")

    for f in sorted((root / "android/app/src/main/kotlin").rglob("*.kt")):
        if re.search(r"java\.net\.|javax\.net\.|okhttp|HttpURLConnection", f.read_text(encoding="utf-8")):
            loi.append(f"{f.relative_to(root)}: gọi mạng. Lúc có cuộc gọi chỉ được đọc SQLite")

    rules = re.findall(r"\.dem <= (\d+)", doc("firestore.rules"))
    app = re.findall(r"toiDaMoiNgay = (\d+)", doc("lib/services/report.dart"))
    if len(rules) != 1 or rules != app:
        loi.append(f"Hạn mức báo cáo lệch: firestore.rules {rules}, report.dart {app}")

    return loi


if __name__ == "__main__":
    loi = kiem(pathlib.Path(__file__).resolve().parent.parent)
    if loi:
        sys.exit("\n".join(loi))
    print("Ràng buộc sản phẩm: đạt")
