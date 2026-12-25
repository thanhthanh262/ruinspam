# Cấu hình và bí mật

## Hằng số nằm trong mã nguồn (công khai, không phải bí mật)

| Tên | Giá trị | Nơi dùng | Phạm vi | Vì sao công khai được |
|---|---|---|---|---|
| `firebaseApiKey` | `AIzaSyCaTG2mjAcfJZqKm4YiKg0awff0roYd158` | `lib/services/auth.dart` | Client | Chỉ cho biết gọi vào project nào. Quyền đọc ghi do `firestore.rules` quyết định. Nằm sẵn trong mọi APK — coi là bí mật là hiểu sai mô hình. |
| `firebaseProjectId` | `ruinspam` | `lib/services/report.dart` | Client | Như trên. Không phải project number. |
| `productId` | `pro_yearly` | `lib/services/store.dart` | Client | Phải trùng Play Console |
| `manifestUrl` | `https://ruinspam.web.app/...` | `community.dart`, `presets.dart` | Client | Nội dung công khai, toàn vẹn kiểm bằng SHA-256 |

Nếu `firebaseApiKey` để trống, app báo "tính năng tài khoản chưa bật" và vẫn chặn cuộc gọi
bình thường. Tính năng tài khoản là tuỳ chọn, không phải điều kiện.

## Bí mật trong GitHub Actions

| Tên | Dùng ở | Phạm vi | Nguồn | Xoay vòng | Rủi ro nếu lộ |
|---|---|---|---|---|---|
| `FIREBASE_SERVICE_ACCOUNT` | `community.yml` | Runner | Google Cloud Console → Service Accounts | **Chưa có lịch.** Nên xoay khi đổi người giữ repo | **Cao** — đọc được toàn bộ `reports` và `accounts`, tức toàn bộ số điện thoại đã báo kèm uid |
| `ANDROID_KEYSTORE_BASE64` | `release.yml`, `distribute.yml` | Runner | `ruinspam-release.jks`, base64 | **Không xoay được.** Đổi keystore là đổi danh tính app | **Rất cao** — ký được bản giả mạo cài đè lên app thật |
| `ANDROID_KEYSTORE_PASSWORD` | `release.yml`, `distribute.yml` | Runner | Lúc tạo keystore | Chỉ đổi được bằng cách đổi mật khẩu keystore | Cao, nếu lộ cùng keystore |
| `ANDROID_KEY_ALIAS` | `release.yml`, `distribute.yml` | Runner | `ruinspam` | — | Thấp |
| `ANDROID_KEY_PASSWORD` | `release.yml`, `distribute.yml` | Runner | **Phải bằng `ANDROID_KEYSTORE_PASSWORD`** — keystore là PKCS12, không có mật khẩu khoá riêng | — | Như trên |
| `FIREBASE_APP_ID` | `distribute.yml` | Runner | Firebase Console → Project settings | — | Thấp, không phải bí mật thật |
| `FIREBASE_TESTER_GROUPS` | `distribute.yml` | Runner | Alias nhóm trong App Distribution | — | Thấp |

`GITHUB_TOKEN` do runner tự cấp. `community.yml` dùng với `contents: write` để commit vào
`main`; `pages.yml` dùng `pages: write` + `id-token: write`.

## Xác nhận: không có bí mật nào đóng gói trong app

Đã rà soát. Trong APK chỉ có `firebaseApiKey` và `firebaseProjectId`, cả hai công khai theo
thiết kế. **Không có** service account, **không có** `google-services.json`, **không có**
khoá ký, **không có** endpoint riêng tư. Firebase SDK không được cài, nên không có file cấu
hình nào bị nhúng.

Keystore và service account JSON nằm ngoài repo, tại `C:\Users\thanh.ptt\Keys\`, và được
`.gitignore` chặn theo mẫu `*.jks`, `*.keystore`, `ruinspam-*.json`,
`*-firebase-adminsdk-*.json`.

## Dữ liệu người dùng lưu trên máy

| Khoá / bảng | Nội dung | Nhạy cảm | Bảo vệ |
|---|---|---|---|
| `settings.session` | JSON `{email, refresh}` — **refresh token** | **Có** | Chỉ `android:allowBackup="false"`. **Không mã hoá** — xem R2 |
| `settings.pro`, `pro_checked`, `pro_off` | Pro còn hiệu lực, lúc hỏi Play gần nhất, những gì bị tắt vì hết Pro | Không | Không — xem R1 |
| `block_log`, `seen_log` | Số điện thoại + thời điểm. `seen_log` giữ 50 dòng gần nhất | **Có** | Không rời máy. Nằm trong sao lưu thủ công của người dùng (`lib/data/backup.dart`) |
| `whitelist` | Số người dùng tự thêm | **Có** | Như trên |
| `callers` | Tên và loại người dùng tự ghi cho một số | **Có** | Như trên. Tên không có đường gửi đi |
| `community_numbers`, `community_kinds` | Kho công khai đã tải về | Không | — |

Không có gì trong nhóm này được gửi đi, trừ khi người dùng chủ động gửi báo cáo (F2) hoặc
tự xuất file sao lưu rồi chia sẻ.

## Việc cần làm trước khi phát hành

- [ ] Sao lưu `ruinspam-release.jks` ra **ít nhất hai nơi**. Mất là mất vĩnh viễn khả năng
      cập nhật app; người dùng phải gỡ cài lại.
- [ ] Lưu mật khẩu keystore vào trình quản lý mật khẩu, rồi **xoá**
      `C:\Users\thanh.ptt\Keys\ruinspam-release.password.txt`.
- [ ] **Xoay `FIREBASE_SERVICE_ACCOUNT`.** File JSON đã nằm trong thư mục OneDrive khoảng
      15 phút nên nhiều khả năng đã đồng bộ lên cloud. Tạo key mới, xoá key cũ trong
      Google Cloud Console.
- [ ] Xác nhận service account chỉ có quyền **đọc** Firestore. Hiện chưa xác nhận được;
      `community.yml` chỉ cần đọc.
- [ ] Quyết định về R3: hoặc bỏ khẩu hiệu "không có quyền mạng" khỏi trang chính sách và
      mô tả cửa hàng, hoặc tách phần mạng ra khỏi bản cài cơ bản.
- [ ] Duyệt `site/privacy.html` và **điền email liên hệ thật** (hiện còn chỗ trống, `release.yml` chặn build
      và dấu BẢN NHÁP ở dòng đầu). Nội dung đã khớp mã nguồn; chỉ thiếu bước duyệt.
- [ ] Cân nhắc thêm `robots.txt` chặn `/community/` nếu không muốn số điện thoại trong kho
      cộng đồng bị máy tìm kiếm lập chỉ mục.
- [ ] Mở rộng `ALLOWLIST` trong `functions/scoring.py` với tổng đài nhà mạng và ngân hàng
      (chú thích trong mã đã ghi nhận việc này chưa làm).
