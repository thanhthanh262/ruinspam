import 'package:flutter_test/flutter_test.dart';
import 'package:ruinspam/models/call_plan.dart';
import 'package:ruinspam/models/rule.dart';

Rule rule(String prefix, [int x = Rule.anyLength]) =>
    Rule(prefix: prefix, soChuSoX: x, ngayTao: DateTime(2026));

int count(CallPlan p) => [
  for (final b in p.blocks)
    for (final (a, z) in b) z - a + 1,
].fold(0, (a, b) => a + b);

void main() {
  test('Quy tắc thành dải số có mã nước', () {
    expect(CallPlan.of([rule('0868', 6)], const []).blocks, [
      [(84868000000, 84868999999)],
    ]);
    // Mọi độ dài: tự lấy độ dài thật của số di động.
    expect(CallPlan.of([rule('0868')], const []).blocks, [
      [(84868000000, 84868999999)],
    ]);
    expect(CallPlan.of([rule('+22412', 2)], const []).blocks, [
      [(2241200, 2241299)],
    ]);
  });

  test('1900 có số 8 tới 10 chữ số', () {
    expect(CallPlan.of([rule('190012')], const []).blocks, [
      [
        (8419001200, 8419001299),
        (84190012000, 84190012999),
        (841900120000, 841900129999),
      ],
    ]);
  });

  test('Bỏ quy tắc quá rộng, nói rõ quy tắc nào', () {
    final p = CallPlan.of([
      rule('024'),
      rule('0247', 7),
      rule('086', 7),
      rule('+224'),
      rule('0868', 6),
    ], const []);
    expect(p.gaps, {
      '024*': RuleGap.tooWide,
      '0247xxxxxxx': RuleGap.tooWide,
      '086xxxxxxx': RuleGap.tooWide,
      '+224*': RuleGap.tooWide,
    });
    expect(count(p), 1000000);
  });

  test('Hết chỗ thì giữ quy tắc hẹp, không chặn nửa quy tắc', () {
    final p = CallPlan.of(
      [rule('0868', 6), rule('08991', 5), rule('0979', 6)],
      const [],
      extensions: 1,
      capacity: 1500000,
    );
    expect(p.gaps, {'0979xxxxxx': RuleGap.noRoom});
    expect(count(p), 1100000);
  });

  test('Gộp dải chồng nhau và chia đều cho các extension', () {
    final p = CallPlan.of(
      [rule('09111', 5), rule('091112', 4), rule('09112', 5)],
      const [],
      extensions: 3,
      capacity: 150000,
    );
    expect(p.gaps, isEmpty);
    expect(p.blocks, [
      [(84911100000, 84911249999)],
      [(84911250000, 84911299999)],
    ]);
  });

  test('Số được phép bị khoét khỏi dải, kể cả ở hai đầu', () {
    final p = CallPlan.of(
      [rule('091111111', 1)],
      const ['0911111110', '0911111115', '0911111116', '0911111119', '113'],
    );
    expect(p.blocks, [
      [(84911111111, 84911111114), (84911111117, 84911111118)],
    ]);
  });

  test('Số chặn riêng thắng danh sách được phép', () {
    final one = Rule(
      prefix: '02439449626',
      soChuSoX: 0,
      nguon: Rule.single,
      ngayTao: DateTime(2026),
    );
    final plan = CallPlan.of([one], const ['02439449626']);
    expect(plan.blocks, [
      [(842439449626, 842439449626)],
    ]);
    expect(plan.gaps, isEmpty);
  });

  test('Không có quy tắc thì không cần extension nào', () {
    expect(CallPlan.of(const [], const ['0911111111']).blocks, isEmpty);
  });

  test('File cho extension: tăng dần, tên nằm trên một dòng', () {
    expect(encodeBlocks([(1, 3), (5, 5)]), '1\t3\n5\t5\n');
    expect(
      encodeNames({'0911111111': 'Anh\tTư\nshipper', '024111': 'A', '09': ' '}),
      '8424111\t=\tA\n84911111111\t=\tAnh Tư shipper\n',
    );
  });
}
