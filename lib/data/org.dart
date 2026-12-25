import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/org.dart';
import 'pages.dart';

/// Kho đầu số tổ chức đã công bố, tải từ Firebase Hosting và cache trên máy. Giữ
/// trong bộ nhớ chứ không vào SQLite: chỉ màn hình tra cứu đọc, service Kotlin
/// không cần.
class OrgRepository {
  OrgRepository({required this.cacheDir, http.Client? client})
    : _client = client ?? http.Client();

  final String cacheDir;
  final http.Client _client;

  File get _cache => File('$cacheDir/to-chuc.json');

  /// Bản đã cache. Chưa tải lần nào hoặc cache hỏng thì trả kho rỗng.
  Future<OrgFile> load() async {
    try {
      return OrgFile.parse(await _cache.readAsString());
    } on FormatException {
      return OrgFile.empty();
    } on FileSystemException {
      return OrgFile.empty();
    }
  }

  /// Trả về bản mới nếu server có version cao hơn [current], ngược lại null.
  Future<OrgFile?> update(int current) => updateFromPages(
    client: _client,
    path: 'to-chuc/to-chuc.json',
    cache: _cache,
    current: current,
    parse: OrgFile.parse,
    versionOf: (f) => f.version,
  );
}
