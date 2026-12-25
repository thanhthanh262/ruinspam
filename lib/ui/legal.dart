import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/pages.dart';
import '../services/native.dart';
import '../services/report.dart';
import 'common.dart';
import 'theme.dart';

Future<void> openLegal(BuildContext context, Native native, String page) async {
  final ok = await native.openUrl('${pagesRoot.resolve(page)}');
  if (!ok && context.mounted) context.toast(context.l.errorGeneric);
}

/// Ô đồng ý, không bao giờ tích sẵn (Điều 6 Nghị định 356/2025), kèm đường dẫn
/// tới hai văn bản.
class ConsentBox extends StatelessWidget {
  const ConsentBox({
    super.key,
    required this.native,
    required this.value,
    required this.onChanged,
  });

  final Native native;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(l.consentBox),
          value: value,
          onChanged: (v) => onChanged(v ?? false),
        ),
        Wrap(
          children: [
            TextButton(
              onPressed: () => openLegal(context, native, 'terms.html'),
              child: Text(l.terms),
            ),
            TextButton(
              onPressed: () => openLegal(context, native, 'privacy.html'),
              child: Text(l.privacy),
            ),
          ],
        ),
      ],
    );
  }
}

/// Hỏi người đăng nhập từ trước khi có ô đồng ý, hoặc khi văn bản đã đổi.
/// Trả null nếu người dùng không đồng ý.
Future<ReportResult?> ensureConsent(
  BuildContext context,
  AppState state,
) async {
  if (state.consented) return const ReportResult(true);
  final agreed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ConsentSheet(state.native),
  );
  return agreed == true ? state.recordConsent() : null;
}

class _ConsentSheet extends StatefulWidget {
  const _ConsentSheet(this.native);
  final Native native;

  @override
  State<_ConsentSheet> createState() => _ConsentSheetState();
}

class _ConsentSheetState extends State<_ConsentSheet> {
  bool _agree = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.consentTitle, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ConsentBox(
              native: widget.native,
              value: _agree,
              onChanged: (v) => setState(() => _agree = v),
            ),
            const SizedBox(height: 16),
            ButtonPair(
              secondary: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l.cancel),
              ),
              primary: FilledButton(
                onPressed: _agree ? () => Navigator.pop(context, true) : null,
                child: Text(l.consentContinue),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
