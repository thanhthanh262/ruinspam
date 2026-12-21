import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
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
    final tone = danger
        ? t.colorScheme.error
        : safe
        ? t.colorScheme.primary
        : t.colorScheme.tertiary;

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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconBadge(
                          danger
                              ? Icons.gpp_bad_outlined
                              : safe
                              ? Icons.verified_user_outlined
                              : Icons.gpp_maybe_outlined,
                          size: 48,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            danger
                                ? l.urlDanger
                                : safe
                                ? l.urlSafe
                                : l.urlWarn,
                            style: t.textTheme.titleLarge?.copyWith(
                              color: tone,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      danger
                          ? l.urlDangerBody
                          : safe
                          ? l.urlSafeBody
                          : l.urlWarnBody,
                      style: TextStyle(color: t.colorScheme.onSurfaceVariant),
                    ),
                    if (check.registrable != null) ...[
                      const SizedBox(height: 16),
                      Text(l.urlDomainLabel, style: t.textTheme.labelMedium),
                      const SizedBox(height: 4),
                      SelectableText(
                        check.registrable!,
                        style: t.textTheme.titleMedium?.copyWith(color: tone),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(l.urlFullLabel, style: t.textTheme.labelMedium),
                    const SizedBox(height: 4),
                    SelectableText(
                      check.raw,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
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
              const SizedBox(height: 12),
              Text(l.urlWhy, style: t.textTheme.titleMedium),
              const SizedBox(height: 4),
              for (final s in check.signals)
                if (s.kind != UrlSignalKind.official)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const IconBadge(Icons.warning_amber_outlined),
                    title: Text(_reason(l, s)),
                  ),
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
    final t = Theme.of(context);
    return AppPage(
      title: l.urlCheckTitle,
      body: ListView(
        padding: pagePadding(context),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _text,
                    autocorrect: false,
                    keyboardType: TextInputType.url,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(
                      labelText: l.urlCheckHint,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _check(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _paste,
                          icon: const Icon(Icons.content_paste),
                          label: Text(l.urlPaste),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _check,
                          icon: const Icon(Icons.search),
                          label: Text(l.urlCheckAction),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(l.urlHowTitle, style: t.textTheme.titleMedium),
          const SizedBox(height: 4),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l.urlHowBody,
                style: TextStyle(
                  color: t.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
