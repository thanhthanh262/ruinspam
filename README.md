# Chặn đầu số (RuinSpam)

App Android chặn cuộc gọi rác theo đầu số, ví dụ mọi số `0868xxxxxx`. Giao diện Flutter, phần chặn viết bằng Kotlin (`CallScreeningService`). Cần Android 10 trở lên.

## Chạy
Cần Flutter 3.50.3, JDK 21 và Android SDK 36. Trên Windows, đặt repo ở đường dẫn không dấu (ví dụ `C:\dev\ruinspam`).

```
flutter pub get
flutter run
```

## Kiểm tra
```
flutter analyze
flutter test
cd android && ./gradlew :app:testDebugUnitTest   # sau khi đã flutter build apk --debug một lần
```

## Sửa bộ đầu số dựng sẵn
1. Sửa `assets/presets.json` và tăng `version`. `x` là số chữ số bất kỳ theo sau, `-1` là mọi độ dài. Khoá `uy_tin` là bộ số không bị chặn: chỉ thêm số đã có trong `site/to-chuc/to-chuc.json` với chiều `goi_ra`.
2. Chạy `python tool/presets.py` để cập nhật `site/presets/`.
3. Khi vào `main`, Firebase Hosting phát hành bản mới và app tải về khi người dùng bấm "Kiểm tra bản mới".

## Tài liệu
[Kiến trúc](docs/ARCHITECTURE.md) · [Hiện trạng](docs/STATUS.md) · [Kiểm thử](docs/TEST_ANDROID.md) · [Phát hành](docs/RELEASE.md) · [Chính sách Google Play](docs/ANDROID_POLICY.md) · [Store listing](docs/STORE_LISTING.md) · [Nhận diện](docs/BRANDING.md)
