import 'dart:convert';

import 'phone.dart';

/// Một số tổ chức đã công bố. Chỉ để hiện tên và nguồn: số hiển thị có thể bị
/// làm giả, nên có tên ở đây không có nghĩa cuộc gọi là thật.
/// Định dạng: docs/TO_CHUC.md.
class OrgNumber {
  const OrgNumber({
    required this.so,
    required this.ten,
    required this.nhom,
    required this.chieu,
    required this.mucDich,
    required this.nguon,
    required this.ngayNguon,
    required this.ngayXem,
    required this.link,
    required this.ghiChu,
  });

  static const goiRa = 'goi_ra';
  static const goiVao = 'goi_vao';

  /// Các giá trị của [nguon]. Còn lại là trang bên thứ ba.
  static const tuToChuc = 'to_chuc';
  static const tuBaoChi = 'bao_chi';

  final String so;
  final String ten;

  /// Tên nhóm ngành, ví dụ "Ngân hàng".
  final String nhom;

  /// [goiRa], [goiVao], hoặc giá trị khác nghĩa là chưa rõ.
  final String chieu;
  final String mucDich;
  final String nguon;

  /// `YYYY-MM-DD`, `YYYY`, hoặc rỗng nếu trang nguồn không ghi ngày.
  final String ngayNguon;
  final String ngayXem;
  final String link;
  final String ghiChu;
}

/// Số hoặc đầu số bị nêu là giả danh một tổ chức.
class FakeNumber {
  const FakeNumber({
    required this.so,
    required this.laDauSo,
    required this.maoDanh,
    required this.nguon,
    required this.ngayNguon,
    required this.link,
  });

  final String so;

  /// true: khớp mọi số bắt đầu bằng [so]. false: khớp đúng số.
  final bool laDauSo;
  final String maoDanh;
  final String nguon;
  final String ngayNguon;
  final String link;

  bool matches(String s) => laDauSo ? s.startsWith(so) : s == so;
}

/// Nội dung to-chuc.json.
class OrgFile {
  OrgFile(this.version, Iterable<OrgNumber> numbers, this.fakes)
    : _bySo = {for (final n in numbers) n.so: n};

  OrgFile.empty() : this(0, const [], const []);

  final int version;
  final Map<String, OrgNumber> _bySo;
  final List<FakeNumber> fakes;

  int get count => _bySo.length;

  OrgNumber? find(String number) => _bySo[normalizePhone(number)];

  FakeNumber? findFake(String number) {
    final s = normalizePhone(number);
    return fakes.where((f) => f.matches(s)).firstOrNull;
  }

  /// Ném [FormatException] nếu nội dung không đúng schema.
  factory OrgFile.parse(String text) {
    try {
      final j = jsonDecode(text) as Map;
      if (j['schema'] != 1) throw const FormatException('schema');
      return OrgFile(
        j['version'] as int,
        [
          for (final g in j['nhom'] as List)
            for (final n in g['so'] as List)
              OrgNumber(
                so: _so(n['so']),
                ten: n['ten'] as String,
                nhom: g['ten'] as String,
                chieu: n['chieu'] as String,
                mucDich: n['muc_dich'] as String,
                nguon: n['nguon'] as String,
                ngayNguon: n['ngay_nguon'] as String,
                ngayXem: n['ngay_xem'] as String,
                link: n['link'] as String,
                ghiChu: n['ghi_chu'] as String,
              ),
        ],
        [
          for (final n in j['gia_danh'] as List)
            FakeNumber(
              so: _so(n['so']),
              laDauSo: n['kieu'] == 'dau_so',
              maoDanh: n['mao_danh'] as String,
              nguon: n['nguon'] as String,
              ngayNguon: n['ngay_nguon'] as String,
              link: n['link'] as String,
            ),
        ],
      );
    } on TypeError {
      throw const FormatException('to-chuc');
    } on NoSuchMethodError {
      throw const FormatException('to-chuc');
    }
  }

  /// Chuỗi rỗng ở [FakeNumber.so] sẽ khớp mọi số, nên phải chặn ở đây.
  static String _so(Object? raw) {
    final s = normalizePhone(raw as String);
    if (s.length < 3) throw FormatException('so $raw');
    return s;
  }
}
