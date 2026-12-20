import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../data/app_db.dart';
import '../models/phone.dart';
import 'common.dart';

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
    final t = Theme.of(context).textTheme;
    final time = DateFormat(
      'dd/MM HH:mm:ss',
      Localizations.localeOf(context).toLanguageTag(),
    );
    final hit = widget.state.ruleFor(_number);
    return Scaffold(
      appBar: AppBar(title: Text(l.diagnostics)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: l.diagnosticsTry,
            ),
            onChanged: (v) => setState(() => _number = v),
          ),
          if (normalizePhone(_number).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                hit == null
                    ? l.diagnosticsMiss
                    : l.diagnosticsHit(formatPhone(hit.pattern)),
              ),
            ),
          const SizedBox(height: 24),
          Text(l.diagnosticsSeen, style: t.titleMedium),
          const SizedBox(height: 4),
          Text(l.diagnosticsHelp),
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
      ),
    );
  }
}
