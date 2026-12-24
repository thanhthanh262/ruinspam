"""Đổi CSV quét từ Trang Trắng thành file cho app: docs/TRANG_TRANG.md.

  python3 tool/trang_trang.py <file.csv> <ngày quét YYYY-MM-DD> <file ra.json>

Repo công khai, nên ĐỪNG commit file ra: nó chứa cả số cá nhân.
"""
import csv
import json
import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(root / "functions"))
from scoring import chuan_hoa  # noqa: E402


def doi(rows, ngay):
    loai, so = [], {}
    for r in rows:
        if r["loai_pho_bien"] not in loai:
            loai.append(r["loai_pho_bien"])
        s, n = chuan_hoa(r["so"]), int(r["so_nhan_xet"])
        # Hai cách viết của cùng một số: giữ dòng nhiều nhận xét hơn.
        if s not in so or so[s][0] < n:
            so[s] = [n, loai.index(r["loai_pho_bien"])]
    return {"schema": 1, "ngay_quet": ngay, "loai": loai, "so": so}


if __name__ == "__main__":
    vao, ngay, ra = sys.argv[1:]
    with open(vao, encoding="utf-8-sig", newline="") as f:
        kho = doi(csv.DictReader(f), ngay)
    pathlib.Path(ra).write_text(
        json.dumps(kho, ensure_ascii=False, separators=(",", ":")), "utf-8"
    )
    print(f"{len(kho['so'])} số")
