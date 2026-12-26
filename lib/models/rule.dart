import 'phone.dart';

/// Quy tắc chặn: mọi số gồm [prefix] theo sau bởi đúng [soChuSoX] chữ số bất kỳ.
class Rule {
  const Rule({
    this.id,
    required this.prefix,
    required this.soChuSoX,
    this.chanGoi = true,
    this.chanSMS = false,
    this.batTat = true,
    this.nguon = manual,
    required this.ngayTao,
  });

  /// Giá trị [soChuSoX] nghĩa là "bắt đầu bằng prefix, dài bao nhiêu cũng chặn".
  static const anyLength = -1;
  static const manual = 'thu_cong';

  /// Người dùng chặn riêng một số: [prefix] là cả số, [soChuSoX] bằng 0.
  static const single = 'so_rieng';

  final int? id;
  final String prefix;
  final int soChuSoX;
  final bool chanGoi;
  final bool chanSMS;
  final bool batTat;

  /// [manual], [single] hoặc `preset:<id bộ>`.
  final String nguon;
  final DateTime ngayTao;

  /// 0868xxxxxx, hoặc 024* khi không giới hạn độ dài. Trùng định dạng với Kotlin.
  String get pattern =>
      soChuSoX == anyLength ? '$prefix*' : prefix + 'x' * soChuSoX;

  /// Số lượng số bị phủ (10^X), null nếu không giới hạn độ dài.
  int? get coverage {
    if (soChuSoX == anyLength) return null;
    var n = 1;
    for (var i = 0; i < soChuSoX; i++) {
      n *= 10;
    }
    return n;
  }

  String get rangeStart => prefix + '0' * (soChuSoX < 0 ? 0 : soChuSoX);
  String get rangeEnd => prefix + '9' * (soChuSoX < 0 ? 0 : soChuSoX);

  bool matches(String rawNumber) {
    final n = normalizePhone(rawNumber);
    return n.startsWith(prefix) &&
        (soChuSoX == anyLength || n.length == prefix.length + soChuSoX);
  }

  /// Mọi số khớp [other] cũng khớp quy tắc này.
  bool covers(Rule other) {
    if (!other.prefix.startsWith(prefix)) return false;
    if (soChuSoX == anyLength) return true;
    if (other.soChuSoX == anyLength) return false;
    return prefix.length + soChuSoX == other.prefix.length + other.soChuSoX;
  }

  Rule copyWith({int? id, String? prefix, int? soChuSoX, bool? batTat}) => Rule(
    id: id ?? this.id,
    prefix: prefix ?? this.prefix,
    soChuSoX: soChuSoX ?? this.soChuSoX,
    chanGoi: chanGoi,
    chanSMS: chanSMS,
    batTat: batTat ?? this.batTat,
    nguon: nguon,
    ngayTao: ngayTao,
  );

  /// Bản sao chưa có id, để thêm lại quy tắc vừa xoá.
  Rule withoutId() => Rule.fromMap(toMap()..remove('id'));

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'prefix': prefix,
    'so_chu_so_x': soChuSoX,
    'chan_goi': chanGoi ? 1 : 0,
    'chan_sms': chanSMS ? 1 : 0,
    'bat_tat': batTat ? 1 : 0,
    'nguon': nguon,
    'ngay_tao': ngayTao.millisecondsSinceEpoch,
  };

  factory Rule.fromMap(Map<String, Object?> m) => Rule(
    id: m['id'] as int?,
    prefix: m['prefix'] as String,
    soChuSoX: m['so_chu_so_x'] as int,
    chanGoi: m['chan_goi'] == 1,
    chanSMS: m['chan_sms'] == 1,
    batTat: m['bat_tat'] == 1,
    nguon: m['nguon'] as String,
    ngayTao: DateTime.fromMillisecondsSinceEpoch(m['ngay_tao'] as int),
  );
}

enum RuleProblem {
  empty,
  tooBroad,
  tooShort,
  tooLong,
  unknownPrefix,
  duplicate,
}

extension RuleProblemSeverity on RuleProblem {
  /// Đầu số lạ chỉ là cảnh báo; các vấn đề khác không cho lưu.
  bool get blocking => this != RuleProblem.unknownPrefix;
}

/// Đầu số ngắn hơn thì chặn quá rộng. Không tính dấu + của mã quốc gia.
const minDigits = 3;

/// Kiểm tra quy tắc trước khi lưu. [existing] là các quy tắc người dùng đã có.
RuleProblem? checkRule(Rule r, Iterable<Rule> existing) {
  final p = r.prefix;
  if (p.isEmpty || p == '+') return RuleProblem.empty;
  if (!RegExp(r'^\+?\d+$').hasMatch(p)) return RuleProblem.empty;
  if (p.replaceFirst('+', '').length < minDigits) return RuleProblem.tooBroad;
  final want = expectedLength(p);
  if (r.soChuSoX != Rule.anyLength) {
    final total = p.length + r.soChuSoX;
    if (want != null && total < want) return RuleProblem.tooShort;
    if (total > (want ?? 16)) return RuleProblem.tooLong;
  } else if (p.length > (want ?? 16)) {
    return RuleProblem.tooLong;
  }
  if (existing.any((e) => e.id != r.id && e.covers(r))) {
    return RuleProblem.duplicate;
  }
  final known =
      p.startsWith('+') ||
      p.startsWith('02') ||
      RegExp(r'^1[89]').hasMatch(p) ||
      carrierOf(p) != null;
  return known ? null : RuleProblem.unknownPrefix;
}
