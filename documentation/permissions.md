# Phân quyền

## Vai trò

Hệ thống **không có vai trò ở tầng ứng dụng** — không có admin, không có moderator, không
có claim tuỳ biến nào trong token. Thay vào đó là bốn tư cách, phân biệt bằng nơi chúng
đứng chứ không bằng dữ liệu phân quyền.

| Tư cách | Xác định bằng | Nơi kiểm |
|---|---|---|
| Khách (chưa đăng nhập) | Không có refresh token trong `settings.session` | Chỉ ở client |
| Đã đăng nhập, **chưa** xác minh email | `email_verified == false` trong ID token | `firestore.rules` → `daXacMinh()` |
| Đã đăng nhập, **đã** xác minh email | `email_verified == true` | `firestore.rules` → `daXacMinh()` |
| Chủ dự án | Giữ `FIREBASE_SERVICE_ACCOUNT`, hoặc truy cập Firebase Console | Google IAM, **không** qua `firestore.rules` |

Tư cách "Pro" **không phải vai trò phân quyền**: nó chỉ mở khoá giới hạn số lượng ở giao
diện, lưu trong SQLite cục bộ, và không ảnh hưởng quyền gì trên server.

## Phạm vi được suy ra từ đâu

| Thông tin | Nguồn | Có tin được không |
|---|---|---|
| `uid` | Claim `sub`/`user_id` trong ID token | **Server tin** (Firestore kiểm chữ ký). Client đọc mà không kiểm chữ ký — chỉ để vẽ giao diện. |
| `email_verified` | Claim trong ID token | Như trên |
| `tin_cay` (độ tin cậy người báo) | Trường trong `accounts/<uid>`, **chỉ đặt tay trong Console** | Tin được: `firestore.rules` không cho client ghi trường này (`keys().hasOnly` không gồm nó) |
| Tuổi tài khoản | `accounts/<uid>.tao`, gán bằng `request.time` | Tin được: rules buộc `tao == request.time` lúc tạo và không cho sửa về sau |
| Trạng thái Pro | `settings.pro` trong SQLite cục bộ | **Không tin được** — xem R1 |

Nguyên tắc đã được áp dụng nhất quán: mọi thứ dùng để chấm điểm đều lấy từ `accounts`
(server gán) chứ không lấy từ `reports` (client ghi).

## Ma trận tài nguyên × thao tác × tư cách

Firestore — kiểm bằng `firestore.rules`:

| Tài nguyên | Thao tác | Khách | Đăng nhập, chưa xác minh | Đã xác minh | Service account |
|---|---|---|---|---|---|
| `accounts/<uid>` của **chính mình** | get | ✗ | ✓ | ✓ | ✓ |
| `accounts/<uid>` của **chính mình** | create | ✗ | ✗ | ✓ (đúng 4 khoá, `dem == 1`) | ✓ |
| `accounts/<uid>` của **chính mình** | update | ✗ | ✓ chỉ `so_cuoi = ''` | ✓ (tăng bộ đếm hoặc sang ngày mới) | ✓ |
| `accounts/<uid>` của **chính mình** | delete | ✗ | ✗ | ✗ | ✓ |
| `accounts/<uid>` của **người khác** | mọi thao tác | ✗ | ✗ | ✗ | ✓ |
| `reports/<uid>_<số>` của mình | get, list, delete | ✗ | ✓ | ✓ | ✓ |
| `reports/<uid>_<số>` của mình | create, update | ✗ | ✗ | ✓ | ✓ |
| `reports/*` của người khác | mọi thao tác | ✗ | ✗ | ✗ | ✓ |
| Bất kỳ collection nào khác | mọi thao tác | ✗ | ✗ | ✗ | ✓ |

**Không có quy tắc bắt tất.** Collection nào không khớp `accounts/{uid}` hoặc `reports/{id}`
thì mặc định bị từ chối — đúng mặc định an toàn của Firestore.

