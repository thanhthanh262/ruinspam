import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../models/community.dart';
import '../models/caller.dart';
import '../models/org.dart';
import '../models/phone.dart';
import '../models/trang_trang.dart';
import '../services/store.dart';
import 'common.dart';
import 'guides.dart';
import 'report_screen.dart';
import 'rule_edit.dart';
import 'theme.dart';

/// Nơi nhận yêu cầu báo sai và gỡ số, hiện công khai trong app.
const contactEmail = 'luclethanh38@gmail.com';

/// "2025-07-14" -> "14/07/2025", null nếu không phải ngày đầy đủ.
String? _day(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? null : DateFormat('dd/MM/yyyy').format(d);
}

/// "Nguồn: ..., ngày 14/07/2025".
String sourceLine(AppLocalizations l, String source, String date) {
  final day = _day(date);
  final when = date.isEmpty
      ? l.lookupNoDate
      : day == null
      ? l.lookupYear(date)
      : l.lookupDate(day);
  return '$source, $when';
}

typedef _Result = ({
  String so,
  CommunityNumber? spam,
  CommunityKind? kind,
  TrangTrangFile trangTrang,
});

/// Tra một số trong mọi dữ liệu đã có trên máy. Không gửi số đi đâu.
class LookupTab extends StatefulWidget {
  const LookupTab({super.key, required this.state, this.store});
  final AppState state;
  final ProStore? store;

  @override
  State<LookupTab> createState() => _LookupTabState();
}

class _LookupTabState extends State<LookupTab> {
  final _text = TextEditingController();

