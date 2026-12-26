import 'package:flutter_test/flutter_test.dart';
import 'package:ruinspam/models/phone.dart';
import 'package:ruinspam/models/rule.dart';

Rule rule(String p, int x, {int? id}) =>
    Rule(id: id, prefix: p, soChuSoX: x, ngayTao: DateTime(2026));

void main() {
  group('normalizePhone', () {
    const cases = {
      '0868123456': '0868123456',
      '+84868123456': '0868123456',
      '84868123456': '0868123456',
      '0084868123456': '0868123456',
      '086 812 3456': '0868123456',
      '086.812.3456': '0868123456',
      '086-812-3456': '0868123456',
      '(086) 812 3456': '0868123456',
      '+84 868 123 456': '0868123456',
      '+84-868-123-456': '0868123456',
      ' 0868123456 ': '0868123456',
      'tel:+84868123456': '0868123456',
      '+842438123456': '02438123456',
      '842438123456': '02438123456',
      '024 3812 3456': '02438123456',
      '19001234': '19001234',
      '1800 1091': '18001091',
      '+12025550123': '+12025550123',
      '+224 620 000 000': '+224620000000',
      '84868': '84868',
      '+84': '0',
      '': '',
      'abc': '',
    };
    for (final e in cases.entries) {
      test('"${e.key}"', () => expect(normalizePhone(e.key), e.value));
    }
  });

  test('toE164', () {
    expect(toE164('0868 123 456'), '+84868123456');
    expect(toE164('+84868123456'), '+84868123456');
    expect(toE164('+12025550123'), '+12025550123');
    expect(toE164('19001234'), '19001234');
  });

  test('nhà mạng và số hợp lệ', () {
    expect(carrierOf('0868123456'), 'Viettel');
    expect(carrierOf('+84912345678'), 'VinaPhone');
    expect(carrierOf('0707'), 'MobiFone');
    expect(carrierOf('0512345678'), isNull);
    for (final ok in [
      '0868123456',
      '+84912345678',
      '02438123456',
      '19001234',
      '1900123456',
    ]) {
      expect(isValidVnNumber(ok), isTrue, reason: ok);
    }
    for (final bad in [
      '086812345',
      '08681234567',
      '0512345678',
      '0243812345',
      '+12025550123',
      '',
    ]) {
      expect(isValidVnNumber(bad), isFalse, reason: bad);
    }
  });

  test('formatPhone', () {
    expect(formatPhone('0868123456'), '0868 123 456');
    expect(formatPhone('0868xxxxxx'), '0868 xxx xxx');
    expect(formatPhone('02438123456'), '0243 812 3456');
    expect(formatPhone('0708'), '0708');
    expect(formatPhone('07*'), '07*');
    expect(formatPhone('+224*'), '+224*');
  });

  test('extractPhone từ văn bản và vCard', () {
    expect(extractPhone('Gọi cho tôi: 086 812 3456 nhé'), '0868123456');
    expect(
      extractPhone(
        'BEGIN:VCARD\r\nVERSION:2.1\r\nN:Nguyen;20261220;;;\r\n'
        'TEL;CELL:+84 868 123 456\r\nEND:VCARD\r\n',
      ),
      '0868123456',
    );
    expect(
      extractPhone(
        'BEGIN:VCARD\nitem1.TEL;TYPE=CELL:tel:0912-345-678\nEND:VCARD',
      ),
      '0912345678',
    );
    expect(extractPhone('không có số'), isNull);
  });

  group('Rule', () {
    test('mẫu, dải và số lượng', () {
      final r = rule('0868', 6);
      expect(r.pattern, '0868xxxxxx');
      expect((r.rangeStart, r.rangeEnd), ('0868000000', '0868999999'));
      expect(r.coverage, 1000000);
      expect(rule('024', Rule.anyLength).pattern, '024*');
      expect(rule('024', Rule.anyLength).coverage, isNull);
    });

    test('matches xét đúng độ dài', () {
      expect(rule('0868', 6).matches('+84 868 123 456'), isTrue);
      expect(rule('0868', 6).matches('08681234567'), isFalse);
      expect(rule('0868', Rule.anyLength).matches('08681234567'), isTrue);
    });

    test('toMap/fromMap giữ nguyên dữ liệu', () {
      final r = Rule(
        id: 3,
        prefix: '09',
        soChuSoX: 8,
        chanGoi: false,
        chanSMS: true, //
        batTat: false,
        nguon: 'preset:a',
        ngayTao: DateTime(2026, 12, 21),
      );
      expect(Rule.fromMap(r.toMap()).toMap(), r.toMap());
      expect(r.withoutId().id, isNull);
    });
  });

  test('checkRule', () {
    RuleProblem? check(String p, int x, [List<Rule> have = const []]) =>
        checkRule(rule(p, x), have);
    expect(check('0868', 6), isNull);
    expect(check('070', Rule.anyLength), isNull);
    expect(check('07', Rule.anyLength), RuleProblem.tooBroad);
    expect(check('+84', Rule.anyLength), RuleProblem.tooBroad);
    expect(check('+224', Rule.anyLength), isNull);
    expect(check('024', 8), isNull);
    expect(check('1900', 4), isNull);
    expect(check('', 6), RuleProblem.empty);
    expect(check('+', 6), RuleProblem.empty);
    expect(check('0', Rule.anyLength), RuleProblem.tooBroad);
    expect(check('0868', 5), RuleProblem.tooShort);
    expect(check('0868', 7), RuleProblem.tooLong);
    expect(check('08681234567', Rule.anyLength), RuleProblem.tooLong);
    expect(check('0512', 6), RuleProblem.unknownPrefix);
    expect(check('0868', 6, [rule('0868', 6, id: 1)]), RuleProblem.duplicate);
    expect(check('0868', 6, [rule('086', 7, id: 1)]), RuleProblem.duplicate);
    expect(
      check('0868', 6, [rule('08', Rule.anyLength, id: 1)]),
      RuleProblem.duplicate,
    );
    expect(check('086', 7, [rule('0868', 6, id: 1)]), isNull);
    final self = rule('0868', 6, id: 1);
    expect(checkRule(self, [self]), isNull);
  });
}
