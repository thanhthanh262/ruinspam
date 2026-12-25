# Phát hành Android

## 1. Tạo keystore (chủ dự án làm, một lần)
Chạy trên máy của bạn, **ngoài thư mục repo**:

```
keytool -genkeypair -v -keystore ruinspam-release.jks -alias ruinspam -keyalg RSA -keysize 4096 -validity 10000
```

Lưu file và mật khẩu ở hai nơi an toàn. Không gửi qua chat, không commit.

## 2. Thêm GitHub Secrets
| Secret | Giá trị |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Nội dung file .jks mã hoá base64 |
| `ANDROID_KEYSTORE_PASSWORD` | Mật khẩu keystore |
| `ANDROID_KEY_ALIAS` | `ruinspam` |
| `ANDROID_KEY_PASSWORD` | Mật khẩu khoá |

Lấy base64 trong PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("ruinspam-release.jks")) | Set-Clipboard`

## 3. Build
Actions → **Release AAB** → Run workflow → tải `release-aab`.

## 4. Google Play
1. Tạo một thuê bao với ID `pro` (trùng `ProStore.productId`) có hai base plan tự gia hạn: `thang` kỳ 1 tháng giá 10.000 đồng, `nam` kỳ 1 năm giá 59.000 đồng. Kích hoạt cả hai. App nhận gói theo chu kỳ, không theo tên base plan. Chưa thêm bản dùng thử hay giá khuyến mãi: app bỏ qua chúng.
2. Tải AAB lên Closed testing và mời ít nhất 12 tester. Họ phải tham gia liên tục 14 ngày.
3. Dashboard → Apply for production. Google thường duyệt trong 7 ngày, có khi lâu hơn.
4. Phát hành production.

## Gửi bản thử trước khi phát hành
Xem [DISTRIBUTE.md](DISTRIBUTE.md): Firebase App Distribution, người thử nhận
thông báo và bấm cài, không phải tự tải APK từ Actions.

## Còn thiếu
- Crashlytics: cần `google-services.json` (task 19.2). Khi thêm phải sửa trang chính sách, vì báo cáo lỗi sẽ rời khỏi máy người dùng.
- Icon chính thức: cần chọn phương án trong [BRANDING.md](BRANDING.md).
