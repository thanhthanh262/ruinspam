import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/phone.dart';
import 'auth.dart';

/// Project ID của Firebase: một chuỗi ngắn chỉ gồm chữ thường, số và dấu
/// gạch ngang, ví dụ `ruinspam-9f3c1`. Lấy ở Firebase Console > Project
/// settings > Project ID.
///
/// KHÔNG phải project number (450142084174) và KHÔNG phải OAuth client id
/// (chuỗi kết thúc bằng .apps.googleusercontent.com). Client id thuộc về
/// [googleServerClientId] trong auth.dart. Điền nhầm vào đây là endpoint
/// thành một tên miền không tồn tại và mọi báo cáo đều hỏng.
const firebaseProjectId = 'CHUA_DIEN_PROJECT_ID';

/// Lý do báo cáo không gửi được, để giao diện nói cho người dùng.
enum ReportError { chuaDangNhap, quaHanMuc, khongHopLe, mang }

class ReportResult {
  const ReportResult(this.ok, [this.error]);
  final bool ok;
  final ReportError? error;
}

/// Gửi báo cáo spam lên Cloud Function. App cố ý không dùng Firebase SDK:
/// function tự kiểm ID token Google, xem functions/main.py.
class ReportClient {
  ReportClient(this.tokens, {Uri? endpoint, http.Client? client})
    : endpoint = endpoint ?? _macDinh,
      _client = client ?? http.Client();

  static final _macDinh = Uri.parse(
    'https://asia-southeast1-$firebaseProjectId.cloudfunctions.net/',
  );

  /// Báo gắn với cuộc gọi thật nặng gấp bốn lần số nhập tay khi chấm điểm.
  static const tuCuocGoi = 'cuoc_goi';
  static const nhapTay = 'nhap_tay';

  final IdTokenSource tokens;
  final Uri endpoint;
  final http.Client _client;

  /// Báo [number] là spam. [phanBien] để nói ngược lại: không phải spam.
  Future<ReportResult> report(
    String number, {
    required String nguon,
    String nhan = 'khac',
    bool phanBien = false,
  }) {
    return _post('report', {
      'so': normalizePhone(number),
      'nguon': nguon,
      'nhan': nhan,
      'phan_bien': phanBien,
    });
  }

  /// Google Play bắt buộc với app có đăng nhập: xoá tài khoản phải xoá cả
  /// báo cáo đã gửi. Điểm các số liên quan được tính lại ở lần chạy sau.
  Future<ReportResult> deleteAccount() async {
    final r = await _post('delete_account', const {});
    if (r.ok) await tokens.signOut();
    return r;
  }

  Future<ReportResult> _post(String path, Map<String, Object?> body) async {
    final token = await tokens.idToken();
    if (token == null) {
      return const ReportResult(false, ReportError.chuaDangNhap);
    }
    try {
      final r = await _client
          .post(
            endpoint.resolve(path),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      switch (r.statusCode) {
        case 200:
          return const ReportResult(true);
        case 401:
          return const ReportResult(false, ReportError.chuaDangNhap);
        case 429:
          return const ReportResult(false, ReportError.quaHanMuc);
        default:
          return const ReportResult(false, ReportError.khongHopLe);
      }
    } catch (_) {
      return const ReportResult(false, ReportError.mang);
    }
  }
}
