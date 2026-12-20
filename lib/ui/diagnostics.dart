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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: l.diagnosticsTry),
                    onChanged: (v) => setState(() => _number = v),
                  ),
                  if (normalizePhone(_number).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                      child: Text(
                        hit == null
                            ? l.diagnosticsMiss
                            : l.diagnosticsHit(formatPhone(hit.pattern)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SectionTitle(l.diagnosticsSeen),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(l.diagnosticsHelp),
          ),
          FutureBuilder(
            future: _seen,
            builder: (_, s) => TileGroup([
              for (final e in s.data ?? const <SeenEntry>[])
                ListTile(
                  title: Text(
                    e.number == null ? l.seenNoNumber : formatPhone(e.number!),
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
            ]),
          ),
        ],
      ),
    );
  }
}
