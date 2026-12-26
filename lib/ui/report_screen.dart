import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../models/caller.dart';
import '../models/community.dart';
import '../models/phone.dart';
import '../services/auth.dart';
import '../services/report.dart';
import '../services/store.dart';
import 'account_screen.dart';
import 'common.dart';
import 'complaint_screen.dart';
import 'legal.dart';
import 'lookup.dart';
import 'theme.dart';

/// Chỉ nêu loại khi quá nửa số người báo chọn nó: 3 trong 10 người nói lừa đảo
/// thì chưa đủ để gọi số đó là lừa đảo.
String spamTitle(AppLocalizations l, CommunityNumber n) => n.quaBan
    ? l.communitySpam(n.soNguoiBao, kindLabel(l, n.nhan))
    : l.communitySpamMixed(n.soNguoiBao);

/// Quá chừng này ngày thì nhắc là báo cáo đã cũ. Số bị thu hồi rồi cấp lại.
const oldReportDays = 180;

/// Tỉ lệ, mức bằng chứng và lần báo gần nhất, mỗi thứ một dòng.
/// [share] tắt khi tỉ lệ đã được vẽ riêng.
String spamDetail(AppLocalizations l, CommunityNumber n, {bool share = true}) {
  final days = DateTime.now().difference(n.capNhat).inDays;
  final same = n.cungNhan;
  return [
    if (share && same != null && same < n.soNguoiBao)
      l.communityShare(same, n.soNguoiBao, kindLabel(l, n.nhan)),
    n.laSpam ? l.communityStrong : l.communityWeak,
    days < 1 ? l.communityToday : l.communityDaysAgo(days),
    if (days > oldReportDays) l.communityOld,
  ].join('\n');
}

String kindLabel(AppLocalizations l, String kind) => switch (kind) {
  'quang_cao' => l.reportAds,
  'lua_dao' => l.reportScam,
  'doi_no' => l.reportDebt,
  'ngan_hang' => l.kindBank,
  'chung_khoan' => l.kindSecurities,
  'bao_hiem' => l.kindInsurance,
  'bat_dong_san' => l.kindRealEstate,
  'benh_vien' => l.kindHospital,
  'giao_hang' => l.kindDelivery,
  'truong_hoc' => l.kindSchool,
  'nha_mang' => l.kindCarrier,
  'tuyen_dung' => l.kindRecruit,
  'cua_hang' => l.kindShop,
  loaiKhac => l.kindOther,
  _ => l.reportOther,
};

/// Dòng chính của một số: tên đã đặt, không có thì loại, không có nữa thì số.
String callerTitle(AppLocalizations l, Caller? c, String number) => switch (c) {
  Caller(:final ten) when ten.isNotEmpty => ten,
  Caller(:final loai?) when loai != loaiKhac => kindLabel(l, loai),
  _ => formatPhone(number),
};

/// Phần còn lại sau [callerTitle].
String callerSubtitle(AppLocalizations l, Caller c) => [
  if (callerTitle(l, c, c.so) != formatPhone(c.so)) formatPhone(c.so),
  if (c.ten.isNotEmpty || c.loai == loaiKhac)
    if (c.loai case final loai?) kindLabel(l, loai),
].join(' · ');

Future<void> openReport(
  BuildContext context,
  AppState state, {
  ProStore? store,
  String? number,
  bool fromLog = false,
  bool fromLookup = false,
}) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (_) => ReportScreen(
      state: state,
      store: store,
      number: number,
      fromLog: fromLog,
      fromLookup: fromLookup,
    ),
  ),
);

