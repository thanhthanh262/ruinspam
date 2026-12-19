package vn.thanh.chandauso

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PrefixMatcherTest {

    @Test fun chuanHoaCacDinhDangVietNam() {
        assertEquals("0708123456", PrefixMatcher.normalize("0708123456"))
        assertEquals("0708123456", PrefixMatcher.normalize("+84708123456"))
        assertEquals("0708123456", PrefixMatcher.normalize("84708123456"))
        assertEquals("0708123456", PrefixMatcher.normalize("0084708123456"))
        assertEquals("0708123456", PrefixMatcher.normalize("070 812 3456"))
        assertEquals("0708123456", PrefixMatcher.normalize("070-812.3456"))
    }

    @Test fun dauSo07ChanMoiDinhDang() {
        val ps = listOf("07")
        assertEquals("07", PrefixMatcher.match("0708123456", ps))
        assertEquals("07", PrefixMatcher.match("+84708123456", ps))
        assertEquals("07", PrefixMatcher.match("84708123456", ps))
        assertEquals("07", PrefixMatcher.match("070 812 3456", ps))
    }

    @Test fun khongChanSoNgoaiDauSo() {
        val ps = listOf("07")
        assertNull(PrefixMatcher.match("0908123456", ps))
        assertNull(PrefixMatcher.match("+84908123456", ps))
        assertNull(PrefixMatcher.match("02412345678", ps))
    }

    @Test fun dauSoCoDinhVaQuocTe() {
        assertEquals("024", PrefixMatcher.match("02438123456", listOf("024")))
        assertEquals("+1", PrefixMatcher.match("+12025550123", listOf("+1")))
        assertNull(PrefixMatcher.match("+12025550123", listOf("+7")))
    }

    @Test fun soRongHoacKhongCoSo() {
        assertNull(PrefixMatcher.match(null, listOf("07")))
        assertNull(PrefixMatcher.match("", listOf("07")))
        assertNull(PrefixMatcher.match("0708123456", emptyList()))
    }

    @Test fun nhieuDauSoThiTraVeCaiKhop() {
        val ps = listOf("024", "07", "+1")
        assertEquals("07", PrefixMatcher.match("0778899000", ps))
        assertEquals("024", PrefixMatcher.match("0243999111", ps))
    }
}
