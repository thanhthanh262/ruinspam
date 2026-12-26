import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../models/call_plan.dart';
import '../models/phone.dart';
import '../models/rule.dart';
import '../services/store.dart';
import 'call_setup.dart';
import 'common.dart';
import 'paywall.dart';
import 'theme.dart';

/// Mở màn hình thêm/sửa. [number] là một số đầy đủ (từ chia sẻ hoặc thông báo):
/// thanh trượt khi đó chọn bao nhiêu chữ số cuối được thay bằng X.
Future<void> openRuleEditor(
  BuildContext context,
  AppState state,
  ProStore? store, {
  Rule? rule,
  String? number,
}) async {
  if (rule == null && !state.canAddRule) {
    return openPaywall(context, state, store);
  }
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => RuleEditScreen(
        state: state,
        store: store,
        rule: rule,
        number: number,
      ),
    ),
  );
}

/// Xoá và cho hoàn tác.
Future<void> deleteRule(BuildContext context, AppState state, Rule rule) async {
  final l = context.l;
  final messenger = ScaffoldMessenger.of(context);
  await state.deleteRule(rule);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l.ruleDeleted(formatPhone(rule.pattern))),
        persist: false,
        action: SnackBarAction(
          label: l.undo,
          onPressed: () => state.restoreRule(rule),
        ),
      ),
    );
}

class RuleEditScreen extends StatefulWidget {
  const RuleEditScreen({
    super.key,
    required this.state,
    this.store,
    this.rule,
    this.number,
  });
  final AppState state;
  final ProStore? store;
  final Rule? rule;
  final String? number;

  @override
  State<RuleEditScreen> createState() => _RuleEditScreenState();
}

class _RuleEditScreenState extends State<RuleEditScreen> {
  static const _minX = 1, _maxX = 7;

  late final _text = TextEditingController(
    text: widget.number ?? widget.rule?.prefix ?? '',
  );
  late int _x = _fromNumber
      ? 3
      : (widget.rule?.soChuSoX ?? 6).clamp(_minX, _maxX);
  late bool _any = widget.rule?.soChuSoX == Rule.anyLength;
  late bool _on = widget.rule?.batTat ?? true;
  bool _saving = false;

  bool get _fromNumber => widget.number != null;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Rule get _rule {
    var p = normalizePhone(_text.text);
    if (_fromNumber) p = p.length > _x ? p.substring(0, p.length - _x) : '';
    final base =
        widget.rule ?? Rule(prefix: p, soChuSoX: _x, ngayTao: DateTime.now());
    return base.copyWith(
      prefix: p,
      soChuSoX: _any ? Rule.anyLength : _x,
      batTat: _on,
    );
  }

  /// Tự chọn số chữ số X cho đủ độ dài số Việt Nam.
  void _onText(String _) => setState(() {
    if (_fromNumber) return;
    final p = normalizePhone(_text.text);
    final want = expectedLength(p);
    if (want == null) {
      _any = p.startsWith('+');
      return;
    }
    final x = want - p.length;
    _any = x > _maxX;
    _x = x.clamp(_minX, _maxX);
  });

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await guarded(
      context,
      widget.state,
      widget.store,
      () => widget.state.saveRule(_rule),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final t = Theme.of(context);
    final rule = _rule;
    final problem = checkRule(rule, widget.state.rules);
    final message = switch (problem) {
      null => null,
      RuleProblem.empty => l.problemEmpty,
      RuleProblem.tooBroad => l.problemTooBroad,
      RuleProblem.tooShort => l.problemTooShort,
      RuleProblem.tooLong => l.problemTooLong,
      RuleProblem.unknownPrefix => l.problemUnknown,
      RuleProblem.duplicate => l.problemDuplicate,
    };
    final invalid = problem?.blocking ?? false;
    final gap = invalid ? null : widget.state.gapFor(rule);
    final blocked = invalid || gap == RuleGap.tooWide;
    return AppPage(
      title: widget.rule == null ? l.ruleAdd : l.ruleEdit,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                TextField(
                  controller: _text,
                  autofocus: widget.rule == null && !_fromNumber,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ .\-]')),
                    LengthLimitingTextInputFormatter(24),
                  ],
                  style: t.textTheme.headlineMedium,
                  decoration: InputDecoration(
                    labelText: _fromNumber ? l.numberLabel : l.prefixLabel,
                    hintText: l.prefixHint,
                  ),
                  onChanged: _onText,
                ),
                const SizedBox(height: 16),
                if (!_any) ...[
                  Text(l.xDigits(_x)),
                  Slider(
                    value: _x.toDouble(),
                    min: _minX.toDouble(),
                    max: _maxX.toDouble(),
                    divisions: _maxX - _minX,
                    label: '$_x',
                    semanticFormatterCallback: (v) => l.xDigits(v.round()),
                    onChanged: (v) => setState(() => _x = v.round()),
                  ),
                ],
                if (!_fromNumber)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.anyLength),
                    subtitle: Text(l.anyLengthHint),
                    value: _any,
                    onChanged: (v) => setState(() => _any = v),
                  ),
                if (widget.rule != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.ruleOn),
                    value: _on,
                    onChanged: (v) => setState(() => _on = v),
                  ),
                const SizedBox(height: 16),
                // Không lưu được thì chỉ nêu lý do, để bàn phím không che mất.
                if (rule.prefix.isNotEmpty && gap != RuleGap.tooWide)
                  ToneCard(
                    tone: context.colors.brand,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          formatPhone(rule.pattern),
                          style: t.textTheme.headlineMedium!.copyWith(
                            color: context.colors.brand.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _any
                              ? l.previewAny(rule.prefix)
                              : l.previewRange(rule.rangeStart, rule.rangeEnd),
                        ),
                        if (rule.coverage case final n?) Text(l.coverage(n)),
                      ],
                    ),
                  ),
                if (gap != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: NoteRow(Icons.warning_amber, gapText(context, gap)),
                  ),
                if (message != null && _text.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        message,
                        style: TextStyle(
                          color: invalid
                              ? t.colorScheme.error
                              : t.colorScheme.tertiary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          BottomActions([
            FilledButton(
              onPressed: blocked || _saving ? null : _save,
              child: Text(l.save),
            ),
            if (widget.rule case final r?)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: t.colorScheme.error,
                ),
                onPressed: _saving
                    ? null
                    : () {
                        Navigator.pop(context);
                        deleteRule(context, widget.state, r);
                      },
                child: Text(l.ruleDelete),
              ),
          ]),
        ],
      ),
    );
  }
}
