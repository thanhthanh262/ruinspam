import 'phone.dart';
import 'rule.dart';

/// Dải số quốc tế không dấu +, tính cả hai đầu: 84868000000 tới 84868999999.
typedef NumberRange = (int, int);

/// Vì sao iPhone không chặn được một quy tắc.
enum RuleGap {
  /// Đầu số quá ngắn nên phủ hơn [CallPlan.maxPerRule] số, hoặc không biết số
  /// dài bao nhiêu nên không liệt kê được. Không cho lưu.
  tooWide,

  /// Quy tắc vừa, nhưng các quy tắc khác đã dùng hết chỗ.
  noRoom,
}

/// Đổi quy tắc thành danh sách số để nạp trước vào iOS.
///
/// iOS không hỏi app lúc có cuộc gọi. App phải liệt kê từng số cần chặn, chia
/// cho nhiều extension vì mỗi extension chỉ nạp được có hạn.
class CallPlan {
  const CallPlan(this.blocks, this.gaps);

  /// Phải trùng số extension chan1..chan8 trong ios/Runner.xcodeproj.
  static const extensions = 8;

  /// Apple không công bố giới hạn. Các lập trình viên khác báo nạp được từ 1,5
  /// tới 2 triệu số mỗi extension; lấy mức thấp. Chưa đo trên máy thật.
  static const capacity = 1500000;

  /// Mức rộng nhất của một quy tắc: vừa đủ cho 4 chữ số đầu của số di động
  /// (0868), 5 chữ số đầu của máy bàn (02473), và cả đầu 1900.
  static const maxPerRule = 1110000;

  /// Mỗi phần tử là danh sách của một extension, số tăng dần. Chỉ gồm những
  /// extension cần dùng, dồn vào số ít nhất để người dùng phải bật ít nhất.
  final List<List<NumberRange>> blocks;

  /// Các quy tắc bị bỏ, khoá là [Rule.pattern]. Bỏ cả quy tắc chứ không chặn
  /// nửa vời, để app nói đúng quy tắc nào có tác dụng.
  final Map<String, RuleGap> gaps;

  /// [allowed] là các số không bao giờ chặn, trừ số người dùng chặn riêng.
  factory CallPlan.of(
    Iterable<Rule> rules,
    Iterable<String> allowed, {
    int extensions = CallPlan.extensions,
    int capacity = CallPlan.capacity,
  }) {
    final room = extensions * capacity;
    final gaps = <String, RuleGap>{};
    final wanted = <(Rule, List<NumberRange>, int)>[];
    for (final r in rules) {
      final ranges = _rangesOf(r);
      final n = _count(ranges);
      if (ranges.isEmpty || n > maxPerRule) {
        gaps[r.pattern] = RuleGap.tooWide;
      } else {
        wanted.add((r, ranges, n));
      }
    }
    // Quy tắc hẹp vào trước để giữ được nhiều quy tắc nhất.
    wanted.sort((a, b) => a.$3.compareTo(b.$3));
    var all = <NumberRange>[];
    for (final (r, ranges, _) in wanted) {
      final next = _merge([...all, ...ranges]);
      if (_count(next) > room) {
        gaps[r.pattern] = RuleGap.noRoom;
      } else {
        all = next;
      }
    }
    final skip =
        ({for (final n in allowed) ?internationalNumber(n)}..removeAll([
              for (final r in rules)
                if (r.nguon == Rule.single) internationalNumber(r.prefix),
            ]))
            .toList()
          ..sort();
    return CallPlan(_split(_without(all, skip), capacity), gaps);
  }
}

/// 0868123456 -> 84868123456, +22412 -> 22412. Tổng đài và số ngắn trong nước
/// cũng thêm 84 ở đầu, vì CallKit yêu cầu mã nước. null nếu không phải số.
int? internationalNumber(String raw) {
  final s = normalizePhone(raw);
  return int.tryParse(
    s.startsWith('+')
        ? s.substring(1)
        : '84${s.startsWith('0') ? s.substring(1) : s}',
  );
}

/// Rỗng nếu không biết số dài bao nhiêu nên không liệt kê được.
List<NumberRange> _rangesOf(Rule r) {
  final p = r.prefix;
  final lengths = r.soChuSoX != Rule.anyLength
      ? [p.length + r.soChuSoX]
      : RegExp(r'^1[89]00').hasMatch(p)
      ? const [8, 9, 10]
      : [?expectedLength(p)];
  return _merge([
    for (final n in lengths)
      if (n >= p.length)
        (
          internationalNumber(p.padRight(n, '0'))!,
          internationalNumber(p.padRight(n, '9'))!,
        ),
  ]);
}

int _count(Iterable<NumberRange> ranges) =>
    ranges.fold(0, (n, r) => n + r.$2 - r.$1 + 1);

/// Sắp tăng dần và gộp các dải chồng hoặc liền nhau: iOS từ chối số trùng.
List<NumberRange> _merge(List<NumberRange> ranges) {
  final out = <NumberRange>[];
  for (final (a, b) in ranges..sort((x, y) => x.$1.compareTo(y.$1))) {
    if (out.isNotEmpty && a <= out.last.$2 + 1) {
      final (first, last) = out.last;
      out.last = (first, b > last ? b : last);
    } else {
      out.add((a, b));
    }
  }
  return out;
}

/// Khoét các số [skip] (đã sắp tăng dần) ra khỏi [ranges].
List<NumberRange> _without(List<NumberRange> ranges, List<int> skip) {
  final out = <NumberRange>[];
  for (final (a, b) in ranges) {
    var from = a;
    for (final n in skip) {
      if (n < from || n > b) continue;
      if (n > from) out.add((from, n - 1));
      from = n + 1;
    }
    if (from <= b) out.add((from, b));
  }
  return out;
}

List<List<NumberRange>> _split(List<NumberRange> ranges, int capacity) {
  final out = <List<NumberRange>>[];
  var room = 0;
  for (var (a, b) in ranges) {
    while (a <= b) {
      if (room == 0) {
        out.add([]);
        room = capacity;
      }
      final end = b - a + 1 > room ? a + room - 1 : b;
      out.last.add((a, end));
      room -= end - a + 1;
      a = end + 1;
    }
  }
  return out;
}

/// Nội dung file cho extension chặn. Định dạng: ios/Shared/DirectoryList.swift.
String encodeBlocks(List<NumberRange> ranges) =>
    ranges.map((r) => '${r.$1}\t${r.$2}\n').join();

/// Nội dung file cho extension hiện tên. Khoá là số như app lưu.
String encodeNames(Map<String, String> names) {
  final byNumber = {
    for (final MapEntry(:key, :value) in names.entries)
      if (value.trim().isNotEmpty)
        ?internationalNumber(key): value.replaceAll(RegExp(r'\s+'), ' ').trim(),
  };
  return [
    for (final n in byNumber.keys.toList()..sort()) '$n\t=\t${byNumber[n]}\n',
  ].join();
}
