# Kiến trúc hệ thống — ChanDauSo (RuinSpam)

## Sản phẩm là gì

App Android chặn cuộc gọi rác **theo đầu số** cho thị trường Việt Nam. Người dùng khai
các mẫu đầu số (ví dụ `024` + 8 chữ số bất kỳ); khi có cuộc gọi đến, hệ thống Android
hỏi app và app trả lời cho qua hay chặn. Hai nhánh phụ: **kho số cộng đồng** (cảnh báo,
không chặn) và **kiểm tra liên kết lạ** trong tin nhắn (hoàn toàn offline).

Định vị cốt lõi: nhẹ, không đồng bộ danh bạ, không đọc nhật ký cuộc gọi, không tài khoản
bắt buộc. Mọi tính năng chính chạy được khi chưa đăng nhập.

## Giả định nền

- **Không có backend của riêng dự án.** Không có Cloud Function nào được triển khai:
  `firebase.json` không khai mục `functions`, và không workflow nào deploy. `functions/scoring.py`
  là thư viện tính toán thuần, do `tool/community.py` gọi trong GitHub Actions.
- Client ghi **thẳng** vào Firestore qua REST. `firestore.rules` là lớp bảo vệ duy nhất.
- Chấm điểm cộng đồng chạy **lệch pha** (mỗi ngày một lần trong CI), không chạy lúc nhận
  báo cáo. Một báo cáo ác ý không đổi được trạng thái một số ngay lập tức.
- App **không xin** `READ_CONTACTS`, `READ_CALL_LOG`, `READ_SMS`. Vì không có `READ_CONTACTS`,
  Android không chuyển cuộc gọi từ danh bạ tới `CallScreeningService` — người trong danh bạ
  không bao giờ bị chặn, và đó là một bảo đảm của hệ điều hành chứ không phải của mã nguồn.

## Ngăn xếp

| Lớp | Công nghệ | Vị trí |
|---|---|---|
| Giao diện | Flutter 3.50.3 / Dart | `lib/ui/`, `lib/app_state.dart` |
| Chặn cuộc gọi | Kotlin `CallScreeningService` | `android/app/src/main/kotlin/vn/thanh/chandauso/` |
| Lưu trữ cục bộ | SQLite qua `sqflite`, file `ruinspam.db` | `lib/data/app_db.dart`, đọc lại bởi `RuleStore.kt` |
| Xác thực | Firebase Authentication **REST** (không dùng SDK) | `lib/services/auth.dart` |
| Dữ liệu báo cáo | Firestore **REST** | `lib/services/report.dart` |
| Phát hành dữ liệu | Firebase Hosting (`site/`) | `.github/workflows/hosting.yml` |
| Chấm điểm cộng đồng | Python trong GitHub Actions | `tool/community.py` + `functions/scoring.py` |
| Thanh toán | Google Play Billing qua `in_app_purchase` | `lib/services/store.dart` |

Phụ thuộc runtime cố ý giữ mỏng: `http`, `crypto`, `sqflite`, `path_provider`,
`in_app_purchase`, `file_picker`, `share_plus`, `intl`. **Không** có `firebase_core`,
`firebase_auth`, `cloud_firestore` — mọi lệnh gọi Firebase đều là HTTP thủ công.

## Luồng xác thực

1. Đăng ký / đăng nhập bằng email + mật khẩu qua `identitytoolkit.googleapis.com`
   (`accounts:signUp`, `accounts:signInWithPassword`).
2. Sau đăng ký, app gọi `accounts:sendOobCode` để Firebase gửi email xác minh.
3. App lưu **refresh token + email** dưới dạng JSON trong bảng `settings`, khoá `session`
   (SQLite thường, xem *Rủi ro*). Mật khẩu không bao giờ được lưu.
4. Mỗi lần cần, `AuthClient.token()` đổi refresh token lấy ID token mới qua
   `securetoken.googleapis.com`, trừ hao 60 giây trước khi hết hạn.
5. App **đọc** claim `email_verified` và `sub` từ phần payload của JWT **mà không kiểm chữ ký**
   (`AuthClient._claims`). Đây là chủ ý: việc xác thực chữ ký thuộc về phía Firestore. Hệ quả:
   claim đọc ở client chỉ để vẽ giao diện, không phải cơ sở cấp quyền.
6. `ReportClient` gắn `Authorization: Bearer <id token>` vào mọi lệnh REST tới Firestore.

## Ranh giới tin cậy

| Ranh giới | Bên gọi | Bên kiểm | Kiểm bằng gì |
|---|---|---|---|
| Hệ điều hành → app | Android Telecom | `BlockScreeningService` | Quyền `BIND_SCREENING_SERVICE`, chỉ hệ thống bind được |
| Flutter → Kotlin | `MethodChannel` cùng tiến trình | — | Không có ranh giới thật; cùng UID |
| App → Firestore | `ReportClient` | **`firestore.rules`** | Chủ sở hữu uid, `email_verified`, định dạng số, hạn mức 10/ngày |
| App → Firebase Auth | `AuthClient` | Firebase | Mật khẩu, API key công khai |
| GitHub Actions → Firestore | `tool/community.py` | Service account | Secret `FIREBASE_SERVICE_ACCOUNT`, quyền đọc |
| Firebase Hosting → app | `CommunityRepository`, `PresetRepository` | **App** | SHA-256 đối chiếu `manifest.json` + kiểm schema |
| Google Play → app | `in_app_purchase` | **Không ai** | Xem *Rủi ro* |

