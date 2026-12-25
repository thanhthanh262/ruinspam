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
              fillColor: Theme.of(context).colorScheme.surface,
              suffixIcon: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton(
                  tooltip: l.lookupTitle,
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(48),
                    backgroundColor: context.colors.badge,
                    foregroundColor: context.colors.onBadge,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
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
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              l.lookupPrivacy,
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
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
    final carrier = carrierOf(so);
    final tt = r.trangTrang.find(so);
    final known =
        fake != null ||
        org != null ||
        r.spam != null ||
        r.kind != null ||
        tt != null;
    void report() => openReport(context, state, number: so);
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
      const SizedBox(height: 40),
      _Orb(
        icon: org != null
            ? Icons.business
            : r.kind != null
            ? Icons.groups_outlined
            : Icons.help_outline,
        warning: fake != null || org == null && (r.spam != null || tt != null),
        count: fake != null || org != null
            ? null
            : r.spam?.soNguoiBao ?? tt?.nhanXet,
      ),
      const SizedBox(height: 16),
      Semantics(
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatPhone(so),
            style: Theme.of(context).textTheme.displaySmall,
          ),
        ),
      ),
      const SizedBox(height: 16),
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
        _Verdict(title: spamTitle(l, s), body: spamDetail(l, s)),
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
        _Verdict(
          title: l.lookupTrangTrang(tt.nhanXet, tt.loai),
          body: l.lookupTrangTrangNote(_day(r.trangTrang.ngayQuet) ?? ''),
        ),
        const SizedBox(height: 12),
      ],
      if (!known) ...[
        _Verdict(title: l.lookupNone, body: l.lookupNoneBody),
        const SizedBox(height: 12),
      ],
      if (other.isNotEmpty) ...[SectionTitle(l.lookupOther), TileGroup(other)],
      const SizedBox(height: 24),
      // Số chưa bị chặn thì chặn là việc chính, còn lại là đặt tên.
      if (rule == null && !allowed) ...[
        FilledButton.icon(
          onPressed: () =>
              openRuleEditor(context, state, widget.store, number: so),
          icon: const Icon(Icons.block),
          label: Text(l.lookupBlock),
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: report, child: Text(reportLabel)),
      ] else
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

/// Khối tròn đầu kết quả. Màu đỏ chỉ dành cho cảnh báo.
class _Orb extends StatelessWidget {
  const _Orb({required this.icon, required this.warning, this.count});
  final IconData icon;
  final bool warning;

  /// Số lượt báo cáo.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final count = this.count;
    // Con số đã có trong thẻ kết luận ngay bên dưới.
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _Ripples(context.colors.barMuted),
        child: Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Material(
                color: c.surface,
                shape: const CircleBorder(),
                elevation: 10,
                shadowColor: const Color(0x66033236),
                child: SizedBox.square(
                  dimension: warning ? 128 : 88,
                  child: Center(
                    child: warning
                        ? const SolidIcon('alert', size: 76)
                        : Icon(icon, size: 40, color: context.colors.onBadge),
                  ),
                ),
              ),
              if (count != null)
                Positioned(
                  right: -6,
                  bottom: 0,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 46,
                      minHeight: 46,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: context.colors.panel,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      '$count',
                      textScaler: TextScaler.noScaling,
                      style: t.textTheme.titleLarge!.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Các vòng mờ dần quanh khối tròn.
class _Ripples extends CustomPainter {
  const _Ripples(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (r, a) in const [(14.0, 0.42), (27.0, 0.28), (40.0, 0.16)]) {
      canvas.drawCircle(
        size.center(Offset.zero),
        size.height / 2 + r,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color.withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(_Ripples old) => old.color != color;
}

/// Kết luận chính về một số.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.title, required this.body});
  final String title, body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(title, style: t.titleLarge),
            Text(body, style: t.bodyLarge),
          ],
        ),
      ),
    );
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
            l.lookupNotAffiliated,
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
