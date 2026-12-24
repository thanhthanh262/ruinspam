"""Test kho đầu số tổ chức. Chạy: python3 tool/test_to_chuc.py"""
import unittest

import to_chuc


def so(so="0911001091", **kw):
    return {"so": so, "ten": "A", "nganh": "", "chieu": "goi_ra", "muc_dich": "",
            "nguon": "to_chuc", "ngay_nguon": "2025-09-12", "ngay_xem": "",
            "link": "https://a.vn", "ghi_chu": "", **kw}


def gia(so, kieu="so"):
    return {"so": so, "kieu": kieu, "mao_danh": "A", "nguon": "A",
            "ngay_nguon": "", "link": "https://a.vn"}


def kiem(*cac_so, gia_danh=()):
    return to_chuc.kiem([{"id": "x", "ten": "X", "so": list(cac_so)}], list(gia_danh))


class TestKiem(unittest.TestCase):
    def test_du_lieu_dung_thi_qua(self):
        self.assertEqual(kiem(so(), so("02473045415"), so("19001234"), so("112")), [])

    def test_mat_so_0_vi_excel(self):
        self.assertTrue(kiem(so("911001091")))

    def test_chua_chuan_hoa(self):
        self.assertTrue(kiem(so("+84911001091")))

    def test_trung_so(self):
        self.assertTrue(kiem(so(), so()))

    def test_gia_danh_khong_duoc_trung_so_to_chuc(self):
        self.assertTrue(kiem(so(), gia_danh=[gia("0911001091")]))
        self.assertTrue(kiem(so(), gia_danh=[gia("0911", "dau_so")]))

    def test_thieu_nguon(self):
        self.assertTrue(kiem(so(link="")))

    def test_gia_tri_la(self):
        self.assertTrue(kiem(so(chieu="ra")))
        self.assertTrue(kiem(so(nguon="tin don")))


if __name__ == "__main__":
    unittest.main()