/// Hỏi đăng nhập nếu cần, gửi, rồi báo kết quả. Trả true nếu đã gửi.
/// [onBusy] chỉ được gọi khi màn hình còn mở. [notSent] hiện khi người dùng bỏ
/// đăng nhập.
Future<bool> sendReport(
  BuildContext context,
  AppState state,
  String number, {
  required String nguon,
  required String notSent,
  required ValueChanged<bool> onBusy,
  String nhan = CommunityNumber.nhanMacDinh,
  bool phanBien = false,
  String chiTiet = '',
}) async {
  if (state.email == null) {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AccountScreen(state: state)),
    );
    if (!context.mounted) return false;
    if (ok != true) {
      context.toast(notSent);
      return false;
    }
  }
  final consent = await ensureConsent(context, state);
  if (!context.mounted) return false;
  if (consent == null) {
    context.toast(notSent);
    return false;
  }
  onBusy(true);
  final r = consent.ok
      ? await state.report(
          number,
          nguon: nguon,
          nhan: nhan,
          phanBien: phanBien,
          chiTiet: chiTiet,
        )
      : consent;
  if (!context.mounted) return false;
  onBusy(false);
  final l = context.l;
  if (r.error == ReportError.chuaXacMinh) {
    await _askVerify(context, state);
    return false;
  }
  context.toast(switch (r.error) {
    null => l.reportSent,
    ReportError.chuaDangNhap => l.reportNeedSignIn,
    ReportError.quaHanMuc => l.reportTooMany,
    ReportError.mang => l.reportNetwork,
    ReportError.khongHopLe || ReportError.chuaXacMinh => l.errorGeneric,
  });
  return r.ok;
}

Future<void> _askVerify(BuildContext context, AppState state) async {
  final l = context.l;
  final resend = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l.verifyTitle),
      content: Text(l.verifyBody(state.email ?? '')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(l.verifyResend),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(l.close),
        ),
      ],
    ),
  );
  if (resend != true) return;
  String message;
  try {
    await state.auth?.sendVerification();
    message = l.verifySent;
  } on AuthException catch (e) {
    message = authMessage(l, e.error);
  }
  if (context.mounted) context.toast(message);
}

