import '../data/url_rules.dart';

/// Mức độ nguy hiểm của một liên kết.
enum UrlVerdict { safe, warn, danger }

/// Loại dấu hiệu tìm thấy. Phần chữ hiển thị nằm ở l10n, không ở đây.
enum UrlSignalKind {
  malformed,
  official,
  brandSpoof,
  brandInPath,
  punycode,
  userInfo,
  rawIp,
  riskyTld,
  shortener,
  keyword,
  nonHttps,
  deepSubdomain,
}

class UrlSignal {
  const UrlSignal(this.kind, this.weight, [this.detail]);

  final UrlSignalKind kind;
  final int weight;

  /// Tên thương hiệu, đuôi tên miền hoặc từ khoá cụ thể, để ghép vào câu.
  final String? detail;
}

class UrlCheck {
  const UrlCheck({
    required this.raw,
    required this.verdict,
    required this.score,
    required this.signals,
    this.host,
    this.registrable,
    this.spoofedBank,
  });

  final String raw;
  final UrlVerdict verdict;
  final int score;
  final List<UrlSignal> signals;

  /// Phần tên miền đầy đủ, ví dụ `msb.vn-cvs.top`.
  final String? host;

  /// Tên miền đăng ký thật (eTLD+1), ví dụ `vn-cvs.top`. Đây là thứ quyết định
  /// trang thuộc về ai; mọi thứ bên trái nó ai cũng đặt được.
  final String? registrable;

  /// Tên ngân hàng bị mạo danh, nếu có → hiện câu nhắc không có link đăng nhập.
  final String? spoofedBank;
}

/// Ngưỡng điểm. Dưới [_warnAt] coi như không có dấu hiệu đáng kể.
const _warnAt = 25, _dangerAt = 60;

/// Chấm điểm một liên kết hoàn toàn trên máy: không có lượt gọi mạng nào.
UrlCheck checkUrl(String input) {
  final raw = input.trim();
  final uri = _parse(raw);
  final host = uri?.host.toLowerCase();
  if (uri == null || host == null || host.isEmpty) {
    return UrlCheck(
      raw: raw,
      verdict: UrlVerdict.warn,
      score: _warnAt,
      signals: const [UrlSignal(UrlSignalKind.malformed, _warnAt)],
    );
  }

  final signals = <UrlSignal>[];
  final registrable = registrableOf(host);

  if (_isIp(host)) {
    signals.add(const UrlSignal(UrlSignalKind.rawIp, 50));
  }
  if (host.split('.').any((l) => l.startsWith('xn--'))) {
    signals.add(const UrlSignal(UrlSignalKind.punycode, 45));
  }
  if (uri.userInfo.isNotEmpty) {
    signals.add(const UrlSignal(UrlSignalKind.userInfo, 60));
  }

  // Thương hiệu: tên nằm trong host nhưng tên miền đăng ký không phải của họ.
  String? spoofedBank;
  final inHost = _brandsIn(host);
  for (final token in inHost) {
    final owned =
        registrable != null &&
        officialDomains.contains(registrable) &&
        _brandsIn(registrable).contains(token);
    if (owned) continue;
    signals.add(UrlSignal(UrlSignalKind.brandSpoof, 100, brandNames[token]));
    if (bankBrands.contains(token)) spoofedBank ??= brandNames[token];
  }

  final trusted =
      registrable != null &&
      officialDomains.contains(registrable) &&
      !signals.any((s) => s.kind == UrlSignalKind.brandSpoof);
  if (trusted) signals.add(const UrlSignal(UrlSignalKind.official, 0));

  if (!trusted) {
    if (registrable != null && shorteners.contains(registrable)) {
      signals.add(UrlSignal(UrlSignalKind.shortener, 30, registrable));
    }
    final tld = registrable?.split('.').last;
    if (tld != null && riskyTlds.contains(tld)) {
      signals.add(UrlSignal(UrlSignalKind.riskyTld, 25, tld));
    }
    if (host.split('.').length >= 5) {
      signals.add(const UrlSignal(UrlSignalKind.deepSubdomain, 10));
    }
    if (uri.scheme == 'http') {
      signals.add(const UrlSignal(UrlSignalKind.nonHttps, 10));
    }

    final tail = '${uri.path} ${uri.query}'.toLowerCase();
    for (final token in _brandsIn(tail)) {
      if (inHost.contains(token)) continue;
      signals.add(UrlSignal(UrlSignalKind.brandInPath, 30, brandNames[token]));
      if (bankBrands.contains(token)) spoofedBank ??= brandNames[token];
    }
    final word = scamKeywords.firstWhere(
      (k) => _fold(tail).contains(k),
      orElse: () => '',
    );
    if (word.isNotEmpty) {
      signals.add(UrlSignal(UrlSignalKind.keyword, 15, word));
    }
  }

  final score = signals.fold(0, (sum, s) => sum + s.weight);
  return UrlCheck(
    raw: raw,
    host: host,
    registrable: registrable,
    verdict: score >= _dangerAt
        ? UrlVerdict.danger
        : score >= _warnAt
        ? UrlVerdict.warn
        : UrlVerdict.safe,
    score: score,
    signals: signals,
    spoofedBank: spoofedBank,
  );
}

