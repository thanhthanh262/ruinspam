import 'package:sqflite/sqflite.dart';

import '../models/backup.dart';
import '../models/caller.dart';
import '../models/community.dart';
import '../models/phone.dart';
import '../models/rule.dart';

class BlockEntry {
  const BlockEntry(this.number, this.time, this.pattern);
  final String number;
  final DateTime time;
  final String pattern;
}

class SeenEntry {
  const SeenEntry(this.number, this.time, this.pattern);
  final String? number;
  final DateTime time;

  /// Quy tắc đã khớp, 'off' nếu đang tắt chặn, 'allow' nếu trong danh sách cho phép.
  final String? pattern;
}

/// SQLite dùng chung với service Kotlin (xem RuleStore.kt). Đổi schema ở đây thì
/// phải đổi cả phía Kotlin.
class AppDb {
  AppDb(this.db);
  final Database db;

  static const fileName = 'ruinspam.db';
  static const logDays = 90;

  static Future<AppDb> open({DatabaseFactory? factory, String? path}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      path ?? '${await f.getDatabasesPath()}/$fileName',
      options: OpenDatabaseOptions(
        version: _migrations.length,
        onCreate: (db, v) => _migrate(db, 0, v),
        onUpgrade: _migrate,
      ),
    );
    return AppDb(db);
  }

  /// Phần tử thứ i nâng schema từ version i lên i+1. Chỉ thêm, không sửa cái cũ.
  static const _migrations = <List<String>>[
    [
      '''CREATE TABLE rules(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        prefix TEXT NOT NULL,
        so_chu_so_x INTEGER NOT NULL,
        chan_goi INTEGER NOT NULL DEFAULT 1,
        chan_sms INTEGER NOT NULL DEFAULT 0,
        bat_tat INTEGER NOT NULL DEFAULT 1,
        nguon TEXT NOT NULL,
        ngay_tao INTEGER NOT NULL,
        UNIQUE(prefix, so_chu_so_x, nguon))''',
      '''CREATE TABLE block_log(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        so TEXT NOT NULL, thoi_gian INTEGER NOT NULL, quy_tac TEXT NOT NULL)''',
      'CREATE INDEX block_log_time ON block_log(thoi_gian)',
      'CREATE TABLE whitelist(so TEXT PRIMARY KEY, ngay_them INTEGER NOT NULL)',
      'CREATE TABLE settings(khoa TEXT PRIMARY KEY, gia_tri TEXT NOT NULL)',
      '''CREATE TABLE seen_log(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        so TEXT, thoi_gian INTEGER NOT NULL, quy_tac TEXT)''',
    ],
    [
      '''CREATE TABLE community_numbers(
        so TEXT PRIMARY KEY,
        so_nguoi_bao INTEGER NOT NULL,
        diem REAL NOT NULL,
        trang_thai TEXT NOT NULL,
        nhan TEXT NOT NULL,
        cap_nhat INTEGER NOT NULL)''',
    ],
    [
      '''CREATE TABLE callers(
        so TEXT PRIMARY KEY,
        ten TEXT NOT NULL,
        loai TEXT)''',
      '''CREATE TABLE community_kinds(
        so TEXT PRIMARY KEY,
        so_nguoi_bao INTEGER NOT NULL,
        loai TEXT NOT NULL)''',
    ],
    ['ALTER TABLE community_numbers ADD COLUMN cung_nhan INTEGER'],
    ['CREATE TABLE trusted_numbers(so TEXT PRIMARY KEY)'],
  ];

  static Future<void> _migrate(Database db, int from, int to) async {
    for (var v = from; v < to; v++) {
      for (final sql in _migrations[v]) {
        await db.execute(sql);
      }
    }
  }

  // ---- rules ----

  Future<List<Rule>> rules() async => (await db.query(
    'rules',
    orderBy: 'ngay_tao DESC, id DESC',
  )).map(Rule.fromMap).toList();

  /// Thêm mới hoặc cập nhật theo id. Trùng prefix + X + nguồn thì ném lỗi.
  Future<int> saveRule(Rule r) async {
    if (r.id == null) return db.insert('rules', r.toMap());
    await db.update('rules', r.toMap(), where: 'id = ?', whereArgs: [r.id]);
    return r.id!;
  }

  Future<void> deleteRule(int id) =>
      db.delete('rules', where: 'id = ?', whereArgs: [id]);

  /// Thay toàn bộ quy tắc của một bộ dựng sẵn trong một transaction.
  Future<void> replaceSource(String nguon, Iterable<Rule> rules) =>
      db.transaction((t) async {
        await t.delete('rules', where: 'nguon = ?', whereArgs: [nguon]);
        final b = t.batch();
        for (final r in rules) {
          b.insert(
            'rules',
            r.toMap(),
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
        await b.commit(noResult: true);
      });

  /// Bỏ qua quy tắc đã có. Hoặc vào hết, hoặc không vào gì.
  Future<void> addRules(Iterable<Rule> rules) => db.transaction((t) async {
    final b = t.batch();
    for (final r in rules) {
      b.insert('rules', r.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await b.commit(noResult: true);
  });

  // ---- whitelist ----

  Future<List<String>> whitelist() async => (await db.query(
    'whitelist',
    orderBy: 'ngay_them DESC',
  )).map((m) => m['so'] as String).toList();

  /// Cho phép và chặn riêng loại trừ nhau: lựa chọn sau cùng thắng.
  Future<void> allow(String number) => db.transaction((t) async {
    final so = normalizePhone(number);
    await _unblock(t, so);
    await t.insert('whitelist', {
      'so': so,
      'ngay_them': _now(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  Future<void> block(String number) => db.transaction((t) async {
    final so = normalizePhone(number);
    await t.delete('whitelist', where: 'so = ?', whereArgs: [so]);
    await t.insert(
      'rules',
      Rule(
        prefix: so,
        soChuSoX: 0,
        nguon: Rule.single,
        ngayTao: DateTime.now(),
      ).toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  });

  Future<void> unblock(String number) => _unblock(db, normalizePhone(number));

  Future<void> _unblock(DatabaseExecutor e, String so) => e.delete(
    'rules',
    where: 'prefix = ? AND nguon = ?',
    whereArgs: [so, Rule.single],
  );

  Future<void> disallow(String number) => db.delete(
    'whitelist',
    where: 'so = ?',
    whereArgs: [normalizePhone(number)],
  );

  // ---- bộ số uy tín, rỗng khi người dùng tắt ----

  Future<Set<String>> trusted() async => {
    for (final m in await db.query('trusted_numbers')) m['so'] as String,
  };

  Future<void> replaceTrusted(Iterable<String> numbers) =>
      db.transaction((t) async {
        await t.delete('trusted_numbers');
        final b = t.batch();
        for (final n in numbers) {
          b.insert('trusted_numbers', {
            'so': n,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        await b.commit(noResult: true);
      });

  // ---- tên và loại người dùng tự ghi ----

  Future<List<Caller>> callers() async => (await db.query(
    'callers',
    orderBy: 'ten COLLATE NOCASE, so',
  )).map(Caller.fromMap).toList();

  /// Bỏ trống cả tên lẫn loại thì xoá.
  Future<void> saveCaller(Caller c) => c.isEmpty
      ? db.delete('callers', where: 'so = ?', whereArgs: [c.so])
      : db.insert(
          'callers',
          c.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

  // ---- khôi phục bản sao lưu ----

  /// Thêm những gì máy chưa có. Cái đã có trên máy luôn thắng, kể cả khi số đó
  /// đang được cho phép ở đây mà bị chặn riêng trong [b], hoặc ngược lại.
  Future<void> restore(Backup b) => db.transaction((t) async {
    const skip = ConflictAlgorithm.ignore;
    final allowed = {
      for (final m in await t.query('whitelist')) m['so'] as String,
    };
    final blocked = {
      for (final m in await t.query(
        'rules',
        where: 'nguon = ?',
        whereArgs: [Rule.single],
      ))
        m['prefix'] as String,
    };
    final now = _now();
    final w = t.batch();
    for (final r in b.rules) {
      if (r.nguon == Rule.single && allowed.contains(r.prefix)) continue;
      w.insert('rules', r.withoutId().toMap(), conflictAlgorithm: skip);
    }
    for (final (i, so) in b.whitelist.indexed) {
      if (blocked.contains(so)) continue;
      w.insert('whitelist', {
        'so': so,
        'ngay_them': now - i,
      }, conflictAlgorithm: skip);
    }
    for (final c in b.callers) {
      if (!c.isEmpty) w.insert('callers', c.toMap(), conflictAlgorithm: skip);
    }
    for (final e in b.settings.entries) {
      w.insert('settings', {
        'khoa': e.key,
        'gia_tri': e.value,
      }, conflictAlgorithm: skip);
    }
    await w.commit(noResult: true);
  });

  // ---- nhật ký ----

  Future<void> addLog(BlockEntry e) => db.insert('block_log', {
    'so': e.number,
    'thoi_gian': e.time.millisecondsSinceEpoch,
    'quy_tac': e.pattern,
  });

  Future<List<BlockEntry>> log({int limit = 500}) async =>
      (await db.query('block_log', orderBy: 'thoi_gian DESC', limit: limit))
          .map(
            (m) => BlockEntry(
              m['so'] as String,
              DateTime.fromMillisecondsSinceEpoch(m['thoi_gian'] as int),
              m['quy_tac'] as String,
            ),
          )
          .toList();

  /// Xoá cả nhật ký chẩn đoán, vì nó cũng chứa số điện thoại.
  Future<void> clearLog() => db.transaction((t) async {
    await t.delete('block_log');
    await t.delete('seen_log');
  });

  Future<int> pruneLog(DateTime now) => db.delete(
    'block_log',
    where: 'thoi_gian < ?',
    whereArgs: [
      now.subtract(const Duration(days: logDays)).millisecondsSinceEpoch,
    ],
  );

  Future<List<SeenEntry>> seen() async =>
      (await db.query('seen_log', orderBy: 'id DESC', limit: 50))
          .map(
            (m) => SeenEntry(
              m['so'] as String?,
              DateTime.fromMillisecondsSinceEpoch(m['thoi_gian'] as int),
              m['quy_tac'] as String?,
            ),
          )
          .toList();

  // ---- kho số cộng đồng ----

  /// Thay toàn bộ kho trong một transaction: hoặc vào hết, hoặc giữ bản cũ.
  Future<void> replaceCommunity(
    Iterable<CommunityNumber> numbers, [
    Iterable<CommunityKind> kinds = const [],
  ]) => db.transaction((t) async {
    await t.delete('community_numbers');
    await t.delete('community_kinds');
    final b = t.batch();
    for (final n in numbers) {
      b.insert(
        'community_numbers',
        n.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    for (final k in kinds) {
      b.insert(
        'community_kinds',
        k.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await b.commit(noResult: true);
  });

  /// Thông tin cộng đồng về [number], null nếu kho không có số này.
  Future<CommunityNumber?> community(String number) async {
    final rows = await db.query(
      'community_numbers',
      where: 'so = ?',
      whereArgs: [normalizePhone(number)],
      limit: 1,
    );
    return rows.isEmpty ? null : CommunityNumber.fromMap(rows.first);
  }

  Future<CommunityKind?> communityKind(String number) async {
    final rows = await db.query(
      'community_kinds',
      where: 'so = ?',
      whereArgs: [normalizePhone(number)],
      limit: 1,
    );
    return rows.isEmpty ? null : CommunityKind.fromMap(rows.first);
  }

  Future<int> communityCount() async {
    final r = await db.rawQuery(
      'SELECT (SELECT COUNT(*) FROM community_numbers)'
      ' + (SELECT COUNT(*) FROM community_kinds)',
    );
    return Sqflite.firstIntValue(r) ?? 0;
  }

  // ---- thống kê ----

  /// Số cuộc gọi bị chặn theo tuần (bắt đầu thứ Hai), cũ nhất trước.
  Future<List<(DateTime, int)>> weekly(DateTime now, {int weeks = 8}) async {
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final out = <(DateTime, int)>[];
    for (var i = weeks - 1; i >= 0; i--) {
      final a = DateTime(monday.year, monday.month, monday.day - 7 * i);
      final b = DateTime(a.year, a.month, a.day + 7);
      final n = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM block_log WHERE thoi_gian >= ? AND thoi_gian < ?',
          [a.millisecondsSinceEpoch, b.millisecondsSinceEpoch],
        ),
      );
      out.add((a, n ?? 0));
    }
    return out;
  }

  Future<List<(String, int)>> topRules({int limit = 5}) async =>
      (await db.rawQuery(
        'SELECT quy_tac, COUNT(*) AS n FROM block_log '
        'GROUP BY quy_tac ORDER BY n DESC, quy_tac LIMIT ?',
        [limit],
      )).map((m) => (m['quy_tac'] as String, m['n'] as int)).toList();

  // ---- cấu hình (service Kotlin đọc: enabled, skip_call_log, suggest) ----

  Future<Map<String, String>> settings() async => {
    for (final m in await db.query('settings'))
      m['khoa'] as String: m['gia_tri'] as String,
  };

  Future<void> setSetting(String key, String value) => db.insert('settings', {
    'khoa': key,
    'gia_tri': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  int _now() => DateTime.now().millisecondsSinceEpoch;
}
