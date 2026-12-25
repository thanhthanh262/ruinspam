# Hiện trạng

Cập nhật 20/12/2026, nhánh `dev`.

## Trước khi bắt đầu
Repo là app Kotlin thuần (361 dòng): một màn hình, lưu bằng SharedPreferences, so khớp tiền tố, 6 unit test, CI build APK. Phần đó đã được chuyển vào `android/` và thay giao diện bằng Flutter.

## Đã kiểm tra
- `flutter analyze` sạch, 65 test Dart và 9 test Kotlin qua.
- So khớp với 10.000 quy tắc: trung vị 0,001 ms, p99 0,002 ms (JVM trên máy tính).
- Bản release (AAB và APK, ký bằng khoá thử tạm) build được; APK release chặn đúng trên máy ảo.
- Máy ảo Android 14, gọi giả lập:

| Tình huống | Kết quả |
| --- | --- |
| Số khớp quy tắc | Từ chối |
| Số không khớp | Đổ chuông |
| Tiến trình app đã bị tắt hẳn | Từ chối |
| Dữ liệu bản 1.0, chưa mở app | Từ chối theo danh sách cũ |
| Số trong danh bạ | Hệ thống không chuyển cho app |
| Số trong danh sách cho phép; công tắc chặn đang tắt | Đổ chuông |
| Gợi ý "Chặn số tương tự?", chia sẻ số | Chạy |

## Chưa kiểm tra
- Máy thật, máy 2 SIM, máy Samsung/Xiaomi.
- Mua và khôi phục Pro (chưa có sản phẩm trên Play Console).
- Tải bộ đầu số từ GitHub Pages (chưa bật Pages).
- Workflow phát hành AAB và GitHub Pages (chưa chạy).
- Thời gian khởi động trên máy thật.

## Giới hạn đã biết
- Pro hỏi Google Play mỗi lần mở app và tự khoá khi hết hạn hoặc hoàn tiền. Không hỏi được Play thì giữ Pro thêm tối đa 14 ngày. Không có server xác minh biên nhận.
- Thông báo gợi ý hiện ngay lúc có cuộc gọi đến, vì Android không báo cho app loại này khi cuộc gọi kết thúc.