**`delete` trên `accounts` bị cấm với mọi client**, kể cả chủ sở hữu. Đây là chủ ý: xoá rồi
tạo lại là đặt lại được hạn mức 10 báo cáo/ngày.

Firebase Authentication — kiểm bởi Firebase, không bởi rules:

| Thao tác | Khách | Đã đăng nhập |
|---|---|---|
| `signUp`, `signInWithPassword` | ✓ | ✓ |
| `sendOobCode` (PASSWORD_RESET, theo email) | ✓ | ✓ |
| `sendOobCode` (VERIFY_EMAIL, theo idToken) | ✗ | ✓ |
| `update` (đổi mật khẩu) | ✗ | ✓, app đăng nhập lại bằng mật khẩu hiện tại ngay trước đó |
| `delete` (xoá tài khoản) | ✗ | ✓, Firebase đòi phiên vừa đăng nhập |

## Row-level security hay kiểm trong mã

| Tài nguyên | Cách thực thi |
|---|---|
| `accounts`, `reports` | **Rules** — tương đương RLS. Lớp kiểm duy nhất và thật sự. |
| Hạn mức 10 báo cáo/ngày | **Rules** (`conHan`, `ngayMoi`, `daDem`). Client cũng kiểm trước ở `_demThem`, nhưng chỉ để báo lỗi sớm — **bỏ qua được**. |
| Mỗi tài khoản một báo cáo mỗi số | **Rules**, qua ràng buộc `id == tai_khoan + '_' + so`. |
| Mỗi tài khoản tính một phiếu khi chấm điểm | **Mã Python** (`scoring.tong_hop`), chạy trong CI, không phải rules. |
| Ngưỡng 3 người báo mới gắn nhãn | **Mã Python**, chạy lệch pha mỗi ngày. |
| Allowlist số cấp cứu (113/114/115/111) | **Mã Python**. Không được bảo vệ ở tầng ghi — ai cũng *báo* được số 113, chỉ là báo xong không có tác dụng. |
| Giới hạn bản miễn phí (3 quy tắc, 1 bộ) | **Mã Dart client**, `app_state.dart`. Không có đối chiếu server. |
| Trạng thái Pro | **SQLite cục bộ**. Không có đối chiếu server. |
| Vai trò chặn cuộc gọi | **Android RoleManager**. Hệ điều hành thực thi; app chỉ hỏi xin. |
| Danh bạ không bị chặn | **Android**, vì app không xin `READ_CONTACTS`. Mạnh hơn kiểm trong mã. |

## Quyền Android

| Quyền | Vì sao cần | Nhạy cảm |
|---|---|---|
| `INTERNET` | Tải bộ đầu số, kho cộng đồng; đăng nhập; gửi báo cáo; mua Pro | Không, nhưng phá khẩu hiệu "không mạng" — R3 |
| `POST_NOTIFICATIONS` | Hiện tên và loại người gọi, cảnh báo số bị báo spam, gợi ý chặn số tương tự | Runtime, API 33+ |
| `SYSTEM_ALERT_WINDOW` | Cửa sổ nổi hiện tên, loại, cảnh báo lúc đổ chuông | Có. Tự cấp từ Android 11 khi app giữ `ROLE_CALL_SCREENING`, mất khi mất vai trò |
| `BIND_SCREENING_SERVICE` | Khai trên service để **chỉ hệ thống** bind được | Bảo vệ, không phải xin |
| `ROLE_CALL_SCREENING` | Vai trò, không phải quyền. Người dùng cấp qua hộp thoại hệ thống | Có — là trọng tâm khi Play duyệt |

**Không xin:** `READ_CONTACTS`, `READ_CALL_LOG`, `READ_SMS`, `RECEIVE_SMS`, `READ_PHONE_STATE`.
Đây là lựa chọn có chủ ý và là nền của định vị sản phẩm. Thêm bất kỳ quyền nào trong nhóm
này đều kéo theo Permissions Declaration Form trên Play Console.