  /// Kết quả đang hiện, null khi chưa tra hoặc đang sửa số.
  _Result? _result;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    // Lần đầu dùng app có thể chưa kịp tải kho.
    if (state.orgs.version == 0) state.updateOrgs();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final so = normalizePhone(_text.text);
    if (so.length < 3 || so.length > 15) {
      return context.toast(context.l.reportBadNumber);
    }
    FocusScope.of(context).unfocus();
    final spam = await state.db.community(so);
    final kind = await state.db.communityKind(so);
    final trangTrang = await state.trangTrang();
    // Người dùng có thể đã sửa số trong lúc chờ.
    if (!mounted || normalizePhone(_text.text) != so) return;
    setState(
      () => _result = (so: so, spam: spam, kind: kind, trangTrang: trangTrang),
    );
  }

  Future<void> _open(String link) async {
    final ok = await state.native.openUrl(link);
    if (!ok && mounted) context.toast(context.l.errorGeneric);
  }

  /// Mở app email với thư soạn sẵn. Không có app email thì vẫn cho người dùng
  /// thấy địa chỉ để tự gửi.
  Future<void> _dispute(String so) async {
    final l = context.l;
    final uri = Uri(
      scheme: 'mailto',
      path: contactEmail,
      query:
          'subject=${Uri.encodeComponent(l.lookupDisputeSubject(so))}'
          '&body=${Uri.encodeComponent(l.lookupDisputeBody)}',
    );
    final ok = await state.native.openUrl('$uri');
    if (!ok && mounted) context.toast(l.lookupDisputeNoApp(contactEmail));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => ListView(
        padding: pagePadding(context),
        children: [
          TextField(
            controller: _text,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: l.lookupHint,
              suffixIcon: IconButton(
                tooltip: l.lookupTitle,
                icon: const Icon(Icons.search),
                onPressed: _search,
              ),
            ),
            onSubmitted: (_) => _search(),
            // Không để kết quả của số cũ nằm dưới số mới.
            onChanged: (_) => setState(() => _result = null),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              l.lookupPrivacy,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (state.orgs.version == 0) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                title: Text(l.lookupNoOrgs),
                trailing: TextButton(
                  onPressed: () async {
                    final ok = await state.updateOrgs();
                    if (!ok && context.mounted) {
                      context.toast(l.authNetwork);
                    }
                  },
                  child: Text(l.lookupReload),
                ),
              ),
            ),
          ],
          if (_result case final r?)
            ..._show(context, r)
          else
            ..._help(context),
        ],
      ),
    );
  }

  /// Lúc chưa tra số nào.
  List<Widget> _help(BuildContext context) {
    final l = context.l;
    Widget guide(Guide g) => ListTile(
      leading: IconBadge(g.icon),
      title: Text(g.title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openGuide(context, g),
    );
    return [
      SectionTitle(l.lookupNow),
      TileGroup([
        for (final (i, tip) in [
          l.lookupTipOtp,
          l.lookupTipSave,
          l.lookupTipCheck,
        ].indexed)
          ListTile(
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(tip),
          ),
      ]),
      SectionTitle(l.lookupGuides),
      TileGroup([for (final g in guides) guide(g)]),
      const SizedBox(height: 12),
      Card(child: guide(howItWorks)),
    ];
  }

  List<Widget> _show(BuildContext context, _Result r) {
    final l = context.l;
    final so = r.so;
    final fake = state.orgs.findFake(so);
    final org = state.orgs.find(so);
    final mine = state.callerOf(so);
    final rule = state.ruleFor(so);
    final allowed = state.whitelist.contains(so);
    final carrier = carrierOf(so);
    final tt = r.trangTrang.find(so);
    final known =
        fake != null ||
        org != null ||
        r.spam != null ||
        r.kind != null ||
        tt != null;
    final other = [
      if (mine != null)
        ListTile(
          leading: const IconBadge(Icons.edit_outlined),
          title: Text(callerTitle(l, mine, so)),
          subtitle: Text(l.lookupMine),
        ),
      if (allowed)
        ListTile(
          leading: const IconBadge(Icons.check_circle_outline),
          title: Text(l.lookupAllowed),
        )
      else if (rule != null)
        ListTile(
          leading: const IconBadge(Icons.phone_disabled),
          title: Text(l.lookupRule(formatPhone(rule.pattern))),
        ),
      if (so.startsWith('0') && org == null && !isValidVnNumber(so))
        ListTile(
          leading: const IconBadge(Icons.help_outline),
          title: Text(l.lookupOdd),
        )
      else if (carrier != null)
        ListTile(
          leading: const IconBadge(Icons.cell_tower),
          title: Text(l.lookupCarrier(carrier)),
        ),
    ];
    return [
      const SizedBox(height: 24),
      Semantics(
        header: true,
        child: Text(
          formatPhone(so),
          style: Theme.of(context).textTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: 16),
      if (fake != null) ...[
        _Warning(
          title: fake.laDauSo
              ? l.lookupFakePrefix(fake.so, fake.maoDanh)
              : l.lookupFake(fake.maoDanh),
          body: sourceLine(l, l.lookupSourceFrom(fake.nguon), fake.ngayNguon),
          onSource: () => _open(fake.link),
        ),
        const SizedBox(height: 12),
      ],
      // Tên tổ chức có nguồn đứng trước số lượt báo: tổng đài thật cũng hay bị
      // báo nhầm, và kẻ gian giả được số hiển thị.
      if (org != null) ...[
        _OrgCard(org, onSource: () => _open(org.link)),
        const SizedBox(height: 12),
        if (r.spam != null || tt != null) ...[
          Card(
            child: ListTile(
              leading: const IconBadge(Icons.forum_outlined),
              title: Text(l.lookupOrgReported),
              subtitle: Text(l.lookupOrgReportedBody),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ] else if (r.spam case final s?) ...[
        _Warning(title: l.communitySpam(s.soNguoiBao, kindLabel(l, s.nhan))),
        const SizedBox(height: 12),
      ],
      if (r.kind case final k?) ...[
        Card(
          child: ListTile(
            leading: const IconBadge(Icons.groups_outlined),
            title: Text(l.communityKind(k.soNguoiBao, kindLabel(l, k.loai))),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (tt != null && org == null) ...[
        Card(
          child: ListTile(
            leading: const IconBadge(Icons.flag_outlined),
            title: Text(l.lookupTrangTrang(tt.nhanXet, tt.loai)),
            subtitle: Text(
              l.lookupTrangTrangNote(_day(r.trangTrang.ngayQuet) ?? ''),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (!known) ...[
        Card(
          child: ListTile(
            leading: const IconBadge(Icons.help_outline),
            title: Text(l.lookupNone),
            subtitle: Text(l.lookupNoneBody),
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (other.isNotEmpty) ...[SectionTitle(l.lookupOther), TileGroup(other)],
      const SizedBox(height: 24),
      FilledButton(
        onPressed: () => openReport(context, state, number: so),
        child: Text(l.lookupReport),
      ),
      if (rule == null && !allowed) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () =>
              openRuleEditor(context, state, widget.store, number: so),
          child: Text(l.lookupBlock),
        ),
      ],
      const SizedBox(height: 12),
      TextButton(onPressed: () => _dispute(so), child: Text(l.lookupDispute)),
    ];
  }
}

class _Warning extends StatelessWidget {
  const _Warning({required this.title, this.body, this.onSource});
  final String title;
  final String? body;
  final VoidCallback? onSource;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final body = this.body;
    return Card(
      color: c.errorContainer,
      child: ListTile(
        textColor: c.onErrorContainer,
        iconColor: c.onErrorContainer,
        leading: const Icon(Icons.warning_amber),
        title: Text(title),
        subtitle: body == null
            ? null
            : Text(body, style: TextStyle(color: c.onErrorContainer)),
        trailing: onSource == null
            ? null
            : IconButton(
                tooltip: context.l.lookupOpenSource,
                icon: const Icon(Icons.open_in_new),
                onPressed: onSource,
              ),
      ),
    );
  }
}

class _OrgCard extends StatelessWidget {
  const _OrgCard(this.org, {required this.onSource});
  final OrgNumber org;
  final VoidCallback onSource;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final small = Theme.of(context).textTheme.bodySmall;
    final source = switch (org.nguon) {
      OrgNumber.tuToChuc => l.lookupSourceOrg,
      OrgNumber.tuBaoChi => l.lookupSourcePress,
      _ => l.lookupSourceThird,
    };
    return TileGroup([
      ListTile(
        leading: const IconBadge(Icons.business),
        title: Text(org.ten),
        subtitle: Text(
          [org.nhom, if (org.mucDich.isNotEmpty) org.mucDich].join('\n'),
        ),
      ),
      ListTile(
        title: Text(switch (org.chieu) {
          OrgNumber.goiRa => l.lookupOutbound,
          OrgNumber.goiVao => l.lookupInbound,
          _ => l.lookupUnclear,
        }),
      ),
      ListTile(
        title: Text(
          [
            sourceLine(l, source, org.ngayNguon),
            if (org.ghiChu.isNotEmpty) org.ghiChu,
          ].join('\n'),
          style: small,
        ),
        trailing: IconButton(
          tooltip: l.lookupOpenSource,
          icon: const Icon(Icons.open_in_new),
          onPressed: onSource,
        ),
      ),
    ]);
  }
}
