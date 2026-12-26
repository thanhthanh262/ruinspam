import 'dart:convert';

import 'caller.dart';
import 'phone.dart';
import 'rule.dart';

/// Những gì người dùng tự đặt trong app, để lấy lại sau khi cài lại. Không có
/// nhật ký cuộc gọi: đó là chuyện ai đã gọi cho ai, không nên rời khỏi máy.
class Backup {
  const Backup({
    this.rules = const [],
    this.whitelist = const [],
    this.callers = const [],
    this.settings = const {},
    this.pro = false,
  });

  static const version = 1;

  /// Giá trị của bộ dựng sẵn đang bật. Trên máy nó là version của bộ; để khác
  /// mọi version thì AppState tự nạp lại nội dung bộ theo bản đang có.
  static const presetOn = 'bat';

  static bool isPreset(String key) =>
      key == 'trusted_on' || key.startsWith('preset_on:');

  /// Cài đặt được sao lưu. Quyền Android, phiên đăng nhập và Pro không có ở
  /// đây: chúng thuộc về máy hoặc về Google Play.
  static bool keeps(String key) =>
      isPreset(key) ||
      const {
        'enabled',
        'skip_call_log',
        'suggest',
        'rules_list',
        'giao_dien',
      }.contains(key);

  /// Quy tắc tự đặt và số chặn riêng.
  final List<Rule> rules;

  /// Mới nhất trước.
  final List<String> whitelist;
  final List<Caller> callers;
  final Map<String, String> settings;

  /// Lúc sao lưu có Pro, hoặc từng có. Quy tắc và bộ bị tắt vì hết Pro vẫn ghi
  /// là bật, để gia hạn trên máy mới thì chúng bật lại.
  final bool pro;

  String encode() => jsonEncode({
    'v': version,
    'pro': pro,
    'quy_tac': [for (final r in rules) r.toMap()..remove('id')],
    'cho_phep': whitelist,
    'ten': [for (final c in callers) c.toMap()],
    'cai_dat': {for (final k in settings.keys.toList()..sort()) k: settings[k]},
  });

  /// Bỏ qua mục hỏng. Ném [FormatException] nếu cả bản không đọc được, kể cả
  /// khi do app mới hơn ghi: khi đó máy này không được ghi đè lên nó.
  factory Backup.parse(String text) {
    final m = jsonDecode(text);
    if (m is! Map || m['v'] != version) {
      throw const FormatException('Không đọc được bản sao lưu');
    }
    List<Object?> list(String key) => m[key] is List ? m[key] as List : [];
    final prefix = RegExp(r'^\+?\d{1,16}$');
    return Backup(
      pro: m['pro'] == true,
      rules: [
        for (final r in list('quy_tac'))
          if (r
              case {
                'prefix': final String p,
                'so_chu_so_x': final int x,
                'nguon': Rule.manual || Rule.single,
                'ngay_tao': int _,
              }
              when prefix.hasMatch(p) && x >= Rule.anyLength && x <= 16)
            Rule.fromMap(r.cast()),
      ],
      whitelist: [
        for (final s in list('cho_phep'))
          if (s is String && normalizePhone(s).isNotEmpty) normalizePhone(s),
      ],
      callers: [
        for (final c in list('ten'))
          if (c case {'so': final String so, 'ten': String _, 'loai': String? _}
              when normalizePhone(so).isNotEmpty)
            Caller.fromMap(c.cast()),
      ],
      settings: {
        if (m['cai_dat'] case final Map s)
          for (final e in s.entries)
            if (e case MapEntry(key: final String k, value: final String v)
                when keeps(k))
              k: v,
      },
    );
  }
}
