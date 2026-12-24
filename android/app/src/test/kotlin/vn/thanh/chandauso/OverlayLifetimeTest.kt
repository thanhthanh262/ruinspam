package vn.thanh.chandauso

import android.media.AudioManager.MODE_IN_CALL
import android.media.AudioManager.MODE_NORMAL
import android.media.AudioManager.MODE_RINGTONE
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OverlayLifetimeTest {
    @Test
    fun hienTuTruocLucDoChuongToiKhiHetChuong() {
        val l = OverlayLifetime(MODE_NORMAL)
        assertFalse(l.shouldHide(MODE_NORMAL, 500))
        assertFalse(l.shouldHide(MODE_RINGTONE, 1_000))
        assertTrue(l.shouldHide(MODE_NORMAL, 1_500))
    }

    @Test
    fun ngheMayKhiDangImLangThiCat() {
        val l = OverlayLifetime(MODE_NORMAL)
        assertFalse(l.shouldHide(MODE_NORMAL, 5_000))
        assertTrue(l.shouldHide(MODE_IN_CALL, 5_500))
    }

    @Test
    fun cuocThuHaiKhiDangGoiThiVanHien() {
        val l = OverlayLifetime(MODE_IN_CALL)
        assertFalse(l.shouldHide(MODE_IN_CALL, 1_000))
        assertTrue(l.shouldHide(MODE_IN_CALL, OverlayLifetime.MAX_MS))
    }
}
