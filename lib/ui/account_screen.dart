import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../services/auth.dart';
import 'common.dart';
import 'legal.dart';
import 'theme.dart';

String authMessage(AppLocalizations l, AuthError e) => switch (e) {
  AuthError.chuaCauHinh => l.authNotConfigured,
  AuthError.emailSai => l.authBadEmail,
  AuthError.emailDaDung => l.authEmailUsed,
  AuthError.matKhauYeu => l.authWeakPassword(AuthClient.minPassword),
  AuthError.saiThongTin => l.authWrong,
  AuthError.biKhoa => l.authDisabled,
  AuthError.quaNhieuLan => l.authTooMany,
  AuthError.mang => l.authNetwork,
  AuthError.khac => l.errorGeneric,
};

/// Phần chung của các màn tài khoản: chặn bấm hai lần và nói lý do khi lỗi.
mixin AuthForm<T extends StatefulWidget> on State<T> {
  bool busy = false;

  /// Chạy [f], trả true nếu xong. [wrong] thay câu báo khi sai thông tin.
  Future<bool> run(Future<void> Function() f, {String? wrong}) async {
    if (busy) return false;
    setState(() => busy = true);
    try {
      await f();
      return true;
    } on AuthException catch (e) {
      if (mounted) {
        context.toast(
          e.error == AuthError.saiThongTin && wrong != null
              ? wrong
              : authMessage(context.l, e.error),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

/// Nút chính của màn tài khoản, quay vòng khi đang chờ mạng.
class SubmitButton extends StatelessWidget {
  const SubmitButton(
    this.label, {
    super.key,
    required this.busy,
    required this.onPressed,
  });
  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(label),
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.isNew = false,
    this.helper,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String label;

  /// Mật khẩu sắp đặt, để trình quản lý mật khẩu gợi ý và lưu đúng cái mới.
  final bool isNew;
  final String? helper;

  /// null thì phím Enter chuyển sang ô kế tiếp.
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final submit = widget.onSubmitted;
    return TextField(
      controller: widget.controller,
      obscureText: !_show,
      textInputAction: submit == null
          ? TextInputAction.next
          : TextInputAction.done,
      autofillHints: [
        widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
      ],
      onSubmitted: submit == null ? null : (_) => submit(),
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helper,
        suffixIcon: IconButton(
          tooltip: _show ? l.accountHidePassword : l.accountShowPassword,
          icon: Icon(
            _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
          onPressed: () => setState(() => _show = !_show),
        ),
      ),
    );
  }
}

/// Đăng nhập hoặc tạo tài khoản. Trả về true qua Navigator khi xong.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.state, this.signUp = false});
  final AppState state;

  /// Mở sẵn phần tạo tài khoản.
  final bool signUp;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> with AuthForm {
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _signUp = widget.signUp;
  bool _agree = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final signUp = _signUp;
    // Bàn phím cũng gọi hàm này, không chỉ nút bấm.
    if (signUp && !_agree) return context.toast(context.l.consentNeeded);
    final s = widget.state;
    var restored = BackupResult.khongDoi;
    final ok = await run(() async {
      if (signUp) {
        await s.signUp(_email.text, _password.text);
      } else {
        restored = await s.signIn(_email.text, _password.text);
      }
    });
    if (!ok || !mounted) return;
    final l = context.l;
    final message = switch (restored) {
      _ when signUp => l.accountCreated,
      BackupResult.daKhoiPhuc => l.backupRestored,
      BackupResult.loi => l.backupRestoreFailed,
      BackupResult.khongDoi => null,
    };
    if (message != null) context.toast(message);
    // Người đồng ý với bản chính sách cũ chưa đồng ý cho sao lưu.
    if (!signUp && s.backupClient != null) await ensureConsent(context, s);
    if (mounted) Navigator.pop(context, true);
  }

  void _forgot() => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) =>
          ForgotPasswordScreen(state: widget.state, email: _email.text),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final title = _signUp ? l.accountSignUp : l.accountSignIn;
    return AppPage(
      title: l.account,
      body: AutofillGroup(
        child: ListView(
          padding: pagePadding(context),
          children: [
            Headline(title, l.headAccountHint),
            const SizedBox(height: 20),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(labelText: l.accountEmail),
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _password,
              label: l.accountPassword,
              isNew: _signUp,
              helper: _signUp
                  ? l.accountPasswordHint(AuthClient.minPassword)
                  : null,
              onSubmitted: _submit,
            ),
            if (_signUp) ...[
              const SizedBox(height: 8),
              ConsentBox(
                native: widget.state.native,
                value: _agree,
                onChanged: (v) => setState(() => _agree = v),
              ),
            ],
            const SizedBox(height: 24),
            SubmitButton(
              title,
              busy: busy,
              onPressed: _signUp && !_agree ? null : _submit,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy ? null : () => setState(() => _signUp = !_signUp),
              child: Text(_signUp ? l.accountToSignIn : l.accountToSignUp),
            ),
            if (!_signUp)
              TextButton(
                onPressed: busy ? null : _forgot,
                child: Text(l.accountForgot),
              ),
            const SizedBox(height: 16),
            Text(l.accountNote, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Gửi link đặt lại mật khẩu. Đặt mật khẩu mới trên trang của Firebase.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.state, this.email = ''});
  final AppState state;
  final String email;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with AuthForm {
  /// Giây phải chờ trước khi gửi lại, để không đụng giới hạn của Firebase.
  static const _wait = 60;

  late final _email = TextEditingController(text: widget.email.trim());
  bool _sent = false;
  int _left = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!await run(() => widget.state.sendPasswordReset(_email.text))) return;
    if (!mounted) return;
    setState(() {
      _sent = true;
      _left = _wait;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _left--);
      if (_left == 0) t.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final body = Theme.of(context).textTheme.bodyLarge;
    return AppPage(
      title: l.account,
      body: ListView(
        padding: pagePadding(context),
        children: _sent
            ? [
                Headline(l.forgotSentTitle, l.forgotSentHint),
                const SizedBox(height: 20),
                Text(l.forgotSentBody(_email.text.trim()), style: body),
                const SizedBox(height: 24),
                SubmitButton(
                  _left > 0 ? l.forgotResendIn(_left) : l.forgotResend,
                  busy: busy,
                  onPressed: _left > 0 ? null : _send,
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: busy ? null : () => setState(() => _sent = false),
                  child: Text(l.forgotOtherEmail),
                ),
              ]
            : [
                Headline(l.forgotTitle, l.forgotHint),
                const SizedBox(height: 20),
                Text(l.forgotBody, style: body),
                const SizedBox(height: 20),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(labelText: l.accountEmail),
                ),
                const SizedBox(height: 24),
                SubmitButton(l.forgotSend, busy: busy, onPressed: _send),
              ],
      ),
    );
  }
}

/// Đổi mật khẩu khi đang đăng nhập.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen>
    with AuthForm {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _repeat.dispose();
    super.dispose();
  }

  /// Lỗi thấy được ngay mà không cần hỏi server.
  String? _problem() {
    final l = context.l;
    if (_current.text.isEmpty) return l.changeMissing;
    if (_new.text.length < AuthClient.minPassword) {
      return l.authWeakPassword(AuthClient.minPassword);
    }
    if (_new.text == _current.text) return l.changeSame;
    if (_new.text != _repeat.text) return l.changeMismatch;
    return null;
  }

  Future<void> _submit() async {
    if (_problem() case final problem?) return context.toast(problem);
    final ok = await run(
      () => widget.state.changePassword(_current.text, _new.text),
      wrong: context.l.changeWrong,
    );
    if (!ok || !mounted) return;
    context.toast(context.l.changeDone);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      title: l.account,
      body: AutofillGroup(
        child: ListView(
          padding: pagePadding(context),
          children: [
            Headline(l.changeTitle, l.changeHint),
            const SizedBox(height: 20),
            PasswordField(controller: _current, label: l.changeCurrent),
            const SizedBox(height: 16),
            PasswordField(
              controller: _new,
              label: l.changeNew,
              isNew: true,
              helper: l.accountPasswordHint(AuthClient.minPassword),
            ),
            const SizedBox(height: 16),
            PasswordField(
              controller: _repeat,
              label: l.changeRepeat,
              isNew: true,
              onSubmitted: _submit,
            ),
            const SizedBox(height: 24),
            SubmitButton(l.changeTitle, busy: busy, onPressed: _submit),
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy
                  ? null
                  : () => Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ForgotPasswordScreen(
                          state: widget.state,
                          email: widget.state.email ?? '',
                        ),
                      ),
                    ),
              child: Text(l.changeForgot),
            ),
            const SizedBox(height: 16),
            Text(l.changeNote, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
