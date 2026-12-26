import 'phone.dart';

/// Báo cáo làm phiền. Đủ người báo thì app cảnh báo.
const spamKinds = ['quang_cao', 'lua_dao', 'doi_no', 'khac'];

/// Loại người gọi, không phải báo spam. Cố ý không có công an hay cơ quan nhà
/// nước: đó là vai kẻ lừa đảo hay đóng nhất, app không được nói hộ họ.
///
/// Phải trùng với firestore.rules, functions/scoring.py và CallerInfo.kt.
const callerKinds = [
  'ngan_hang',
  'chung_khoan',
  'bao_hiem',
  'bat_dong_san',
  'benh_vien',
  'giao_hang',
  'truong_hoc',
  'nha_mang',
  'tuyen_dung',
  'cua_hang',
  loaiKhac,
];

/// Không thuộc loại nào ở trên. Chỉ là ghi chú của người dùng: không hiện lúc
/// có cuộc gọi, và cộng đồng không công bố vì "Khác" không giúp gì ai.
const loaiKhac = 'loai_khac';

/// Tên và loại người dùng tự ghi cho một số. Không cần danh bạ.
/// Tên có thể là tên người thật nên chỉ rời máy trong bản sao lưu của chính
/// người dùng, không bao giờ đi cùng báo cáo.
class Caller {
  Caller({required String so, String ten = '', this.loai})
    : so = normalizePhone(so),
      ten = ten.trim();

  static const maxName = 40;

  final String so;

  /// Rỗng nếu người dùng chỉ chọn loại.
  final String ten;

  /// Một mục trong [spamKinds] hoặc [callerKinds], null nếu chưa chọn.
  final String? loai;

  bool get isEmpty => ten.isEmpty && loai == null;

  Map<String, Object?> toMap() => {'so': so, 'ten': ten, 'loai': loai};

  factory Caller.fromMap(Map<String, Object?> m) => Caller(
    so: m['so'] as String,
    ten: m['ten'] as String,
    loai: m['loai'] as String?,
  );
}

/// Loại của một số theo cộng đồng. Chỉ là lời kể của người dùng khác, chưa ai
/// xác minh, nên giao diện không được trình bày như một xác nhận an toàn.
class CommunityKind {
  const CommunityKind({
    required this.so,
    required this.soNguoiBao,
    required this.loai,
  });

  final String so;

  /// Số tài khoản khác nhau cùng chọn loại này.
  final int soNguoiBao;
  final String loai;

  Map<String, Object?> toMap() => {
    'so': so,
    'so_nguoi_bao': soNguoiBao,
    'loai': loai,
  };

  factory CommunityKind.fromMap(Map<String, Object?> m) => CommunityKind(
    so: m['so'] as String,
    soNguoiBao: m['so_nguoi_bao'] as int,
    loai: m['loai'] as String,
  );
}
