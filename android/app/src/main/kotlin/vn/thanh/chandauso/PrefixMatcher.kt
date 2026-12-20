package vn.thanh.chandauso

/**
 * Logic chuẩn hoá số và so khớp đầu số. Tách riêng, không phụ thuộc Android,
 * để chạy được unit test trên máy tính mà không cần điện thoại hay máy ảo.
 *
 * Dùng trie nên thời gian so khớp chỉ phụ thuộc độ dài số, không phụ thuộc số quy tắc.
 */
class PrefixMatcher {
    private class Node {
        val next = arrayOfNulls<Node>(SYMBOLS)
        /** Bit x bật: có quy tắc dừng ở đây với đúng x chữ số theo sau. */
        var lengths = 0
        var anyLength = false
    }

    private val root = Node()

    fun add(prefix: String, x: Int) {
        if (prefix.isEmpty() || x < ANY_LENGTH || x >= Int.SIZE_BITS) return
        var node = root
        for (c in prefix) {
            val i = symbol(c)
            if (i < 0) return
            node = node.next[i] ?: Node().also { node.next[i] = it }
        }
        if (x == ANY_LENGTH) node.anyLength = true else node.lengths = node.lengths or (1 shl x)
    }

    /** Trả về mẫu của quy tắc khớp cụ thể nhất (0868xxxxxx hoặc 024*), hoặc null. */
    fun match(number: String?): String? {
        if (number.isNullOrBlank()) return null
        val n = normalize(number)
        var node = root
        var hit: String? = null
        for (i in n.indices) {
            val s = symbol(n[i])
            if (s < 0) break
            node = node.next[s] ?: break
            val left = n.length - i - 1
            if (left < Int.SIZE_BITS && node.lengths and (1 shl left) != 0) {
                hit = n.substring(0, i + 1) + "x".repeat(left)
            } else if (node.anyLength) {
                hit = n.substring(0, i + 1) + "*"
            }
        }
        return hit
    }

    companion object {
        const val ANY_LENGTH = -1
        private const val SYMBOLS = 11

        private fun symbol(c: Char): Int = when (c) {
            in '0'..'9' -> c - '0'
            '+' -> 10
            else -> -1
        }

        /** Chuẩn hoá về dạng nội địa: +84xxx / 0084xxx / 84xxx -> 0xxx; bỏ khoảng trắng, dấu chấm, gạch. */
        fun normalize(raw: String): String {
            var s = raw.filter { it in '0'..'9' || it == '+' }
            if (s.startsWith("+84")) s = "0" + s.substring(3)
            else if (s.startsWith("0084")) s = "0" + s.substring(4)
            else if (s.startsWith("84") && s.length >= 11) s = "0" + s.substring(2)
            return s
        }
    }
}
