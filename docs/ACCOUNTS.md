# Tài khoản email và mật khẩu

Đăng nhập bằng email và mật khẩu qua Firebase Authentication, không cần tài khoản Google. Báo cáo spam ghi thẳng vào Firestore. Cả hai chạy được trên **gói Spark miễn phí**, không cần Cloud Functions.

```
App ──► Firebase Auth (đăng ký, đăng nhập, xác minh email, quên và đổi mật khẩu)
App ──► Firestore ◄── firestore.rules kiểm từng lần ghi
              └──► job hằng ngày chấm điểm ──► kho/cong_dong trong Firestore
```

App gọi thẳng REST API, không có Firebase SDK. Mật khẩu không lưu trên máy, chỉ lưu refresh token trong SQLite riêng của app.

## Bật lên (làm một lần)

1. Firebase Console > **Authentication** > **Get started** > **Sign-in method** > bật **Email/Password**. Không bật "Email link".
2. **Authentication** > **Settings** > **User actions**: giữ bật **Email enumeration protection**.
3. **Authentication** > **Templates**: đổi ngôn ngữ và tên app trong email nếu muốn.
   Nên đặt thêm ở **Settings** > **Password policy**: tối thiểu 8 ký tự. App đã đòi 8, nhưng trang đặt lại mật khẩu của Firebase mặc định chỉ đòi 6.
4. **Firestore Database** > **Create database** > **Production mode**, vị trí `asia-southeast1`. Vị trí **không đổi được** sau khi tạo.
5. **Project settings** > **General** > chép **Web API Key** vào `firebaseApiKey` trong `lib/services/auth.dart`. Khoá này công khai, commit được. Để trống thì app báo chưa bật tính năng tài khoản.
6. Đẩy rules lên:

```bash
npx firebase-tools@latest login
npx firebase-tools@latest deploy --project ruinspam --only firestore:rules
```

**Chưa làm bước 6 thì đừng phát hành**: rules là lớp bảo vệ duy nhất.

7. Service account trong secret `FIREBASE_SERVICE_ACCOUNT` cần vai trò **Cloud Datastore User** để job chấm điểm đọc báo cáo và ghi kho.

## Rules bảo đảm điều gì

| Điều kiện | Cách làm |
| --- | --- |
| Chỉ email đã xác minh mới báo được | Đọc `email_verified` trong token |
| Mỗi tài khoản một báo cáo cho mỗi số | Id là `<uid>_<số>` |
| Tối đa 10 báo cáo trong 24 giờ | Bộ đếm `accounts/<uid>` phải tăng trong cùng commit với báo cáo |
| Không khai gian ngày giờ | `ngay`, `moc`, `tao` phải bằng giờ server |
| Kho số chỉ cho tài khoản đã xác minh | `kho/` chỉ mở `get`, app không ghi được |
| Có bằng chứng đồng ý | `dong_y/<uid>` ghi giờ server, không xoá được |
| Không ai khác đọc được bản sao lưu | `sao_luu/<uid>` chỉ chủ đọc, ghi, xoá; tối đa 500.000 ký tự |
| Không đọc được báo cáo của người khác | Chỉ chủ báo cáo mới đọc và xoá được |

Hạn mức nằm ở hai nơi, sửa thì sửa cả hai: `firestore.rules` và `toiDaMoiNgay` trong `lib/services/report.dart`.

## Bắt buộc đăng nhập và khoá app

Chủ dự án chọn ngày 26/12/2026: phải đăng nhập mới vào được app, sau đó mở bằng mã PIN hoặc sinh trắc học.

- **Chặn cuộc gọi không phụ thuộc đăng nhập.** Service đọc thẳng SQLite, nên khoá app, đăng xuất hay hết phiên thì quy tắc vẫn chạy.
- **PIN** 6 số, băm kèm muối, chỉ nằm trên máy và gắn với tài khoản. Sai 5 lần thì phải dùng mật khẩu hoặc sinh trắc học.
- **Khoá lại** khi mở app từ đầu, hoặc rời app từ 1 phút.
- **Màn cảnh báo liên kết** mở được khi app đang khoá, vì không lộ dữ liệu gì.
- **Người duyệt Google Play** cần một tài khoản mẫu đã xác minh email, khai ở mục App access.
- Build với `CONG_DONG=false` thì không có tài khoản nên cũng không có khoá.

## Sao lưu

`AppState.syncBackup` giữ một bản sao lưu cho mỗi tài khoản: quy tắc tự đặt, số chặn riêng, số cho phép, tên đã đặt, cài đặt và các bộ đang bật. Không có nhật ký cuộc gọi.

- **Khi nào gửi:** 3 giây sau thay đổi cuối, và khi mở lại app nếu còn thay đổi chưa gửi. Chỉ gửi khi người dùng đã đồng ý bản chính sách hiện tại.
- **Khi nào lấy về:** lúc đăng nhập, và trước mỗi lần ghi nếu máy khác vừa ghi.
- **Gộp:** cái đã có trên máy thắng, bản trên server chỉ thêm phần còn thiếu. Vì vậy hai máy cùng dùng một tài khoản thì quy tắc vừa xoá ở máy này có thể trở lại từ máy kia.
- **Pro** không nằm trong bản sao lưu, Google Play giữ. Máy chưa có Pro nhận đủ quy tắc nhưng phần vượt mức miễn phí ở trạng thái tắt.

## Test rules

```bash
npx firebase-tools@15 emulators:exec --project ruinspam \
  --only auth,firestore "flutter test test/emulator_test.dart"
```

Dùng bản 15 vì bản 16 đòi Java 25. CI chạy sẵn việc này.

Trên Windows, emulator Firestore tắt ngay khi thư mục dự án có dấu tiếng Việt. Khi đó chép `firebase.json` và `firestore.rules` sang thư mục không dấu, chạy `emulators:exec` ở đó, với lệnh test tự `cd` về dự án.

## Giới hạn đã biết

- **App không chứng minh được báo cáo gắn với cuộc gọi thật.** Người sửa app vẫn khai được `cuoc_goi`. Bản dùng Cloud Function cũng vậy.
- **Email dùng một lần vẫn lọt.** Tạo ba tài khoản khó hơn không cần xác minh, nhưng không phải là không làm được. Đặt `tin_cay` nhỏ trong `accounts/<uid>` bằng tay để giảm trọng số người phá.
- **Xoá tài khoản để lại bản ghi `accounts/<uid>`** gồm mã người dùng, ngày tạo và bộ đếm, không có email hay số điện thoại. Cho xoá nốt thì ai cũng tự đặt lại được hạn mức.
- **Hạn mức miễn phí dùng chung cho cả project.** Hết thì người dùng thấy lỗi mạng tới ngày hôm sau, không phát sinh tiền.
- Trang web để yêu cầu xoá tài khoản mà Google Play đòi: `site/delete-account.html`.
