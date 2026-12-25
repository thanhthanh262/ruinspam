"""Chấm điểm số bị cộng đồng báo spam.

Thuần tính toán, không chạm Firestore và không đọc mạng, để chạy test được
trên máy. Hàm vào là danh sách báo cáo thô, hàm ra là bản ghi cho
community.json. Ngưỡng và trọng số: xem docs/COMMUNITY_REPORTS.md.
"""

NGHI_NGO = "nghi_ngo"
SPAM = "spam"

# Số tài khoản khác nhau tối thiểu. Một người báo bao nhiêu lần cũng không đủ.
TOI_THIEU_NGUOI_BAO = 3
MOC_NGHI_NGO = 2.0
MOC_SPAM = 6.0

# Nửa chu kỳ suy giảm: số bị thu hồi rồi cấp lại cho người khác.
BAN_CHU_KY_NGAY = 90

TRONG_SO_NGUON = {"cuoc_goi": 1.0, "nhap_tay": 0.25}
HE_SO_PHAN_BIEN = 0.8
TAI_KHOAN_MOI_NGAY = 3
HE_SO_TAI_KHOAN_MOI = 0.3
NHAN_HOP_LE = ("quang_cao", "lua_dao", "doi_no", "khac")
NHAN_MAC_DINH = "khac"

# Loại người gọi. Phải trùng callerKinds trong lib/models/caller.dart.
LOAI_HOP_LE = (
    "ngan_hang", "chung_khoan", "bao_hiem", "bat_dong_san", "benh_vien",
    "giao_hang", "truong_hoc", "nha_mang", "tuyen_dung", "cua_hang",
)
# Báo "Khác": không công bố, nhưng là phiếu chống với mọi loại ở trên.
LOAI_KHAC = "loai_khac"
# Một loại phải chiếm chừng này trọng số, tính cả báo spam, mới được công bố.
TI_LE_DONG_THUAN = 0.75

# Không bao giờ gắn nhãn, dù bao nhiêu người báo: gọi gấp mà bị cảnh báo thì
# nguy hiểm. Danh sách này phải mở rộng thêm tổng đài nhà mạng và ngân hàng.
ALLOWLIST = frozenset({"113", "114", "115", "111"})

MOT_NGAY_MS = 86_400_000


def chuan_hoa(raw):
    """Phải cho cùng kết quả với normalizePhone (Dart) và
    PrefixMatcher.normalize (Kotlin). Lệch một trong ba là server và máy
    hiểu khác nhau về cùng một số."""
    s = "".join(c for c in raw if c.isdigit() or c == "+")
    if s.startswith("+84"):
        s = "0" + s[3:]
    elif s.startswith("0084"):
        s = "0" + s[4:]
    elif s.startswith("84") and len(s) >= 11:
        s = "0" + s[2:]
    return s


def he_so_thoi_gian(tuoi_ngay):
    """Báo cáo càng cũ càng nhẹ. 90 ngày còn một nửa."""
    return 0.5 ** (max(tuoi_ngay, 0.0) / BAN_CHU_KY_NGAY)


def trong_so(bao_cao, now_ms):
    """Trọng số một báo cáo, đã tính suy giảm và độ tin cậy người báo."""
    w = TRONG_SO_NGUON.get(bao_cao.get("nguon"), 0.0)
    if w == 0.0:
        return 0.0
    tuoi_tk = (now_ms - bao_cao.get("tai_khoan_tao", 0)) / MOT_NGAY_MS
    if tuoi_tk < TAI_KHOAN_MOI_NGAY:
        w *= HE_SO_TAI_KHOAN_MOI
    w *= float(bao_cao.get("tin_cay", 1.0))
    return w * he_so_thoi_gian((now_ms - bao_cao["ngay"]) / MOT_NGAY_MS)


def trang_thai(diem, so_nguoi_bao):
    """None nghĩa là chưa đủ dữ liệu, không xuất ra community.json."""
    if so_nguoi_bao < TOI_THIEU_NGUOI_BAO or diem < MOC_NGHI_NGO:
        return None
    return SPAM if diem >= MOC_SPAM else NGHI_NGO


