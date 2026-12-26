import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/pin.dart';
import 'account_screen.dart';
import 'common.dart';
import 'theme.dart';

/// Ô nhập mã PIN. Đủ số thì gọi [onDone] luôn, khỏi phải bấm nút.
class PinField extends StatelessWidget {
  const PinField({
    super.key,
    required this.controller,
    required this.label,
    required this.onDone,
    this.error,
  });
  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onDone;
  final String? error;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: true,
    obscureText: true,
    enableSuggestions: false,
    keyboardType: TextInputType.number,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.headlineSmall!
        .copyWith(letterSpacing: 12),
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(AppState.pinLength),
    ],
    onChanged: (v) {
      if (v.length == AppState.pinLength) onDone(v);
    },
    decoration: InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 3,
    ),
  );
}

/// Đặt mã PIN: nhập, nhập lại, rồi hỏi có dùng sinh trắc học không.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key, required this.state, this.onDone});
  final AppState state;

  /// Gọi sau khi đã lưu. Bỏ trống khi màn này nằm ở gốc: lưu xong thì app tự
  /// chuyển sang bước sau.
  final VoidCallback? onDone;

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  final _pin = TextEditingController();
  String? _first;
  String? _error;
  bool _repeated = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _entered(String pin) {
    final l = context.l;
    final first = _first;
    if (first == null) {
      setState(() {
        _error = isWeakPin(pin) ? l.pinWeak : null;
        if (_error == null) _first = pin;
      });
    } else if (pin != first) {
      setState(() {
        _error = l.pinMismatch;
        _first = null;
      });
    } else if (widget.state.canBiometric && !widget.state.biometricOn) {
      FocusScope.of(context).unfocus();
      setState(() => _repeated = true);
    } else {
      _save();
      return;
    }
    _pin.clear();
  }

  Future<void> _save({bool biometric = false}) async {
    final s = widget.state;
    final l = context.l;
    if (biometric) {
      if (!await s.native.authenticate(l.biometricPrompt, l.cancel)) return;
      await s.setBiometric(true);
    }
    await s.setPin(_first!);
    widget.onDone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      // Ở gốc thì không có trang nào để quay lại.
      title: widget.onDone == null ? null : l.pin,
      body: ListView(
        padding: pagePadding(context),
        children: _repeated
            ? [
                Headline(l.biometricTitle, l.biometricHint),
                const SizedBox(height: 20),
                Text(l.biometricBody),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => _save(biometric: true),
                  child: Text(l.biometricOn),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: _save, child: Text(l.skip)),
              ]
            : [
                Headline(l.pinNewTitle, l.pinNewHint),
                const SizedBox(height: 20),
                Text(l.pinBody),
                const SizedBox(height: 20),
                PinField(
                  key: ValueKey(_first == null),
                  controller: _pin,
                  label: _first == null
                      ? l.pinEnter(AppState.pinLength)
                      : l.pinRepeat,
                  error: _error,
                  onDone: _entered,
                ),
              ],
      ),
    );
  }
}

/// Đổi mã PIN từ Cài đặt: phải nhập đúng mã đang dùng trước.
class ChangePinScreen extends StatefulWidget {
  const ChangePinScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  bool _ok = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    if (_ok) {
      return PinSetupScreen(
        state: widget.state,
        onDone: () {
          context.toast(l.pinChanged);
          Navigator.pop(context);
        },
      );
    }
    return AppPage(
      title: l.pin,
      body: ListView(
        padding: pagePadding(context),
        children: [
          Headline(l.pinChange, l.pinChangeHint),
          const SizedBox(height: 20),
          _PinCheck(
            state: widget.state,
            onOk: () => setState(() => _ok = true),
          ),
        ],
      ),
    );
  }
}

/// Ô nhập mã đang dùng, báo số lượt còn lại khi sai.
class _PinCheck extends StatefulWidget {
  const _PinCheck({required this.state, required this.onOk});
  final AppState state;
  final VoidCallback onOk;

  @override
  State<_PinCheck> createState() => _PinCheckState();
}

class _PinCheckState extends State<_PinCheck> {
  final _pin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _check(String pin) async {
    final ok = await widget.state.checkPin(pin);
    if (!mounted) return;
    _pin.clear();
    if (ok) return widget.onOk();
    setState(() => _error = context.l.pinWrong(widget.state.pinTriesLeft));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    // Mở khoá bằng cách khác thì ô nhập phải trở lại.
    return ListenableBuilder(
      listenable: widget.state,
      builder: (_, _) => widget.state.pinTriesLeft == 0
          ? Text(l.pinLocked)
          : PinField(
              controller: _pin,
              label: l.pinEnter(AppState.pinLength),
              error: _error,
              onDone: _check,
            ),
    );
  }
}

/// Phủ lên cả app khi đang khoá, xem main.dart.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.state});
  final AppState state;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  AppState get _s => widget.state;

  @override
  void initState() {
    super.initState();
    if (_s.biometricOn) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
    }
  }

  Future<void> _biometric() async {
    final l = context.l;
    if (await _s.native.authenticate(l.biometricPrompt, l.biometricUsePin)) {
      await _s.unlock();
    }
  }

  void _password() => Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => PasswordUnlockScreen(state: _s)),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _s,
          builder: (_, _) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Center(child: SolidIcon('shield', size: 116)),
              const SizedBox(height: 16),
              Headline(l.lockTitle, l.lockHint),
              const SizedBox(height: 20),
              _PinCheck(state: _s, onOk: _s.unlock),
              const SizedBox(height: 16),
              if (_s.biometricOn)
                OutlinedButton.icon(
                  onPressed: _biometric,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(l.biometricUse),
                ),
              TextButton(onPressed: _password, child: Text(l.lockForgot)),
              const SizedBox(height: 8),
              Text(
                l.lockNote,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quên mã PIN: nhập mật khẩu tài khoản rồi đặt mã mới.
class PasswordUnlockScreen extends StatefulWidget {
  const PasswordUnlockScreen({super.key, required this.state});
  final AppState state;

  @override
  State<PasswordUnlockScreen> createState() => _PasswordUnlockScreenState();
}

class _PasswordUnlockScreenState extends State<PasswordUnlockScreen>
    with AuthForm {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = widget.state;
    final ok = await run(
      () => s.checkPassword(_password.text),
      wrong: context.l.lockPasswordWrong,
    );
    if (!ok || !mounted) return;
    Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute(
        builder: (_) => PinSetupScreen(state: s, onDone: s.unlock),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final email = widget.state.email ?? '';
    return AppPage(
      title: l.account,
      body: ListView(
        padding: pagePadding(context),
        children: [
          Headline(l.lockTitle, l.lockPasswordHint),
          const SizedBox(height: 20),
          Text(email),
          const SizedBox(height: 16),
          PasswordField(
            controller: _password,
            label: l.accountPassword,
            onSubmitted: _submit,
          ),
          const SizedBox(height: 24),
          SubmitButton(l.next, busy: busy, onPressed: _submit),
          TextButton(
            onPressed: busy
                ? null
                : () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ForgotPasswordScreen(
                        state: widget.state,
                        email: email,
                      ),
                    ),
                  ),
            child: Text(l.accountForgot),
          ),
        ],
      ),
    );
  }
}
