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
import 'complaint_screen.dart';
import 'guides.dart';
import 'report_screen.dart';
import 'rule_edit.dart';
import 'theme.dart';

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

/// Mở trang tra cứu với [number] đã tra sẵn.
Future<void> openLookup(
  BuildContext context,
  AppState state, {
  ProStore? store,
  required String number,
  bool fromReport = false,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (context) => AppPage(
      title: context.l.lookupTitle,
      body: LookupTab(
        state: state,
        store: store,
        number: number,
        fromReport: fromReport,
      ),
    ),
  ),
);

/// Tra một số trong mọi dữ liệu đã có trên máy. Không gửi số đi đâu.
class LookupTab extends StatefulWidget {
  const LookupTab({
    super.key,
    required this.state,
    this.store,
    this.number,
    this.fromReport = false,
  });
  final AppState state;
  final ProStore? store;

  /// Tra luôn số này. null: tab Tra cứu, chờ người dùng nhập số.
  final String? number;

  /// Mở từ màn đặt tên của [number]: nút đặt tên chỉ cần quay lại.
  final bool fromReport;

  @override
  State<LookupTab> createState() => _LookupTabState();
}

class _LookupTabState extends State<LookupTab> {
  late final _text = TextEditingController(text: widget.number);

  /// Kết quả đang hiện, null khi chưa tra hoặc đang sửa số.
  _Result? _result;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    // Lần đầu dùng app có thể chưa kịp tải kho.
    if (state.orgs.version == 0) state.updateOrgs();
    if (widget.number case final number?) _find(normalizePhone(number));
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
    await _find(so);
  }

  Future<void> _find(String so) async {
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

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => ListView(
        padding: pagePadding(context),
        children: [
          if (widget.number == null) ...[
            Headline(l.headLookup, l.headLookupHint),
            const SizedBox(height: 20),
          ],
          TextField(
            controller: _text,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: l.lookupHint,
              contentPadding: const EdgeInsets.fromLTRB(20, 18, 8, 18),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  tooltip: l.lookupTitle,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  color: Theme.of(context).colorScheme.onSurface,
                  icon: const Icon(Icons.search),
                  onPressed: _search,
                ),
              ),
            ),
            onSubmitted: (_) => _search(),
            // Không để kết quả của số cũ nằm dưới số mới.
            onChanged: (_) => setState(() => _result = null),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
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

  Future<void> _setBlocked(String so, bool on) async {
    final l = context.l;
    final ok = await guarded(
      context,
      state,
      widget.store,
      () => on ? state.block(so) : state.unblock(so),
    );
    if (!ok || !mounted) return;
    final number = formatPhone(so);
    context.toast(on ? l.blockedOne(number) : l.unblockedOne(number));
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
      _Tips([
        (Icons.visibility_off_outlined, l.lookupTipOtp),
        (Icons.edit_outlined, l.lookupTipSave),
        (Icons.search, l.lookupTipCheck),
      ]),
      SectionTitle(l.lookupGuides),
      TileGroup([for (final g in guides) guide(g)]),
      const SizedBox(height: 12),
      if (state.communityOn)
        TileGroup([guide(howItWorks), guide(validComplaint)]),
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
    final blocked = state.blockedNumbers.contains(so);
    final carrier = carrierOf(so);
    final tt = r.trangTrang.find(so);
    final known =
        fake != null ||
        org != null ||
        r.spam != null ||
        r.kind != null ||
        tt != null;
    void report() {
      if (widget.fromReport && so == widget.number) {
        return Navigator.pop(context);
      }
      openReport(
        context,
        state,
        store: widget.store,
        number: so,
        fromLookup: true,
      );
    }

    final reportLabel = state.communityOn ? l.lookupReport : l.reportTitleLocal;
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
      else if (state.enabled && state.trusts(so))
        ListTile(
          leading: const IconBadge(Icons.check_circle_outline),
          title: Text(l.lookupTrusted),
        )
      // Đang chặn riêng thì công tắc ở dưới đã nói.
      else if (rule != null && !blocked)
        ListTile(
          leading: const IconBadge(Icons.block),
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
      if (fake != null) ...[
        _Warning(
          title: fake.laDauSo
              ? l.lookupFakePrefix(fake.so, fake.maoDanh)
              : l.lookupFake(fake.maoDanh),
          body: [
            if (fake.laDauSo) l.lookupFakePrefixNote,
            sourceLine(l, l.lookupSourceFrom(fake.nguon), fake.ngayNguon),
          ].join('\n'),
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
        Verdict(
          icon: 'alert',
          title: spamTitle(l, s),
          body: spamDetail(l, s, share: false),
          warning: true,
        ),
        const SizedBox(height: 16),
        if (s.cungNhan case final same? when same < s.soNguoiBao) ...[
          _ShareCard(
            l.communityShare(same, s.soNguoiBao, kindLabel(l, s.nhan)),
            same / s.soNguoiBao,
          ),
          const SizedBox(height: 12),
        ],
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
        Verdict(
          icon: 'alert',
          warning: true,
          title: l.lookupTrangTrang(tt.nhanXet, tt.loai),
          body: l.lookupTrangTrangNote(_day(r.trangTrang.ngayQuet) ?? ''),
        ),
        const SizedBox(height: 12),
      ],
      if (!known) ...[
        Verdict(icon: 'mobile', title: l.lookupNone, body: l.lookupNoneBody),
        const SizedBox(height: 12),
      ],
      if (other.isNotEmpty) ...[SectionTitle(l.lookupOther), TileGroup(other)],
      SectionTitle(l.lookupBlock),
      TileGroup([
        SwitchListTile(
          secondary: const IconBadge(Icons.block),
          title: Text(l.blockOne),
          subtitle: Text(l.blockOneBody),
          value: blocked,
          onChanged: (v) => _setBlocked(so, v),
        ),
        ListTile(
          leading: const IconBadge(Icons.playlist_add),
          title: Text(l.blockRange),
          subtitle: Text(l.blockRangeBody),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => openRuleEditor(context, state, widget.store, number: so),
        ),
      ]),
      const SizedBox(height: 24),
      FilledButton(onPressed: report, child: Text(reportLabel)),
      if (state.communityOn && (r.spam != null || tt != null)) ...[
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => openComplaint(context, state, so),
          child: Text(l.complaint),
        ),
      ],
    ];
  }
}

