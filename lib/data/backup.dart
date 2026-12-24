import 'dart:convert';

import '../models/caller.dart';
import '../models/phone.dart';
import '../models/rule.dart';

enum BackupError { notBackup, newerVersion, corrupt }

class BackupException implements Exception {
  const BackupException(this.error);
  final BackupError error;
}

const backupSchema = 1;

/// Chỉ xuất quy tắc người dùng tự tạo; bộ dựng sẵn được tải lại từ nguồn.
String encodeBackup(
  Iterable<Rule> rules,
  Iterable<String> whitelist, [
  Iterable<Caller> callers = const [],
]) => const JsonEncoder.withIndent('  ').convert({
  'app': 'ruinspam',
  'schema': backupSchema,
  'rules': [
    for (final r in rules)
      if (r.nguon == Rule.manual)
        {
          'prefix': r.prefix,
          'x': r.soChuSoX,
          'chanGoi': r.chanGoi,
          'chanSMS': r.chanSMS,
          'batTat': r.batTat,
          'ngayTao': r.ngayTao.millisecondsSinceEpoch,
        },
  ],
  'whitelist': whitelist.toList(),
  'callers': [for (final c in callers) c.toMap()],
});

(List<Rule>, List<String>, List<Caller>) decodeBackup(String text) {
  final Object? j;
  try {
    j = jsonDecode(text);
  } on FormatException {
    throw const BackupException(BackupError.notBackup);
  }
  if (j is! Map || j['app'] != 'ruinspam') {
    throw const BackupException(BackupError.notBackup);
  }
  final schema = j['schema'];
  if (schema is! int) throw const BackupException(BackupError.corrupt);
  if (schema > backupSchema) {
    throw const BackupException(BackupError.newerVersion);
  }
  try {
    final rules = [
      for (final m in j['rules'] as List)
        Rule(
          prefix: normalizePhone(m['prefix'] as String),
          soChuSoX: m['x'] as int,
          chanGoi: m['chanGoi'] as bool,
          chanSMS: m['chanSMS'] as bool,
          batTat: m['batTat'] as bool,
          ngayTao: DateTime.fromMillisecondsSinceEpoch(m['ngayTao'] as int),
        ),
    ];
    for (final r in rules) {
      final bad =
          r.soChuSoX < Rule.anyLength ||
          (checkRule(r, const [])?.blocking ?? false);
      if (bad) throw const BackupException(BackupError.corrupt);
    }
    // Bản sao lưu cũ chưa có mục này.
    final callers = [
      for (final m in j['callers'] as List? ?? const [])
        Caller.fromMap((m as Map).cast<String, Object?>()),
    ];
    for (final c in callers) {
      final loai = c.loai;
      final bad =
          c.so.length < 3 ||
          c.isEmpty ||
          c.ten.length > Caller.maxName ||
          (loai != null &&
              !spamKinds.contains(loai) &&
              !callerKinds.contains(loai));
      if (bad) throw const BackupException(BackupError.corrupt);
    }
    return (rules, (j['whitelist'] as List).cast<String>().toList(), callers);
  } on TypeError {
    throw const BackupException(BackupError.corrupt);
  }
}
