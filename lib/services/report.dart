import '../models/caller.dart';
import '../models/phone.dart';
import 'auth.dart';
import 'firestore.dart';

export 'firestore.dart' show ReportError, firebaseProjectId;

class ReportResult {
  const ReportResult(this.ok, [this.error]);
  final bool ok;
  final ReportError? error;
}

/// Ghi báo cáo spam thẳng vào Firestore qua REST. Không có server riêng ở
/// giữa: mọi điều kiện (đúng chủ, email đã xác minh, hạn mức mỗi ngày) do
/// firestore.rules kiểm. Đổi cách ghi ở đây là phải đổi cả file đó.
class ReportClient extends FirestoreClient {
  ReportClient(super.tokens, {super.base, super.client});

  /// Báo gắn với cuộc gọi thật nặng gấp bốn lần số nhập tay khi chấm điểm.
  static const tuCuocGoi = 'cuoc_goi';
  static const nhapTay = 'nhap_tay';

  /// Phải trùng với firestore.rules.
  static const toiDaMoiNgay = 10;

  /// Số ký tự tối đa người dùng gõ được. firestore.rules chặn ở mức rộng hơn
  /// vì một emoji có thể tính là nhiều ký tự.
  static const chiTietToiDa = 200;

  static const _docs = FirestoreClient.docs;

  /// Báo [number] là spam, hoặc thuộc một loại trong [callerKinds]. [phanBien]
  /// để nói ngược lại: không phải spam. Báo loại luôn đi kèm phản biện, nên dù
  /// bộ chấm điểm chưa biết loại thì cũng không tính nó thành báo spam.
  /// [chiTiet] chỉ chủ dự án đọc, không bao giờ vào kho công khai.
  Future<ReportResult> report(
    String number, {
    required String nguon,
    String nhan = 'khac',
    bool phanBien = false,
    String chiTiet = '',
  }) => _run(() async {
    var t = await tokens.token();
    // Người dùng có thể vừa bấm link xác minh: token cũ chưa biết điều đó.
    if (t != null && !t.verified) t = await tokens.token(refresh: true);
    if (t == null) throw ReportError.chuaDangNhap;
    if (!t.verified) throw ReportError.chuaXacMinh;

    final so = normalizePhone(number);
    final ghiChu = chiTiet.trim();
    await post(t, ':commit', {
      'writes': [
        await _demThem(t, so),
        {
          'update': {
            'name': '$_docs/reports/${t.uid}_$so',
            'fields': {
              'so': {'stringValue': so},
              'tai_khoan': {'stringValue': t.uid},
              'nguon': {'stringValue': nguon},
              'nhan': {'stringValue': nhan},
              'phan_bien': {
                'booleanValue': phanBien || callerKinds.contains(nhan),
              },
              if (ghiChu.isNotEmpty) 'chi_tiet': {'stringValue': ghiChu},
            },
          },
          'updateTransforms': [FirestoreClient.serverTime('ngay')],
        },
      ],
    });
  });

  /// Bản điều khoản và chính sách người dùng đồng ý. Đổi nội dung quan trọng ở
  /// site/privacy.html hay terms.html thì đổi ngày này để app hỏi lại.
  static const banDongY = '2026-12-27';

  /// Ghi lại việc người dùng vừa đồng ý, kèm giờ của server.
  Future<ReportResult> recordConsent() => _run(() async {
    final t = await signedIn();
    await post(t, ':commit', {
      'writes': [
        {
          'update': {
            'name': '$_docs/dong_y/${t.uid}',
            'fields': {
              'ban': {'stringValue': banDongY},
            },
          },
          'updateTransforms': [FirestoreClient.serverTime('luc')],
        },
      ],
    });
  });

  /// Bản người dùng đã đồng ý, theo server. Để người cài lại app không bị hỏi
  /// lại. null nếu chưa đồng ý lần nào hoặc không hỏi được.
  Future<String?> agreedVersion() async {
    try {
      final t = await signedIn();
      return switch (await read(t, 'dong_y/${t.uid}')) {
        {'found': {'fields': {'ban': {'stringValue': final String ban}}}} =>
          ban,
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }

  /// Xoá mọi báo cáo của người đang đăng nhập. Bản ghi hạn mức ở lại, chỉ xoá
  /// số điện thoại trong đó: xoá cả bản ghi thì ai cũng tự đặt lại được hạn mức.
  Future<ReportResult> deleteReports() => _run(() async {
    final t = await signedIn();
    while (true) {
      final rows = await post(t, ':runQuery', {
        'structuredQuery': {
          'select': {
            'fields': [
              {'fieldPath': '__name__'},
            ],
          },
          'from': [
            {'collectionId': 'reports'},
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'tai_khoan'},
              'op': 'EQUAL',
              'value': {'stringValue': t.uid},
            },
          },
          'limit': 200,
        },
      });
      final names = [
        for (final r in rows as List)
          if (r case {'document': {'name': final String n}}) n,
      ];
      if (names.isEmpty) break;
      await post(t, ':commit', {
        'writes': [
          for (final n in names) {'delete': n},
        ],
      });
    }
    if ((await _taiKhoan(t)).fields != null) {
      await post(t, ':commit', {
        'writes': [
          {
            'update': {
              'name': '$_docs/accounts/${t.uid}',
              'fields': {
                'so_cuoi': {'stringValue': ''},
              },
            },
            'updateMask': {
              'fieldPaths': ['so_cuoi'],
            },
          },
        ],
      });
    }
  });

  /// Bước ghi tăng bộ đếm trong ngày, phải đi cùng commit với báo cáo.
  Future<Map<String, Object?>> _demThem(AuthToken t, String so) async {
    final (:fields, :now) = await _taiKhoan(t);
    final name = '$_docs/accounts/${t.uid}';
    Map<String, Object?> doc(int dem) => {
      'name': name,
      'fields': {
        'dem': {'integerValue': '$dem'},
        'so_cuoi': {'stringValue': so},
      },
    };
    if (fields == null) {
      return {
        'update': doc(1),
        'updateTransforms': [
          FirestoreClient.serverTime('tao'),
          FirestoreClient.serverTime('moc'),
        ],
        'currentDocument': {'exists': false},
      };
    }
    const mask = {
      'fieldPaths': ['dem', 'so_cuoi'],
    };
    final moc = DateTime.parse((fields['moc'] as Map)['timestampValue']);
    if (now.difference(moc) >= const Duration(days: 1)) {
      return {
        'update': doc(1),
        'updateMask': mask,
        'updateTransforms': [FirestoreClient.serverTime('moc')],
      };
    }
    final dem = int.parse((fields['dem'] as Map)['integerValue']);
    if (dem >= toiDaMoiNgay) throw ReportError.quaHanMuc;
    return {'update': doc(dem + 1), 'updateMask': mask};
  }

  /// Bản ghi hạn mức, null nếu chưa báo lần nào, kèm giờ của server: đồng hồ
  /// trên máy có thể sai.
  Future<({Map<String, Object?>? fields, DateTime now})> _taiKhoan(
    AuthToken t,
  ) async {
    final row = await read(t, 'accounts/${t.uid}');
    return (
      fields: ((row['found'] as Map?)?['fields'] as Map?)
          ?.cast<String, Object?>(),
      now: DateTime.parse(row['readTime'] as String),
    );
  }

  Future<ReportResult> _run(Future<void> Function() f) async {
    try {
      await f();
      return const ReportResult(true);
    } on ReportError catch (e) {
      return ReportResult(false, e);
    } catch (_) {
      return const ReportResult(false, ReportError.mang);
    }
  }
}