/// Ba việc nên làm, thành dải thẻ vuốt ngang.
class _Tips extends StatelessWidget {
  const _Tips(this.tips);
  final List<(IconData, String)> tips;

  @override
  Widget build(BuildContext context) {
    final x = context.colors;
    final style = Theme.of(context).textTheme.labelLarge!;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            for (final (i, (icon, text)) in tips.indexed)
              SizedBox(
                width: (158 * scale).clamp(0, 250),
                child: ToneCard(
                  tone: [x.brand, x.sage, x.mint][i % 3],
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        icon,
                        size: 22,
                        color: [x.brand, x.sage, x.mint][i % 3].ink,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        text,
                        style: style.copyWith(
                          color: [x.brand, x.sage, x.mint][i % 3].ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bao nhiêu phần người báo chọn cùng một loại.
class _ShareCard extends StatelessWidget {
  const _ShareCard(this.text, this.value);
  final String text;
  final double value;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(text),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: value,
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
    ),
  );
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Verdict(
          icon: 'desk',
          title: org.ten,
          body: [org.nhom, if (org.mucDich.isNotEmpty) org.mucDich].join(' · '),
        ),
        const SizedBox(height: 16),
        Text(switch (org.chieu) {
          OrgNumber.goiRa => l.lookupOutbound,
          OrgNumber.goiVao => l.lookupInbound,
          _ => l.lookupUnclear,
        }),
        const SizedBox(height: 12),
        Text(
          [
            sourceLine(l, source, org.ngayNguon),
            if (org.ghiChu.isNotEmpty) org.ghiChu,
            l.lookupNotAffiliated,
          ].join('\n'),
          style: small,
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text(l.lookupOpenSource),
            onPressed: onSource,
          ),
        ),
      ],
    );
  }
}
