"""Test bộ chấm điểm. Chạy: python3 tool/test_scoring.py"""
import datetime
import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "functions"))
import scoring  # noqa: E402
import community  # noqa: E402

NOW = 1_766_000_000_000
NGAY = scoring.MOT_NGAY_MS


def bao(tk, nguon="cuoc_goi", ngay=NOW, nhan="quang_cao", **kw):
    r = {"tai_khoan": tk, "nguon": nguon, "ngay": ngay, "nhan": nhan,
         "tai_khoan_tao": NOW - 365 * NGAY}
    r.update(kw)
    return r


class TestSuyGiam(unittest.TestCase):
    def test_moi_thi_nguyen_trong_so(self):
        self.assertAlmostEqual(scoring.he_so_thoi_gian(0), 1.0)

    def test_chin_muoi_ngay_con_mot_nua(self):
        self.assertAlmostEqual(scoring.he_so_thoi_gian(90), 0.5)

    def test_bao_cao_cu_nhe_hon(self):
        moi = scoring.trong_so(bao("a"), NOW)
        cu = scoring.trong_so(bao("a", ngay=NOW - 90 * NGAY), NOW)
        self.assertAlmostEqual(cu, moi / 2)


class TestTrongSo(unittest.TestCase):
    def test_nhap_tay_nhe_hon_cuoc_goi_that(self):
        self.assertLess(
            scoring.trong_so(bao("a", nguon="nhap_tay"), NOW),
            scoring.trong_so(bao("a"), NOW),
        )

    def test_tai_khoan_moi_bi_ha_trong_so(self):
        tre = bao("a", tai_khoan_tao=NOW - NGAY)
        self.assertAlmostEqual(scoring.trong_so(tre, NOW), 0.3)

    def test_nguon_la_khong_duoc_tinh(self):
        self.assertEqual(scoring.trong_so(bao("a", nguon="bia"), NOW), 0.0)


class TestTrangThai(unittest.TestCase):
    def test_duoi_nguong_nguoi_bao_thi_khong_gan_nhan(self):
        self.assertIsNone(scoring.trang_thai(99.0, 2))

    def test_du_nguoi_nhung_diem_thap(self):
        self.assertIsNone(scoring.trang_thai(1.0, 5))

    def test_nghi_ngo_va_spam(self):
        self.assertEqual(scoring.trang_thai(3.0, 3), scoring.NGHI_NGO)
        self.assertEqual(scoring.trang_thai(6.0, 6), scoring.SPAM)


class TestTongHop(unittest.TestCase):
    def test_ba_nguoi_bao_that_thi_thanh_nghi_ngo(self):
        r = scoring.tong_hop("0877123456", [bao("a"), bao("b"), bao("c")], NOW)
        self.assertEqual(r["trang_thai"], scoring.NGHI_NGO)
        self.assertEqual(r["nguoi_bao"], 3)
        self.assertEqual(r["nhan"], "quang_cao")

    def test_sau_nguoi_bao_that_thi_thanh_spam(self):
        rs = [bao(c) for c in "abcdef"]
        self.assertEqual(
            scoring.tong_hop("0877123456", rs, NOW)["trang_thai"], scoring.SPAM
        )

    def test_lech_thoi_gian_nho_khong_lam_tut_hang(self):
        """Báo cách đây một giây vẫn phải là spam: điểm công bố và trạng
        thái phải tính trên cùng một con số đã làm tròn."""
        rs = [bao(c, ngay=NOW - 1000) for c in "abcdef"]
        r = scoring.tong_hop("0877123456", rs, NOW)
        self.assertEqual(r["diem"], 6.0)
        self.assertEqual(r["trang_thai"], scoring.SPAM)

    def test_mot_nguoi_bao_nhieu_lan_chi_tinh_mot(self):
        rs = [bao("a") for _ in range(20)]
        self.assertIsNone(scoring.tong_hop("0877123456", rs, NOW))

    def test_phan_bien_tru_diem(self):
        rs = [bao(c) for c in "abcdef"]
        co_phan = rs + [bao(c, phan_bien=True) for c in "ghij"]
        self.assertLess(
            scoring.tong_hop("0877123456", co_phan, NOW)["diem"],
            scoring.tong_hop("0877123456", rs, NOW)["diem"],
        )

    def test_allowlist_khong_bao_gio_bi_gan_nhan(self):
        rs = [bao(c) for c in "abcdefghij"]
        self.assertIsNone(scoring.tong_hop("113", rs, NOW))

    def test_nhan_lay_theo_da_so(self):
        rs = [bao("a", nhan="lua_dao"), bao("b", nhan="lua_dao"),
              bao("c", nhan="quang_cao")]
        self.assertEqual(
            scoring.tong_hop("0877123456", rs, NOW)["nhan"], "lua_dao"
        )

    def test_nhan_la_bi_quy_ve_khac(self):
        rs = [bao(c, nhan="bia-dat") for c in "abc"]
        self.assertEqual(scoring.tong_hop("0877123456", rs, NOW)["nhan"], "khac")

    def test_tin_cay_thap_lam_giam_diem(self):
        rs = [bao(c, tin_cay=0.2) for c in "abcdef"]
        self.assertIsNone(scoring.tong_hop("0877123456", rs, NOW))

    def test_bao_cao_qua_cu_thi_het_tac_dung(self):
        rs = [bao(c, ngay=NOW - 900 * NGAY) for c in "abcdef"]
        self.assertIsNone(scoring.tong_hop("0877123456", rs, NOW))


class TestChuanHoa(unittest.TestCase):
    """Phải khớp normalizePhone (Dart) và PrefixMatcher.normalize (Kotlin)."""

    def test_cac_dinh_dang_viet_nam(self):
        for raw in ("0877123456", "+84877123456", "84877123456",
                    "0084877123456", "087 712 3456", "087-712.3456"):
            self.assertEqual(scoring.chuan_hoa(raw), "0877123456", raw)

    def test_so_quoc_te_giu_nguyen(self):
        self.assertEqual(scoring.chuan_hoa("+12025550123"), "+12025550123")

    def test_84_ngan_khong_bi_doi(self):
        self.assertEqual(scoring.chuan_hoa("8412345"), "8412345")


class TestTuFirestore(unittest.TestCase):
    T = datetime.datetime(2026, 1, 1, tzinfo=datetime.timezone.utc)

    def bao(self, **kw):
        return {"so": "0877123456", "tai_khoan": "a", "nguon": "cuoc_goi",
                "ngay": self.T, **kw}

    def test_doi_gio_va_ghep_tai_khoan(self):
        r, = community.tu_firestore([self.bao()], {"a": {"tao": self.T}})
        self.assertEqual(r["ngay"], 1_767_225_600_000)
        self.assertEqual(r["tai_khoan_tao"], 1_767_225_600_000)
        self.assertEqual(r["tin_cay"], 1.0)

    def test_tin_cay_trong_bao_cao_bi_bo_qua(self):
        r, = community.tu_firestore(
            [self.bao(tin_cay=99)], {"a": {"tao": self.T, "tin_cay": 0.2}})
        self.assertEqual(r["tin_cay"], 0.2)

    def test_khong_co_tai_khoan_thi_bo(self):
        self.assertEqual(community.tu_firestore([self.bao()], {}), [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
