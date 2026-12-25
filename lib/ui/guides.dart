import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'theme.dart';

/// Bài viết có sẵn trong app để đọc được khi mất mạng.
class Guide {
  const Guide({
    required this.icon,
    required this.title,
    required this.intro,
    required this.sections,
  });
  final IconData icon;
  final String title;
  final String intro;
  final List<(String, List<String>)> sections;
}

/// Mục này liệt kê điều cần cảnh giác, các mục khác là việc nên làm.
const _dauHieu = 'Dấu hiệu';

const _baoCao =
    'Gọi 156 để phản ánh cuộc gọi rác hoặc nghi lừa đảo, rồi báo số trong app.';

const guides = [
  Guide(
    icon: Icons.local_police_outlined,
    title: 'Giả danh công an, toà án',
    intro:
        'Người gọi nói bạn liên quan tới một vụ án rồi bắt chuyển tiền hoặc '
        'cài app. Cơ quan công an không điều tra và không thu tiền qua điện '
        'thoại.',
    sections: [
      (
        _dauHieu,
        [
          'Doạ bắt, doạ khoá tài khoản nếu không làm ngay.',
          'Bắt giữ bí mật, không cho kể với người nhà.',
          'Đòi gọi video, gửi ảnh căn cước, cài app lạ.',
          'Đòi chuyển tiền vào "tài khoản tạm giữ" để xác minh.',
        ],
      ),
      (
        'Làm gì',
        [
          'Cúp máy. Không cần giải thích.',
          'Kể ngay cho một người thân.',
          'Muốn kiểm tra thì tới công an phường, xã nơi bạn ở.',
          _baoCao,
        ],
      ),
    ],
  ),
  Guide(
    icon: Icons.account_balance_outlined,
    title: 'Giả danh ngân hàng',
    intro:
        'Người gọi báo tài khoản có giao dịch lạ hoặc sắp bị khoá để lấy mã '
        'OTP. Nhân viên ngân hàng không hỏi OTP, mật khẩu hay mã PIN.',
    sections: [
      (
        _dauHieu,
        [
          'Hỏi mã OTP, mật khẩu, số thẻ hoặc mã sau thẻ.',
          'Gửi link để "xác thực" hay "nâng hạn mức".',
          'Giục làm ngay trong vài phút.',
          'Số hiển thị giống tổng đài thật. Số này có thể bị làm giả.',
        ],
      ),
      (
        'Làm gì',
        [
          'Cúp máy, không bấm link.',
          'Tự gọi lại số in trên thẻ hoặc trong app ngân hàng.',
          'Đã đọc OTP thì khoá thẻ, khoá tài khoản ngay trong app.',
          _baoCao,
        ],
      ),
    ],
  ),
  Guide(
    icon: Icons.local_shipping_outlined,
    title: 'Giả danh shipper',
    intro:
        'Người gọi nói đã giao hàng và xin chuyển khoản, sau đó báo nhầm tài '
        'khoản để dụ bạn bấm link huỷ.',
    sections: [
      (
        _dauHieu,
        [
          'Bạn không nhớ có đơn hàng nào.',
          'Xin chuyển khoản khi bạn chưa cầm hàng.',
          'Báo chuyển nhầm nên bạn "bị đăng ký hội viên", phải huỷ qua link.',
        ],
      ),
      (
        'Làm gì',
        [
          'Mở app mua hàng để xem đơn và số tiền.',
          'Chỉ trả tiền khi đã nhận hàng.',
          'Không bấm link huỷ và không gọi số "chăm sóc khách hàng" họ gửi.',
          _baoCao,
        ],
      ),
    ],
  ),
  Guide(
    icon: Icons.gpp_maybe_outlined,
    title: 'Đã lỡ lộ thông tin hoặc chuyển tiền',
    intro: 'Làm càng sớm càng tốt, theo đúng thứ tự dưới đây.',
    sections: [
      (
        'Làm gì',
        [
          'Gọi ngân hàng qua số trên thẻ, xin khoá tài khoản và báo giao dịch '
              'lừa đảo.',
          'Đổi mật khẩu ngân hàng, email và Zalo trên một máy khác.',
          'Đã cài app lạ thì tắt mạng trên máy đó, đừng mở app ngân hàng.',
          'Lưu lại số gọi, tin nhắn, biên lai chuyển tiền.',
          'Mang bằng chứng tới công an phường, xã để trình báo.',
          'Báo người thân để họ không bị mượn tiền dưới tên bạn.',
        ],
      ),
      (
        'Coi chừng bị lừa lần hai',
        ['Ai hứa lấy lại tiền rồi thu phí trước đều là lừa đảo.'],
      ),
    ],
  ),
  Guide(
    icon: Icons.phone_missed_outlined,
    title: 'Nhá máy hoặc gọi mà im lặng',
    intro:
        'Có thể là máy gọi tự động dò xem số nào còn dùng, hoặc dụ bạn gọi '
        'lại một số tính cước cao. Cũng có khi chỉ là sóng kém.',
    sections: [
      (
        'Làm gì',
        [
          'Không gọi lại số lạ, nhất là số nước ngoài bắt đầu bằng dấu +.',
          'Người cần gặp bạn thật sẽ gọi lại hoặc nhắn tin.',
          'Nghe máy mà im lặng thì cúp, không cần nói gì.',
          'Bị gọi nhiều lần thì chặn số hoặc chặn cả đầu số.',
        ],
      ),
    ],
  ),
];

