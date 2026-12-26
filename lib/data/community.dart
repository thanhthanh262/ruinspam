import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/community.dart';
import '../services/auth.dart';
import '../services/report.dart';

/// Build với `--dart-define=CONG_DONG=false` thì tắt hẳn tài khoản, báo cáo và
/// kho cộng đồng. Thanh chọn bật cả ở bản phát hành ngày 26/12/2026.
const communityEnabled = bool.fromEnvironment('CONG_DONG', defaultValue: true);

/// Kho số bị cộng đồng báo lừa đảo, đọc từ Firestore. Chỉ tài khoản đã xác
/// minh email đọc được (firestore.rules), không có bản nào nằm công khai.
///
/// Tải sẵn cả kho chứ không hỏi từng số: service Kotlin chỉ được đọc SQLite lúc
/// có cuộc gọi, và server không được biết người dùng tra số nào.
class CommunityRepository {
  CommunityRepository(this.tokens, {Uri? base, http.Client? client})
    : base = base ?? Uri.parse('https://firestore.googleapis.com/v1/'),
      _client = client ?? http.Client();

  /// Phải trùng tool/community.py và firestore.rules.
  static const path =
      'projects/$firebaseProjectId/databases/(default)/documents/kho/cong_dong';

  final TokenSource tokens;
  final Uri base;
  final http.Client _client;

  /// Token đọc được kho, null nếu chưa đăng nhập hoặc chưa xác minh email.
  Future<AuthToken?> access() async {
    var t = await tokens.token();
    if (t != null && !t.verified) t = await tokens.token(refresh: true);
    return t != null && t.verified ? t : null;
  }

  /// Trả về kho nếu server có version khác [current], ngược lại null.
  Future<CommunityFile?> update(AuthToken token, int current) async {
    final head = await _get(token, 'version');
    // Chưa chấm điểm lần nào.
    if (head == null) return null;
    final version = int.parse((head['version'] as Map)['integerValue']);
    if (version == current) return null;
    final body = await _get(token, 'data');
    if (body == null) return null;
    return CommunityFile.parse((body['data'] as Map)['stringValue'] as String);
  }

  /// Đọc riêng một trường, để phần lớn các ngày không phải tải cả kho.
  Future<Map<String, Object?>?> _get(AuthToken t, String field) async {
    final url = Uri.parse('$base$path?mask.fieldPaths=$field');
    final r = await _client
        .get(url, headers: {'Authorization': 'Bearer ${t.value}'})
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw HttpException('${r.statusCode}', uri: url);
    return ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['fields'] as Map)
        .cast();
  }
}
