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
        val (title, lines) = when (c.source) {
            CallerInfo.Source.NAME -> c.name!! to listOfNotNull(c.number, own, spam)
            CallerInfo.Source.OWN_KIND ->
                own!! to listOfNotNull(c.number, getString(R.string.caller_own), spam)
            CallerInfo.Source.SPAM -> c.warn!!.let {
                spamTitle(it) to
                    listOf(getString(R.string.warn_text, it.number, it.reports))
            }
            CallerInfo.Source.COMMUNITY_KIND ->
                getString(R.string.caller_reported, getString(CallerInfo.kindLabel(c.communityKind)!!)) to
                    listOf(c.number, getString(R.string.caller_unverified, c.kindReports))
            null -> return
        }
        val text = lines.joinToString(" · ")
        // Cửa sổ nổi nằm trên màn hình gọi đã có sẵn số, nên chỉ ghi điều mới cho gọn.
        // Câu đầy đủ vẫn ở thông báo.
        val short = when (c.source) {
            CallerInfo.Source.NAME -> listOfNotNull(own, spam)
            CallerInfo.Source.OWN_KIND -> listOfNotNull(getString(R.string.caller_own), spam)
            CallerInfo.Source.SPAM -> listOf(getString(R.string.caller_reports, c.warn!!.reports))
            else -> listOfNotNull(
                getString(R.string.caller_reports, c.kindReports),
                getString(R.string.caller_no_otp).takeIf { c.communityKind in CallerInfo.OTP_KINDS },
            )
        }
        val overlay = try {
            CallerOverlay.show(this, title, short.joinToString(" · "), spam = c.warn != null)
        } catch (e: Exception) {
            Log.e("BlockScreeningService", "Lỗi cửa sổ nổi", e)
            false
        }
        // Có cửa sổ nổi thì thông báo chỉ nằm im trong khay, để bấm sau cuộc gọi.
        notifyCaller(
            when {
                overlay -> quietChannel()
                c.source == CallerInfo.Source.SPAM -> warnChannel()
                else -> callerChannel()
            },
            c.number, title, text,
        )
    }

    /** "Làm phiền khác" không nói được gì, nên chỉ ghi là bị báo spam. */
    private fun spamTitle(w: Warn): String {
        val label = CallerInfo.kindLabel(w.label)?.takeIf { w.label != "khac" }
        return when {
            label != null -> getString(R.string.caller_reported, getString(label))
            w.spam -> getString(R.string.warn_title_spam)
            else -> getString(R.string.warn_title)
        }
    }

    private fun quietChannel() = NotificationChannel(
        QUIET_CHANNEL, getString(R.string.quiet_channel), NotificationManager.IMPORTANCE_LOW,
    )

    private fun warnChannel() = NotificationChannel(
        WARN_CHANNEL, getString(R.string.warn_channel), NotificationManager.IMPORTANCE_HIGH,
    )

    private fun callerChannel() = NotificationChannel(
        CALLER_CHANNEL, getString(R.string.caller_channel), NotificationManager.IMPORTANCE_HIGH,
    ).apply {
        // Máy đang đổ chuông rồi, không kêu hay rung thêm.
        setSound(null, null)
        enableVibration(false)
    }

    private fun notifyCaller(channel: NotificationChannel, number: String, title: String, text: String) {
        if (!canNotify()) return
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(channel)
        nm.notify(
            number.hashCode() + 1,
            Notification.Builder(this, channel.id)
                .setSmallIcon(R.drawable.ic_notification)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setAutoCancel(true)
                .setContentIntent(open(MainActivity.ACTION_SHOW_NUMBER, number))
                .addAction(nameAction(number))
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

    /** Nút mở màn "Đặt tên hoặc báo số" với số này điền sẵn. */
    private fun nameAction(number: String): Notification.Action = Notification.Action.Builder(
        null, getString(R.string.suggest_name), open(MainActivity.ACTION_SHOW_NUMBER, number),
    ).build()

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
                .addAction(nameAction(number))
                .build()
        )
    }

    private companion object {
        const val CHANNEL = "suggest"
        const val WARN_CHANNEL = "warn"
        const val CALLER_CHANNEL = "caller"
        const val QUIET_CHANNEL = "caller_quiet"
    }
}
