package vn.thanh.chandauso

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

/**
 * Khi nào thì cất cửa sổ nổi. App không xin quyền đọc trạng thái điện thoại nên
 * chỉ đoán qua chế độ âm thanh của máy, thứ ai cũng đọc được.
 */
class OverlayLifetime(private val startMode: Int) {
    private var rang = startMode == AudioManager.MODE_RINGTONE

    fun shouldHide(mode: Int, elapsedMs: Long): Boolean {
        if (elapsedMs >= MAX_MS) return true
        if (mode == AudioManager.MODE_RINGTONE) { rang = true; return false }
        // Hết chuông (nghe máy, từ chối hoặc gọi nhỡ), hoặc nghe máy lúc đang im lặng.
        // Đang gọi dở mà có cuộc thứ hai thì chế độ không đổi, chỉ còn cách chờ hết giờ.
        return rang || mode != startMode
    }

    companion object { const val MAX_MS = 40_000L }
}

/** Thẻ nổi đè lên màn hình cuộc gọi. Chỉ chạm vào trên main thread. */
object CallerOverlay {
    private const val TICK_MS = 500L
    private val handler = Handler(Looper.getMainLooper())
    private var hide: (() -> Unit)? = null

    /** Trả false nếu không vẽ được; bên gọi phải lùi về thông báo nổi. */
    fun show(context: Context, title: String, text: String, spam: Boolean): Boolean {
        val app = context.applicationContext
        if (!Settings.canDrawOverlays(app)) return false
        hide?.invoke()
        val wm = app.getSystemService(WindowManager::class.java)
        val audio = app.getSystemService(AudioManager::class.java)
        val view = card(app, title, text, spam)
        try {
            wm.addView(view, params(app))
        } catch (e: Exception) {
            // Máy một số hãng chặn cửa sổ nổi bằng quyền riêng.
            Log.w("CallerOverlay", "Không vẽ được cửa sổ nổi", e)
            return false
        }
        val start = SystemClock.elapsedRealtime()
        val life = OverlayLifetime(audio.mode)
        val tick = object : Runnable {
            override fun run() {
                if (life.shouldHide(audio.mode, SystemClock.elapsedRealtime() - start)) hide?.invoke()
                else handler.postDelayed(this, TICK_MS)
            }
        }
        hide = {
            hide = null
            handler.removeCallbacks(tick)
            try { wm.removeViewImmediate(view) } catch (e: Exception) { Log.w("CallerOverlay", "Không gỡ được cửa sổ nổi", e) }
        }
        handler.postDelayed(tick, TICK_MS)
        return true
    }

    private fun params(c: Context) = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
        // Không nhận bàn phím, chạm ngoài thẻ vẫn tới màn hình cuộc gọi.
        @Suppress("DEPRECATION")
        (WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED),
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP
        // Dưới tên người gọi, trên các nút nghe và từ chối.
        y = c.resources.displayMetrics.heightPixels * 3 / 10
    }

    private fun card(c: Context, title: String, text: String, spam: Boolean): View {
        fun dp(v: Int) = TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP, v.toFloat(), c.resources.displayMetrics,
        ).toInt()
        fun line(s: String, size: Float, medium: Boolean = false) = TextView(c).apply {
            this.text = s
            setTextSize(TypedValue.COMPLEX_UNIT_SP, size)
            setTextColor(Color.WHITE)
            if (medium) typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        }
        val texts = LinearLayout(c).apply {
            orientation = LinearLayout.VERTICAL
            addView(line(title, 14f, medium = true).apply { maxLines = 2 })
            // Ghi tên app để người dùng biết thẻ này của ai.
            val from = listOf(c.getString(R.string.app_name), text).filter { it.isNotEmpty() }
            addView(line(from.joinToString(" · "), 12f).apply { maxLines = 2 })
        }
        val close = line("✕", 15f).apply {
            gravity = Gravity.CENTER
            contentDescription = c.getString(R.string.overlay_close)
            setOnClickListener { hide?.invoke() }
        }
        val icon = ImageView(c).apply {
            setImageResource(if (spam) R.drawable.ic_overlay_warning else R.drawable.ic_overlay_person)
            setPadding(dp(6), dp(6), dp(6), dp(6))
            background = GradientDrawable().apply {
                cornerRadius = dp(10).toFloat()
                setColor(if (spam) Color.WHITE else 0xFFEAF2F0.toInt())
            }
        }
        val card = LinearLayout(c).apply {
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(4), 0, dp(4))
            // Màu thương hiệu, không phải dấu an toàn: app không xác nhận được số nào an toàn.
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                if (spam) intArrayOf(0xFFA32A21.toInt(), 0xFF8E1B17.toInt())
                else intArrayOf(0xFF25645F.toInt(), 0xFF0A3F43.toInt()),
            ).apply { cornerRadius = dp(18).toFloat() }
            addView(icon, LinearLayout.LayoutParams(dp(30), dp(30)))
            addView(
                texts,
                LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                    marginStart = dp(10)
                },
            )
            // 48 dp là vùng chạm tối thiểu, và cũng là chiều cao của thẻ.
            addView(close, LinearLayout.LayoutParams(dp(48), dp(48)))
        }
        return LinearLayout(c).apply {
            setPadding(dp(12), 0, dp(12), 0)
            addView(card, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        }
    }
}
