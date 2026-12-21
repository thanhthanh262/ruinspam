import 'package:google_sign_in/google_sign_in.dart';

/// Nguồn ID token Google. Tách khỏi phần gửi báo cáo để test được mà không
/// cần đăng nhập thật.
abstract class IdTokenSource {
  /// Token hiện có, hoặc null nếu người dùng chưa đăng nhập hoặc đã huỷ.
  Future<String?> idToken();

  Future<void> signOut();
}

/// Đăng nhập Google thật. [serverClientId] là OAuth client id kiểu Web của
/// project: Cloud Function chỉ chấp nhận token phát cho đúng id này.
class GoogleIdTokenSource implements IdTokenSource {
  GoogleIdTokenSource(this.serverClientId);

  final String serverClientId;
  bool _started = false;

  @override
  Future<String?> idToken() async {
    final signIn = GoogleSignIn.instance;
    if (!_started) {
      await signIn.initialize(serverClientId: serverClientId);
      _started = true;
    }
    try {
      final account = await signIn.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException {
      return null;
    }
  }

  @override
  Future<void> signOut() => GoogleSignIn.instance.signOut();
}
