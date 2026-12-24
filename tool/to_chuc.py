"""Sinh site/to-chuc/ từ data/to-chuc/*.csv, mỗi nhóm ngành một file CSV.

Sửa CSV rồi chạy lại script này. Version tự tăng khi nội dung đổi.
Dùng --check trong CI để chắc chắn site/ khớp với data/.
Tách khỏi site/community/ vì tool/community.py ghi lại thư mục đó mỗi ngày.

Có tên trong kho nghĩa là số đã được công bố, KHÔNG có nghĩa cuộc gọi là thật:
số hiển thị có thể bị làm giả. App không được ghi "an toàn" dựa vào kho này.
"""
import csv
import hashlib
import json
import pathlib
import re
import sys

root = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(root / "functions"))
from scoring import chuan_hoa  # noqa: E402

nguon_dir = root / "data/to-chuc"
out = root / "site/to-chuc"

NHOM = {
    "co-quan-nha-nuoc": "Cơ quan nhà nước",
    "ngan-hang": "Ngân hàng",
    "tai-chinh": "Tài chính tiêu dùng, ví, chứng khoán",
    "bao-hiem": "Bảo hiểm",
    "vien-thong": "Viễn thông",
    "dien-nuoc": "Điện, nước",
    "giao-hang": "Giao hàng, gọi xe",
    "ban-le": "Bán lẻ",
    "y-te": "Y tế",
    "hang-khong": "Hàng không",
    "giao-thong": "Giao thông",
    "giao-duc": "Giáo dục",
}
CHIEU = {"goi_ra", "goi_vao", "chua_ro"}
NGUON = {"to_chuc", "bao_chi", "ben_thu_ba"}
# Di động, 069 của công an và quân đội, cố định, 1800/1900, số ngắn.
SO = re.compile(r"0[35789]\d{8}|069\d{4,7}|02\d{9}|1[89]00\d{4,6}|[1-9]\d{2,7}|02361022")
NGAY = re.compile(r"(\d{4}(-\d{2}-\d{2})?)?")


def doc(ten):
    with open(nguon_dir / f"{ten}.csv", encoding="utf-8-sig", newline="") as f:
        return [{k: v.strip() for k, v in r.items()} for r in csv.DictReader(f)]


def loi_chung(r):
    if chuan_hoa(r["so"]) != r["so"]:
        yield "số chưa chuẩn hoá"
    if not NGAY.fullmatch(r["ngay_nguon"]):
        yield "ngay_nguon phải là YYYY-MM-DD, YYYY hoặc để trống"
    if not re.match(r"https?://", r["link"]):
        yield "thiếu link nguồn"


def kiem(nhom, gia_danh):
    """Trả danh sách lỗi. Excel hay làm mất số 0 ở đầu, bước này bắt được."""
    loi, da_co = [], {}
    for n in nhom:
        for r in n["so"]:
            sai = list(loi_chung(r))
            if not SO.fullmatch(r["so"]):
                sai.append("sai dạng số")
            if not r["ten"]:
                sai.append("thiếu tên")
            if r["chieu"] not in CHIEU:
                sai.append(f"chieu lạ: {r['chieu']}")
            if r["nguon"] not in NGUON:
                sai.append(f"nguon lạ: {r['nguon']}")
            if r["so"] in da_co:
                sai.append(f"trùng với {da_co[r['so']]}")
            da_co[r["so"]] = n["id"]
            loi += [f"{n['id']} {r['so']}: {s}" for s in sai]
    for r in gia_danh:
        sai = list(loi_chung(r))
        if r["kieu"] not in {"so", "dau_so"}:
            sai.append(f"kieu lạ: {r['kieu']}")
        trung = [s for s in da_co
                 if s == r["so"] or r["kieu"] == "dau_so" and s.startswith(r["so"])]
        if trung:
            sai.append(f"trùng số của tổ chức: {trung}")
        loi += [f"_gia-danh {r['so']}: {s}" for s in sai]
    return loi


def dong_goi(version, nhom, gia_danh):
    kho = {"schema": 1, "version": version, "nhom": nhom, "gia_danh": gia_danh}
    data = (json.dumps(kho, ensure_ascii=False, separators=(",", ":")) + "\n").encode()
    manifest = {"version": version, "sha256": hashlib.sha256(data).hexdigest()}
    return {
        "to-chuc.json": data,
        "manifest.json": (json.dumps(manifest, indent=2) + "\n").encode(),
    }


def main():
    thua = {f.stem for f in nguon_dir.glob("*.csv")} ^ {*NHOM, "_gia-danh"}
    if thua:
        sys.exit(f"File CSV không khớp danh sách NHOM: {sorted(thua)}")
    nhom = [{"id": i, "ten": t, "so": doc(i)} for i, t in NHOM.items()]
    gia_danh = doc("_gia-danh")
    if loi := kiem(nhom, gia_danh):
        sys.exit("\n".join(loi))

    f = out / "to-chuc.json"
    cu = json.loads(f.read_text("utf-8")) if f.exists() else {"version": 0}
    doi = cu.get("nhom") != nhom or cu.get("gia_danh") != gia_danh
    files = dong_goi(cu["version"] + doi, nhom, gia_danh)
    if "--check" in sys.argv:
        if doi or any((out / n).read_bytes() != b for n, b in files.items()):
            sys.exit("site/to-chuc chưa cập nhật. Chạy: python3 tool/to_chuc.py")
        return
    out.mkdir(parents=True, exist_ok=True)
    for ten, body in files.items():
        (out / ten).write_bytes(body)
    print(f"{sum(len(n['so']) for n in nhom)} số, {len(gia_danh)} số giả danh, "
          f"version {cu['version'] + doi}")


if __name__ == "__main__":
    main()