/// Đặt tên cho một số, chọn loại, và nếu muốn thì báo loại đó cho cộng đồng.
/// Mở từ nhật ký thì số điền sẵn và gửi kèm dấu "có cuộc gọi thật"; mở từ Cài
/// đặt thì người dùng tự nhập, và báo kiểu đó nhẹ hơn bốn lần khi chấm điểm vì
/// dễ bị lạm dụng.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.state,
    this.store,
    this.number,
    this.fromLog = false,
    this.fromLookup = false,
  });

  final AppState state;
  final ProStore? store;
  final String? number;
  final bool fromLog;

  /// Mở từ kết quả tra cứu chính số này: nút tra cứu chỉ cần quay lại.
  final bool fromLookup;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late final _number = TextEditingController(text: widget.number ?? '');
  final _name = TextEditingController();
  final _detail = TextEditingController();
  late final Future<(CommunityNumber?, CommunityKind?)>? _community =
      widget.number == null ? null : _lookup(widget.number!);
  String? _kind;
  bool _sending = false;

  Future<(CommunityNumber?, CommunityKind?)> _lookup(String n) async => (
    await widget.state.db.community(n),
    await widget.state.db.communityKind(n),
  );

  @override
  void initState() {
    super.initState();
    _fill();
  }

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    _detail.dispose();
    super.dispose();
  }

  /// Số đã ghi từ trước thì điền lại, để lưu lần nữa không làm mất tên cũ.
  void _fill() {
    final c = widget.state.callerOf(_number.text);
    if (c == null) return;
    _name.text = c.ten;
    _kind = c.loai;
  }

  /// Lưu trên máy. Trả null nếu số không hợp lệ.
  Future<({Caller caller, bool canNotify})?> _save() async {
    final so = normalizePhone(_number.text);
    if (so.length < 3 || so.length > 15) {
      context.toast(context.l.reportBadNumber);
      return null;
    }
    final c = Caller(so: so, ten: _name.text, loai: _kind);
    return (caller: c, canNotify: await widget.state.saveCaller(c));
  }

  Future<void> _saveLocal() async {
    final r = await _save();
    if (r == null || !mounted) return;
    final l = context.l;
    context.toast(
      r.caller.isEmpty
          ? l.reportRemoved
          : r.caller.ten.isEmpty && r.caller.loai == loaiKhac
          ? l.reportSavedNoName
          : r.canNotify
          ? l.reportSavedLocal
          : widget.state.hasCallLog
          ? l.reportSavedNoNotif
          : l.iosReportSavedOff,
    );
    Navigator.pop(context);
  }

  Future<void> _send() async {
    final kind = _kind;
    // Lưu trước: gửi hỏng hay chưa đăng nhập thì lần sau vẫn nhận ra số này.
    final saved = await _save();
    if (kind == null || saved == null || !mounted) return;
    final ok = await sendReport(
      context,
      widget.state,
      saved.caller.so,
      nguon: widget.fromLog ? ReportClient.tuCuocGoi : ReportClient.nhapTay,
      nhan: kind,
      chiTiet: _detail.text,
      notSent: context.l.reportNotSent,
      onBusy: (b) => setState(() => _sending = b),
    );
    if (ok && mounted) Navigator.pop(context);
  }

  /// Xem số này là ai trước khi đặt tên hoặc báo.
  void _lookUp() {
    if (widget.fromLookup) return Navigator.pop(context);
    final so = normalizePhone(_number.text);
    if (so.length < 3 || so.length > 15) {
      return context.toast(context.l.reportBadNumber);
    }
    openLookup(
      context,
      widget.state,
      store: widget.store,
      number: so,
      fromReport: widget.number != null,
    );
  }

  Widget _chips(List<String> kinds) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final k in kinds)
        ChoiceChip(
          label: Text(kindLabel(context.l, k)),
          selected: _kind == k,
          onSelected: (on) => setState(() => _kind = on ? k : null),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final small = Theme.of(context).textTheme.bodySmall;
    final on = widget.state.communityOn;
    return AppPage(
      title: on ? l.reportTitle : l.reportTitleLocal,
      body: ListView(
        padding: pagePadding(context),
        children: [
          if (widget.number case final number?)
            Semantics(
              header: true,
              child: Text(
                formatPhone(number),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            )
          else
            TextField(
              controller: _number,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: l.reportNumber),
              onChanged: (_) => setState(_fill),
            ),
          FutureBuilder(
            future: _community,
            builder: (_, s) {
              final text = switch (s.data) {
                (final CommunityNumber n, _) =>
                  '${spamTitle(l, n)}\n${spamDetail(l, n)}',
                (_, final CommunityKind k) => l.communityKind(
                  k.soNguoiBao,
                  kindLabel(l, k.loai),
                ),
                _ => null,
              };
              return text == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(text, style: small),
                          if (s.data?.$1 != null)
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: () => openComplaint(
                                context,
                                widget.state,
                                widget.number!,
                              ),
                              child: Text(l.complaint),
                            ),
                        ],
                      ),
                    );
            },
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _lookUp,
            icon: const Icon(Icons.search),
            label: Text(l.lookupThis),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            maxLength: Caller.maxName,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l.reportName,
              counterText: '',
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l.reportNameNote, style: small),
          ),
          if (on) ...[SectionTitle(l.reportSpamKind), _chips(spamKinds)],
          SectionTitle(l.reportCallerKind),
          _chips(callerKinds),
          if (on && _kind != null) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _detail,
              maxLength: ReportClient.chiTietToiDa,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.reportDetail),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.reportDetailNote, style: small),
            ),
          ],
          const SizedBox(height: 24),
          if (!on)
            FilledButton(onPressed: _saveLocal, child: Text(l.reportSaveLocal))
          else ...[
            ButtonPair(
              secondary: OutlinedButton(
                onPressed: _sending ? null : _saveLocal,
                child: Text(l.reportSaveLocal),
              ),
              primary: FilledButton(
                onPressed: _sending || _kind == null ? null : _send,
                child: _sending
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l.reportSend),
              ),
            ),
            const SizedBox(height: 16),
            Text(l.reportNote, style: small),
          ],
        ],
      ),
    );
  }
}
