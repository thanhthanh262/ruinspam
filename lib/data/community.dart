import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../models/community.dart';

/// Kho số bị cộng đồng báo spam: tải từ GitHub Pages, kiểm SHA-256, cache trên
/// máy. Khác bộ dựng sẵn ở chỗ không kèm bản nào trong app — máy chưa tải lần
/// nào thì kho rỗng và app không cảnh báo gì.
///
/// Dùng chung khuôn với [PresetRepository] là có chủ ý: service Kotlin chỉ được
/// đọc SQLite lúc có cuộc gọi, nên mọi thứ phải tải sẵn từ trước.
class CommunityRepository {
  CommunityRepository({
    required this.cacheDir,
    http.Client? client,
  }) : _client = client ?? http.Client();

  static final manifestUrl = Uri.parse(
    'https://thanhthanh262.github.io/ruinspam/community/manifest.json',
  );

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
  /// Chỉ ghi cache khi SHA-256 khớp manifest và nội dung đúng schema.
  Future<CommunityFile?> update(int current) async {
    final m = jsonDecode(utf8.decode(await _get(manifestUrl)));
    if (m is! Map || m['version'] is! int || m['sha256'] is! String) {
      throw const FormatException('manifest');
    }
    if ((m['version'] as int) <= current) return null;
    final bytes = await _get(manifestUrl.resolve('community.json'));
    if (sha256.convert(bytes).toString() != m['sha256']) {
      throw const FormatException('sha256');
    }
    final text = utf8.decode(bytes);
    final file = CommunityFile.parse(text);
    if (file.version != m['version']) throw const FormatException('version');
    final tmp = File('${_cache.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(_cache.path);
    return file;
  }

  Future<List<int>> _get(Uri url) async {
    final r = await _client.get(url).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw HttpException('${r.statusCode}', uri: url);
    return r.bodyBytes;
  }
}
