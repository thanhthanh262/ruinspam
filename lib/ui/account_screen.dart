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

/// Đăng nhập hoặc tạo tài khoản. Trả về true qua Navigator khi xong.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.state});
  final AppState state;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _agree = false;
  bool _show = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Chạy [f], trả true nếu xong; lỗi thì nói lý do.
  Future<bool> _run(Future<void> Function() f) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      await f();
      return true;
    } on AuthException catch (e) {
      if (mounted) context.toast(authMessage(context.l, e.error));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final signUp = _signUp;
    // Bàn phím cũng gọi hàm này, không chỉ nút bấm.
    if (signUp && !_agree) return context.toast(context.l.consentNeeded);
    final ok = await _run(
      () => signUp
          ? widget.state.signUp(_email.text, _password.text)
          : widget.state.signIn(_email.text, _password.text),
    );
    if (!ok || !mounted) return;
    if (signUp) context.toast(context.l.accountCreated);
    Navigator.pop(context, true);
  }

  Future<void> _forgot() async {
    final ok = await _run(
      () async => widget.state.auth?.sendPasswordReset(_email.text),
    );
    if (ok && mounted) context.toast(context.l.accountResetSent);
  }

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
            TextField(
              controller: _password,
              obscureText: !_show,
              autofillHints: [
                _signUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l.accountPassword,
                helperText: _signUp
                    ? l.accountPasswordHint(AuthClient.minPassword)
                    : null,
                suffixIcon: IconButton(
                  tooltip: _show
                      ? l.accountHidePassword
                      : l.accountShowPassword,
                  icon: Icon(
                    _show
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  onPressed: () => setState(() => _show = !_show),
                ),
              ),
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
            FilledButton(
              onPressed: _busy || _signUp && !_agree ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(title),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() => _signUp = !_signUp),
              child: Text(_signUp ? l.accountToSignIn : l.accountToSignUp),
            ),
            if (!_signUp)
              TextButton(
                onPressed: _busy ? null : _forgot,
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
