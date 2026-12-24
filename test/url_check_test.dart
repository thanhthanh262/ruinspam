import 'package:flutter_test/flutter_test.dart';
import 'package:ruinspam/services/url_check.dart';

void main() {
  UrlVerdict verdict(String url) => checkUrl(url).verdict;
  bool spoof(String url) =>
      checkUrl(url).signals.any((s) => s.kind == UrlSignalKind.brandSpoof);

  group('tên miền đăng ký', () {
    test('đuôi hai cấp của Việt Nam', () {
      expect(registrableOf('vietcombank.com.vn'), 'vietcombank.com.vn');
      expect(registrableOf('ebank.vietcombank.com.vn'), 'vietcombank.com.vn');
      expect(registrableOf('msb.vn-cvs.top'), 'vn-cvs.top');
      expect(registrableOf('localhost'), isNull);
    });
  });

  group('tên miền thật của ngân hàng', () {
    test('không cảnh báo', () {
      expect(verdict('https://vietcombank.com.vn/dang-nhap'), UrlVerdict.safe);
      expect(verdict('https://ebank.vietcombank.com.vn'), UrlVerdict.safe);
      expect(spoof('https://msb.com.vn'), isFalse);
    });
  });

  group('mạo danh đã ghi nhận ở Việt Nam', () {
    // Các tên miền này lấy từ cảnh báo của Bảo hiểm tiền gửi Việt Nam.
    for (final url in [
      'http://msb.vn-cvs.top/login',
      'http://vietcombank.vn-vm.top',
      'http://msb.vn-iy.life',
      'http://msb.com.vn-ct.xyz',
    ]) {
      test(url, () {
        expect(verdict(url), UrlVerdict.danger);
        expect(spoof(url), isTrue);
        expect(checkUrl(url).spoofedBank, isNotNull);
      });
    }

    test('thương hiệu nằm trong tên miền nhưng không phải của họ', () {
      expect(verdict('https://vcb-online.com'), UrlVerdict.danger);
      expect(verdict('https://vietcombank-ebank.net'), UrlVerdict.danger);
    });

    test('thương hiệu bị thay chữ bằng số', () {
      expect(spoof('https://v1etc0mbank.top'), isTrue);
    });

    test('thương hiệu đặt trên tên miền của bên khác', () {
      expect(spoof('https://vietcombank.shopee.vn'), isTrue);
    });
  });

  group('tìm liên kết trong văn bản chia sẻ', () {
    test('lấy đúng địa chỉ trong tin nhắn', () {
      expect(
        extractUrl(
          'VCB: TK cua quy khach bi khoa, xac minh tai '
          'http://msb.vn-cvs.top/login ngay',
        ),
        'http://msb.vn-cvs.top/login',
      );
    });
    test('bỏ dấu câu cuối câu', () {
      expect(extractUrl('Xem tai https://abc.vn/tin.'), 'https://abc.vn/tin');
    });
    test('không nhầm email trong danh thiếp là liên kết', () {
      expect(extractUrl('TEL:0868123456\nEMAIL:a@vietcombank.com.vn'), isNull);
    });
    test('không có liên kết', () {
      expect(extractUrl('0868 123 456'), isNull);
    });
  });

  group('dấu hiệu khác', () {
    test('địa chỉ IP trần', () {
      expect(verdict('http://103.1.2.3/login'), UrlVerdict.danger);
    });
    test('dấu @ che tên miền thật', () {
      expect(
        verdict('https://vietcombank.com.vn@kurua.top'),
        UrlVerdict.danger,
      );
    });
    test('punycode', () {
      expect(
        checkUrl('https://xn--vitcombank-m7a.com').signals
            .any((s) => s.kind == UrlSignalKind.punycode),
        isTrue,
      );
    });
    test('liên kết rút gọn luôn đáng ngờ', () {
      expect(verdict('https://bit.ly/3abcdef'), UrlVerdict.warn);
    });
    test('đuôi tên miền rủi ro', () {
      expect(verdict('https://khuyenmai.top'), UrlVerdict.warn);
    });
    test('trang bình thường không bị cảnh báo', () {
      expect(verdict('https://vnexpress.net/bong-da'), UrlVerdict.safe);
      expect(verdict('https://github.com/flutter/flutter'), UrlVerdict.safe);
    });
    test('công ty con dùng chung thương hiệu', () {
      expect(verdict('https://viettelpost.com.vn'), UrlVerdict.safe);
      expect(verdict('https://viettelmoney.vn'), UrlVerdict.safe);
      expect(verdict('https://vietabank.com.vn'), UrlVerdict.safe);
    });
    test('không nhầm vib với vibe', () {
      expect(spoof('https://vibe-concert.com'), isFalse);
    });
    test('địa chỉ không đọc được', () {
      expect(verdict('xin chào'), UrlVerdict.warn);
    });
  });
}
