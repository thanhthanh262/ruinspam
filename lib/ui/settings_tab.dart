import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data/backup.dart';
import '../models/caller.dart';
import '../models/phone.dart';
import '../services/auth.dart';
import '../services/store.dart';
import 'account_screen.dart';
import 'common.dart';
import 'diagnostics.dart';
import 'legal.dart';
import 'paywall.dart';
import 'report_screen.dart';
import 'stats.dart';
import 'url_warning.dart';
import 'theme.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({
    super.key,
    required this.state,
    this.store,
    required this.onShowLog,
  });
  final AppState state;
  final ProStore? store;

  /// Mở tab Nhật ký.
  final VoidCallback onShowLog;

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

  Future<void> _deleteAccount(BuildContext context) async {
    final l = context.l;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (password == null) return;
    String message;
    try {
      final r = await state.deleteAccount(password);
      message = r.ok ? l.accountDeleted : l.errorGeneric;
    } on AuthException catch (e) {
      message = authMessage(l, e.error);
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
    Widget link(IconData icon, String title, VoidCallback onTap) => ListTile(
      leading: IconBadge(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
    return ListView(
      padding: pagePadding(context),
      children: [
        Headline(l.tabSettings, l.headSettingsHint),
        const SizedBox(height: 20),
        _ProCard(state, onTap: () => openPaywall(context, state, store)),
        SectionTitle(l.settingsCalls),
        TileGroup([
          SwitchListTile(
            secondary: const IconBadge(Icons.notifications_none),
            title: Text(l.suggestTitle),
            subtitle: Text(l.suggestBody),
            value: state.suggest,
            onChanged: (v) => run(() async {
              final ok = await state.setSuggest(v);
              if (!ok && context.mounted) context.toast(l.notifDenied);
            }),
          ),
          SwitchListTile(
            secondary: const IconBadge(Icons.visibility_off_outlined),
            title: Text(l.skipLogTitle),
            subtitle: Text(l.skipLogBody),
            value: state.skipCallLog,
            onChanged: (v) => run(() => state.setSkipCallLog(v)),
          ),
          link(
            Icons.check_circle_outline,
            l.whitelist,
            () => _push(
              context,
              WhitelistScreen(state: state, onShowLog: onShowLog),
            ),
          ),
          ListTile(
            leading: const IconBadge(Icons.picture_in_picture_alt_outlined),
            title: Text(l.overlayTitle),
            subtitle: Text(state.overlay ? l.overlayOn : l.overlayOff),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => run(state.native.openOverlaySettings),
          ),
          link(
            Icons.badge_outlined,
            l.callers,
            () => _push(
              context,
              CallersScreen(state: state, store: store, onShowLog: onShowLog),
            ),
          ),
        ]),
        SectionTitle(l.settingsLink),
        TileGroup([
          link(
            Icons.link,
            l.urlCheckTitle,
            () => _push(context, UrlCheckScreen(native: state.native)),
          ),
        ]),
        SectionTitle(state.communityOn ? l.settingsCommunity : l.callers),
        TileGroup([
          link(
            Icons.flag_outlined,
            state.communityOn ? l.reportTitle : l.reportTitleLocal,
            () => openReport(context, state, store: store),
          ),
          if (state.communityOn) ...[
            ListTile(
              leading: const IconBadge(Icons.groups_outlined),
              title: Text(l.communityDb),
              subtitle: Text(
                state.email == null
                    ? l.communitySignIn
                    : l.communityCount(state.communityCount),
              ),
              trailing: const Icon(Icons.refresh),
              onTap: () => run(() async {
                final moi = await state.updateCommunity(force: true);
                if (context.mounted) {
                  context.toast(moi ? l.communityUpdated : l.communityUpToDate);
                }
              }),
            ),
            if (state.email case final email?) ...[
              ListTile(
                leading: const IconBadge(Icons.person_outline),
                title: Text(l.accountSignedIn),
                subtitle: Text(email),
                trailing: TextButton(
                  onPressed: () => run(state.signOut),
                  child: Text(l.accountSignOut),
                ),
              ),
              link(
                Icons.person_remove_outlined,
                l.accountDelete,
                () => _deleteAccount(context),
              ),
            ] else
              link(
                Icons.person_outline,
                l.accountSignIn,
                () => _push(context, AccountScreen(state: state)),
              ),
          ],
        ]),
        SectionTitle(l.settingsData),
        TileGroup([
          link(
            Icons.bar_chart,
            l.stats,
            () => _push(context, StatsScreen(state: state)),
          ),
          link(Icons.upload_file, l.backupExport, () => run(_export)),
          link(
            Icons.download,
            l.backupImport,
            () => run(() => _import(context)),
          ),
          link(
            Icons.troubleshoot,
            l.diagnostics,
            () => _push(context, DiagnosticsScreen(state: state)),
          ),
          link(
            Icons.privacy_tip_outlined,
            l.privacy,
            () => openLegal(context, state.native, 'privacy.html'),
          ),
          link(
            Icons.description_outlined,
            l.terms,
            () => openLegal(context, state.native, 'terms.html'),
          ),
        ]),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l.accountDeleteConfirm),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(labelText: l.accountPassword),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _password.text),
          child: Text(l.delete),
        ),
      ],
    );
  }
}

