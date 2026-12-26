# Bản iOS

Bản đầu tiên dùng Call Directory, không cần server và không cần Apple duyệt riêng. Mã ở `ios/`, giao diện dùng chung `lib/`. Phần thẩm định viết trước khi làm nằm ở cuối file.

## Cách chạy

```
AppState ──► CallPlan (quy tắc thành dải số) ──► CallDirectory ──► file trong App Group ──► 9 extension ──► iOS
```

iOS không gọi app lúc có cuộc gọi. App liệt kê sẵn mọi số cần chặn, iOS tự tra.

| Phần | File |
| --- | --- |
| Đổi quy tắc thành dải số, chia cho các extension | `lib/models/call_plan.dart` |
| Nạp danh sách, theo dõi mục nào đã bật | `lib/services/call_directory.dart` |
| Chữ hiện khi có cuộc gọi | `lib/ui/caller_names.dart` |
| Màn hướng dẫn bật trong Cài đặt | `lib/ui/call_setup.dart` |
| Định dạng file, dùng chung app và extension | `ios/Shared/DirectoryList.swift` |
| Extension `chan1`..`chan8` và `ten`, cùng một mã nguồn | `ios/CallDirectory/` |
| Mục RuinSpam trong bảng Chia sẻ (extension `chiase`) | `ios/Share/`, `ios/Shared/SharedText.swift` |
| Tab Nhật ký trên iPhone | `lib/ui/shared_log.dart` |

- **Dung lượng:** 8 extension, mỗi cái 1,5 triệu số, tổng 12 triệu. Apple không công bố giới hạn. [Lập trình viên trên diễn đàn Apple](https://developer.apple.com/forums/thread/681793) nạp được 1,5 tới 2 triệu, [tác giả WideProtect](https://forums.macrumors.com/threads/wideprotect-spam-call-blocker.2052919/page-4) nói 2 triệu và dùng nhiều extension cùng lúc. **Chưa đo trên máy thật.** Muốn thêm chỗ thì thêm extension, nhưng người dùng phải bật từng cái.
- **Đầu số tối thiểu dài hơn Android:** di động 4 chữ số (`0868`, 1 triệu số), máy bàn 5 (`02473`). Ngắn hơn thì không cho lưu, để một quy tắc không chiếm hết chỗ và nạp nhanh hơn. Đầu số quốc tế không rõ độ dài cũng không lưu được. Đủ chỗ cho ít nhất 10 quy tắc như vậy.
- **Hết chỗ thì bỏ cả quy tắc** và nói rõ trên màn hình, không chặn nửa vời.
- **Số tổng đài 1800/1900** được thêm mã nước 84 như số thường. Chưa kiểm chứng iPhone nhận số gọi đến kiểu này ở dạng nào.

## Khác Android

| | Android | iOS |
| --- | --- | --- |
| Nhật ký | Mọi cuộc app được hỏi | Chỉ các số người dùng chia sẻ từ mục Gần đây. [Không API nào cho đọc lịch sử cuộc gọi](https://developer.apple.com/forums/thread/764958), nên cuộc bị chặn phải xem trong app Điện thoại, [chữ ghi mỗi máy một khác](https://developer.apple.com/forums/thread/770686) |
| Thống kê, gợi ý sau cuộc gọi | Có | Không: iOS không báo cho app |
| Tên lúc đổ chuông | Cửa sổ nổi | iOS tự hiện dòng chữ, chỉ nêu tên hoặc cảnh báo |
| Số trong danh bạ | Không bị chặn | Không bị chặn |
| Số vừa gọi đi | Vẫn chặn | [Vẫn đổ chuông, Apple xác nhận là cố ý](https://developer.apple.com/forums/thread/854681) |
| Cấp quyền | Một hộp thoại | Bật tay từng mục trong Cài đặt. Từ iOS 26 nút Mở Cài đặt [có thể không tới đúng trang](https://developer.apple.com/forums/thread/805507) |
| Nhận liên kết, số từ nút Chia sẻ | Mở app ngay | Lưu lại, người dùng tự mở app: iOS không cho extension này mở app |

## Pro trên App Store

Hai thuê bao tự gia hạn trong cùng một nhóm: `pro_thang` (1 tháng) và `pro_nam` (1 năm). Khác Google Play, nơi hai gói là hai base plan của thuê bao `pro`. Mua Pro ở một bên không dùng được ở bên kia vì app không có server đối chiếu.

## Đưa lên iPhone

Cần tài khoản Apple Developer (99 USD mỗi năm). Trên trang của Apple phải đăng ký:

1. App Group `group.vn.thanh.ruinspam`.
2. App ID `vn.thanh.ruinspam` và 10 App ID con: `.chan1` tới `.chan8`, `.ten`, `.chiase`. Bật App Groups cho cả 11. Tài khoản Apple miễn phí chỉ được 10 App ID, muốn cài thử bằng nó thì tạm bỏ một extension.
3. App tên "RuinSpam: Chặn cuộc gọi rác" (Apple cho tối đa 30 ký tự) trong App Store Connect, rồi khoá API để GitHub Actions ký và gửi lên TestFlight.

`.github/workflows/ios.yml` hiện chỉ build và test, chưa ký. Nó chỉ tự chạy khi `ios/` đổi vì máy macOS đắt; đổi `lib/` mà cần thử thì bấm chạy tay.

## Phải thử trên máy thật

- Chặn một số thật, và một số trong danh sách cho phép vẫn đổ chuông.
- Một quy tắc 1 triệu số, rồi 10 quy tắc như vậy: nạp mất bao lâu, có bị iOS từ chối không.
- Chia sẻ một số từ mục Gần đây: có thấy RuinSpam không, mở lại app có đúng số không. Cuộc bị chặn hiện thế nào ở đó.
- Tên tự đặt hiện lúc đổ chuông. Số 1900 gọi tới.

# Thẩm định trước khi làm (21/12/2026)

Giữ lại vì phần Live Caller ID Lookup vẫn là hướng cho sau này.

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