Điểm đáng chú ý: ranh giới duy nhất có kiểm soát truy cập thực sự là `firestore.rules`.
Mọi thứ khác hoặc do hệ điều hành bảo đảm, hoặc được kiểm bằng toàn vẹn nội dung (SHA-256),
hoặc không được kiểm.

## Rủi ro và giả định đã biết

| # | Rủi ro | Bằng chứng trong mã | Hệ quả |
|---|---|---|---|
| R1 | **Trạng thái Pro không được xác minh phía server.** Mở khoá chỉ là ghi `settings.pro = '1'` trong SQLite cục bộ. | `lib/app_state.dart:223` `unlockPro()`, `:54` `pro => _settings['pro'] == '1'` | Ai có quyền root hoặc sửa được file DB là bật được Pro. Không có xác thực biên nhận Play. |
| R2 | **Refresh token nằm trong SQLite thường, không mã hoá.** | `lib/main.dart:25-28` lưu qua `db.setSetting('session', …)` | Trên máy đã root hoặc qua lỗ hổng sao lưu, token dùng lại được. Giảm nhẹ bằng `android:allowBackup="false"`. |
| R3 | **`android.permission.INTERNET` đang bật**, nên khẩu hiệu "không có quyền mạng" không còn đúng với bản này. | `AndroidManifest.xml` dòng 3 | Ảnh hưởng định vị sản phẩm và nội dung trang chính sách, không phải lỗ hổng. |
| R4 | **Danh sách tên miền chính thức là làm tay nên chắc chắn thiếu.** Domain thật không có trong danh sách sẽ bị gắn cờ mạo danh. | `lib/data/url_rules.dart` `officialDomains` | Cảnh báo nhầm. Chọn có chủ ý: thà thừa còn hơn sót. |
| R5 | **Hạn mức báo cáo tính theo `so_cuoi`, chỉ chặn đúng một báo cáo mỗi lần tăng bộ đếm.** Nếu client gửi hai `write` trong một commit, rule dựa vào `getAfter` để ràng buộc. | `firestore.rules` `daDem()`, `conHan()` | Logic tinh tế; mọi thay đổi `report.dart` phải sửa kèm rules, nếu không hạn mức hở. |
| R6 | **Service account của `community.yml` ghi được Firestore**, bỏ qua `firestore.rules`. | `.github/workflows/community.yml` | Một thay đổi độc hại trong `tool/community.py` được hợp nhất là sửa được mọi dữ liệu. Job không còn quyền ghi vào repo. |
| R7 | **Không có cơ chế thu hồi/kháng nghị cho số bị gắn nhãn.** Allowlist chỉ có 4 số cấp cứu. | `functions/scoring.py` `ALLOWLIST` | Tổng đài ngân hàng, nhà mạng bị báo đủ 3 người là bị cảnh báo. Chú thích trong mã đã ghi nhận cần mở rộng. |
| R8 | **Ai có tài khoản đã xác minh cũng tải được cả kho.** | `firestore.rules` `kho/`, `lib/data/community.dart` | Kho không còn công khai và không nằm trong git, nhưng người có tài khoản vẫn chép lại được. App Check chưa bật. |

## Tài liệu liên quan

- [flows.md](flows.md) — các luồng có đụng tới quyền và tác dụng phụ
- [permissions.md](permissions.md) — vai trò và ma trận quyền
- [variables.md](variables.md) — cấu hình, bí mật, vòng đời xoay vòng
- [emails.md](emails.md) — đường gửi email (do Firebase sở hữu)
- [cron.md](cron.md) — công việc chạy theo lịch
- [seo.md](seo.md) — trang tĩnh công khai
- **Không có `automation.md`**: hệ thống không nhúng agent AI, không gọi LLM, không nhận
  webhook, không có luồng tự động hoá nào ngoài các workflow CI đã mô tả trong `cron.md`.
- `tests.md` chưa được sinh; chạy `/derive-tests` để có bản đồ kiểm thử.

Tài liệu định hướng (thứ sẽ được xây, khác với bản đồ hiện trạng ở trên):

- [brd.md](brd.md) — yêu cầu nghiệp vụ, mô hình doanh thu, phạm vi
- [functional-android.md](functional-android.md) — kiến trúc chức năng Android
- [functional-ios.md](functional-ios.md) — kiến trúc chức năng iOS

Tài liệu cũ trong `docs/` (ARCHITECTURE.md, ACCOUNTS.md, COMMUNITY_REPORTS.md…) là tài liệu
vận hành và hướng dẫn thiết lập do dự án tự viết. Thư mục `documentation/` này là bản đồ
dựng ngược từ mã nguồn để phục vụ rà soát; khi hai bên mâu thuẫn, mã nguồn là nguồn đúng.