/// Tên miền đăng ký thật của [host]: hai nhãn cuối, hoặc ba nếu hai nhãn cuối
/// là hậu tố công cộng như `com.vn`.
String? registrableOf(String host) {
  final labels = host.split('.').where((l) => l.isNotEmpty).toList();
  if (labels.length < 2) return null;
  final last2 = labels.sublist(labels.length - 2).join('.');
  if (labels.length >= 3 && publicSuffixes.contains(last2)) {
    return labels.sublist(labels.length - 3).join('.');
  }
  return last2;
}

Uri? _parse(String raw) {
  // Khoảng trắng giữa chuỗi nghĩa là đây là câu chữ, không phải địa chỉ.
  if (raw.isEmpty || raw.contains(RegExp(r'\s'))) return null;
  final withScheme = raw.contains('://') ? raw : 'https://$raw';
  final uri = Uri.tryParse(withScheme);
  if (uri == null || !uri.hasAuthority) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  return uri;
}

bool _isIp(String host) {
  if (host.contains(':')) return true;
  final parts = host.split('.');
  return parts.length == 4 && parts.every((p) => int.tryParse(p) != null);
}

/// Gập ký tự thay thế (`v1etc0mbank` → `vietcombank`) để so khớp tên thương hiệu.
String _fold(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    b.write(leetMap[ch] ?? ch);
  }
  return b.toString();
}

/// Các tên thương hiệu xuất hiện trong [text], tách theo dấu `.`, `-`, `_`, `/`.
///
/// So khớp theo từng mẩu chứ không phải chuỗi con, để `vib` không khớp `vibe`.
Set<String> _brandsIn(String text) {
  final parts = _fold(text)
      .split(RegExp(r'[^a-z0-9]+'))
      .where((p) => p.isNotEmpty)
      .toSet();
  final found = <String>{};
  for (final token in brandNames.keys) {
    final hit = parts.any(
      (p) =>
          p == token ||
          (token.length >= 6 && (p.contains(token) || _within1(p, token))),
    );
    if (hit) found.add(token);
  }
  return found;
}

/// Khoảng cách Levenshtein của [a] và [b] có ≤ 1 không (bắt `vietconbank`).
bool _within1(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0, j = 0, edits = 0;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      i++;
      j++;
      continue;
    }
    if (++edits > 1) return false;
    if (a.length > b.length) {
      i++;
    } else if (a.length < b.length) {
      j++;
    } else {
      i++;
      j++;
    }
  }
  return edits + (a.length - i) + (b.length - j) <= 1;
}

/// Tìm liên kết trong [text]: tin nhắn được chia sẻ sang, hoặc đoạn chữ người
/// dùng bôi đen rồi chọn app này trong thanh công cụ.
///
/// Chỉ nhận địa chỉ có sẵn `http://` hay `https://`, để không nhầm phần đuôi
/// email trong danh thiếp (`a@b.com`) là một liên kết.
String? extractUrl(String text) {
  final m = RegExp(
    r'https?://[^\s<>"\u0027]+',
    caseSensitive: false,
  ).firstMatch(text);
  if (m == null) return null;
  // Dấu câu cuối câu không thuộc về địa chỉ.
  return m.group(0)!.replaceAll(RegExp(r'[.,;:!?)\]}>]+$'), '');
}
