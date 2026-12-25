import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/pages.dart';
import '../services/native.dart';
import '../services/report.dart';
import 'common.dart';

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
  final agreed = await showDialog<bool>(
    context: context,
    builder: (_) => _ConsentDialog(state.native),
  );
  return agreed == true ? state.recordConsent() : null;
}

class _ConsentDialog extends StatefulWidget {
  const _ConsentDialog(this.native);
  final Native native;

  @override
  State<_ConsentDialog> createState() => _ConsentDialogState();
}

class _ConsentDialogState extends State<_ConsentDialog> {
  bool _agree = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      title: Text(l.consentTitle),
      content: SingleChildScrollView(
        child: ConsentBox(
          native: widget.native,
          value: _agree,
          onChanged: (v) => setState(() => _agree = v),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
        TextButton(
          onPressed: _agree ? () => Navigator.pop(context, true) : null,
          child: Text(l.consentContinue),
        ),
      ],
    );
  }
}
