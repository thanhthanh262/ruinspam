# Chặn đầu số (Android)

App chặn cuộc gọi đến theo đầu số, dùng CallScreeningService. Chạy trên Android 10 trở lên.

## Build
1. Mở thư mục này trong Android Studio (bản Koala trở lên), chờ Gradle sync xong.
2. Chạy bằng nút Run để cài lên máy đang cắm cáp, hoặc chọn Build > Build APK(s) để lấy file `app/build/outputs/apk/debug/app-debug.apk`.

## Sử dụng
1. Mở app, nhấn "Đặt làm ứng dụng chặn cuộc gọi" rồi đồng ý.
2. Thêm đầu số. Số +84 tự được quy về dạng 0 (ví dụ +84868 sẽ thành 0868).
3. Cuộc gọi khớp đầu số sẽ bị từ chối và ghi vào mục "Cuộc gọi đã chặn".
