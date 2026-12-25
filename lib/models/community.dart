import 'dart:convert';

import 'caller.dart';
import 'phone.dart';

/// Một số bị cộng đồng báo là spam. Chỉ dùng để cảnh báo, không dùng để chặn:
/// dữ liệu cộng đồng có thể sai, và chặn nhầm thì mất cuộc gọi thật.
class CommunityNumber {
  const CommunityNumber({
    required this.so,
    required this.soNguoiBao,
    required this.diem,
    required this.trangThai,
    required this.nhan,
    required this.capNhat,
    this.cungNhan,
  });

  static const nghiNgo = 'nghi_ngo';
  static const spam = 'spam';

  /// Số tài khoản khác nhau tối thiểu để một số được xuất ra community.json.
  /// Một người báo bao nhiêu lần cũng không đủ.
  static const toiThieuNguoiBao = 3;

  static const nhanMacDinh = 'khac';

  final String so;

  /// Số tài khoản khác nhau đã báo, không phải số lượt báo.
  final int soNguoiBao;
  final double diem;

  /// [nghiNgo] hoặc [spam].
  final String trangThai;
  final String nhan;

  /// Lần báo spam gần nhất.
  final DateTime capNhat;

  /// Bao nhiêu trong [soNguoiBao] chọn đúng [nhan]. Null nếu file cũ chưa có.
  final int? cungNhan;

  /// Quá nửa số người báo chọn [nhan]. Không rõ thì coi như có, như file cũ.
  bool get quaBan => (cungNhan ?? soNguoiBao) * 2 > soNguoiBao;

  bool get laSpam => trangThai == spam;

  Map<String, Object?> toMap() => {
    'so': so,
    'so_nguoi_bao': soNguoiBao,
    'diem': diem,
    'trang_thai': trangThai,
    'nhan': nhan,
    'cap_nhat': capNhat.millisecondsSinceEpoch,
    'cung_nhan': cungNhan,
  };

  factory CommunityNumber.fromMap(Map<String, Object?> m) => CommunityNumber(
    so: m['so'] as String,
    soNguoiBao: m['so_nguoi_bao'] as int,
    diem: (m['diem'] as num).toDouble(),
    trangThai: m['trang_thai'] as String,
    nhan: m['nhan'] as String,
    capNhat: DateTime.fromMillisecondsSinceEpoch(m['cap_nhat'] as int),
    cungNhan: m['cung_nhan'] as int?,
  );
}

/// Nội dung community.json. Server chỉ xuất số đã qua ngưỡng, nhưng app vẫn
/// kiểm lại: một file hỏng hoặc bị sửa không được phép gắn nhãn spam bừa lên
/// số của người khác.
class CommunityFile {
  const CommunityFile(this.version, this.numbers, [this.kinds = const []]);
  final int version;
  final List<CommunityNumber> numbers;

  /// Khoá riêng `loai`, không trộn vào `numbers`: bản app cũ gặp nhãn lạ trong
  /// `numbers` thì bỏ cả file, còn khoá lạ thì nó lờ đi.
  final List<CommunityKind> kinds;

  /// Ném [FormatException] nếu nội dung không đúng schema.
  factory CommunityFile.parse(String text) {
    try {
      final j = jsonDecode(text) as Map;
      if (j['schema'] != 1) throw const FormatException('schema');
      return CommunityFile(
        j['version'] as int,
        [for (final n in j['numbers'] as List) _number(n as Map)],
        [
          for (final n in j['loai'] as List? ?? const [])
            // Loại lạ là do server có loại mới hơn app: bỏ qua riêng số đó.
            if (callerKinds.contains((n as Map)['loai'])) _kind(n),
        ],
      );
    } on TypeError {
      throw const FormatException('community');
    }
  }

  static CommunityKind _kind(Map n) {
    final item = CommunityKind(
      so: normalizePhone(n['so'] as String),
      soNguoiBao: n['nguoi_bao'] as int,
      loai: n['loai'] as String,
    );
    final hopLe =
        item.so.length >= 3 &&
        item.soNguoiBao >= CommunityNumber.toiThieuNguoiBao;
    if (!hopLe) throw FormatException('so ${n['so']}');
    return item;
  }

  static CommunityNumber _number(Map n) {
    final item = CommunityNumber(
      so: normalizePhone(n['so'] as String),
      soNguoiBao: n['nguoi_bao'] as int,
      diem: (n['diem'] as num).toDouble(),
      trangThai: n['trang_thai'] as String,
      nhan: n['nhan'] as String,
      capNhat: DateTime.fromMillisecondsSinceEpoch(n['cap_nhat'] as int),
      cungNhan: n['cung_nhan'] as int?,
    );
    final hopLe =
        item.so.length >= 3 &&
        item.soNguoiBao >= CommunityNumber.toiThieuNguoiBao &&
        (item.cungNhan ?? 1) >= 1 &&
        (item.cungNhan ?? 1) <= item.soNguoiBao &&
        spamKinds.contains(item.nhan) &&
        (item.laSpam || item.trangThai == CommunityNumber.nghiNgo);
    if (!hopLe) throw FormatException('so ${n['so']}');
    return item;
  }
}
