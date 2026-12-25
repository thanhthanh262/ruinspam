"""Sinh site/community/community.json từ báo cáo của người dùng.

Chạy theo lịch trong .github/workflows/community.yml. Nguồn dữ liệu:
  --reports file.json   đọc từ file, để chạy thử offline
  --firestore           đọc thẳng collection reports

Chấm điểm nằm ở đây chứ không nằm ở lúc nhận báo cáo: một báo cáo ác ý
không đổi được trạng thái của một số ngay lập tức, và toàn bộ logic nằm
trong repo nên có test và có lịch sử sửa đổi.

Version chỉ tăng khi nội dung đổi, để máy người dùng không tải lại vô ích.
"""

import argparse
import hashlib
import json
import pathlib
import sys
import time

sys.path.insert(
    0, str(pathlib.Path(__file__).resolve().parent.parent / "functions")
)
import scoring  # noqa: E402

root = pathlib.Path(__file__).resolve().parent.parent
out = root / "site/community"


def doc_bao_cao(args):
    if args.reports:
        return json.loads(pathlib.Path(args.reports).read_text("utf-8"))
    from google.cloud import firestore

    db = firestore.Client()
    # Chủ dự án tạo tay go_nhan/<số> khi duyệt khiếu nại của chủ số.
    da_go = {scoring.chuan_hoa(d.id): _ms(d.create_time)
             for d in db.collection("go_nhan").stream()}
    return bo_da_go(tu_firestore(
        [d.to_dict() for d in db.collection("reports").stream()],
        {d.id: d.to_dict() for d in db.collection("accounts").stream()},
    ), da_go)


def bo_da_go(bao_caos, da_go):
    """Bỏ báo cáo có trước lúc số được gỡ nhãn. Báo cáo sau đó vẫn tính, để số
    được gỡ rồi quay lại làm phiền thì vẫn bị gắn nhãn."""
    return [b for b in bao_caos
            if b["ngay"] > da_go.get(scoring.chuan_hoa(b["so"]), 0)]


def tu_firestore(bao_caos, tai_khoans):
    """Đổi bản ghi Firestore sang dạng scoring cần.

    Tuổi và độ tin cậy lấy từ accounts chứ không từ báo cáo, vì báo cáo do
    client ghi. `tin_cay` chỉ chủ dự án đặt được, bằng tay trong Console.
    """
    ket_qua = []
    for b in bao_caos:
        tk = tai_khoans.get(b["tai_khoan"])
        if tk is None:
            continue
        ket_qua.append({
            **b,
            "ngay": _ms(b["ngay"]),
            "tai_khoan_tao": _ms(tk["tao"]),
            "tin_cay": tk.get("tin_cay", 1.0),
        })
    return ket_qua


def _ms(t):
    return int(t.timestamp() * 1000)


def dung_kho(bao_caos, now_ms):
    """Gộp báo cáo theo số, bỏ số chưa đủ điều kiện. Trả (số spam, loại)."""
    theo_so = {}
    for b in bao_caos:
        theo_so.setdefault(scoring.chuan_hoa(b["so"]), []).append(b)
    numbers, loai = [], []
    for so in sorted(theo_so):
        if r := scoring.tong_hop(so, theo_so[so], now_ms):
            numbers.append(r)
        elif r := scoring.tong_hop_loai(so, theo_so[so], now_ms):
            loai.append(r)
    return numbers, loai


def version_moi(numbers, loai):
    cu = out / "community.json"
    if not cu.exists():
        return 1
    try:
        truoc = json.loads(cu.read_text("utf-8"))
    except ValueError:
        return 1
    if truoc.get("numbers") == numbers and truoc.get("loai", []) == loai:
        return truoc.get("version", 1)
    return truoc.get("version", 0) + 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--reports", help="file JSON chứa danh sách báo cáo")
    ap.add_argument("--firestore", action="store_true")
    ap.add_argument("--now", type=int, help="mốc thời gian, để test")
    args = ap.parse_args()
    if not args.reports and not args.firestore:
        sys.exit("cần --reports hoặc --firestore")

    now = args.now or int(time.time() * 1000)
    numbers, loai = dung_kho(doc_bao_cao(args), now)
    # `loai` là khoá riêng để bản app cũ, vốn chỉ đọc `numbers`, vẫn chạy.
    kho = {"schema": 1, "version": version_moi(numbers, loai),
           "numbers": numbers, "loai": loai}
    data = (
        json.dumps(kho, ensure_ascii=False, separators=(",", ":")) + "\n"
    ).encode()
    manifest = {"version": kho["version"], "sha256": hashlib.sha256(data).hexdigest()}

    out.mkdir(parents=True, exist_ok=True)
    (out / "community.json").write_bytes(data)
    (out / "manifest.json").write_bytes(
        (json.dumps(manifest, indent=2) + "\n").encode()
    )
    print(f"{len(numbers)} số spam, {len(loai)} số có loại, version {kho['version']}")


if __name__ == "__main__":
    main()
