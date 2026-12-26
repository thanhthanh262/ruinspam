import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../models/caller.dart';
import '../models/phone.dart';
import '../services/auth.dart';
import '../services/store.dart';
import 'account_screen.dart';
import 'common.dart';
import 'diagnostics.dart';
import 'legal.dart';
import 'lock.dart';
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

  Future<void> _setBackup(BuildContext context, bool on) async {
    if (on) {
      final consent = await ensureConsent(context, state);
      if (consent == null) return;
      if (!consent.ok) throw consent.error!;
    } else {
      final l = context.l;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(l.backupOffConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.backupOff),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await state.setBackup(on);
  }

  String _backupStatus(BuildContext context) {
    final l = context.l;
    if (!state.backupOn) return l.backupBody;
    if (state.backupFailed) return l.backupFailed;
    final time = state.backupTime;
    if (time == null) return l.backupPending;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return l.backupDone(DateFormat('HH:mm, d/M', locale).format(time));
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
        SectionTitle(l.appearance),
        _Appearance(state),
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
          link(
            Icons.block,
            l.blockedNumbers,
            () => _push(context, BlockedScreen(state: state)),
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
              ),
              SwitchListTile(
                secondary: const IconBadge(Icons.cloud_outlined),
                title: Text(l.backupTitle),
                subtitle: Text(_backupStatus(context)),
                value: state.backupOn,
                onChanged: (v) => run(() => _setBackup(context, v)),
              ),
              link(
                Icons.lock_outline,
                l.changeTitle,
                () => _push(context, ChangePasswordScreen(state: state)),
              ),
              link(
                Icons.pin_outlined,
                l.pinChange,
                () => _push(context, ChangePinScreen(state: state)),
              ),
              if (state.canBiometric)
                SwitchListTile(
                  secondary: const IconBadge(Icons.fingerprint),
                  title: Text(l.biometricSetting),
                  value: state.biometricOn,
                  onChanged: (v) => run(() async {
                    if (v &&
                        !await state.native.authenticate(
                          l.biometricPrompt,
                          l.cancel,
                        )) {
                      return;
                    }
                    await state.setBiometric(v);
                  }),
                ),
              link(Icons.logout, l.accountSignOut, () => run(state.signOut)),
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

/// Chọn giao diện sáng, tối hoặc theo cài đặt của máy.
class _Appearance extends StatelessWidget {
  const _Appearance(this.state);
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final x = context.colors;
    final t = Theme.of(context);
    Widget option(String value, IconData icon, String label) {
      final on = state.appearance == value;
      final color = on ? x.onBadge : t.colorScheme.onSurfaceVariant;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          inMutuallyExclusiveGroup: true,
          child: Material(
            color: on ? x.badge : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => state.setAppearance(value),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 4,
                ),
                child: Column(
                  spacing: 6,
                  children: [
                    Icon(icon, size: 22, color: color),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: t.textTheme.labelLarge!.copyWith(color: color),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            option('', Icons.brightness_auto_outlined, l.appearanceSystem),
            option('sang', Icons.light_mode_outlined, l.appearanceLight),
            option('toi', Icons.dark_mode_outlined, l.appearanceDark),
          ],
        ),
      ),
    );
  }
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      title: l.blockedNumbers,
      body: ListenableBuilder(
        listenable: state,
        builder: (_, _) => state.blockedNumbers.isEmpty
            ? EmptyState(
                icon: 'mobile',
                title: l.whitelistEmptyTitle,
                body: l.blockedNumbersEmpty,
              )
            : ListView(
                padding: pagePadding(context),
                children: [
                  TileGroup([
                    for (final n in state.blockedNumbers)
                      ListTile(
                        leading: const IconBadge(Icons.block),
                        title: Text(formatPhone(n)),
                        trailing: IconButton(
                          tooltip: l.unblockOne,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => state.unblock(n),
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
