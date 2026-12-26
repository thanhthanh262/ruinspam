import 'firestore.dart';

/// Bản sao lưu đang nằm trên server.
class RemoteBackup {
  const RemoteBackup(this.data, this.time);
  final String data;

  /// Mốc của lần ghi gần nhất. Khác mốc máy này biết nghĩa là máy khác, hoặc
  /// lần cài trước, đã ghi.
  final String time;
}

/// Mỗi tài khoản một bản sao lưu ở `sao_luu/<uid>`, chỉ chủ đọc được. Cả bản
/// là một chuỗi JSON, xem models/backup.dart. Mọi hàm ném lỗi khi không xong.
class BackupClient extends FirestoreClient {
  BackupClient(super.tokens, {super.base, super.client});

  Future<RemoteBackup?> load() async {
    final t = await signedIn();
    final row = await read(t, 'sao_luu/${t.uid}');
    return switch (row['found']) {
      {
        'fields': {'du_lieu': {'stringValue': final String data}},
        'updateTime': final String time,
      } =>
        RemoteBackup(data, time),
      _ => null,
    };
  }

  /// Ghi đè đúng bản có mốc [replaces], null nghĩa là chưa có bản nào. Có máy
  /// khác chen vào giữa thì ném lỗi thay vì đè mất. Trả về mốc mới.
  Future<String> save(String data, {String? replaces}) async {
    final t = await signedIn();
    final r = await post(t, ':commit', {
      'writes': [
        {
          'update': {
            'name': '${FirestoreClient.docs}/sao_luu/${t.uid}',
            'fields': {
              'du_lieu': {'stringValue': data},
            },
          },
          'updateTransforms': [FirestoreClient.serverTime('luc')],
          'currentDocument': replaces == null
              ? {'exists': false}
              : {'updateTime': replaces},
        },
      ],
    });
    final result = ((r as Map)['writeResults'] as List).first as Map;
    return result['updateTime'] as String;
  }

  Future<void> delete() async {
    final t = await signedIn();
    await post(t, ':commit', {
      'writes': [
        {'delete': '${FirestoreClient.docs}/sao_luu/${t.uid}'},
      ],
    });
  }
}
