import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n/app_localizations.dart';
import '../models/phone.dart';
import '../services/report.dart';
import 'common.dart';
import 'theme.dart';

/// Báo một số là spam. Mở từ nhật ký thì số điền sẵn và gửi kèm dấu "có cuộc
/// gọi thật"; mở từ Cài đặt thì người dùng tự nhập, và báo kiểu đó nhẹ hơn
/// bốn lần khi chấm điểm vì dễ bị lạm dụng.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.state,
    this.number,
    this.fromLog = false,
  });

  final AppState state;
  final String? number;
  final bool fromLog;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _nhans = ['quang_cao', 'lua_dao', 'doi_no', 'khac'];

  late final _number = TextEditingController(text: widget.number ?? '');
  String _nhan = 'quang_cao';
  bool _sending = false;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  String _label(AppLocalizations l, String n) => switch (n) {
    'quang_cao' => l.reportAds,
    'lua_dao' => l.reportScam,
    'doi_no' => l.reportDebt,
    _ => l.reportOther,
  };

  Future<void> _send() async {
    final so = normalizePhone(_number.text);
    if (so.length < 3) {
      context.toast(context.l.reportBadNumber);
      return;
    }
    setState(() => _sending = true);
    final r = await widget.state.report(
      so,
      nguon: widget.fromLog ? ReportClient.tuCuocGoi : ReportClient.nhapTay,
      nhan: _nhan,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    final l = context.l;
    context.toast(switch (r.error) {
      null => l.reportSent,
      ReportError.chuaDangNhap => l.reportNeedSignIn,
      ReportError.quaHanMuc => l.reportTooMany,
      ReportError.mang => l.reportNetwork,
      ReportError.khongHopLe => l.errorGeneric,
    });
    if (r.ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      title: l.reportTitle,
      body: ListView(
        padding: pagePadding(context),
        children: [
          TextField(
            controller: _number,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: l.reportNumber),
          ),
          SectionTitle(l.reportKind),
          TileGroup([
            for (final n in _nhans)
              ListTile(
                title: Text(_label(l, n)),
                trailing: _nhan == n ? const Icon(Icons.check) : null,
                onTap: () => setState(() => _nhan = n),
              ),
          ]),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: _sending
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l.reportSend),
          ),
          const SizedBox(height: 24),
          Text(l.reportNote, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
