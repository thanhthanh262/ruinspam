package vn.thanh.chandauso

import android.Manifest
import android.app.role.RoleManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Cầu nối Flutter ↔ Android. Phía Dart: lib/services/native.dart. */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingRole: MethodChannel.Result? = null
    private var pendingNotification: MethodChannel.Result? = null
    private var sharedText: String? = null
    private var pendingUrl: String? = null
    private var pendingNumber: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Khi Activity được tạo lại thì intent cũ đã xử lý rồi.
        if (savedInstanceState == null) {
            sharedText = readShared(intent)
            pendingUrl = readUrl(intent)
            pendingNumber = readNumber(intent)
        }
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        readUrl(intent)?.let {
            pendingUrl = it
            channel?.invokeMethod("urlReady", null)
            return
        }
        readNumber(intent)?.let {
            pendingNumber = it
            channel?.invokeMethod("numberReady", null)
            return
        }
        sharedText = readShared(intent) ?: return
        channel?.invokeMethod("sharedTextReady", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vn.thanh.chandauso/native").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "roleStatus" -> result.success(roleStatus())
                    "requestRole" -> requestRole(result)
                    "requestNotifications" -> requestNotifications(result)
                    "canOverlay" -> result.success(Settings.canDrawOverlays(this@MainActivity))
                    "openOverlaySettings" -> result.success(openOverlaySettings())
                    "canBiometric" -> result.success(canBiometric())
                    "authenticate" -> authenticate(call.argument("title"), call.argument("cancel"), result)
                    "reload" -> { RuleStore.invalidate(); result.success(null) }
                    "takeSharedText" -> { result.success(sharedText); sharedText = null }
                    "takeUrl" -> { result.success(pendingUrl); pendingUrl = null }
                    "takeNumber" -> { result.success(pendingNumber); pendingNumber = null }
                    "openUrl" -> result.success(openUrl(call.arguments as? String))
                    "legacy" -> result.success(
                        mapOf(
                            "enabled" to RuleStore.legacyEnabled(this@MainActivity),
                            "prefixes" to RuleStore.legacyPrefixes(this@MainActivity),
                        )
                    )
                    else -> result.notImplemented()
                }
            }
        }
    }

    private val roles get() = getSystemService(RoleManager::class.java)

    private fun roleStatus(): String = when {
        !roles.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING) -> "unavailable"
        roles.isRoleHeld(RoleManager.ROLE_CALL_SCREENING) -> "held"
        else -> "missing"
    }

    private fun requestRole(result: MethodChannel.Result) {
        if (roleStatus() != "missing" || pendingRole != null) { result.success(roleStatus()); return }
        pendingRole = result
        @Suppress("DEPRECATION")
        startActivityForResult(roles.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING), REQ_ROLE)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_ROLE) {
            pendingRole?.success(roleStatus())
            pendingRole = null
        } else {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    private fun canNotify() = Build.VERSION.SDK_INT < 33 ||
        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    private fun requestNotifications(result: MethodChannel.Result) {
        if (canNotify() || pendingNotification != null) { result.success(canNotify()); return }
        pendingNotification = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFY)
    }

    private fun canBiometric(): Boolean {
        val m = getSystemService(BiometricManager::class.java) ?: return false
        @Suppress("DEPRECATION")
        val status = if (Build.VERSION.SDK_INT >= 30) {
            m.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK)
        } else {
            m.canAuthenticate()
        }
        return status == BiometricManager.BIOMETRIC_SUCCESS
    }

    /** Quét sai thì hộp thoại tự cho thử lại, nên chỉ trả lời khi xong hẳn hoặc người dùng bỏ. */
    private fun authenticate(title: String?, cancel: String?, result: MethodChannel.Result) {
        if (title == null || cancel == null || !canBiometric()) { result.success(false); return }
        var answered = false
        fun answer(ok: Boolean) {
            if (answered) return
            answered = true
            result.success(ok)
        }
        val prompt = BiometricPrompt.Builder(this)
            .setTitle(title)
            .setNegativeButton(cancel, mainExecutor) { _, _ -> answer(false) }
        if (Build.VERSION.SDK_INT >= 30) {
            prompt.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK)
        }
        prompt.build().authenticate(
            CancellationSignal(),
            mainExecutor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) = answer(true)
                override fun onAuthenticationError(code: Int, message: CharSequence?) = answer(false)
            },
        )
    }

    /** Từ Android 11 hệ thống bỏ qua tên app và mở danh sách, người dùng phải tự chọn app. */
    private fun openOverlaySettings(): Boolean = try {
        startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
        true
    } catch (e: android.content.ActivityNotFoundException) {
        false
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (requestCode == REQ_NOTIFY) {
            pendingNotification?.success(canNotify())
            pendingNotification = null
        } else {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    /** Liên kết người dùng bấm trong tin nhắn và chọn mở bằng app này. */
    private fun readUrl(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val uri = intent.data ?: return null
        if (uri.scheme != "http" && uri.scheme != "https") return null
        return uri.toString().take(MAX_URL)
    }

    /**
     * Mở [url] bằng trình duyệt, loại chính app này khỏi danh sách để không
     * quay vòng lại màn cảnh báo. Trả về false nếu máy không có trình duyệt.
     */
    private fun openUrl(url: String?): Boolean {
        val uri = url?.let { Uri.parse(it) } ?: return false
        if (uri.scheme == "mailto") {
            return try {
                startActivity(Intent(Intent.ACTION_SENDTO, uri))
                true
            } catch (e: android.content.ActivityNotFoundException) {
                false
            }
        }
        if (uri.scheme != "http" && uri.scheme != "https") return false
        val view = Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE)
        val chooser = Intent.createChooser(view, null).putExtra(
            Intent.EXTRA_EXCLUDE_COMPONENTS,
            arrayOf(ComponentName(this, MainActivity::class.java)),
        )
        return try {
            startActivity(chooser)
            true
        } catch (e: android.content.ActivityNotFoundException) {
            false
        }
    }

    /** Số vừa gọi, khi người dùng bấm thông báo tên người gọi. */
    private fun readNumber(intent: Intent?): String? =
        if (intent?.action == ACTION_SHOW_NUMBER) intent.getStringExtra(EXTRA_NUMBER)?.take(32) else null

    /** Văn bản hoặc vCard chứa số điện thoại, từ thông báo gợi ý hoặc nút Chia sẻ. */
    private fun readShared(intent: Intent?): String? = when (intent?.action) {
        ACTION_BLOCK_SIMILAR -> intent.getStringExtra(EXTRA_NUMBER)
        Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT) ?: readStream(intent)
        Intent.ACTION_PROCESS_TEXT ->
            intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()
        else -> null
    }?.take(MAX_SHARED)

    private fun readStream(intent: Intent): String? {
        @Suppress("DEPRECATION")
        val uri = intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM) ?: return null
        // Chỉ nhận content:// để app khác không dụ app này đọc file nội bộ của chính nó.
        if (uri.scheme != "content") return null
        return try {
            contentResolver.openInputStream(uri)?.bufferedReader()?.use { r ->
                val buf = CharArray(MAX_SHARED)
                var n = 0
                while (n < buf.size) { val k = r.read(buf, n, buf.size - n); if (k < 0) break; n += k }
                String(buf, 0, n)
            }
        } catch (e: Exception) {
            null
        }
    }

    companion object {
        const val ACTION_BLOCK_SIMILAR = "vn.thanh.chandauso.BLOCK_SIMILAR"
        const val ACTION_SHOW_NUMBER = "vn.thanh.chandauso.SHOW_NUMBER"
        const val EXTRA_NUMBER = "number"
        private const val REQ_ROLE = 4101
        private const val REQ_NOTIFY = 4102
        private const val MAX_SHARED = 64 * 1024
        private const val MAX_URL = 4096
    }
}
