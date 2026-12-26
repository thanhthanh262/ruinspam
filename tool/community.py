"""Chấm điểm báo cáo của người dùng và ghi kho số vào Firestore.

Chạy theo lịch trong .github/workflows/community.yml. Nguồn dữ liệu:
  --reports file.json   đọc từ file rồi in kho ra màn hình, để chạy thử offline
  --firestore           đọc collection reports, ghi document kho/cong_dong

Chấm điểm nằm ở đây chứ không nằm ở lúc nhận báo cáo: một báo cáo ác ý
không đổi được trạng thái của một số ngay lập tức, và toàn bộ logic nằm
trong repo nên có test và có lịch sử sửa đổi.

Kho không ghi ra file trong repo và không in ra log của Actions, vì cả hai đều
có thể công khai. Version chỉ tăng khi nội dung đổi, để máy người dùng không
tải lại vô ích.
"""

import argparse
import json
import pathlib
import sys
import time

sys.path.insert(
    0, str(pathlib.Path(__file__).resolve().parent.parent / "functions")
)
import scoring  # noqa: E402

# Phải trùng lib/data/community.dart và firestore.rules.
KHO = ("kho", "cong_dong")
# Một document Firestore tối đa 1 MiB, chừa chỗ cho tên trường.
TOI_DA_BYTE = 1_000_000

# Chủ dự án chọn ngày 26/12/2026: công bố mọi nhãn, và app luôn ghi là "được
# người dùng báo là ...". Muốn rút một nhãn vì lý do pháp lý thì bỏ nó khỏi đây,
# lần chấm sau sẽ gỡ khỏi máy người dùng.
NHAN_CONG_BO = scoring.NHAN_HOP_LE
LOAI_CONG_BO = scoring.LOAI_HOP_LE


def doc_bao_cao(db):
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
            if duoc_cong_bo(r):
                numbers.append(r)
        elif r := scoring.tong_hop_loai(so, theo_so[so], now_ms):
            if r["loai"] in LOAI_CONG_BO:
                loai.append(r)
    return numbers, loai


def duoc_cong_bo(r):
    # Quá nửa người báo phải chọn cùng nhãn, vì nhãn được ghi thẳng ở tiêu đề.
    return r["nhan"] in NHAN_CONG_BO and r["cung_nhan"] * 2 > r["nguoi_bao"]


def kho_moi(cu, numbers, loai):
    """Kho cần ghi, None nếu nội dung không đổi so với [cu]."""
    if cu and cu["numbers"] == numbers and cu["loai"] == loai:
        return None
    # Bắt đầu từ 2: máy từng tải kho cũ trên Pages đã lưu version 1.
    return {"schema": 1, "version": cu["version"] + 1 if cu else 2,
            "numbers": numbers, "loai": loai}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--reports", help="file JSON chứa danh sách báo cáo")
    ap.add_argument("--firestore", action="store_true")
    ap.add_argument("--now", type=int, help="mốc thời gian, để test")
    args = ap.parse_args()
    now = args.now or int(time.time() * 1000)
    if args.reports:
        rs = json.loads(pathlib.Path(args.reports).read_text("utf-8"))
        print(dong_goi(kho_moi(None, *dung_kho(rs, now))))
        return
    if not args.firestore:
        sys.exit("cần --reports hoặc --firestore")

    from google.cloud import firestore

    db = firestore.Client()
    numbers, loai = dung_kho(doc_bao_cao(db), now)
    ref = db.collection(KHO[0]).document(KHO[1])
    cu = ref.get()
    kho = kho_moi(json.loads(cu.get("data")) if cu.exists else None, numbers, loai)
    if kho is None:
        print("Kho không đổi.")
        return
    data = dong_goi(kho)
    if len(data.encode()) > TOI_DA_BYTE:
        sys.exit("Kho quá lớn cho một document, phải chia nhỏ.")
    ref.set({"version": kho["version"], "data": data})
    print(f"{len(numbers)} số làm phiền, {len(loai)} số có loại, version {kho['version']}")


def dong_goi(kho):
    return json.dumps(kho, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
