import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../models/phone.dart';
import '../models/rule.dart';
import 'pages.dart';

class PresetSet {
  const PresetSet(this.id, this.name, this.description, this.rules);
  final String id;
  final String name;
  final String description;
  final List<Rule> rules;

  String get source => 'preset:$id';
}

/// Số các tổ chức đã công bố là dùng để gọi cho khách. Khác [PresetSet]: bật thì
/// các số này không bị chặn. Để ở khoá riêng trong file, vì bản app cũ coi mọi
/// thứ trong `sets` là đầu số cần chặn.
class TrustedSet {
  const TrustedSet(this.name, this.description, this.orgs);
  static const empty = TrustedSet('', '', []);

  final String name;
  final String description;
  final List<(String, List<String>)> orgs;

  Iterable<String> get numbers => orgs.expand((o) => o.$2);
}

class PresetFile {
  const PresetFile(this.version, this.sets, [this.trusted = TrustedSet.empty]);
  final int version;
  final List<PresetSet> sets;
  final TrustedSet trusted;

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
      ], _trusted(j['uy_tin'] as Map?));
    } on TypeError {
      throw const FormatException('presets');
    }
  }

  static TrustedSet _trusted(Map? j) {
    if (j == null) return TrustedSet.empty;
    return TrustedSet(j['name'] as String, j['description'] as String, [
      for (final o in j['orgs'] as List)
        (
          o['name'] as String,
          [for (final n in o['numbers'] as List) _number(n as String)],
        ),
    ]);
  }

  static String _number(String raw) {
    final n = normalizePhone(raw);
    if (n.length < 3) throw FormatException('số $raw');
    return n;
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

/// Bộ đầu số dựng sẵn: kèm trong app, cập nhật qua Firebase Hosting, cache trên máy.
class PresetRepository {
  PresetRepository({
    required this.cacheDir,
    http.Client? client,
    this.loadAsset,
  }) : _client = client ?? http.Client();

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
  Future<PresetFile?> update(int current) => updateFromPages(
    client: _client,
    path: 'presets/presets.json',
    cache: _cache,
    current: current,
    parse: PresetFile.parse,
    versionOf: (f) => f.version,
  );
}
