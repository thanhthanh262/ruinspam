import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/call_directory.dart';
import '../services/native.dart';
import '../services/url_check.dart';
import 'common.dart';
import 'theme.dart';

/// Màn cảnh báo hiện ra khi người dùng bấm một liên kết và chọn mở bằng app
/// này. Toàn bộ việc chấm điểm chạy trên máy, không có lượt gọi mạng nào.
class UrlWarningScreen extends StatelessWidget {
  const UrlWarningScreen({
    super.key,
    required this.url,
    required this.native,
    required this.onDone,
  });

  final String url;
  final Native native;

  /// Gọi khi người dùng đóng màn này hoặc đã chuyển sang trình duyệt.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final check = checkUrl(url);
    final danger = check.verdict == UrlVerdict.danger;
    final safe = check.verdict == UrlVerdict.safe;
    final c = t.colorScheme;
    final label = t.textTheme.labelLarge!.copyWith(
      color: danger ? c.onErrorContainer : c.onSurfaceVariant,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onDone();
      },
      child: AppPage(
        title: l.urlCheckTitle,
        body: ListView(
          padding: pagePadding(context),
          children: [
            Verdict(
              icon: safe ? 'shield' : 'alert',
              title: danger
                  ? l.urlDanger
                  : safe
                  ? l.urlSafe
                  : l.urlWarn,
              warning: danger,
            ),
            const SizedBox(height: 14),
            Text(
              danger
                  ? l.urlDangerBody
                  : safe
                  ? l.urlSafeBody
                  : l.urlWarnBody,
            ),
            const SizedBox(height: 20),
            Card(
              elevation: 0,
              color: danger ? c.errorContainer : context.colors.field,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    if (check.registrable case final domain?) ...[
                      Text(l.urlDomainLabel, style: label),
                      SelectableText(
                        domain,
                        style: t.textTheme.titleLarge!.copyWith(
                          color: danger ? c.error : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Text(l.urlFullLabel, style: label),
                    SelectableText(check.raw, style: t.textTheme.labelLarge),
                  ],
                ),
              ),
            ),
            if (check.spoofedBank != null) ...[
              const SizedBox(height: 12),
              Card(
                color: t.colorScheme.errorContainer,
                child: ListTile(
                  leading: const IconBadge(Icons.account_balance_outlined),
                  title: Text(l.urlBankNote(check.spoofedBank!)),
                ),
              ),
            ],
            if (check.signals.any((s) => s.kind != UrlSignalKind.official)) ...[
              SectionTitle(l.urlWhy),
              for (final s in check.signals)
                if (s.kind != UrlSignalKind.official)
                  NoteRow(Icons.warning_amber, _reason(l, s), color: c.error),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: safe ? () => _open(context, check.raw) : onDone,
              icon: Icon(safe ? Icons.open_in_browser : Icons.close),
              label: Text(safe ? l.urlOpen : l.urlClose),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: check.raw));
                if (context.mounted) context.toast(l.urlCopied);
              },
              icon: const Icon(Icons.copy_all_outlined),
              label: Text(l.urlCopy),
            ),
            if (!safe) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _open(context, check.raw),
                child: Text(l.urlOpenAnyway),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              l.urlOfflineNote,
              textAlign: TextAlign.center,
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, String url) async {
    final ok = await native.openUrl(url);
    if (!context.mounted) return;
    if (ok) {
      onDone();
    } else {
      context.toast(context.l.urlNoBrowser);
    }
  }

  String _reason(AppLocalizations l, UrlSignal s) => switch (s.kind) {
    UrlSignalKind.malformed => l.sigMalformed,
    UrlSignalKind.official => '',
    UrlSignalKind.brandSpoof => l.sigBrandSpoof(s.detail ?? ''),
    UrlSignalKind.brandInPath => l.sigBrandInPath(s.detail ?? ''),
    UrlSignalKind.punycode => l.sigPunycode,
    UrlSignalKind.userInfo => l.sigUserInfo,
    UrlSignalKind.rawIp => l.sigRawIp,
    UrlSignalKind.riskyTld => l.sigRiskyTld(s.detail ?? ''),
    UrlSignalKind.shortener => l.sigShortener,
    UrlSignalKind.keyword => l.sigKeyword(s.detail ?? ''),
    UrlSignalKind.nonHttps => l.sigNonHttps,
    UrlSignalKind.deepSubdomain => l.sigDeepSubdomain,
  };
}

/// Mở màn cảnh báo cho [url].
Future<void> openUrlWarning(BuildContext context, Native native, String url) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (c) => UrlWarningScreen(
          url: url,
          native: native,
          onDone: () => Navigator.pop(c),
        ),
      ),
    );

/// Dán liên kết vào đây để kiểm tra. Đường vào này luôn dùng được, kể cả khi
/// Android gửi thẳng link cho trình duyệt mặc định mà không hỏi "Mở bằng".
class UrlCheckScreen extends StatefulWidget {
  const UrlCheckScreen({super.key, required this.native});
  final Native native;

  @override
  State<UrlCheckScreen> createState() => _UrlCheckScreenState();
}

class _UrlCheckScreenState extends State<UrlCheckScreen> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _paste();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Lấy sẵn liên kết người dùng vừa sao chép, đỡ phải dán tay.
  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    final url = extractUrl(text) ?? text.trim();
    if (url.isNotEmpty) _text.text = url;
  }

  Future<void> _check() async {
    final url = _text.text.trim();
    if (url.isEmpty) {
      context.toast(context.l.urlEmpty);
      return;
    }
    await openUrlWarning(context, widget.native, url);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return AppPage(
      title: l.urlCheckTitle,
      body: ListView(
        padding: pagePadding(context),
        children: [
          Headline(l.headUrl, l.headUrlHint),
          const SizedBox(height: 20),
          TextField(
            controller: _text,
            autocorrect: false,
            keyboardType: TextInputType.url,
            maxLines: 3,
            minLines: 1,
            decoration: InputDecoration(labelText: l.urlCheckHint),
            onSubmitted: (_) => _check(),
          ),
          const SizedBox(height: 14),
          ButtonPair(
            secondary: OutlinedButton(
              onPressed: _paste,
              child: Text(l.urlPaste),
            ),
            primary: FilledButton(
              onPressed: _check,
              child: Text(l.urlCheckAction),
            ),
          ),
          SectionTitle(l.urlHowTitle),
          Text(widget.native is IosNative ? l.iosUrlHowBody : l.urlHowBody),
          const SizedBox(height: 16),
          Text(l.urlOfflineNote, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
