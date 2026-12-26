# Chính sách Google Play và quyết định về SMS

Đối chiếu ngày 20/12/2026.

| Yêu cầu | App |
| --- | --- |
| Quyền SMS và Nhật ký cuộc gọi bị hạn chế ([nguồn](https://support.google.com/googleplay/android-developer/answer/10208820)) | Không xin quyền nào trong nhóm này |
| Target API 36 cho app mới từ 31/08/2026 ([nguồn](https://developer.android.com/google/play/requirements/target-sdk)) | Dùng `flutter.targetSdkVersion`; kiểm tra lại trước khi nộp |
| Tài khoản cá nhân mới: 12 tester liên tục 14 ngày, rồi xin quyền production, duyệt thường tới 7 ngày ([nguồn](https://support.google.com/googleplay/android-developer/answer/14151465)) | Xem [RELEASE.md](RELEASE.md) |

Quyền app dùng: `INTERNET` (tải bộ đầu số), `POST_NOTIFICATIONS`, `SYSTEM_ALERT_WINDOW` (hiện tên người gọi; Thanh duyệt ngày 24/12/2026, [Android 11 trở lên tự cấp](https://developer.android.com/about/versions/11/privacy/permissions) cho app giữ vai trò sàng lọc cuộc gọi), `USE_BIOMETRIC` (mở khoá app, quyền thường, không hỏi người dùng) và quyền thanh toán do thư viện mua hàng thêm vào.

## SMS rác trên Android: đề xuất bỏ ở bản đầu (chờ duyệt, task 13.2)

| Phương án | Vấn đề |
| --- | --- |
| Làm app SMS mặc định | Phải viết cả một app nhắn tin; quyền SMS bị xét duyệt chặt |
| Đọc thông báo (NotificationListener) | Đọc được thông báo của mọi app, gồm cả mã OTP. Khó thuyết phục người dùng tin, và chỉ ẩn được thông báo chứ không chặn được tin |
| **Bỏ qua, dựa vào bộ lọc của app Tin nhắn** | Android thiếu một tính năng so với iOS |

Trường `chanSMS` đã có sẵn trong dữ liệu để iOS dùng. Giao diện Android không hiện mục này.
