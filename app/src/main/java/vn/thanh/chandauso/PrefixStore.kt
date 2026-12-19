package vn.thanh.chandauso

import android.content.Context
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Lưu danh sách đầu số chặn và nhật ký cuộc gọi đã chặn (SharedPreferences). */
class PrefixStore(context: Context) {
    private val sp = context.getSharedPreferences("chan_dau_so", Context.MODE_PRIVATE)

    var enabled: Boolean
        get() = sp.getBoolean("enabled", true)
        set(v) = sp.edit().putBoolean("enabled", v).apply()

    fun prefixes(): List<String> =
        sp.getString("prefixes", "")!!.split("\n").filter { it.isNotBlank() }

    fun add(raw: String): Boolean {
        val p = normalize(raw)
        if (p.length < 2) return false
        val list = prefixes().toMutableList()
        if (p in list) return false
        list.add(p)
        sp.edit().putString("prefixes", list.joinToString("\n")).apply()
        return true
    }

    fun remove(p: String) {
        sp.edit().putString("prefixes", prefixes().filter { it != p }.joinToString("\n")).apply()
    }

    /** Trả về đầu số khớp, hoặc null nếu không bị chặn. */
    fun match(number: String?): String? {
        if (!enabled || number.isNullOrBlank()) return null
        val n = normalize(number)
        return prefixes().firstOrNull { n.startsWith(it) }
    }

    fun log(): List<String> = sp.getString("log", "")!!.split("\n").filter { it.isNotBlank() }

    fun addLog(number: String, prefix: String) {
        val time = SimpleDateFormat("dd/MM HH:mm", Locale.getDefault()).format(Date())
        val list = (listOf("$time  $number  (đầu số $prefix)") + log()).take(200)
        sp.edit().putString("log", list.joinToString("\n")).apply()
    }

    fun clearLog() = sp.edit().remove("log").apply()

    // ---- Nhật ký chẩn đoán: mọi cuộc gọi đến mà service nhìn thấy ----

    fun seen(): List<String> = sp.getString("seen", "")!!.split("\n").filter { it.isNotBlank() }

    fun addSeen(number: String?, hit: String?) {
        val time = SimpleDateFormat("dd/MM HH:mm:ss", Locale.getDefault()).format(Date())
        val raw = number ?: "(không có số)"
        val verdict = when {
            !enabled -> "ĐANG TẮT CHẶN"
            hit != null -> "ĐÃ CHẶN (khớp $hit)"
            else -> "không khớp đầu số nào"
        }
        val list = (listOf("$time\n   số gốc: $raw\n   chuẩn hoá: ${normalize(raw)}\n   → $verdict") + seen()).take(50)
        sp.edit().putString("seen", list.joinToString("\n")).apply()
    }

    fun clearSeen() = sp.edit().remove("seen").apply()

    companion object {
        /** Chuẩn hoá về dạng nội địa: +84xxx / 84xxx -> 0xxx; bỏ khoảng trắng, dấu chấm, gạch. */
        fun normalize(raw: String): String {
            var s = raw.filter { it.isDigit() || it == '+' }
            if (s.startsWith("+84")) s = "0" + s.substring(3)
            else if (s.startsWith("0084")) s = "0" + s.substring(4)
            else if (s.startsWith("84") && s.length >= 11) s = "0" + s.substring(2)
            return s
        }
    }
}
