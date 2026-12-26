import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Dấu vân tay của mã PIN, kèm muối. PIN chỉ có một triệu khả năng nên lớp bảo
/// vệ chính là số lần thử (AppState.checkPin); băm chậm chỉ để người đọc được
/// file dữ liệu không thấy ngay mã.
String hashPin(String pin) {
  final r = Random.secure();
  final salt = base64Encode([for (var i = 0; i < 16; i++) r.nextInt(256)]);
  return '$salt ${_derive(pin, salt)}';
}

bool matchesPin(String pin, String hash) {
  final [salt, want] = hash.split(' ');
  return _derive(pin, salt) == want;
}

/// PBKDF2-HMAC-SHA256, một khối.
String _derive(String pin, String salt) {
  final mac = Hmac(sha256, utf8.encode(pin));
  var u = mac.convert([...base64Decode(salt), 0, 0, 0, 1]).bytes;
  final out = [...u];
  for (var i = 1; i < 10000; i++) {
    u = mac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return base64Encode(out);
}

/// Một chữ số lặp lại, hoặc dãy liền nhau như 123456 và 987654.
bool isWeakPin(String pin) {
  final d = pin.codeUnits;
  final step = d[1] - d[0];
  if (step.abs() > 1) return false;
  return [for (var i = 1; i < d.length; i++) d[i] - d[i - 1]]
      .every((s) => s == step);
}
