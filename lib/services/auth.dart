import 'dart:convert';

import 'package:http/http.dart' as http;

/// Web API key của project: Firebase Console > Project settings > General.
/// Công khai, không phải bí mật: nó chỉ cho biết gọi vào project nào, còn
/// quyền đọc ghi do firestore.rules quyết định. Để trống thì app báo tính
/// năng tài khoản chưa bật. Cách lấy: docs/ACCOUNTS.md.
const firebaseApiKey = 'AIzaSyCaTG2mjAcfJZqKm4YiKg0awff0roYd158';

/// Lý do đăng nhập không được, để giao diện nói cho người dùng.
enum AuthError {
  chuaCauHinh,
  emailSai,
  emailDaDung,
  matKhauYeu,
  saiThongTin,
  biKhoa,
  quaNhieuLan,
  mang,
  khac,
}

class AuthException implements Exception {
  const AuthException(this.error);
  final AuthError error;

  @override
  String toString() => 'AuthException(${error.name})';
}

/// Token còn hạn của người đang đăng nhập.
class AuthToken {
  const AuthToken(this.value, this.uid, {required this.verified});
  final String value;
  final String uid;

  /// Email đã xác minh, đọc từ chính token vì firestore.rules cũng đọc ở đó.
  final bool verified;
}

/// Nguồn token. Tách khỏi phần gửi báo cáo để test được mà không cần mạng.
abstract class TokenSource {
  /// null nếu chưa đăng nhập. [refresh] để lấy token mới dù token cũ còn hạn.
  Future<AuthToken?> token({bool refresh = false});
}

/// Tài khoản email và mật khẩu, qua REST API của Firebase Authentication.
/// Không dùng Firebase SDK. Mật khẩu không bao giờ được lưu trên máy: chỉ lưu
/// refresh token, qua [load] và [save].
class AuthClient implements TokenSource {
  AuthClient({
    required this.load,
    required this.save,
    this.apiKey = firebaseApiKey,
    Uri? authBase,
    Uri? tokenUrl,
    http.Client? client,
  }) : authBase =
           authBase ?? Uri.parse('https://identitytoolkit.googleapis.com/v1/'),
       tokenUrl =
           tokenUrl ?? Uri.parse('https://securetoken.googleapis.com/v1/token'),
       _client = client ?? http.Client();

  static const minPassword = 8;

  final Future<String?> Function() load;
  final Future<void> Function(String) save;
  final String apiKey;
  final Uri authBase;
  final Uri tokenUrl;
  final http.Client _client;

  String? _email;
  String? _refreshToken;
  AuthToken? _token;
  DateTime _expires = DateTime(0);

  /// Email đang đăng nhập, null nếu chưa. Chỉ đúng sau khi gọi [restore].
  String? get email => _email;

  /// Đọc lại phiên đã lưu.
  Future<void> restore() async {
    try {
      final m = jsonDecode(await load() ?? '');
      if (m case {'email': final String e, 'refresh': final String r}) {
        _email = e;
        _refreshToken = r;
      }
    } on FormatException {
      // Chưa từng đăng nhập hoặc dữ liệu hỏng: coi như chưa đăng nhập.
    }
  }

  /// Tạo tài khoản rồi gửi email xác minh.
  Future<void> signUp(String email, String password) async {
    if (password.length < minPassword) {
      throw const AuthException(AuthError.matKhauYeu);
    }
    await _start(
      await _call('signUp', {
        'email': email.trim(),
        'password': password,
        'returnSecureToken': true,
      }),
    );
    try {
      await sendVerification();
    } on AuthException {
      // Tài khoản đã tạo xong. Email xác minh gửi lại được từ màn hình báo cáo.
    }
  }

  Future<void> signIn(String email, String password) async => _start(
    await _call('signInWithPassword', {
      'email': email.trim(),
      'password': password,
      'returnSecureToken': true,
    }),
  );

  Future<void> sendVerification() async {
    final t = await token();
    if (t == null) throw const AuthException(AuthError.saiThongTin);
    await _call('sendOobCode', {
      'requestType': 'VERIFY_EMAIL',
      'idToken': t.value,
    });
  }

