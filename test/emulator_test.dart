// Chạy app thật với Auth và Firestore giả lập, để kiểm firestore.rules:
//   npx firebase-tools@16 emulators:exec --project ruinspam \
//     --only auth,firestore "flutter test test/emulator_test.dart"
// Ngoài emulator thì các test này tự bỏ qua.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/data/app_db.dart';
import 'package:ruinspam/data/community.dart';
import 'package:ruinspam/models/caller.dart';
import 'package:ruinspam/models/rule.dart';
import 'package:ruinspam/services/auth.dart';
import 'package:ruinspam/services/backup.dart';
import 'package:ruinspam/services/report.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers.dart';

void main() {
  final authHost = Platform.environment['FIREBASE_AUTH_EMULATOR_HOST'];
  final dbHost = Platform.environment['FIRESTORE_EMULATOR_HOST'];
  final skip = authHost == null || dbHost == null ? 'cần emulator' : null;
  const root = 'projects/$firebaseProjectId/databases/(default)/documents';
  const password = 'matkhau123';
  var n = 0;

  final db = Uri.parse('http://$dbHost/v1/');
  late AuthClient auth;
  late ReportClient reports;
  late String email;

  AuthClient newAuth() {
    String? saved;
    return AuthClient(
      load: () async => saved,
      save: (s) async => saved = s,
      apiKey: 'gia',
      authBase: Uri.parse(
        'http://$authHost/identitytoolkit.googleapis.com/v1/',
      ),
      tokenUrl: Uri.parse(
        'http://$authHost/securetoken.googleapis.com/v1/token',
      ),
    );
  }

  /// Bấm link trong email xác minh mới nhất.
  Future<void> verify(String email) async {
    final r = await http.get(
      Uri.parse(
        'http://$authHost/emulator/v1/projects/$firebaseProjectId/oobCodes',
      ),
    );
    final codes = (jsonDecode(r.body) as Map)['oobCodes'] as List;
    final mine = codes.lastWhere(
      (c) => c['email'] == email && c['requestType'] == 'VERIFY_EMAIL',
    );
    expect((await http.get(Uri.parse(mine['oobLink']))).statusCode, 200);
  }

  Future<String> resetCode(String email) async {
    final r = await http.get(
      Uri.parse(
        'http://$authHost/emulator/v1/projects/$firebaseProjectId/oobCodes',
      ),
    );
    final codes = (jsonDecode(r.body) as Map)['oobCodes'] as List;
    return codes.lastWhere(
          (c) => c['email'] == email && c['requestType'] == 'PASSWORD_RESET',
        )['oobCode']
        as String;
  }

  /// Gọi Firestore bằng quyền chủ dự án ("owner") hoặc bằng token bất kỳ.
  Future<http.Response> commit(String token, List<Object> writes) => http.post(
    Uri.parse('$db$root:commit'),
    headers: {'Authorization': 'Bearer $token'},
    body: jsonEncode({'writes': writes}),
  );
  Future<Map<String, dynamic>> docs(String collection) async {
    final r = await http.get(
      Uri.parse('$db$root/$collection?pageSize=300'),
      headers: {'Authorization': 'Bearer owner'},
    );
    return {
      for (final d in (jsonDecode(r.body) as Map)['documents'] as List? ?? [])
        (d['name'] as String).split('/').last: d['fields'],
    };
  }

  Map<String, Object> reportWrite(
    String uid,
    String so, {
    String? id,
    Map<String, Object> extra = const {},
  }) => {
    'update': {
      'name': '$root/reports/${id ?? '${uid}_$so'}',
      'fields': {
        'so': {'stringValue': so},
        'tai_khoan': {'stringValue': uid},
        'nguon': {'stringValue': 'cuoc_goi'},
        'nhan': {'stringValue': 'khac'},
        'phan_bien': {'booleanValue': false},
        ...extra,
      },
    },
    'updateTransforms': [
      {'fieldPath': 'ngay', 'setToServerValue': 'REQUEST_TIME'},
    ],
  };
  Map<String, Object> countWrite(String uid, int dem, String so) => {
    'update': {
      'name': '$root/accounts/$uid',
      'fields': {
        'dem': {'integerValue': '$dem'},
        'so_cuoi': {'stringValue': so},
      },
    },
    'updateMask': {
      'fieldPaths': ['dem', 'so_cuoi'],
    },
  };

  setUp(() async {
    if (skip != null) return;
    auth = newAuth();
    reports = ReportClient(auth, base: db);
    email = 'u${DateTime.now().microsecondsSinceEpoch}${n++}@example.com';
    await auth.signUp(email, password);
  });

  Future<AuthToken> verified() async {
    await verify(email);
    return (await auth.token(refresh: true))!;
  }

  final wrong = throwsA(
    isA<AuthException>().having((e) => e.error, 'error', AuthError.saiThongTin),
  );

  test('đổi mật khẩu: mật khẩu cũ hết dùng được, phiên này còn', () async {
    await expectLater(auth.changePassword('nham-roi', 'matkhaumoi1'), wrong);
    final uid = (await auth.token())!.uid;
    await auth.changePassword(password, 'matkhaumoi1');
    expect((await auth.token(refresh: true))!.uid, uid);
    await expectLater(newAuth().signIn(email, password), wrong);
    await newAuth().signIn(email, 'matkhaumoi1');
  }, skip: skip);

  test('quên mật khẩu: đặt lại bằng mã trong email', () async {
    await newAuth().sendPasswordReset(' $email ');
    final r = await http.post(
      Uri.parse(
        'http://$authHost/identitytoolkit.googleapis.com/v1/'
        'accounts:resetPassword?key=gia',
      ),
      body: jsonEncode({
        'oobCode': await resetCode(email),
        'newPassword': 'matkhaumoi2',
      }),
      headers: {'Content-Type': 'application/json'},
    );
    expect(r.statusCode, 200, reason: r.body);
    await expectLater(newAuth().signIn(email, password), wrong);
    await newAuth().signIn(email, 'matkhaumoi2');
  }, skip: skip);

  test('chưa xác minh bị từ chối, xác minh xong thì gửi được', () async {
    final t = (await auth.token())!;
    var r = await reports.report('0877123456', nguon: 'cuoc_goi');
    expect(r.error, ReportError.chuaXacMinh);

    // Bỏ qua kiểm tra của app và ghi thẳng: rules vẫn phải chặn.
    final write = countWrite(t.uid, 1, '0877123456')..remove('updateMask');
    write['updateTransforms'] = [
      for (final f in ['tao', 'moc'])
        {'fieldPath': f, 'setToServerValue': 'REQUEST_TIME'},
    ];
    final body = [write, reportWrite(t.uid, '0877123456')];
    expect((await commit(t.value, body)).statusCode, 403);

    await verify(email);
    r = await reports.report('0877123456', nguon: 'cuoc_goi');
    expect(r.ok, isTrue);
    expect(await docs('reports'), contains('${t.uid}_0877123456'));
  }, skip: skip);

  test('hạn mức 10 báo cáo mỗi ngày, qua ngày thì đếm lại', () async {
    final t = await verified();
    for (var i = 0; i < 10; i++) {
      final r = await reports.report('087712345$i', nguon: 'nhap_tay');
      expect(r.ok, isTrue, reason: 'lần $i');
    }
    final r = await reports.report('0999999999', nguon: 'nhap_tay');
    expect(r.error, ReportError.quaHanMuc);
    const so = '0999999999';
    for (final dem in [11, 1, 10]) {
      final w = [countWrite(t.uid, dem, so), reportWrite(t.uid, so)];
      expect((await commit(t.value, w)).statusCode, 403, reason: 'dem $dem');
    }

    // Lùi mốc về hôm trước bằng quyền chủ dự án.
    final truoc = DateTime.now().toUtc().subtract(const Duration(hours: 25));
    await commit('owner', [
      {
        'update': {
          'name': '$root/accounts/${t.uid}',
          'fields': {
            'moc': {'timestampValue': truoc.toIso8601String()},
          },
        },
        'updateMask': {
          'fieldPaths': ['moc'],
        },
      },
    ]);
    expect((await reports.report(so, nguon: 'nhap_tay')).ok, isTrue);
    expect((await docs('accounts'))[t.uid]['dem'], {'integerValue': '1'});
  }, skip: skip);

  test('rules chặn các kiểu ghi gian', () async {
    final t = await verified();
    expect((await reports.report('0877000001', nguon: 'cuoc_goi')).ok, isTrue);
    const so = '0877000002';
    final dem = countWrite(t.uid, 2, so);
    final cases = <String, List<Object>>{
      'không tăng bộ đếm': [reportWrite(t.uid, so)],
      'hai báo cáo, một lần đếm': [
        dem,
        reportWrite(t.uid, so),
        reportWrite(t.uid, '0877000003'),
      ],
      'id không khớp số': [dem, reportWrite(t.uid, so, id: 'x')],
      'mạo danh người khác': [dem, reportWrite('nguoi_khac', so)],
      'nhãn lạ': [
        dem,
        reportWrite(
          t.uid,
          so,
          extra: {
            'nhan': {'stringValue': 'bia'},
          },
        ),
      ],
      'loại người gọi mà ghi như báo spam': [
        dem,
        reportWrite(
          t.uid,
          so,
          extra: {
            'nhan': {'stringValue': 'ngan_hang'},
          },
        ),
      ],
      for (final (ten, v) in [
        ('chi tiết quá dài', {'stringValue': 'a' * 1001}),
        ('chi tiết rỗng', {'stringValue': ''}),
        ('chi tiết không phải chữ', {'integerValue': '1'}),
      ])
        ten: [
          dem,
          reportWrite(t.uid, so, extra: {'chi_tiet': v}),
        ],
      'thêm trường': [
        dem,
        reportWrite(
          t.uid,
          so,
          extra: {
            'tin_cay': {'doubleValue': 99},
          },
        ),
      ],
      'xoá bản ghi hạn mức': [
        {'delete': '$root/accounts/${t.uid}'},
      ],
      'tự tăng độ tin cậy': [
        {
          'update': {
            'name': '$root/accounts/${t.uid}',
            'fields': {
              'tin_cay': {'doubleValue': 99},
            },
          },
          'updateMask': {
            'fieldPaths': ['tin_cay'],
          },
        },
      ],
    };
    for (final c in cases.entries) {
      final r = await commit(t.value, c.value);
      expect(r.statusCode, 403, reason: c.key);
    }
    // Bản đúng vẫn qua, nên các lần từ chối ở trên không phải do dữ liệu mẫu hỏng.
    final r = await commit(t.value, [dem, reportWrite(t.uid, so)]);
    expect(r.statusCode, 200, reason: r.body);
  }, skip: skip);

  test('gửi được mọi loại người gọi, kèm chi tiết', () async {
    final t = await verified();
    // Quá hạn mức mỗi ngày của một tài khoản nên phải chia hai lượt.
    const luot = ReportClient.toiDaMoiNgay;
    expect(callerKinds.length, lessThanOrEqualTo(2 * luot));
    for (final (i, k) in callerKinds.indexed) {
      if (i == luot) {
        final khac = newAuth();
        await khac.signUp('loai$email', password);
        await khac.sendVerification();
        await verify('loai$email');
        reports = ReportClient(khac, base: db);
      }
      final r = await reports.report(
        '08770001${i.toString().padLeft(2, '0')}',
        nguon: 'cuoc_goi',
        nhan: k,
        chiTiet: i == 0 ? 'ă' * ReportClient.chiTietToiDa : '',
      );
      expect(r.ok, isTrue, reason: k);
    }
    final d = (await docs('reports'))['${t.uid}_0877000100'];
    expect(d['nhan'], {'stringValue': callerKinds.first});
    expect(d['chi_tiet'], {'stringValue': 'ă' * ReportClient.chiTietToiDa});
  }, skip: skip);

  test('khiếu nại thay báo cáo cũ, không tự duyệt gỡ nhãn được', () async {
    final t = await verified();
    const so = '0877123456';
    expect((await reports.report(so, nguon: 'cuoc_goi')).ok, isTrue);
    final r = await reports.report(
      so,
      nguon: 'nhap_tay',
      phanBien: true,
      chiTiet: 'Đây là số của tôi',
    );
    expect(r.ok, isTrue);
    final d = (await docs('reports'))['${t.uid}_$so'];
    expect(d['phan_bien'], {'booleanValue': true});
    expect(d['nhan'], {'stringValue': 'khac'});
    final go = await commit(t.value, [
      {
        'update': {'name': '$root/go_nhan/$so', 'fields': <String, Object>{}},
      },
    ]);
    expect(go.statusCode, 403);
  }, skip: skip);

  test('ba người gán nhãn thì máy của người thứ tư nhận được nhãn', () async {
    const nhan = {'0240000501': 'giao_hang', '0240000502': 'quang_cao'};
    for (var i = 0; i < 3; i++) {
      final nguoi = newAuth();
      final mail = 'bao$i$email';
      await nguoi.signUp(mail, password);
      await nguoi.sendVerification();
      await verify(mail);
      final uid = (await nguoi.token(refresh: true))!.uid;
      final bao = ReportClient(nguoi, base: db);
      for (final MapEntry(key: so, value: loai) in nhan.entries) {
        final r = await bao.report(so, nguon: 'cuoc_goi', nhan: loai);
        expect(r.ok, isTrue, reason: '${r.error}');
      }
      // Tài khoản mới dưới 3 ngày bị tính nhẹ, nên cho nó cũ đi.
      final r = await commit('owner', [
        {
          'update': {
            'name': '$root/accounts/$uid',
            'fields': {
              'tao': {'timestampValue': '2026-01-01T00:00:00Z'},
            },
          },
          'updateMask': {
            'fieldPaths': ['tao'],
          },
        },
      ]);
      expect(r.statusCode, 200, reason: r.body);
    }
    final cham = await Process.run(
      'python3',
      ['tool/community.py', '--firestore'],
      environment: {'GOOGLE_CLOUD_PROJECT': firebaseProjectId},
    );
    expect(cham.exitCode, 0, reason: '${cham.stderr}');

    await verified();
    final repo = CommunityRepository(auth, base: db);
    final kho = (await repo.update((await repo.access())!, 0))!;
    sqfliteFfiInit();
    // E2E_DB: giữ lại DB để đưa vào máy ảo Android rồi gọi thử.
    final may = await AppDb.open(
      factory: databaseFactoryFfi,
      path: Platform.environment['E2E_DB'] ?? inMemoryDatabasePath,
    );
    await may.replaceCommunity(kho.numbers, kho.kinds);
    final loai = await may.communityKind('0240000501');
    expect((loai!.loai, loai.soNguoiBao), ('giao_hang', 3));
    expect((await may.community('0240000502'))!.nhan, 'quang_cao');
    await may.db.close();
  }, skip: skip);

  test('kho số: chỉ người đã xác minh đọc được, không ai ghi được', () async {
    const doc = '$root/kho/cong_dong';
    await commit('owner', [
      {
        'update': {
          'name': doc,
          'fields': {
            'version': {'integerValue': '7'},
            'data': {
              'stringValue': '{"schema":1,"version":7,"numbers":[],"loai":[]}',
            },
          },
        },
      },
    ]);
    final repo = CommunityRepository(auth, base: db);
    expect(await repo.access(), isNull);
    final chua = (await auth.token())!;
    Future<int> get(String path, [String? token]) async => (await http.get(
      Uri.parse('$db$path'),
      headers: {if (token != null) 'Authorization': 'Bearer $token'},
    )).statusCode;
    expect(await get(doc), 403);
    expect(await get(doc, chua.value), 403);

    final t = await verified();
    expect((await repo.update((await repo.access())!, 1))!.version, 7);
    expect(await get('$root/kho', t.value), 403);
    final ghi = await commit(t.value, [
      {
        'update': {'name': doc, 'fields': <String, Object>{}},
      },
    ]);
    expect(ghi.statusCode, 403);
  }, skip: skip);

  test('ghi lại đồng ý của chính mình, không xoá được', () async {
    final t = (await auth.token())!;
    expect((await reports.recordConsent()).ok, isTrue);
    final d = (await docs('dong_y'))[t.uid];
    expect(d['ban'], {'stringValue': ReportClient.banDongY});
    expect(d['luc'], contains('timestampValue'));
    for (final w in [
      {'delete': '$root/dong_y/${t.uid}'},
      {
        'update': {
          'name': '$root/dong_y/nguoi_khac',
          'fields': {
            'ban': {'stringValue': 'x'},
          },
        },
        'updateTransforms': [
          {'fieldPath': 'luc', 'setToServerValue': 'REQUEST_TIME'},
        ],
      },
    ]) {
      expect((await commit(t.value, [w])).statusCode, 403);
    }
  }, skip: skip);

  test('sao lưu: chưa xác minh vẫn lưu được, chỉ chủ đọc được', () async {
    final mine = BackupClient(auth, base: db);
    final uid = (await auth.token())!.uid;
    expect(await reports.agreedVersion(), isNull);
    await reports.recordConsent();
    expect(await reports.agreedVersion(), ReportClient.banDongY);

    expect(await mine.load(), isNull);
    final t1 = await mine.save('{"ten":"Cô Lan"}');
    final got = (await mine.load())!;
    expect((got.data, got.time), ('{"ten":"Cô Lan"}', t1));
    // Hai máy cùng ghi: máy cầm mốc cũ không đè được.
    final t2 = await mine.save('b', replaces: t1);
    await expectLater(mine.save('c'), throwsA(anything));
    await expectLater(mine.save('c', replaces: t1), throwsA(anything));
    expect((await mine.load())!.data, 'b');
    await mine.save('x' * 500000, replaces: t2);

    final khac = newAuth();
    await khac.signUp('khac$email', password);
    final b = (await khac.token())!;
    final id = '$root/sao_luu/$uid';
    for (final path in [id, '$root/sao_luu']) {
      final r = await http.get(
        Uri.parse('$db$path'),
        headers: {'Authorization': 'Bearer ${b.value}'},
      );
      expect(r.statusCode, 403, reason: path);
    }
    Map<String, Object> write(String name, Map<String, Object> fields) => {
      'update': {'name': name, 'fields': fields},
      'updateTransforms': [
        {'fieldPath': 'luc', 'setToServerValue': 'REQUEST_TIME'},
      ],
    };
    const ok = {'stringValue': 'x'};
    final cua = '$root/sao_luu/${b.uid}';
    final cases = <String, Map<String, Object>>{
      'ghi hộ người khác': write(id, {'du_lieu': ok}),
      'xoá của người khác': {'delete': id},
      'thêm trường': write(cua, {'du_lieu': ok, 'la': ok}),
      'thiếu dữ liệu': write(cua, {}),
      'quá dài': write(cua, {
        'du_lieu': {'stringValue': 'x' * 500001},
      }),
    };
    for (final c in cases.entries) {
      expect((await commit(b.value, [c.value])).statusCode, 403, reason: c.key);
    }
    final r = await commit(b.value, [
      write(cua, {'du_lieu': ok}),
    ]);
    expect(r.statusCode, 200, reason: r.body);

    await mine.delete();
    expect(await mine.load(), isNull);
  }, skip: skip);

  test('cài lại app rồi đăng nhập thì có lại quy tắc và tên', () async {
    sqfliteFfiInit();
    final dir = Directory.systemTemp.createTempSync('ruinspam');
    addTearDown(() => dir.deleteSync(recursive: true));
    Future<AppState> phone(String name) async {
      final may = await AppDb.open(
        factory: databaseFactoryFfi,
        path: '${dir.path}/$name.db',
      );
      final a = newAuth();
      final s = AppState(
        may,
        FakeNative(),
        presetRepo(),
        auth: a,
        reportClient: ReportClient(a, base: db),
        backupClient: BackupClient(a, base: db),
      );
      addTearDown(may.db.close);
      addTearDown(s.dispose);
      await s.init();
      return s;
    }

    final cu = await phone('cu');
    await cu.signUp('cu$email', password);
    await cu.saveRule(
      Rule(prefix: '0868', soChuSoX: 6, ngayTao: DateTime(2026)),
    );
    await cu.saveCaller(Caller(so: '0901234567', ten: 'Cô Lan'));
    expect(await cu.syncBackup(), BackupResult.khongDoi);
    expect(cu.backupTime, isNotNull);

    final moi = await phone('moi');
    expect(await moi.signIn('cu$email', password), BackupResult.daKhoiPhuc);
    expect(moi.rules.single.prefix, '0868');
    expect(moi.callers.single.ten, 'Cô Lan');
    expect(moi.backupOn, isTrue);

    final uid = (await moi.auth!.token())!.uid;
    expect((await docs('sao_luu')).keys, contains(uid));
    expect((await moi.deleteAccount(password)).ok, isTrue);
    expect((await docs('sao_luu')).keys, isNot(contains(uid)));
  }, skip: skip);

  test('không đọc hay xoá được báo cáo của người khác', () async {
    final a = await verified();
    expect((await reports.report('0877123456', nguon: 'cuoc_goi')).ok, isTrue);
    final khac = newAuth();
    await khac.signUp('khac$email', password);
    final b = (await khac.token())!;
    final id = '$root/reports/${a.uid}_0877123456';
    expect(
      (await commit(b.value, [
        {'delete': id},
      ])).statusCode,
      403,
    );
    for (final path in [id, '$root/reports', '$root/accounts/${a.uid}']) {
      final r = await http.get(
        Uri.parse('$db$path'),
        headers: {'Authorization': 'Bearer ${b.value}'},
      );
      expect(r.statusCode, 403, reason: path);
    }
  }, skip: skip);

  test('xoá tài khoản thì mất báo cáo, số cuối và đăng nhập', () async {
    final t = await verified();
    await reports.report('0877123456', nguon: 'cuoc_goi');
    await reports.report('0877123457', nguon: 'cuoc_goi');
    expect((await reports.deleteReports()).ok, isTrue);
    expect((await docs('reports')).keys.where((k) => k.startsWith(t.uid)), []);
    expect((await docs('accounts'))[t.uid]['so_cuoi'], {'stringValue': ''});
    await auth.delete();
    expect(auth.email, isNull);
    await expectLater(
      auth.signIn(email, password),
      throwsA(isA<AuthException>()),
    );
  }, skip: skip);
}
