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

    def test_dem_nguoi_chon_nhan_nhieu_nhat(self):
        rs = [bao("a", nhan="lua_dao"), bao("b", nhan="lua_dao"),
              bao("c", nhan="quang_cao"), bao("d", nhan="doi_no"),
              bao("e", nhan="khac")]
        r = scoring.tong_hop("0877123456", rs, NOW)
        self.assertEqual((r["nhan"], r["cung_nhan"], r["nguoi_bao"]),
                         ("lua_dao", 2, 5))

    def test_lan_bao_gan_nhat_bo_qua_khieu_nai_va_loai(self):
        rs = [bao(c, ngay=NOW - 9 * NGAY) for c in "abcde"]
        rs += [bao("f", ngay=NOW - 5 * NGAY),
               bao("g", phan_bien=True, nhan="khac"),
               bao("h", phan_bien=True, nhan="giao_hang")]
        self.assertEqual(scoring.tong_hop("0877123456", rs, NOW)["cap_nhat"],
                         NOW - 5 * NGAY)

    def test_nhan_la_bi_quy_ve_khac(self):
        rs = [bao(c, nhan="bia-dat") for c in "abc"]
        self.assertEqual(scoring.tong_hop("0877123456", rs, NOW)["nhan"], "khac")

    def test_tin_cay_thap_lam_giam_diem(self):
        rs = [bao(c, tin_cay=0.2) for c in "abcdef"]
        self.assertIsNone(scoring.tong_hop("0877123456", rs, NOW))

    def test_bao_cao_qua_cu_thi_het_tac_dung(self):
        rs = [bao(c, ngay=NOW - 900 * NGAY) for c in "abcdef"]
        self.assertIsNone(scoring.tong_hop("0877123456", rs, NOW))


class TestLoai(unittest.TestCase):
    SO = "0877123456"

    def loai(self, rs, so=SO):
        return scoring.tong_hop_loai(so, rs, NOW)

    def phieu(self, tks, nhan="giao_hang", **kw):
        return [bao(c, nhan=nhan, phan_bien=True, **kw) for c in tks]

    def test_ba_nguoi_cung_loai(self):
        self.assertEqual(self.loai(self.phieu("abc")),
                         {"so": self.SO, "nguoi_bao": 3, "loai": "giao_hang"})

    def test_hai_nguoi_hoac_nhap_tay_thi_chua_du(self):
        self.assertIsNone(self.loai(self.phieu("ab")))
        self.assertIsNone(self.loai(self.phieu("abc", nguon="nhap_tay")))

    def test_mot_nguoi_bao_nhieu_lan_chi_tinh_mot(self):
        self.assertIsNone(self.loai(self.phieu("aaaaaa")))

    def test_khong_qua_ban_thi_khong_gan(self):
        self.assertIsNone(
            self.loai(self.phieu("abc") + self.phieu("def", "ngan_hang")))

    def test_so_spam_khong_duoc_mang_ten_ngan_hang(self):
        rs = [bao(c, nhan="lua_dao") for c in "abc"]
        self.assertIsNone(self.loai(rs + self.phieu("defghijk", "ngan_hang")))

    def test_bao_spam_la_phieu_chong(self):
        """Hai người báo lừa đảo chưa đủ gắn nhãn spam, nhưng đủ để không
        hiện số đó là ngân hàng."""
        rs = [bao(c, nhan="lua_dao") for c in "ab"]
        self.assertIsNone(scoring.tong_hop(self.SO, rs, NOW))
        self.assertIsNone(self.loai(rs + self.phieu("cde", "ngan_hang")))

    def test_loai_khong_dung_vao_diem_spam(self):
        rs = [bao(c) for c in "abcdef"]
        self.assertEqual(
            scoring.tong_hop(self.SO, rs, NOW),
            scoring.tong_hop(self.SO, rs + self.phieu("ghij"), NOW))

    def test_khac_la_phieu_chong_va_khong_cong_bo(self):
        self.assertIsNone(self.loai(self.phieu("abcdef", "loai_khac")))
        self.assertIsNone(
            self.loai(self.phieu("abc") + self.phieu("de", "loai_khac")))

    def test_khac_khong_dung_vao_diem_spam(self):
        rs = [bao(c) for c in "abcdef"]
        self.assertEqual(
            scoring.tong_hop(self.SO, rs, NOW),
            scoring.tong_hop(self.SO, rs + self.phieu("gh", "loai_khac"), NOW))

    def test_chi_tiet_khong_ra_kho_cong_khai(self):
        rs = [bao(c, so="0877000001", nhan="lua_dao", chi_tiet="bi mat")
              for c in "abc"]
        rs += [{**b, "so": "0877000002", "chi_tiet": "bi mat"}
               for b in self.phieu("abc")]
        numbers, loai = community.dung_kho(rs, NOW)
        self.assertEqual((len(numbers), len(loai)), (1, 1))
        self.assertNotIn("bi mat", repr((numbers, loai)))

    def test_cong_bo_moi_nhan_khi_qua_nua_dong_y(self):
        rs = []
        for so, nhans in {
            "0877000001": ["lua_dao"] * 3,
            "0877000002": ["quang_cao"] * 6,
            "0877000003": ["doi_no"] * 6,
            "0877000004": ["khac"] * 6,
            # Lừa đảo nhiều phiếu nhất nhưng chỉ đúng một nửa.
            "0877000005": ["lua_dao"] * 3 + ["quang_cao"] * 2 + ["khac"],
        }.items():
            rs += [bao(str(i), so=so, nhan=n) for i, n in enumerate(nhans)]
        rs += [{**b, "so": "0877000006"} for b in self.phieu("abc")]
        numbers, loai = community.dung_kho(rs, NOW)
        self.assertEqual([(n["so"], n["nhan"]) for n in numbers], [
            ("0877000001", "lua_dao"), ("0877000002", "quang_cao"),
            ("0877000003", "doi_no"), ("0877000004", "khac")])
        self.assertEqual(loai, [
            {"so": "0877000006", "nguoi_bao": 3, "loai": "giao_hang"}])

    def test_version_chi_tang_khi_noi_dung_doi(self):
        kho = community.kho_moi(None, [], [])
        self.assertEqual(kho["version"], 2)
        self.assertIsNone(community.kho_moi(kho, [], []))
        self.assertEqual(community.kho_moi(kho, [{"so": "1"}], [])["version"], 3)


