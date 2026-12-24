import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Nơi app tải mọi dữ liệu dùng chung, mỗi kho một thư mục có manifest.json.
final pagesRoot = Uri.parse('https://thanhthanh262.github.io/ruinspam/');

/// Tải [path] (ví dụ `community/community.json`) nếu manifest cùng thư mục có
/// version cao hơn [current], ngược lại trả null. Chỉ ghi [cache] khi SHA-256
/// khớp manifest và [parse] đọc được nội dung.
Future<T?> updateFromPages<T extends Object>({
  required http.Client client,
  required String path,
  required File cache,
  required int current,
  required T Function(String) parse,
  required int Function(T) versionOf,
}) async {
  final url = pagesRoot.resolve(path);
  final m = jsonDecode(
    utf8.decode(await _get(client, url.resolve('manifest.json'))),
  );
  if (m is! Map || m['version'] is! int || m['sha256'] is! String) {
    throw const FormatException('manifest');
  }
  if ((m['version'] as int) <= current) return null;
  final bytes = await _get(client, url);
  if (sha256.convert(bytes).toString() != m['sha256']) {
    throw const FormatException('sha256');
  }
  final text = utf8.decode(bytes);
  final file = parse(text);
  if (versionOf(file) != m['version']) throw const FormatException('version');
  final tmp = File('${cache.path}.tmp');
  await tmp.writeAsString(text, flush: true);
  await tmp.rename(cache.path);
  return file;
}

Future<List<int>> _get(http.Client client, Uri url) async {
  final r = await client.get(url).timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw HttpException('${r.statusCode}', uri: url);
  return r.bodyBytes;
}
