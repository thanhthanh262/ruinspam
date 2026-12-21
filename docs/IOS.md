# Kiến trúc iOS — đánh giá tính khả thi

Viết ngày 21/12/2026 để thẩm định trước khi quyết định làm iOS. Chưa cài đặt gì.

## Kết luận ngắn

iOS không có thứ tương đương `CallScreeningService`. Có hai cơ chế, và chúng hợp với hai tính năng khác nhau của app:

| Tính năng | Android | iOS |
| --- | --- | --- |
| Chặn theo đầu số do người dùng tự đặt | Chạy tốt | **Hợp rất kém.** Phải liệt kê từng số |
| Cảnh báo số bị cộng đồng báo spam | Đang làm | **Hợp rất tốt.** Đúng mục đích Live Caller ID Lookup |

Nói cách khác, iOS không phải là bản chuyển nguyên trạng của app Android. Tính năng lõi hiện nay là thứ iOS làm dở nhất, còn tính năng đang xây lại là thứ iOS làm tốt nhất.

## Cơ chế 1: Call Directory Extension (iOS 10+)

Extension nạp sẵn một danh sách số hữu hạn vào hệ thống, số phải sắp xếp tăng dần, mỗi số là một `Int64`. Hệ thống tra danh sách đó, app không được gọi lúc có cuộc gọi.

**Vấn đề là mô hình dữ liệu.** Quy tắc hiện tại là tiền tố cộng số chữ số, không phải số cụ thể. Để đưa lên iOS phải liệt kê hết:

| Quy tắc | Số mục phải nạp |
| --- | --- |
| `0868xxxxxx` | 1.000.000 |
| `0877xxxxxx` | 1.000.000 |
| `024*` (mọi độ dài) | Không liệt kê được |

Một quy tắc hẹp còn xoay xở được. Mươi quy tắc là hàng chục triệu mục, và extension bị giới hạn bộ nhớ chặt. ARCHITECTURE.md đã ghi nhận điểm này; phần trên chỉ là phép tính cụ thể.

Cần đo thật, không đoán: ngưỡng số mục mà extension còn nạp nổi trên máy đời thấp. Đây là con số quyết định tính năng chặn theo đầu số có bán được trên iOS hay không.

## Cơ chế 2: Live Caller ID Lookup (iOS 18, Truecaller dùng từ 18.2)

Đây mới là thứ đáng quan tâm. Khi có cuộc gọi đến, [hệ thống gọi tới dịch vụ bên thứ ba để lấy dữ liệu PIR từ server của bạn](https://developer.apple.com/documentation/identitylookup/formatting-data-for-blocking-and-identity-information). Truy vấn được [mã hoá đồng cấu, nên server trả lời được mà không biết số điện thoại trong truy vấn](https://swift.org/blog/announcing-swift-homomorphic-encryption/). Apple [giấu luôn địa chỉ IP của máy và dùng xác thực ẩn danh](https://developer.apple.com/documentation/identitylookup/understanding-how-live-caller-id-lookup-preserves-privacy).

Điểm hay cho dự án này: kho số cộng đồng không bị giới hạn kích thước như Call Directory, và quyền riêng tư tốt hơn hẳn bản Android. Server không biết ai hỏi về số nào, nên rủi ro theo Nghị định 13/2023 giảm đáng kể so với việc phát tán cả file `community.json`.

**Cái giá phải trả:**

| Việc | Ghi chú |
| --- | --- |
| Phải tự vận hành server PIR | Apple có [bản mẫu live-caller-id-lookup-example](https://github.com/apple/live-caller-id-lookup-example) chạy được, nhưng là server Swift thường trú, không phải Cloud Function |
| Dữ liệu phải biên dịch trước | [Bản mẫu nhận input.txtpd rồi sinh ra block.binpb và identity.binpb](https://developer.apple.com/forums/thread/761862). Cập nhật kho nghĩa là sinh lại và triển khai lại, không phải ghi thẳng vào Firestore |
| Có vẻ cần Apple duyệt | Apple có [biểu mẫu đăng ký riêng](https://developer.apple.com/contact/request/live-caller-id-lookup/). **Phải hỏi trước khi bỏ công làm** |
| Chi phí hạ tầng | Server thường trú, khác hẳn mô hình hiện tại gần như 0 đồng |

## Dùng lại được gì

Thư mục `lib/` dùng lại gần hết: model, chuẩn hoá số, giao diện, sao lưu. Phần phải viết mới là lớp dưới cùng.

| Phần | iOS |
| --- | --- |
| `lib/` | Dùng lại |
| `RuleStore.kt`, `PrefixMatcher.kt` | Viết lại bằng Swift trong extension |
| SQLite | Phải nằm trong App Group thì extension mới đọc được |
| Nhật ký chặn | Call Directory không báo cho app số nào đã bị chặn. **Mất tính năng thống kê** |

Mất nhật ký là điểm đáng chú ý: màn hình thống kê và gợi ý "Chặn số tương tự?" đều dựa vào nó.

## Ba việc cần làm trước khi quyết

1. Hỏi Apple qua biểu mẫu xem Live Caller ID Lookup có được duyệt cho một app cá nhân không. Nếu không thì toàn bộ hướng cộng đồng trên iOS sụp, và chỉ còn Call Directory.
2. Đo ngưỡng số mục Call Directory nạp được trên một máy đời thấp.
3. Ước tính chi phí chạy server PIR thường trú so với doanh thu Pro dự kiến từ người dùng iOS.

Trước khi có câu trả lời cho việc 1, mình khuyên không viết dòng Swift nào.
