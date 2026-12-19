package vn.thanh.chandauso

/**
 * Logic chuẩn hoá số và so khớp đầu số. Tách riêng, không phụ thuộc Android,
 * để chạy được unit test trên máy tính mà không cần điện thoại hay máy ảo.
 */
object PrefixMatcher {

    /** Chuẩn hoá về dạng nội địa: +84xxx / 0084xxx / 84xxx -> 0xxx; bỏ khoảng trắng, dấu chấm, gạch. */
    fun normalize(raw: String): String {
        var s = raw.filter { it.isDigit() || it == '+' }
        if (s.startsWith("+84")) s = "0" + s.substring(3)
        else if (s.startsWith("0084")) s = "0" + s.substring(4)
        else if (s.startsWith("84") && s.length >= 11) s = "0" + s.substring(2)
        return s
    }

    /** Trả về đầu số khớp, hoặc null nếu số không thuộc đầu số nào trong danh sách. */
    fun match(number: String?, prefixes: List<String>): String? {
        if (number.isNullOrBlank()) return null
        val n = normalize(number)
        return prefixes.firstOrNull { it.isNotBlank() && n.startsWith(it) }
    }
}