def tong_hop(so, bao_caos, now_ms):
    """Gộp báo cáo về một số. Trả None nếu số chưa đủ điều kiện gắn nhãn.

    Mỗi tài khoản chỉ tính một lần, lấy báo cáo nặng nhất của tài khoản đó.
    """
    if so in ALLOWLIST:
        return None
    bao, phan = {}, {}
    phieu_nhan = {}
    bao_gan_nhat = 0
    for b in bao_caos:
        # Loại không cộng mà cũng không trừ điểm spam: telesales chứng khoán
        # vừa đúng là chứng khoán vừa làm phiền.
        if b.get("nhan") in LOAI_HOP_LE or b.get("nhan") == LOAI_KHAC:
            continue
        w = trong_so(b, now_ms)
        if w <= 0.0:
            continue
        tk = b["tai_khoan"]
        if not b.get("phan_bien"):
            bao_gan_nhat = max(bao_gan_nhat, b["ngay"])
        kho = phan if b.get("phan_bien") else bao
        if w <= kho.get(tk, 0.0):
            continue
        kho[tk] = w
        if not b.get("phan_bien"):
            nhan = b.get("nhan")
            if nhan not in NHAN_HOP_LE:
                nhan = NHAN_MAC_DINH
            phieu_nhan[tk] = nhan
    # Làm tròn TRƯỚC khi xếp hạng: lệch vài mili giây giữa lúc báo và lúc
    # chấm làm 6.0 thành 5.999999, và điểm công bố sẽ mâu thuẫn với trạng thái.
    diem = round(sum(bao.values()) - HE_SO_PHAN_BIEN * sum(phan.values()), 3)
    tt = trang_thai(diem, len(bao))
    if tt is None:
        return None
    nhan = _nhan_nhieu_phieu(phieu_nhan.values())
    return {
        "so": so,
        "nguoi_bao": len(bao),
        # Bao nhiêu người trong số đó chọn đúng `nhan`. App dựa vào đây để
        # không gọi một số là lừa đảo khi chỉ thiểu số nói vậy.
        "cung_nhan": sum(n == nhan for n in phieu_nhan.values()),
        "diem": diem,
        "trang_thai": tt,
        "nhan": nhan,
        # Lần báo spam gần nhất. Khiếu nại hay báo loại không làm nó mới lên.
        "cap_nhat": bao_gan_nhat,
    }


def tong_hop_loai(so, bao_caos, now_ms):
    """Loại người gọi được hầu hết người báo chọn, None nếu chưa đủ căn cứ.

    Ngặt hơn báo spam vì sai ở đây nguy hiểm hơn: kẻ lừa đảo muốn số của mình
    hiện là "Ngân hàng". Số đã bị gắn nhãn spam thì không có loại, và báo spam
    được tính là phiếu chống.
    """
    if so in ALLOWLIST or tong_hop(so, bao_caos, now_ms):
        return None
    phieu = {}
    for b in bao_caos:
        nhan = b.get("nhan")
        loai = nhan if nhan in LOAI_HOP_LE else None
        if loai is None and nhan != LOAI_KHAC and b.get("phan_bien"):
            continue
        w = trong_so(b, now_ms)
        if w > phieu.get(b["tai_khoan"], (0.0, None))[0]:
            phieu[b["tai_khoan"]] = (w, loai)
    diem, dem = {}, {}
    for w, loai in phieu.values():
        diem[loai] = diem.get(loai, 0.0) + w
        dem[loai] = dem.get(loai, 0) + 1
    for loai in LOAI_HOP_LE:
        if (
            dem.get(loai, 0) >= TOI_THIEU_NGUOI_BAO
            and round(diem[loai], 3) >= MOC_NGHI_NGO
            and diem[loai] >= TI_LE_DONG_THUAN * sum(diem.values())
        ):
            return {"so": so, "nguoi_bao": dem[loai], "loai": loai}
    return None


def _nhan_nhieu_phieu(nhans):
    dem = {}
    for n in nhans:
        dem[n] = dem.get(n, 0) + 1
    # Hoà phiếu thì lấy nhãn có tên nhỏ nhất, cho kết quả ổn định giữa các lần chạy.
    return min(sorted(dem), key=lambda n: (-dem[n], n)) if dem else NHAN_MAC_DINH
