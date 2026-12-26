import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth.dart';

/// Project ID của Firebase, lấy ở Firebase Console > Project settings.
/// KHÔNG phải project number (450142084174).
const firebaseProjectId = 'ruinspam';

/// Lý do không ghi được lên Firestore, để giao diện nói cho người dùng.
enum ReportError { chuaDangNhap, chuaXacMinh, quaHanMuc, khongHopLe, mang }

/// Gọi Firestore qua REST. Không có server riêng ở giữa: mọi điều kiện do
/// firestore.rules kiểm.
abstract class FirestoreClient {
  FirestoreClient(this.tokens, {Uri? base, http.Client? client})
    : base = base ?? Uri.parse('https://firestore.googleapis.com/v1/'),
      _client = client ?? http.Client();

  static const docs =
      'projects/$firebaseProjectId/databases/(default)/documents';

  final TokenSource tokens;
  final Uri base;
  final http.Client _client;

  Future<AuthToken> signedIn() async =>
      await tokens.token() ?? (throw ReportError.chuaDangNhap);

  /// Ném [ReportError] khi server từ chối.
  Future<Object?> post(AuthToken t, String method, Object body) async {
    final r = await _client
        .post(
          Uri.parse('$base$docs$method'),
          headers: {
            'Authorization': 'Bearer ${t.value}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return switch (r.statusCode) {
      200 => jsonDecode(utf8.decode(r.bodyBytes)),
      401 => throw ReportError.chuaDangNhap,
      // Hết hạn mức miễn phí của cả project, không phải của riêng người này.
      429 || >= 500 => throw ReportError.mang,
      _ => throw ReportError.khongHopLe,
    };
  }

  /// Đọc một bản ghi. `found` là null nếu chưa có; `readTime` là giờ server.
  Future<Map<String, Object?>> read(AuthToken t, String path) async {
    final rows = await post(t, ':batchGet', {
      'documents': ['$docs/$path'],
    });
    return ((rows as List).first as Map).cast();
  }

  static Map<String, String> serverTime(String field) => {
    'fieldPath': field,
    'setToServerValue': 'REQUEST_TIME',
  };
}
