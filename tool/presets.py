"""Chép assets/presets.json ra site/ và tạo manifest có SHA-256.

Chạy sau mỗi lần sửa assets/presets.json (nhớ tăng "version").
Dùng --check trong CI để chắc chắn site/ khớp với assets/.
"""
import hashlib
import json
import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent
data = (root / "assets/presets.json").read_bytes().replace(b"\r\n", b"\n")
manifest = {
    "version": json.loads(data)["version"],
    "sha256": hashlib.sha256(data).hexdigest(),
}
want = {
    "presets.json": data,
    "manifest.json": (json.dumps(manifest, indent=2) + "\n").encode(),
}
out = root / "site/presets"
if "--check" in sys.argv:
    bad = [n for n, b in want.items() if not (out / n).exists() or (out / n).read_bytes() != b]
    if bad:
        sys.exit(f"site/presets chưa cập nhật: {bad}. Chạy: python tool/presets.py")
else:
    out.mkdir(parents=True, exist_ok=True)
    for name, body in want.items():
        (out / name).write_bytes(body)
