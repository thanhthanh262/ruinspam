import 'package:material_ui/material_ui.dart';
import 'package:in_app_purchase/in_app_purchase.dart' show ProductDetails;

import '../app_state.dart';
import '../services/store.dart';
import 'common.dart';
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
  late final Future<ProductDetails?> _product =
      widget.store?.product() ?? Future.value();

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
    context.toast(
      active == null ? context.l.proUnavailable : context.l.proNone,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final store = widget.store;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: ListenableBuilder(
          listenable: widget.state,
          builder: (_, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconBadge(Icons.star_outline, size: 56),
              ),
              const SizedBox(height: 16),
              Text(l.proTitle, style: t.textTheme.headlineSmall),
              const SizedBox(height: 12),
              if (widget.state.pro) ...[
                Text(l.proActive),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () =>
                      widget.state.native.openUrl(ProStore.manageUrl),
                  child: Text(l.proManage),
                ),
              ] else ...[
                Text(l.proBody(AppState.freeRules, AppState.freePresets)),
                const SizedBox(height: 24),
                FutureBuilder(
                  future: _product,
                  builder: (_, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final p = snap.data;
                    if (p == null || store == null) {
                      return Text(l.proUnavailable);
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed: () => _run(() => store.buy(p)),
                          child: Text(l.proBuy(p.price)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l.proRenews(p.price),
                          style: t.textTheme.bodySmall,
                        ),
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
}
