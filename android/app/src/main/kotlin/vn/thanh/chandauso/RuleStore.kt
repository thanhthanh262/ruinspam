package vn.thanh.chandauso

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteException
import android.util.Log

/** Quyết định cho một cuộc gọi. [pattern] là quy tắc khớp, hoặc null nếu cho qua. */
class Verdict(
    val pattern: String?,
    val skipCallLog: Boolean,
    val suggest: Boolean,
    val caller: CallerInfo? = null,
)

/** Số không bị chặn nhưng đã bị cộng đồng báo spam. Chỉ dùng để cảnh báo. */
class Warn(val number: String, val reports: Int, val label: String, val spam: Boolean)

/**
 * Đọc quy tắc từ SQLite do Flutter tạo (lib/data/app_db.dart) và ghi nhật ký vào đó.
 * Không tự tạo schema: nếu người dùng vừa nâng cấp từ bản cũ và chưa mở app thì DB
 * chưa có, khi đó dùng danh sách đầu số cũ trong SharedPreferences.
 */
class RuleStore(private val context: Context) {

    private class Snapshot(
        val matcher: PrefixMatcher,
        val allowed: Set<String>,
        val trusted: Set<String>,
        val enabled: Boolean,
        val skipCallLog: Boolean,
        val suggest: Boolean,
    )

    fun check(number: String?): Verdict {
        val s = snapshot()
        val n = number?.let(PrefixMatcher::normalize)
        val rule = s.matcher.match(n)
        val allowed = n != null && (n in s.allowed || n in s.trusted && !isExact(rule, n))
        val state = when {
            !s.enabled -> "off"
            allowed -> "allow"
            else -> rule
        }
        val blocked = rule.takeIf { s.enabled && !allowed }
        val caller = if (blocked == null && s.enabled && !n.isNullOrEmpty()) identify(n) else null
        write {
            insert("seen_log", null, row(n, state))
            execSQL("DELETE FROM seen_log WHERE id <= (SELECT MAX(id) FROM seen_log) - 50")
            if (blocked != null) insert("block_log", null, row(n, blocked))
        }
        // Đã hiện tên hoặc cảnh báo thì thôi gợi ý: một cuộc gọi không nên sinh hai thông báo.
        val suggest = s.enabled && s.suggest && state == null && caller == null
        return Verdict(blocked, s.skipCallLog, suggest, caller)
    }

    /** Điều app biết về [number], null nếu không biết gì. */
    private fun identify(number: String): CallerInfo? {
        val own = lookup("SELECT ten, loai FROM callers WHERE so = ?", number) {
            it.getString(0) to it.getString(1)
        }
        val warn = lookup(
            "SELECT so_nguoi_bao, nhan, trang_thai FROM community_numbers WHERE so = ?", number,
        ) { Warn(number, it.getInt(0), it.getString(1), it.getString(2) == "spam") }
        val kind = lookup("SELECT loai, so_nguoi_bao FROM community_kinds WHERE so = ?", number) {
            it.getString(0) to it.getInt(1)
        }
        return CallerInfo(number, own?.first, own?.second, warn, kind?.first, kind?.second ?: 0)
            .takeIf { it.source != null }
    }

    /**
     * Đọc một dòng theo số. Bảng có thể chưa tồn tại nếu người dùng nâng cấp app
     * mà chưa mở lần nào, nên mọi lỗi đều coi như không có thông tin về số này.
     */
    private fun <T> lookup(sql: String, number: String, read: (Cursor) -> T): T? = try {
        open()?.use { db ->
            db.rawQuery(sql, arrayOf(number)).use { if (it.moveToNext()) read(it) else null }
        }
    } catch (e: Exception) {
        Log.w("RuleStore", "Không tra được thông tin số", e)
        null
    }

    private fun row(number: String?, rule: String?) = ContentValues().apply {
        put("so", number)
        put("thoi_gian", System.currentTimeMillis())
        put("quy_tac", rule)
    }

    private fun snapshot(): Snapshot = cached ?: synchronized(lock) {
        cached ?: (load() ?: legacy()).also { cached = it }
    }

    private fun load(): Snapshot? = open()?.use { db ->
        val matcher = PrefixMatcher()
        db.rawQuery("SELECT prefix, so_chu_so_x FROM rules WHERE bat_tat = 1 AND chan_goi = 1", null).use {
            while (it.moveToNext()) matcher.add(it.getString(0), it.getInt(1))
        }
        val allowed = HashSet<String>()
        db.rawQuery("SELECT so FROM whitelist", null).use {
            while (it.moveToNext()) allowed.add(it.getString(0))
        }
        val trusted = HashSet<String>()
        try {
            db.rawQuery("SELECT so FROM trusted_numbers", null).use {
                while (it.moveToNext()) trusted.add(it.getString(0))
            }
        } catch (e: SQLiteException) {
            // Vừa nâng cấp app mà chưa mở lần nào: chưa có bảng. Vẫn phải chặn như thường.
            Log.w("RuleStore", "Chưa có bộ số uy tín", e)
        }
        val settings = HashMap<String, String>()
        db.rawQuery("SELECT khoa, gia_tri FROM settings", null).use {
            while (it.moveToNext()) settings[it.getString(0)] = it.getString(1)
        }
        Snapshot(
            matcher, allowed, trusted,
            enabled = settings["enabled"] != "0",
            skipCallLog = settings["skip_call_log"] == "1",
            suggest = settings["suggest"] == "1",
        )
    }

    private fun legacy(): Snapshot {
        val matcher = PrefixMatcher()
        legacyPrefixes(context).forEach { matcher.add(it, PrefixMatcher.ANY_LENGTH) }
        return Snapshot(matcher, emptySet(), emptySet(), legacyEnabled(context), skipCallLog = false, suggest = false)
    }

    /** Lỗi ghi nhật ký không được làm hỏng việc chặn. */
    private fun write(block: SQLiteDatabase.() -> Unit) {
        try {
            open()?.use { it.block() }
        } catch (e: Exception) {
            Log.w("RuleStore", "Không ghi được nhật ký", e)
        }
    }

    private fun open(): SQLiteDatabase? {
        val file = context.getDatabasePath("ruinspam.db")
        if (!file.exists()) return null
        return try {
            val db = SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE)
            // version 0: Flutter đang tạo schema dở.
            if (db.version == 0) { db.close(); null } else db
        } catch (e: Exception) {
            Log.w("RuleStore", "Không mở được DB", e)
            null
        }
    }

    companion object {
        private val lock = Any()
        @Volatile private var cached: Snapshot? = null

        /** Gọi sau mỗi lần Flutter đổi quy tắc, danh sách cho phép hoặc cấu hình. */
        fun invalidate() { synchronized(lock) { cached = null } }

        /** Quy tắc chặn đích danh [number], nên thắng bộ số uy tín. */
        fun isExact(rule: String?, number: String) = rule?.removeSuffix("*") == number

        private fun prefs(c: Context) = c.getSharedPreferences("chan_dau_so", Context.MODE_PRIVATE)
        fun legacyEnabled(c: Context) = prefs(c).getBoolean("enabled", true)
        fun legacyPrefixes(c: Context): List<String> =
            prefs(c).getString("prefixes", "")!!.split("\n").filter { it.isNotBlank() }
    }
}