class TestKhieuNai(unittest.TestCase):
    SO = "0877123456"

    def khieu(self, tks, **kw):
        return [bao(c, nhan="khac", phan_bien=True, so=self.SO, **kw)
                for c in tks]

    def bao3(self):
        return [bao(c, so=self.SO) for c in "abc"]

    def test_hai_nguoi_tung_nghe_may_thi_het_nhan(self):
        mot = scoring.tong_hop(self.SO, self.bao3() + self.khieu("d"), NOW)
        self.assertEqual(mot["diem"], 2.2)
        self.assertEqual(mot["nguoi_bao"], 3)
        self.assertIsNone(
            scoring.tong_hop(self.SO, self.bao3() + self.khieu("de"), NOW))

    def test_tai_khoan_moi_nhap_tay_kho_xoa_nhan(self):
        """Kẻ gian lập 10 tài khoản mới để tự gỡ nhãn cho số của mình."""
        rs = self.bao3() + self.khieu(
            "defghijklm", nguon="nhap_tay", tai_khoan_tao=NOW)
        self.assertIsNotNone(scoring.tong_hop(self.SO, rs, NOW))

    def test_duyet_go_thi_bo_bao_cao_cu_nhung_van_tinh_bao_cao_moi(self):
        go = {self.SO: NOW - NGAY}
        cu = [{**b, "ngay": NOW - 2 * NGAY} for b in self.bao3()]
        khac = bao("a", so="0877000001", ngay=NOW - 2 * NGAY)
        self.assertEqual(community.bo_da_go(cu + [khac], go), [khac])
        moi = [bao(c, so="+84877123456", nhan="lua_dao") for c in "abc"]
        numbers, _ = community.dung_kho(community.bo_da_go(cu + moi, go), NOW)
        self.assertEqual([n["so"] for n in numbers], [self.SO])


class TestDanhSachLoai(unittest.TestCase):
    def test_moi_noi_giong_nhau(self):
        root = pathlib.Path(__file__).resolve().parent.parent
        for f in ("lib/models/caller.dart", "firestore.rules",
                  "android/app/src/main/kotlin/vn/thanh/chandauso/CallerInfo.kt"):
            text = (root / f).read_text("utf-8")
            for n in scoring.LOAI_HOP_LE + scoring.NHAN_HOP_LE:
                self.assertRegex(text, f"['\"]{n}['\"]", f"{f}: {n}")

    def test_khac_co_o_app_va_rules(self):
        root = pathlib.Path(__file__).resolve().parent.parent
        for f in ("lib/models/caller.dart", "firestore.rules"):
            self.assertIn(f"'{scoring.LOAI_KHAC}'", (root / f).read_text("utf-8"), f)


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