/// Phải khớp functions/scoring.py. Đổi ngưỡng ở đó thì sửa ở đây.
const howItWorks = Guide(
  icon: Icons.info_outline,
  title: 'RuinSpam tính số bị báo thế nào',
  intro:
      'Kết quả là thông tin tham khảo từ người dùng và từ nguồn công khai, '
      'không phải kết luận về chủ số.',
  sections: [
    (
      'Khi nào một số bị gắn cảnh báo',
      [
        'Có ít nhất 3 tài khoản khác nhau báo số đó, và quá nửa nói là lừa '
            'đảo.',
        'Số chỉ bị báo quảng cáo, đòi nợ hay làm phiền thì không hiện cho '
            'người khác.',
        'Báo từ cuộc gọi thật nặng hơn báo bằng cách nhập tay.',
        'Báo cáo cũ nhẹ dần, sau 90 ngày chỉ còn một nửa.',
        'Người khác báo "không phải spam" thì điểm giảm.',
        'Chỉ người đã đăng nhập và xác minh email mới tải được các số này.',
      ],
    ),
    (
      'App làm gì với số đó',
      [
        'Chỉ cảnh báo. App không tự chặn số nào vì người khác báo.',
        'Tên tổ chức đã có nguồn luôn đứng trước số lượt báo.',
        'Số chưa có thông tin không có nghĩa là an toàn.',
      ],
    ),
    (
      'Riêng tư',
      [
        'Tra số chạy ngay trên máy, số bạn nhập không gửi đi đâu.',
        'App không biết chủ số là ai.',
      ],
    ),
  ],
);

