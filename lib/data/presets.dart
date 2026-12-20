import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/phone.dart';
import '../models/rule.dart';

class PresetSet {
  const PresetSet(this.id, this.name, this.description, this.rules);
  final String id;
  final String name;
  final String description;
  final List<Rule> rules;

  String get source => 'preset:$id';
}

class PresetFile {
  const PresetFile(this.version, this.sets);
  final int version;
  final List<PresetSet> sets;

  /// Ném [FormatException] nếu nội dung không đúng schema.
  factory PresetFile.parse(String text) {
    try {
      final j = jsonDecode(text) as Map;
      if (j['schema'] != 1) throw const FormatException('schema');
      return PresetFile(j['version'] as int, [
        for (final s in j['sets'] as List)
          PresetSet(
            s['id'] as String,
            s['name'] as String,
            s['description'] as String,
            [for (final r in s['rules'] as List) _rule(r as Map, s['id'])],
          ),
      ]);
    } on TypeError {
      throw const FormatException('presets');
    }
  }

  static Rule _rule(Map r, Object? setId) {
    final rule = Rule(
      prefix: normalizePhone(r['prefix'] as String),
      soChuSoX: r['x'] as int,
      nguon: 'preset:$setId',
      ngayTao: DateTime.fromMillisecondsSinceEpoch(0),
    );
    if (rule.soChuSoX < Rule.anyLength ||
        (checkRule(rule, const [])?.blocking ?? false)) {
      throw FormatException('rule ${r['prefix']}');
    }
    return rule;
  }
}

/// Bộ đầu số dựng sẵn: kèm trong app, cập nhật qua GitHub Pages, cache trên máy.
class PresetRepository {
  PresetRepository({
    required this.cacheDir,
    http.Client? client,
    this.loadAsset,
  }) : _client = client ?? http.Client();

  static final manifestUrl = Uri.parse(
    'https://thanhthanh262.github.io/ruinspam/presets/manifest.json',
  );

  final String cacheDir;
  final http.Client _client;
  final Future<String> Function()? loadAsset;

  File get _cache => File('$cacheDir/presets.json');

  /// Bản mới hơn giữa cache và bản kèm app. Cache hỏng thì bỏ qua.
  Future<PresetFile> load() async {
    final bundled = PresetFile.parse(
      await (loadAsset ?? () => rootBundle.loadString('assets/presets.json'))(),
    );
    try {
      final cached = PresetFile.parse(await _cache.readAsString());
      return cached.version > bundled.version ? cached : bundled;
    } on FormatException {
      return bundled;
    } on FileSystemException {
      return bundled;
    }
  }

  /// Trả về bản mới nếu server có version cao hơn [current], ngược lại null.
  /// Chỉ ghi cache khi SHA-256 khớp manifest và nội dung đúng schema.
  Future<PresetFile?> update(int current) async {
    final m = jsonDecode(utf8.decode(await _get(manifestUrl)));
    if (m is! Map || m['version'] is! int || m['sha256'] is! String) {
      throw const FormatException('manifest');
    }
    if ((m['version'] as int) <= current) return null;
    final bytes = await _get(manifestUrl.resolve('presets.json'));
    if (sha256.convert(bytes).toString() != m['sha256']) {
      throw const FormatException('sha256');
    }
    final text = utf8.decode(bytes);
    final file = PresetFile.parse(text);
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
