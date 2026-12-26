package vn.thanh.chandauso

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PrefixMatcherTest {
    private val any = PrefixMatcher.ANY_LENGTH
    private fun matcher(vararg rules: Pair<String, Int>) =
        PrefixMatcher().apply { rules.forEach { (p, x) -> add(p, x) } }

    @Test fun chuanHoaCacDinhDangVietNam() {
        for (raw in listOf("0708123456", "+84708123456", "84708123456", "0084708123456", "070 812 3456", "070-812.3456")) {
            assertEquals("0708123456", PrefixMatcher.normalize(raw))
        }
    }

    @Test fun dauSo07ChanMoiDinhDang() {
        val m = matcher("07" to any)
        for (raw in listOf("0708123456", "+84708123456", "84708123456", "070 812 3456")) assertEquals("07*", m.match(raw))
    }

    @Test fun khongChanSoNgoaiDauSo() {
        val m = matcher("07" to any)
        for (raw in listOf("0908123456", "+84908123456", "02412345678")) assertNull(m.match(raw))
    }

    @Test fun dauSoCoDinhVaQuocTe() {
        assertEquals("024*", matcher("024" to any).match("02438123456"))
        assertEquals("+1*", matcher("+1" to any).match("+12025550123"))
        assertNull(matcher("+7" to any).match("+12025550123"))
    }

    @Test fun soRongHoacKhongCoSo() {
        assertNull(matcher("07" to any).match(null))
        assertNull(matcher("07" to any).match(""))
        assertNull(matcher().match("0708123456"))
    }

    @Test fun dungSoChuSoX() {
        val m = matcher("0868" to 6, "1900" to 4, "0912345678" to 0)
        assertEquals("0868xxxxxx", m.match("+84868123456"))
        assertNull(m.match("08681234567"))
        assertNull(m.match("086812345"))
        assertEquals("1900xxxx", m.match("19001234"))
        assertNull(m.match("1900123456"))
        assertEquals("0912345678", m.match("0912345678"))
    }

    @Test fun traVeQuyTacCuTheNhat() {
        val m = matcher("07" to any, "0708" to 6)
        assertEquals("0708xxxxxx", m.match("0708123456"))
        assertEquals("07*", m.match("0778899000"))
    }

    @Test fun quyTacSaiBiBoQua() {
        assertNull(matcher("" to any, "0a" to any, "07" to 40, "07" to -2).match("0708123456"))
    }

    /** Yêu cầu: 10.000 quy tắc, một lần so khớp dưới 5 ms. */
    @Test fun hieuNang10000QuyTac() {
        val m = PrefixMatcher()
        for (i in 0 until 10_000) m.add("08" + i.toString().padStart(5, '0'), 3)
        val numbers = List(10_000) { "+848" + (it * 7919L % 100_000_000).toString().padStart(8, '0') }
        numbers.forEach(m::match)
        val times = LongArray(numbers.size) { i ->
            val t = System.nanoTime(); m.match(numbers[i]); System.nanoTime() - t
        }.sorted()
        val p99 = times[times.size * 99 / 100] / 1e6
        println("BENCH 10.000 quy tắc: trung vị ${times[times.size / 2] / 1e6} ms, p99 $p99 ms, max ${times.last() / 1e6} ms")
        assertTrue("p99 = $p99 ms", p99 < 5)
    }

    @Test
    fun `chi quy tac dich danh moi thang bo so uy tin`() {
        val so = "02473000000"
        assertTrue(RuleStore.isExact(so, so))
        assertTrue(RuleStore.isExact("$so*", so))
        assertFalse(RuleStore.isExact("024xxxxxxxx", so))
        assertFalse(RuleStore.isExact("024*", so))
        assertFalse(RuleStore.isExact(null, so))
    }

    @Test
    fun `so chan rieng thang quy tac theo dai va theo dau so`() {
        val so = "0868123456"
        val m = matcher("0868" to 6, "086" to any, so to 0)
        assertEquals(so, m.match(so))
        assertTrue(RuleStore.isExact(m.match(so), so))
        assertEquals("0868xxxxxx", m.match("0868123457"))
    }
}
