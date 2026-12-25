package vn.thanh.chandauso

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import vn.thanh.chandauso.CallerInfo.Source

class CallerInfoTest {
    private val so = "0877123456"
    private val spam = Warn(so, 5, "lua_dao", true)

    @Test
    fun khongBietGiThiKhongHien() {
        assertNull(CallerInfo(so).source)
        assertNull(CallerInfo(so, name = " ").source)
    }

    @Test
    fun tenTuDatDungTruocMoiThu() {
        val c = CallerInfo(so, "Shipper quen", "giao_hang", spam, "ngan_hang", 9)
        assertEquals(Source.NAME, c.source)
    }

    @Test
    fun loaiTuGhiDungTruocCongDong() {
        assertEquals(Source.OWN_KIND, CallerInfo(so, ownKind = "benh_vien", warn = spam).source)
    }

    @Test
    fun baoSpamDungTruocLoaiCuaCongDong() {
        val c = CallerInfo(so, warn = spam, communityKind = "ngan_hang", kindReports = 9)
        assertEquals(Source.SPAM, c.source)
    }

    @Test
    fun loaiKhacKhongCheThongTinCongDong() {
        assertNull(CallerInfo(so, ownKind = "loai_khac").source)
        assertEquals(Source.SPAM, CallerInfo(so, ownKind = "loai_khac", warn = spam).source)
        assertEquals(Source.NAME, CallerInfo(so, name = "Anh Ba", ownKind = "loai_khac").source)
    }

    @Test
    fun loaiLaThiCoiNhuKhongBiet() {
        assertNull(CallerInfo(so, communityKind = "loai_moi", kindReports = 9).source)
        assertNotNull(CallerInfo.kindLabel("cua_hang"))
    }
}
