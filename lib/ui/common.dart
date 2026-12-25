import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../services/store.dart';
import 'paywall.dart';
import 'theme.dart';

extension ContextX on BuildContext {
  AppLocalizations get l => AppLocalizations.of(this);

  void toast(String text) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Chạy [action]; vượt giới hạn Free thì mở paywall, lỗi khác thì báo.
/// Trả về true nếu thành công.
Future<bool> guarded(
  BuildContext context,
  AppState state,
  ProStore? store,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } on ProRequired {
    if (context.mounted) await openPaywall(context, state, store);
  } catch (e) {
    debugPrint('$e');
    if (context.mounted) context.toast(context.l.errorGeneric);
  }
  return false;
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  /// Tên biểu tượng khối, xem [SolidIcon].
  final String icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            SolidIcon(icon, size: 116),
            const SizedBox(height: 16),
            Text(
              title,
              style: t.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.colorScheme.onSurfaceVariant),
            ),
            if (action case final action?) ...[
              const SizedBox(height: 24),
              SizedBox(width: double.infinity, child: action),
            ],
          ],
        ),
      ),
    );
  }
}
