import 'dart:convert';

import 'phone.dart';

/// Số bị nhận xét trên trangtrang.com. Dữ liệu TẠM, chỉ hiện ở màn hình tra
/// cứu: không chặn, không gắn nhãn cuộc gọi, vì nhận xét chưa ai kiểm chứng và
/// có cả số thật của tổ chức. Cách đưa vào và gỡ ra: docs/TRANG_TRANG.md.
class TrangTrangFile {
  const TrangTrangFile(this.ngayQuet, this._loai, this._so);

  static const empty = TrangTrangFile('', [], {});

  /// `YYYY-MM-DD`.
  final String ngayQuet;
  final List<String> _loai;

  /// Số -> [số nhận xét, chỉ mục trong [_loai]].
  final Map<String, Object?> _so;

  int get count => _so.length;

  ({int nhanXet, String loai})? find(String number) {
    final v = _so[normalizePhone(number)];
    if (v is! List) return null;
    return (nhanXet: v[0] as int, loai: _loai[v[1] as int]);
  }

  /// Ném [FormatException] nếu nội dung không đúng schema.
  factory TrangTrangFile.parse(String text) {
    try {
      final j = jsonDecode(text) as Map;
      if (j['schema'] != 1) throw const FormatException('schema');
      return TrangTrangFile(
        j['ngay_quet'] as String,
        (j['loai'] as List).cast<String>(),
        (j['so'] as Map).cast<String, Object?>(),
      );
    } on TypeError {
      throw const FormatException('trang-trang');
    }
  }
}
