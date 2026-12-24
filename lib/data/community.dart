import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/community.dart';
import 'pages.dart';

/// Kho số bị cộng đồng báo spam: tải từ GitHub Pages, kiểm SHA-256, cache trên
/// máy. Khác bộ dựng sẵn ở chỗ không kèm bản nào trong app — máy chưa tải lần
/// nào thì kho rỗng và app không cảnh báo gì.
///
/// Dùng chung khuôn với [PresetRepository] là có chủ ý: service Kotlin chỉ được
/// đọc SQLite lúc có cuộc gọi, nên mọi thứ phải tải sẵn từ trước.
class CommunityRepository {
  CommunityRepository({required this.cacheDir, http.Client? client})
    : _client = client ?? http.Client();

  final String cacheDir;
  final http.Client _client;

  File get _cache => File('$cacheDir/community.json');

  /// Bản đã cache. Chưa tải lần nào hoặc cache hỏng thì trả kho rỗng.
  Future<CommunityFile> load() async {
    try {
      return CommunityFile.parse(await _cache.readAsString());
    } on FormatException {
      return const CommunityFile(0, []);
    } on FileSystemException {
      return const CommunityFile(0, []);
    }
  }

  /// Trả về bản mới nếu server có version cao hơn [current], ngược lại null.
  Future<CommunityFile?> update(int current) => updateFromPages(
    client: _client,
    path: 'community/community.json',
    cache: _cache,
    current: current,
    parse: CommunityFile.parse,
    versionOf: (f) => f.version,
  );
}
