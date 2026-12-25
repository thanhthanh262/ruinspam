import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../models/phone.dart';
import '../services/report.dart';
import 'common.dart';
import 'guides.dart';
import 'report_screen.dart';
import 'theme.dart';

/// Nơi chủ số gửi giấy tờ chứng minh, hiện công khai trong app.
const contactEmail = 'luclethanh38@gmail.com';

enum _Reason { notSpam, owner, newOwner }

String _reasonLabel(AppLocalizations l, _Reason r) => switch (r) {
  _Reason.notSpam => l.complaintNotSpam,
  _Reason.owner => l.complaintOwner,
  _Reason.newOwner => l.complaintNewOwner,
};

Future<void> openComplaint(
  BuildContext context,
  AppState state,
  String number,
) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (_) => ComplaintScreen(state: state, number: number),
  ),
);

/// Khiếu nại một số bị báo sai. Gửi đi là một báo cáo phản biện, trừ điểm của
/// số đó khi chấm (functions/scoring.py). Nó thay báo cáo trước đây của cùng
/// tài khoản cho số này: mỗi người chỉ có một phiếu.
class ComplaintScreen extends StatefulWidget {
  const ComplaintScreen({super.key, required this.state, required this.number});
  final AppState state;
  final String number;

  @override
  State<ComplaintScreen> createState() => _ComplaintScreenState();
}

class _ComplaintScreenState extends State<ComplaintScreen> {
  final _detail = TextEditingController();
  _Reason? _reason;
  bool _sending = false;
  bool _sent = false;

  late final String _so = normalizePhone(widget.number);

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  /// Chủ số gửi bằng chứng qua email, nơi có người trả lời đúng hạn. Phiếu
  /// trong app chỉ trừ điểm, không ai đọc để trả lời họ.
  bool get _byEmail => _reason != null && _reason != _Reason.notSpam;

  /// Chỉ người từng nhận cuộc gọi mới được tính nặng.
  String get _nguon =>
      widget.state.recent.any((e) => normalizePhone(e.number ?? '') == _so) ||
          widget.state.log.any((e) => normalizePhone(e.number) == _so)
      ? ReportClient.tuCuocGoi
      : ReportClient.nhapTay;

  Future<void> _send() async {
    final l = context.l;
    final ghiChu = _detail.text.trim();
    final ly = _reasonLabel(l, _reason!);
    final ok = await sendReport(
      context,
      widget.state,
      _so,
      nguon: _nguon,
      phanBien: true,
      chiTiet: ghiChu.isEmpty ? ly : '$ly: $ghiChu',
      notSent: l.complaintNotSent,
      onBusy: (b) => setState(() => _sending = b),
    );
    if (ok && mounted) setState(() => _sent = true);
  }

  /// Mở app email với thư soạn sẵn. Không có app email thì vẫn cho người dùng
  /// thấy địa chỉ để tự gửi.
  Future<void> _email() async {
    final l = context.l;
    final uri = Uri(
      scheme: 'mailto',
      path: contactEmail,
      query:
          'subject=${Uri.encodeComponent(l.complaintMailSubject(_so))}'
          '&body=${Uri.encodeComponent(l.complaintMailBody)}',
    );
    final ok = await widget.state.native.openUrl('$uri');
    if (!ok && mounted) context.toast(l.complaintNoMailApp(contactEmail));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final small = Theme.of(context).textTheme.bodySmall;
    return AppPage(
      title: l.complaintTitle,
      body: ListView(
        padding: pagePadding(context),
        children: [
          Semantics(
            header: true,
            child: Text(
              formatPhone(_so),
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
          ),
          if (_sent) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const IconBadge(Icons.check_circle_outline),
                title: Text(l.complaintSent),
                subtitle: Text(l.complaintSentBody),
              ),
            ),
          ] else ...[
            SectionTitle(l.complaintWhy),
            RadioGroup<_Reason>(
              groupValue: _reason,
              onChanged: (r) => setState(() => _reason = r),
              child: TileGroup([
                for (final r in _Reason.values)
                  RadioListTile(value: r, title: Text(_reasonLabel(l, r))),
              ]),
            ),
            if (_byEmail) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: _email, child: Text(l.complaintMail)),
              const SizedBox(height: 16),
              Text(l.complaintMailNote, style: small),
            ] else ...[
              const SizedBox(height: 16),
              TextField(
                controller: _detail,
                maxLength: ReportClient.chiTietToiDa,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: l.complaintDetail),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _sending || _reason == null ? null : _send,
                child: Text(l.complaintSend),
              ),
              const SizedBox(height: 16),
              Text(l.complaintNote, style: small),
            ],
          ],
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: IconBadge(validComplaint.icon),
              title: Text(validComplaint.title),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openGuide(context, validComplaint),
            ),
          ),
          if (!_byEmail) ...[
            SectionTitle(l.complaintOwnerTitle),
            Card(
              child: ListTile(
                leading: const IconBadge(Icons.mail_outline),
                title: Text(l.complaintMail),
                subtitle: Text(l.complaintMailNote),
                onTap: _email,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
