import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data/backup.dart';
import '../models/phone.dart';
import '../services/store.dart';
import 'common.dart';
import 'diagnostics.dart';
import 'paywall.dart';
import 'stats.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  Future<void> _export() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/ruinspam-backup.json');
    await f.writeAsString(state.exportBackup(), flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(f.path, mimeType: 'application/json')]),
    );
  }

  Future<void> _import(BuildContext context) async {
    final l = context.l;
    final picked = await FilePicker.pickFile();
    final bytes = await picked?.readAsBytes();
    if (bytes == null) return;
    String message;
    try {
      message = l.backupImported(
        await state.importBackup(utf8.decode(bytes, allowMalformed: true)),
      );
    } on BackupException catch (e) {
      message = switch (e.error) {
        BackupError.notBackup => l.backupNotBackup,
        BackupError.newerVersion => l.backupNewer,
        BackupError.corrupt => l.backupCorrupt,
      };
    }
    if (context.mounted) context.toast(message);
  }

  void _push(BuildContext context, Widget page) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    Future<bool> run(Future<void> Function() f) =>
        guarded(context, state, store, f);
    return ListView(
      children: [
        SwitchListTile(
          title: Text(l.suggestTitle),
          subtitle: Text(l.suggestBody),
          value: state.suggest,
          onChanged: (v) => run(() async {
            final ok = await state.setSuggest(v);
            if (!ok && context.mounted) context.toast(l.notifDenied);
          }),
        ),
        SwitchListTile(
          title: Text(l.skipLogTitle),
          subtitle: Text(l.skipLogBody),
          value: state.skipCallLog,
          onChanged: (v) => run(() => state.setSkipCallLog(v)),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.bar_chart),
          title: Text(l.stats),
          onTap: () => _push(context, StatsScreen(state: state)),
        ),
        ListTile(
          leading: const Icon(Icons.check_circle_outline),
          title: Text(l.whitelist),
          onTap: () => _push(context, WhitelistScreen(state: state)),
        ),
        ListTile(
          leading: const Icon(Icons.upload_file),
          title: Text(l.backupExport),
          onTap: () => run(_export),
        ),
        ListTile(
          leading: const Icon(Icons.download),
          title: Text(l.backupImport),
          onTap: () => run(() => _import(context)),
        ),
        ListTile(
          leading: const Icon(Icons.troubleshoot),
          title: Text(l.diagnostics),
          onTap: () => _push(context, DiagnosticsScreen(state: state)),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.star_outline),
          title: Text(l.pro),
          subtitle: state.pro ? Text(l.proActive) : null,
          onTap: () => openPaywall(context, state, store),
        ),
      ],
    );
  }
}

class WhitelistScreen extends StatelessWidget {
  const WhitelistScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Scaffold(
      appBar: AppBar(title: Text(l.whitelist)),
      body: ListenableBuilder(
        listenable: state,
        builder: (_, _) => state.whitelist.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l.whitelistEmpty),
              )
            : ListView(
                children: [
                  for (final n in state.whitelist)
                    ListTile(
                      title: Text(formatPhone(n)),
                      trailing: IconButton(
                        tooltip: l.delete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => state.disallow(n),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
