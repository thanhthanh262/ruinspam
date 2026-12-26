import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/store.dart';
import 'common.dart';
import 'legal.dart';
import 'theme.dart';

Future<void> openPaywall(
  BuildContext context,
  AppState state,
  ProStore? store,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => PaywallSheet(state: state, store: store),
);

class PaywallSheet extends StatefulWidget {
  const PaywallSheet({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  State<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends State<PaywallSheet> {
  late final Future<List<ProPlan>> _plans =
      widget.store?.plans() ?? Future.value(const []);

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      debugPrint('$e');
      if (mounted) context.toast(context.l.proFailed);
    }
  }

  Future<void> _restore(ProStore store) async {
    final active = await store.active();
    await widget.state.syncPro(active);
    if (!mounted || active == true) return;
    context.toast(switch ((active, widget.state.hasCallLog)) {
      (null, true) => context.l.proUnavailable,
      (null, false) => context.l.iosProUnavailable,
      (_, true) => context.l.proNone,
      (_, false) => context.l.iosProNone,
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final small = Theme.of(context).textTheme.bodySmall;
    final store = widget.store;
    final ios = !widget.state.hasCallLog;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: ListenableBuilder(
          listenable: widget.state,
          builder: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SolidIcon('shield', size: 120)),
              const SizedBox(height: 16),
              if (widget.state.pro) ...[
                Headline(l.proActive, l.proHint, center: true),
                const SizedBox(height: 10),
                Text(l.proActiveBody, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () =>
                      widget.state.native.openUrl(ProStore.manageUrl),
                  child: Text(l.proManage),
                ),
              ] else ...[
                Headline(l.proTitle, l.proHint, center: true),
                const SizedBox(height: 10),
                Text(
                  l.proBody(AppState.freeRules, AppState.freePresets),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FutureBuilder(
                  future: _plans,
                  builder: (_, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final plans = snap.data ?? const <ProPlan>[];
                    if (plans.isEmpty || store == null) return _closed(context);
                    final month = plans
                        .where((p) => p.period == ProPeriod.month)
                        .firstOrNull;
                    // So theo giá thật của Google Play ở nước người dùng.
                    int saving(ProPlan year) => month == null
                        ? 0
                        : yearlySaving(
                            month.details.rawPrice,
                            year.details.rawPrice,
                          );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final p in plans)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            // Gói năm là nút chính.
                            child: switch (p.period) {
                              ProPeriod.month => OutlinedButton(
                                onPressed: () => _run(() => store.buy(p)),
                                child: Text(l.proBuyMonth(p.price)),
                              ),
                              ProPeriod.year => FilledButton(
                                onPressed: () => _run(() => store.buy(p)),
                                child: Column(
                                  children: [
                                    Text(l.proBuyYear(p.price)),
                                    if (saving(p) case final s when s > 0)
                                      Text(
                                        l.proSaving(s),
                                        textAlign: TextAlign.center,
                                        style: small!.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            },
                          ),
                        Text(ios ? l.iosProRenews : l.proRenews, style: small),
                        // App Store bắt buộc có hai liên kết này cạnh giá.
                        if (ios)
                          ButtonPair(
                            secondary: TextButton(
                              onPressed: () => openLegal(
                                context,
                                widget.state.native,
                                'terms.html',
                              ),
                              child: Text(l.terms),
                            ),
                            primary: TextButton(
                              onPressed: () => openLegal(
                                context,
                                widget.state.native,
                                'privacy.html',
                              ),
                              child: Text(l.privacy),
                            ),
                          ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: () => _run(() => _restore(store)),
                          child: Text(l.proRestore),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Chưa hỏi được Google Play: nêu giá niêm yết, không có nút mua.
  Widget _closed(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context).textTheme;
    Widget plan(String name, String price) => Card(
      elevation: 0,
      color: context.colors.field,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(name, style: t.bodySmall),
            Text(price, style: t.titleLarge),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ButtonPair(
          secondary: plan(l.proMonth, l.proListMonth),
          primary: plan(l.proYear, l.proListYear),
        ),
        const SizedBox(height: 12),
        Text(
          l.proSavingYear(yearlySaving(ProStore.listMonth, ProStore.listYear)),
          style: t.titleSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          widget.state.hasCallLog ? l.proUnavailable : l.iosProUnavailable,
          style: t.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
