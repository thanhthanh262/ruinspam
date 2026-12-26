package vn.thanh.chandauso

/**
 * Điều app biết về một số đang gọi đến. Không phụ thuộc Android để unit test
 * chạy được trên máy tính.
 *
 * Tên và loại người dùng tự ghi luôn đứng trước lời kể của cộng đồng.
 */
class CallerInfo(
    val number: String,
    /** Người dùng tự đặt, chỉ nằm trên máy này. */
    val name: String? = null,
    val ownKind: String? = null,
    /** Số bị cộng đồng báo spam. */
    val warn: Warn? = null,
    val communityKind: String? = null,
    val kindReports: Int = 0,
) {
    enum class Source { NAME, OWN_KIND, SPAM, COMMUNITY_KIND }

    /** Thứ được hiện làm tiêu đề, null nếu không biết gì về số này. */
    val source: Source? = when {
        !name.isNullOrBlank() -> Source.NAME
        kindLabel(ownKind) != null -> Source.OWN_KIND
        warn != null -> Source.SPAM
        kindLabel(communityKind) != null -> Source.COMMUNITY_KIND
        else -> null
    }

    companion object {
        /** Vai kẻ lừa đảo hay đóng để xin mã, nên cửa sổ nổi nhắc thêm về OTP. */
        val OTP_KINDS = setOf("ngan_hang", "chung_khoan", "bao_hiem", "nha_mang")

        /**
         * Tên hiển thị của mã loại trong SQLite. Phía Dart: lib/models/caller.dart.
         * Cố ý không có "loai_khac": chữ "Khác" lúc đổ chuông không giúp gì, mà lại
         * che mất cảnh báo hay loại của cộng đồng.
         */
        fun kindLabel(kind: String?): Int? = when (kind) {
            "quang_cao" -> R.string.kind_quang_cao
            "lua_dao" -> R.string.kind_lua_dao
            "doi_no" -> R.string.kind_doi_no
            "khac" -> R.string.kind_khac
            "ngan_hang" -> R.string.kind_ngan_hang
            "chung_khoan" -> R.string.kind_chung_khoan
            "bao_hiem" -> R.string.kind_bao_hiem
            "bat_dong_san" -> R.string.kind_bat_dong_san
            "benh_vien" -> R.string.kind_benh_vien
            "giao_hang" -> R.string.kind_giao_hang
            "truong_hoc" -> R.string.kind_truong_hoc
            "nha_mang" -> R.string.kind_nha_mang
            "tuyen_dung" -> R.string.kind_tuyen_dung
            "cua_hang" -> R.string.kind_cua_hang
            else -> null
        }
    }
}
