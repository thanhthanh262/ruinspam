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
        verdict.caller?.let(::show)
    }

    /**
     * Hiện tên, loại hoặc cảnh báo spam của số đang gọi. Cố ý không chặn: dữ liệu
     * cộng đồng có thể sai, mà chặn nhầm thì người dùng mất một cuộc gọi thật.
     */
    private fun show(c: CallerInfo) {
        val spam = c.warn?.let { getString(R.string.caller_spam, it.reports) }
        val own = CallerInfo.kindLabel(c.ownKind)?.let(::getString)
        when (c.source) {
            CallerInfo.Source.NAME ->
                notifyCaller(c.number, c.name!!, listOfNotNull(c.number, own, spam))
            CallerInfo.Source.OWN_KIND ->
                notifyCaller(c.number, own!!, listOfNotNull(c.number, getString(R.string.caller_own), spam))
            CallerInfo.Source.SPAM -> warn(c.warn!!)
            CallerInfo.Source.COMMUNITY_KIND -> notifyCaller(
                c.number,
                getString(R.string.caller_maybe, getString(CallerInfo.kindLabel(c.communityKind)!!)),
                listOf(c.number, getString(R.string.caller_unverified, c.kindReports)),
            )
            null -> Unit
        }
    }

    private fun notifyCaller(number: String, title: String, lines: List<String>) {
        if (!canNotify()) return
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(
            NotificationChannel(CALLER_CHANNEL, getString(R.string.caller_channel), NotificationManager.IMPORTANCE_HIGH)
                // Máy đang đổ chuông rồi, không kêu hay rung thêm.
                .apply { setSound(null, null); enableVibration(false) }
        )
        val text = lines.joinToString(" · ")
        nm.notify(
            number.hashCode() + 1,
            Notification.Builder(this, CALLER_CHANNEL)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setAutoCancel(true)
                .setContentIntent(open(MainActivity.ACTION_SHOW_NUMBER, number))
                .build()
        )
    }

    private fun open(action: String, number: String): PendingIntent = PendingIntent.getActivity(
        this, number.hashCode(),
        Intent(this, MainActivity::class.java)
            .setAction(action)
            .putExtra(MainActivity.EXTRA_NUMBER, number)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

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
                .setContentIntent(open(MainActivity.ACTION_SHOW_NUMBER, w.number))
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
        nm.notify(
            number.hashCode(),
            Notification.Builder(this, CHANNEL)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(getString(R.string.suggest_title))
                .setContentText(getString(R.string.suggest_text, number))
                .setAutoCancel(true)
                .setContentIntent(open(MainActivity.ACTION_BLOCK_SIMILAR, number))
                .addAction(
                    Notification.Action.Builder(
                        null,
                        getString(R.string.suggest_name),
                        open(MainActivity.ACTION_SHOW_NUMBER, number),
                    ).build()
                )
                .build()
        )
    }

    private companion object {
        const val CHANNEL = "suggest"
        const val WARN_CHANNEL = "warn"
        const val CALLER_CHANNEL = "caller"
    }
}
