package vn.thanh.chandauso

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.telecom.Call
import android.telecom.CallScreeningService
import android.app.Notification
import android.util.Log

/**
 * Hệ thống chỉ gọi service này cho CUỘC GỌI ĐẾN khi app giữ vai trò chặn cuộc gọi mặc định.
 * Không kiểm tra details.callDirection: một số máy (Samsung, Xiaomi...) báo DIRECTION_UNKNOWN
 * thay vì DIRECTION_INCOMING, khiến việc kiểm tra đó bỏ sót cuộc gọi cần chặn.
 *
 * App không xin READ_CONTACTS, nên hệ thống không chuyển cuộc gọi từ danh bạ tới đây:
 * người trong danh bạ không bao giờ bị chặn.
 */
class BlockScreeningService : CallScreeningService() {
    override fun onScreenCall(details: Call.Details) {
        val number = details.handle?.schemeSpecificPart
        val verdict = try {
            RuleStore(this).check(number)
        } catch (e: Exception) {
            // Thà để lọt một cuộc gọi rác còn hơn để hệ thống chờ hết giờ.
            Log.e("BlockScreeningService", "Lỗi khi kiểm tra số", e)
            Verdict(null, skipCallLog = false, suggest = false)
        }
        val response = CallResponse.Builder()
        if (verdict.pattern != null) {
            response.setDisallowCall(true)
                .setRejectCall(true)
                .setSkipCallLog(verdict.skipCallLog)
                .setSkipNotification(true)
        }
        respondToCall(details, response.build())
        if (verdict.suggest && !number.isNullOrBlank()) suggest(number)
        verdict.warn?.let(::warn)
    }

    /**
     * Cảnh báo số đã bị cộng đồng báo spam. Cố ý không chặn: dữ liệu cộng đồng
     * có thể sai, mà chặn nhầm thì người dùng mất một cuộc gọi thật.
     */
    private fun warn(w: Warn) {
        if (!canNotify()) return
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(WARN_CHANNEL, getString(R.string.warn_channel), NotificationManager.IMPORTANCE_HIGH)
        )
        val title = if (w.spam) R.string.warn_title_spam else R.string.warn_title
        nm.notify(
            w.number.hashCode() + 1,
            Notification.Builder(this, WARN_CHANNEL)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(getString(title))
                .setContentText(getString(R.string.warn_text, w.number, w.reports))
                .setAutoCancel(true)
                .build()
        )
    }

    private fun canNotify(): Boolean = Build.VERSION.SDK_INT < 33 ||
        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    /** Thông báo im lặng "Chặn số tương tự?"; bấm vào thì mở màn hình thêm quy tắc. */
    private fun suggest(number: String) {
        if (!canNotify()) return
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, getString(R.string.suggest_channel), NotificationManager.IMPORTANCE_LOW)
        )
        val open = Intent(this, MainActivity::class.java)
            .setAction(MainActivity.ACTION_BLOCK_SIMILAR)
            .putExtra(MainActivity.EXTRA_NUMBER, number)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val id = number.hashCode()
        nm.notify(
            id,
            Notification.Builder(this, CHANNEL)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(getString(R.string.suggest_title))
                .setContentText(getString(R.string.suggest_text, number))
                .setAutoCancel(true)
                .setContentIntent(
                    PendingIntent.getActivity(
                        this, id, open,
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    )
                )
                .build()
        )
    }

    private companion object {
        const val CHANNEL = "suggest"
        const val WARN_CHANNEL = "warn"
    }
}