  /// Không cho biết email có tài khoản hay không, để không ai dò được.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _call('sendOobCode', {
        'requestType': 'PASSWORD_RESET',
        'email': email.trim(),
      });
    } on AuthException catch (e) {
      if (e.error != AuthError.saiThongTin) rethrow;
    }
  }

  /// Đổi mật khẩu. Hỏi lại [current] để người cầm nhờ máy không đổi được, và vì
  /// Firebase đòi phiên vừa đăng nhập. Đổi xong thì mọi phiên cũ hết dùng được,
  /// kể cả ở máy khác; máy này giữ phiên mới nhận về.
  Future<void> changePassword(String current, String password) async {
    final e = _email;
    if (e == null) throw const AuthException(AuthError.saiThongTin);
    if (password.length < minPassword) {
      throw const AuthException(AuthError.matKhauYeu);
    }
    await signIn(e, current);
    final m = await _call('update', {
      'idToken': (await token())!.value,
      'password': password,
      'returnSecureToken': true,
    });
    await _keep(m['idToken'], m['refreshToken'], m['expiresIn']);
  }

  /// Xoá tài khoản đăng nhập. Firebase đòi vừa đăng nhập xong mới cho xoá, nên
  /// phải gọi [signIn] ngay trước đó.
  Future<void> delete() async {
    final t = await token();
    if (t == null) throw const AuthException(AuthError.saiThongTin);
    await _call('delete', {'idToken': t.value});
    await signOut();
  }

  Future<void> signOut() async {
    _email = null;
    _refreshToken = null;
    _token = null;
    await save('');
  }

  @override
  Future<AuthToken?> token({bool refresh = false}) async {
    final r = _refreshToken;
    if (r == null) return null;
    if (!refresh && _token != null && DateTime.now().isBefore(_expires)) {
      return _token;
    }
    try {
      final m = await _send(tokenUrl, {
        'grant_type': 'refresh_token',
        'refresh_token': r,
      });
      await _keep(m['id_token'], m['refresh_token'], m['expires_in']);
      return _token;
    } on AuthException catch (e) {
      // Đổi mật khẩu, bị khoá hoặc đã xoá ở máy khác: phiên này hết dùng được.
      if (e.error != AuthError.saiThongTin && e.error != AuthError.biKhoa) {
        rethrow;
      }
      await signOut();
      return null;
    }
  }

  Future<void> _start(Map<String, Object?> m) async {
    _email = m['email'] as String?;
    await _keep(m['idToken'], m['refreshToken'], m['expiresIn']);
  }

  Future<void> _keep(Object? id, Object? refresh, Object? seconds) async {
    if (id is! String || refresh is! String) {
      throw const AuthException(AuthError.khac);
    }
    final claims = _claims(id);
    _token = AuthToken(
      id,
      claims['sub'] as String? ?? claims['user_id'] as String,
      verified: claims['email_verified'] == true,
    );
    // Bớt một phút để token không hết hạn giữa đường.
    final s = int.tryParse('$seconds') ?? 0;
    _expires = DateTime.now().add(Duration(seconds: s - 60));
    _refreshToken = refresh;
    await save(jsonEncode({'email': _email, 'refresh': refresh}));
  }

  /// Chỉ đọc nội dung, không kiểm chữ ký: việc đó là của server.
  static Map<String, Object?> _claims(String jwt) {
    final body = base64Url.normalize(jwt.split('.')[1]);
    return (jsonDecode(utf8.decode(base64Url.decode(body))) as Map).cast();
  }

  Future<Map<String, Object?>> _call(String method, Object body) =>
      _send(Uri.parse('${authBase}accounts:$method'), jsonEncode(body));

  Future<Map<String, Object?>> _send(Uri url, Object body) async {
    if (apiKey.isEmpty) throw const AuthException(AuthError.chuaCauHinh);
    final http.Response r;
    final Object? m;
    try {
      r = await _client
          .post(
            url.replace(queryParameters: {'key': apiKey}),
            headers: {
              if (body is String) 'Content-Type': 'application/json',
              'X-Firebase-Locale': 'vi',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 15));
      m = jsonDecode(r.body);
    } catch (_) {
      throw const AuthException(AuthError.mang);
    }
    if (r.statusCode == 200 && m is Map) return m.cast();
    throw AuthException(_error(m));
  }

  static AuthError _error(Object? body) {
    if (body case {'error': {'message': final String message}}) {
      // Có khi kèm giải thích: "WEAK_PASSWORD : Password should be...".
      return switch (message.split(' ').first) {
        'INVALID_EMAIL' || 'MISSING_EMAIL' => AuthError.emailSai,
        'EMAIL_EXISTS' => AuthError.emailDaDung,
        'WEAK_PASSWORD' ||
        'PASSWORD_DOES_NOT_MEET_REQUIREMENTS' => AuthError.matKhauYeu,
        'INVALID_LOGIN_CREDENTIALS' ||
        'EMAIL_NOT_FOUND' ||
        'INVALID_PASSWORD' ||
        'MISSING_PASSWORD' ||
        'TOKEN_EXPIRED' ||
        'INVALID_REFRESH_TOKEN' ||
        'INVALID_ID_TOKEN' ||
        'USER_NOT_FOUND' => AuthError.saiThongTin,
        'USER_DISABLED' => AuthError.biKhoa,
        'TOO_MANY_ATTEMPTS_TRY_LATER' ||
        'QUOTA_EXCEEDED' => AuthError.quaNhieuLan,
        'CONFIGURATION_NOT_FOUND' ||
        'OPERATION_NOT_ALLOWED' => AuthError.chuaCauHinh,
        _ => AuthError.khac,
      };
    }
    return AuthError.khac;
  }
}