class CallersScreen extends StatelessWidget {
  const CallersScreen({
    super.key,
    required this.state,
    this.store,
    required this.onShowLog,
  });
  final AppState state;
  final ProStore? store;
  final VoidCallback onShowLog;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      title: l.callers,
      body: ListenableBuilder(
        listenable: state,
        builder: (_, _) => state.callers.isEmpty
            ? EmptyState(
                icon: 'desk',
                title: l.callersEmptyTitle,
                body: l.callersEmpty,
                action: _OpenLog(onShowLog),
              )
            : ListView(
                padding: pagePadding(context),
                children: [
                  TileGroup([
                    for (final c in state.callers)
                      ListTile(
                        title: Text(callerTitle(l, c, c.so)),
                        subtitle: Text(callerSubtitle(l, c)),
                        leading: const IconBadge(Icons.person_outline),
                        onTap: () => openReport(
                          context,
                          state,
                          store: store,
                          number: c.so,
                        ),
                        trailing: IconButton(
                          tooltip: l.delete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => state.saveCaller(Caller(so: c.so)),
                        ),
                      ),
                  ]),
                ],
              ),
      ),
    );
  }
}

class WhitelistScreen extends StatelessWidget {
  const WhitelistScreen({
    super.key,
    required this.state,
    required this.onShowLog,
  });
  final AppState state;
  final VoidCallback onShowLog;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      title: l.whitelist,
      body: ListenableBuilder(
        listenable: state,
        builder: (_, _) => state.whitelist.isEmpty
            ? EmptyState(
                icon: 'headset',
                title: l.whitelistEmptyTitle,
                body: l.whitelistEmpty,
                action: _OpenLog(onShowLog),
              )
            : ListView(
                padding: pagePadding(context),
                children: [
                  TileGroup([
                    for (final n in state.whitelist)
                      ListTile(
                        leading: const IconBadge(Icons.check_circle_outline),
                        title: Text(formatPhone(n)),
                        trailing: IconButton(
                          tooltip: l.delete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => state.disallow(n),
                        ),
                      ),
                  ]),
                ],
              ),
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard(this.state, {required this.onTap});
  final AppState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    final tone = context.colors.brand;
    return ToneCard(
      tone: tone,
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.pro, style: t.titleMedium!.copyWith(color: tone.ink)),
                Text(
                  state.pro ? l.proActive : l.proShort,
                  style: t.bodySmall!.copyWith(color: tone.muted),
                ),
              ],
            ),
          ),
          const SolidIcon('shield', size: 64),
        ],
      ),
    );
  }
}

/// Đóng trang con rồi mở tab Nhật ký.
class _OpenLog extends StatelessWidget {
  const _OpenLog(this.onShowLog);
  final VoidCallback onShowLog;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: () {
      Navigator.pop(context);
      onShowLog();
    },
    child: Text(context.l.openLog),
  );
}
