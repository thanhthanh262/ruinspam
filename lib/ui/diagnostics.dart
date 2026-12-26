import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import 'common.dart';
import 'theme.dart';

/// Thử so khớp một số và xem mọi cuộc gọi service nhận được.
class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  late final _seen = widget.state.db.seen();
  String _number = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final time = DateFormat(
      'dd/MM HH:mm:ss',
      Localizations.localeOf(context).toLanguageTag(),
    );
    final hit = widget.state.ruleFor(_number);
    return AppPage(
      title: l.diagnostics,
      body: ListView(
        padding: pagePadding(context),
        children: [
          TextField(
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: l.diagnosticsTry),
            onChanged: (v) => setState(() => _number = v),
          ),
          if (normalizePhone(_number).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: NoteRow(
                Icons.info_outline,
                hit == null
                    ? l.diagnosticsMiss
                    : l.diagnosticsHit(formatPhone(hit.pattern)),
              ),
            ),
          if (widget.state.hasCallLog) ...[
            SectionTitle(l.diagnosticsSeen),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                l.diagnosticsHelp,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            FutureBuilder(
              future: _seen,
              builder: (_, s) => Column(
                children: [
                  for (final e in s.data ?? const <SeenEntry>[])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        e.number == null
                            ? l.seenNoNumber
                            : formatPhone(e.number!),
                      ),
                      subtitle: Text(
                        '${time.format(e.time)} · ${switch (e.pattern) {
                          null => l.seenMiss,
                          'off' => l.seenOff,
                          'allow' => l.seenAllowed,
                          final String p => formatPhone(p),
                        }}',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
