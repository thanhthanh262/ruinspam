/// Chuẩn hoá và kiểm tra số điện thoại Việt Nam.
///
/// `normalizePhone` phải cho cùng kết quả với `PrefixMatcher.normalize` (Kotlin),
/// vì app ghi quy tắc còn service Kotlin so khớp với chúng.
String normalizePhone(String raw) {
  var s = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (s.startsWith('+84')) {
    s = '0${s.substring(3)}';
  } else if (s.startsWith('0084')) {
    s = '0${s.substring(4)}';
  } else if (s.startsWith('84') && s.length >= 11) {
    s = '0${s.substring(2)}';
  }
  return s;
}

/// 0868123456 -> +84868123456. Số quốc tế được giữ nguyên.
String toE164(String raw) {
  final s = normalizePhone(raw);
  return s.startsWith('0') ? '+84${s.substring(1)}' : s;
}

const _carriers = <String, List<String>>{
  'Viettel': [
    '032', '033', '034', '035', '036', '037', '038', '039', //
    '086', '096', '097', '098',
  ],
  'VinaPhone': ['081', '082', '083', '084', '085', '088', '091', '094'],
  'MobiFone': ['070', '076', '077', '078', '079', '089', '090', '093'],
  'Vietnamobile': ['052', '056', '058', '092'],
  'Gmobile': ['059', '099'],
  'iTel': ['087'],
  'Wintel': ['055'],
};

/// Nhà mạng cấp đầu số này (không xét chuyển mạng giữ số), hoặc null.
String? carrierOf(String raw) {
  final s = normalizePhone(raw);
  if (s.length < 3) return null;
  final head = s.substring(0, 3);
  for (final e in _carriers.entries) {
    if (e.value.contains(head)) return e.key;
  }
  return null;
}

/// Tổng số chữ số của một số bắt đầu bằng [prefix], hoặc null nếu không cố định
/// (số quốc tế, tổng đài 1800/1900, đầu số lạ).
int? expectedLength(String prefix) {
  if (prefix.startsWith('02')) return 11;
  if (RegExp(r'^0[35789]').hasMatch(prefix)) return 10;
  return null;
}

/// Số đầy đủ có hợp lệ theo quy hoạch đánh số Việt Nam không.
bool isValidVnNumber(String raw) {
  final s = normalizePhone(raw);
  if (RegExp(r'^1[89]00\d{4,6}$').hasMatch(s)) return true;
  if (!RegExp(r'^0\d+$').hasMatch(s) || s.length != expectedLength(s)) {
    return false;
  }
  return s.startsWith('02') || carrierOf(s) != null;
}

/// 0868123456 -> 0868 123 456. Chuỗi khác dạng di động/cố định VN giữ nguyên.
String formatPhone(String s) {
  if (!s.startsWith('0') || s.length <= 4) return s;
  final b = StringBuffer(s.substring(0, 4));
  for (var i = 4; i < s.length; i++) {
    if ((i - 4) % 3 == 0 && s.length - i >= 2) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

/// Lấy số điện thoại đầu tiên trong văn bản hoặc vCard được chia sẻ tới app.
String? extractPhone(String text) {
  final tel = RegExp(
    r'^(?:item\d+\.)?TEL[^:\r\n]*:(?:tel:)?(.+)$',
    multiLine: true,
    caseSensitive: false,
  ).firstMatch(text);
  final source = tel?.group(1) ?? text;
  for (final m in RegExp(r'\+?\d[\d\s.\-()]{6,20}\d').allMatches(source)) {
    final s = normalizePhone(m.group(0)!);
    if (s.length >= 8 && s.length <= 16) return s;
  }
  return null;
}
