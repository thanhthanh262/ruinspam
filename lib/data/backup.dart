import 'dart:convert';

import '../models/phone.dart';
import '../models/rule.dart';

enum BackupError { notBackup, newerVersion, corrupt }

class BackupException implements Exception {
  const BackupException(this.error);
  final BackupError error;
}

const backupSchema = 1;

/// Chỉ xuất quy tắc người dùng tự tạo; bộ dựng sẵn được tải lại từ nguồn.
String encodeBackup(Iterable<Rule> rules, Iterable<String> whitelist) =>
    const JsonEncoder.withIndent('  ').convert({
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
    });

(List<Rule>, List<String>) decodeBackup(String text) {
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
    return (rules, (j['whitelist'] as List).cast<String>().toList());
  } on TypeError {
    throw const BackupException(BackupError.corrupt);
  }
}
