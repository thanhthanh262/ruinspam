package vn.thanh.chandauso

import android.Manifest
import android.app.role.RoleManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Cầu nối Flutter ↔ Android. Phía Dart: lib/services/native.dart. */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingRole: MethodChannel.Result? = null
    private var pendingNotification: MethodChannel.Result? = null
    private var sharedText: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Khi Activity được tạo lại thì intent cũ đã xử lý rồi.
        if (savedInstanceState == null) sharedText = readShared(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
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
                    "reload" -> { RuleStore.invalidate(); result.success(null) }
                    "takeSharedText" -> { result.success(sharedText); sharedText = null }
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

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        if (requestCode == REQ_NOTIFY) {
            pendingNotification?.success(canNotify())
            pendingNotification = null
        } else {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    /** Văn bản hoặc vCard chứa số điện thoại, từ thông báo gợi ý hoặc nút Chia sẻ. */
    private fun readShared(intent: Intent?): String? = when (intent?.action) {
        ACTION_BLOCK_SIMILAR -> intent.getStringExtra(EXTRA_NUMBER)
        Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT) ?: readStream(intent)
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
        const val EXTRA_NUMBER = "number"
        private const val REQ_ROLE = 4101
        private const val REQ_NOTIFY = 4102
        private const val MAX_SHARED = 64 * 1024
    }
}
