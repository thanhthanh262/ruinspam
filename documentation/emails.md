# Email

Hệ thống **không tự gửi email nào**. Không có hàng đợi, không có bộ xử lý, không có nhà
cung cấp email, không có template trong repo. Mọi email đều do **Firebase Authentication**
gửi thay, dùng template cấu hình trong Firebase Console.

## Hai email duy nhất

| Email | Kích hoạt bởi | Lệnh gọi | Tham số app gửi đi |
|---|---|---|---|
| Xác minh email | Sau `signUp`, hoặc người dùng bấm gửi lại ở màn hình báo cáo | `accounts:sendOobCode` với `requestType: VERIFY_EMAIL`, `idToken` | Chỉ `idToken` |
| Đặt lại mật khẩu | Người dùng yêu cầu ở màn Quên mật khẩu, gửi lại được sau 60 giây | `accounts:sendOobCode` với `requestType: PASSWORD_RESET`, `email` | Chỉ địa chỉ email đã `trim()` |

Vị trí: `lib/services/auth.dart` → `sendVerification()`, `sendPasswordReset()`.

Header `X-Firebase-Locale: vi` được gửi kèm mọi lệnh, nên Firebase chọn template tiếng Việt.

## Vì sao không có rủi ro chèn dữ liệu vào template

App không truyền biến nào vào nội dung email. Không có tên người dùng, không có số điện
thoại, không có nội dung tự do nào đi vào template. Bề mặt chèn dữ liệu bằng không.

## Xử lý lỗi

- `sendVerification()` thất bại sau khi tạo tài khoản → **nuốt lỗi có chủ ý**. Tài khoản đã
  tạo xong; người dùng gửi lại được từ màn hình báo cáo. Nếu ném lỗi ở đây, người dùng sẽ
  tưởng việc đăng ký thất bại trong khi tài khoản đã tồn tại.
- `sendPasswordReset()` **nuốt `saiThongTin`** có chủ ý: không cho biết một email có tài
  khoản hay không, để không ai dò được danh sách người dùng.
- **Không có retry, không có backoff.** Người dùng tự bấm lại.
- Lỗi `TOO_MANY_ATTEMPTS_TRY_LATER` / `QUOTA_EXCEEDED` quy về `AuthError.quaNhieuLan`.

## Xem lỗi gửi ở đâu

Không có nhật ký phía dự án. Chỉ có Firebase Console → Authentication → Users (cột email đã
xác minh hay chưa). **Nếu Firebase ngừng gửi hoặc email vào thư rác, dự án không biết** —
không có cảnh báo, không có số liệu. Đây là điểm mù vận hành, đáng chú ý vì `email_verified`
là điều kiện bắt buộc để báo cáo (F2): email không tới nghĩa là tính năng cộng đồng đứng im
với người dùng đó.
