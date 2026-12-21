# Gửi bản thử qua Firebase App Distribution

Dùng khi muốn người thử nhận bản mới mà không phải tự tải APK từ Actions.
Đây là bản Android tương đương TestFlight ở mức "có thông báo và bấm cài",
nhưng **mỗi lần cài vẫn là cài ngoài cửa hàng**, không im lặng như Play.
Muốn đúng trải nghiệm bấm Cập nhật trong Play Store thì xem phần Google Play
trong [RELEASE.md](RELEASE.md).

Cách này **không thêm gì vào app**: không `google-services.json`, không thư
viện Firebase, không quyền mới, dung lượng không đổi. Firebase chỉ là nơi
chứa file APK và gửi thư mời.

## 1. Tạo dự án Firebase (một lần)

1. https://console.firebase.google.com → Add project. Không cần bật Analytics.
2. Add app → Android. **Android package name: `vn.thanh.chandauso`** (phải
   trùng `applicationId` trong `android/app/build.gradle.kts`).
3. Bỏ qua bước tải `google-services.json` — cách này không cần.
4. Vào **Release & Monitor → App Distribution** → Get started.
5. Tab **Testers & Groups** → tạo nhóm, đặt alias là `testers` rồi thêm email
   người thử. Alias chính là giá trị dùng ở `FIREBASE_TESTER_GROUPS`.

## 2. Tạo service account (một lần)

Workflow cần quyền đẩy bản build lên, không dùng tài khoản cá nhân.

1. Google Cloud Console → chọn đúng dự án Firebase → **IAM & Admin →
   Service Accounts → Create service account**.
2. Cấp vai trò **Firebase App Distribution Admin**.
3. Keys → Add key → JSON. Tải file về, **không commit**.

## 3. Thêm GitHub Secrets

Bốn secret keystore lấy theo [RELEASE.md](RELEASE.md), thêm hai cái mới:

| Secret | Giá trị |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Nội dung file .jks mã hoá base64 |
| `ANDROID_KEYSTORE_PASSWORD` | Mật khẩu keystore |
| `ANDROID_KEY_ALIAS` | `ruinspam` |
| `ANDROID_KEY_PASSWORD` | **Đúng bằng** `ANDROID_KEYSTORE_PASSWORD`. Keystore PKCS12 không có mật khẩu khoá riêng; đặt khác đi thì Gradle báo nhầm là "No key with alias" |
| `FIREBASE_APP_ID` | Dạng `1:123456789:android:abc123`, lấy ở Project settings → Your apps |
| `FIREBASE_SERVICE_ACCOUNT` | **Toàn bộ nội dung** file JSON ở bước 2, dán nguyên văn |
| `FIREBASE_TESTER_GROUPS` | Alias nhóm, ví dụ `testers`. Bỏ trống thì mặc định `testers` |

Phải ký bằng **cùng một keystore** mỗi lần. Đổi keystore thì Android coi là
app khác và người thử phải gỡ bản cũ đi mới cài được.

## 4. Chạy

Workflow **Bản thử Firebase** chạy tự động mỗi lần đẩy lên nhánh `dev`, hoặc
chạy tay ở Actions → Run workflow (có ô nhập ghi chú cho người thử). Chưa khai
secret thì workflow tự bỏ qua, không làm CI đỏ.

Ghi chú phát hành lấy từ dòng đầu của commit gần nhất nếu không nhập tay.

`versionCode` = `1000 + số thứ tự lần chạy`, tách khỏi dải của **Release AAB**
(`100 + số thứ tự`) để hai workflow không đụng số.

## 5. Người thử làm gì

1. Nhận email mời → bấm link → đăng nhập bằng đúng email được mời.
2. Cài app **App Tester** của Firebase (lần đầu phải cho phép cài app từ
   nguồn này trong Cài đặt).
3. Các bản sau hiện ngay trong App Tester kèm thông báo, bấm cài là xong.

## Giới hạn cần biết

- Người thử phải bật "cài app từ nguồn không xác định" cho App Tester.
- Không đổi được sang bản Play sau này mà giữ nguyên dữ liệu, trừ khi
  keystore trùng với khoá upload của Play.
- Firebase App Distribution không kiểm duyệt nội dung, nhưng cũng không thay
  được Play khi muốn bán gói Pro: `in_app_purchase` chỉ chạy khi app đã có
  trên một track của Google Play.

## Nếu muốn app tự nhắc cập nhật từ bên trong

Firebase có SDK `firebase-appdistribution` hiện hộp thoại cập nhật ngay trong
app. Đổi lại phải thêm `google-services.json`, BoM Firebase và quyền mạng của
thư viện — tức là **phá định hướng app nhẹ, không gửi gì ra ngoài**, và phải
sửa trang chính sách như ghi chú về Crashlytics trong [RELEASE.md](RELEASE.md).
Chưa làm.