/// Phải khớp functions/scoring.py và cách duyệt trong docs/COMMUNITY_REPORTS.md.
const validComplaint = Guide(
  icon: Icons.fact_check_outlined,
  title: 'Thế nào là khiếu nại hợp lệ',
  intro:
      'Khiếu nại dùng khi một số bị báo sai. Cách làm khác nhau tuỳ bạn là '
      'người nghe máy hay là chủ số.',
  sections: [
    (
      'Bạn từng nghe máy từ số này',
      [
        'Chọn "Tôi đã nghe máy, không phải cuộc gọi rác".',
        'Gửi từ máy đã nhận cuộc gọi, khi cuộc gọi còn trong lịch sử. Khiếu '
            'nại như vậy được tính nặng nhất.',
        'Ghi ngắn gọn ai gọi và gọi về việc gì. Ví dụ: "Shipper gọi giao '
            'hàng, đúng đơn của tôi".',
        'Mỗi tài khoản có một phiếu cho mỗi số. Tài khoản mới tạo dưới 3 ngày '
            'được tính nhẹ hơn.',
      ],
    ),
    (
      'Bạn là chủ số',
      [
        'Chọn "Đây là số của tôi" hoặc "Số này đã đổi chủ", rồi gửi bằng '
            'chứng qua email để được xét bỏ báo cáo cũ.',
        'Chỉ cần một trong các bằng chứng ở mục dưới.',
        'Viết vì sao báo cáo sai và bạn dùng số này từ khi nào.',
        'Tự gõ chữ ĐỒNG Ý trong thư để cho phép chúng tôi dùng ảnh khi xét '
            'khiếu nại.',
      ],
    ),
    (
      'Bằng chứng được nhận',
      [
        'Ảnh chụp màn hình VNeID: mở Ví giấy tờ, chọn Số điện thoại. Ảnh phải '
            'thấy rõ số đang khiếu nại.',
        'Ảnh chụp mục thông tin thuê bao trong app nhà mạng, như My Viettel, '
            'My VNPT, My MobiFone. Ảnh phải thấy số và tên chủ thuê bao.',
        'Hợp đồng thuê bao hoặc hoá đơn cước, đọc rõ số, tên chủ thuê bao và '
            'ngày.',
        'Không thấy số trên VNeID thì hỏi nhà mạng, hoặc dùng bằng chứng khác '
            'ở trên.',
      ],
    ),
    (
      'Che lại trước khi gửi',
      [
        'Che số căn cước, địa chỉ, ngày sinh và các số điện thoại khác của '
            'bạn.',
        'Trên VNeID chỉ chụp màn Số điện thoại. Không gửi ảnh thẻ căn cước '
            'hay mã QR, nếu nhận được chúng tôi sẽ xoá và không dùng.',
        'Không gửi mã OTP, mật khẩu hay thông tin thẻ. Chúng tôi không bao '
            'giờ hỏi những thứ này.',
      ],
    ),
    (
      'Khi nào không được chấp nhận',
      [
        'Nhận là chủ số nhưng không có bằng chứng.',
        'Ảnh hoặc giấy tờ bị mờ, bị sửa, hoặc ghi một số khác.',
        'Nhờ người chưa từng nhận cuộc gọi khiếu nại hộ. Phiếu đó gần như '
            'không đổi được điểm.',
      ],
    ),
    (
      'Sau khi gửi',
      [
        'Điểm được tính lại mỗi ngày một lần. Một khiếu nại có thể chưa đủ để '
            'hết cảnh báo.',
        'Với email, chúng tôi trả lời trong 2 ngày làm việc và có kết quả trong '
            '10 ngày. Cần thêm thời gian thì chúng tôi báo lý do, thêm tối đa '
            '10 ngày.',
        'Ảnh chỉ dùng để xét khiếu nại và được xoá khi có kết quả. Bạn có thể '
            'nhắn rút lại hoặc xoá sớm hơn.',
        'Bằng chứng được duyệt thì mọi báo cáo trước đó bị bỏ. Báo cáo mới sau '
            'đó vẫn được tính.',
        'Số lượt báo lấy từ nguồn công khai khác không đổi khi bạn khiếu nại.',
      ],
    ),
  ],
);

Future<void> openGuide(BuildContext context, Guide guide) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => GuideScreen(guide)),
    );

class GuideScreen extends StatelessWidget {
  const GuideScreen(this.guide, {super.key});
  final Guide guide;

  @override
  Widget build(BuildContext context) => AppPage(
    title: context.l.lookupGuide,
    body: ListView(
      padding: pagePadding(context),
      children: [
        Semantics(
          header: true,
          child: Text(
            guide.title,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        ),
        const SizedBox(height: 12),
        Text(guide.intro),
        for (final (title, lines) in guide.sections) ...[
          SectionTitle(title),
          for (final line in lines)
            title == _dauHieu
                ? NoteRow(
                    Icons.warning_amber,
                    line,
                    color: Theme.of(context).colorScheme.error,
                  )
                : NoteRow(Icons.check_circle_outline, line),
        ],
      ],
    ),
  );
}
