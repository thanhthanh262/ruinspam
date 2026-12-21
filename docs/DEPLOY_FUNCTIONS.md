# Triển khai Cloud Function và đăng nhập Google

Làm một lần. Sau bước này đường ghi của kho số cộng đồng mới sống được.
Viết ngày 21/12/2026. Chưa ai chạy hết các bước này, nên nếu vướng ở đâu thì ghi lại vào đây.

## 0. Cần có

```bash
node -v            # phải từ 22 trở lên
python --version   # cần Python 3, CLI tự dựng venv để đóng gói function
npm install -g firebase-tools
firebase login
```

Node 20 không chạy được: firebase-tools 16 báo `incompatible with Node.js v20`.
Trên Windows nhớ tích **Add Python to PATH** lúc cài Python.

## 1. Lấy Project ID

Firebase Console > bánh răng > **Project settings** > dòng **Project ID**.

Đây là chuỗi chữ, không phải số 450142084174 (đó là project *number*). Hai cái khác nhau, dùng nhầm là endpoint sai.

Ghi lại, gọi là `<PROJECT_ID>` trong các bước sau.

## 2. Bật Firestore

Firebase Console > **Firestore Database** > **Create database**.

- Chế độ: **Production mode**. Quy tắc trong `firestore.rules` chặn mọi truy cập thẳng từ client, nên chọn production là đúng.
- Vị trí: `asia-southeast1` cho gần người dùng Việt Nam. **Không đổi được sau khi tạo.**

## 3. Tạo OAuth client

Đây là bước dễ sai nhất. Cần **hai** client id, không phải một.

### 3.1. Màn hình đồng ý

Google Cloud Console > **APIs & Services** > **OAuth consent screen**.

- User type: **External**
- Điền tên app, email hỗ trợ, email liên hệ
- Scope: chỉ `email` và `profile`. Đây là scope không nhạy cảm nên **không phải qua vòng thẩm định** của Google
- Để ở chế độ **Testing** thì chỉ tài khoản trong danh sách test đăng nhập được, tối đa 100. Muốn mở cho mọi người thì bấm **Publish app**

### 3.2. Client id kiểu Web

**Credentials** > **Create credentials** > **OAuth client ID** > Application type: **Web application**.

Không cần điền redirect URI. Chuỗi sinh ra có dạng `123456789-abc.apps.googleusercontent.com`.

Chuỗi này dùng ở hai nơi:
- `serverClientId` trong `GoogleIdTokenSource` (phía app)
- Tham số `GOOGLE_CLIENT_ID` của function (phía server, để kiểm `aud` của token)

Phải là **cùng một chuỗi** ở cả hai nơi, nếu không function luôn trả 401.

### 3.3. Client id kiểu Android

**Create credentials** > **OAuth client ID** > Application type: **Android**.

- Package name: `vn.thanh.chandauso`
- SHA-1: lấy theo mục 3.4

App không đọc chuỗi này, nhưng thiếu nó thì Google từ chối ngay trên máy.

### 3.4. Lấy SHA-1

Cần **ba** vân tay, mỗi cái một client id Android riêng (hoặc thêm dần vào cùng project):

Khoá debug, để chạy thử trên máy mình:

```bash
keytool -list -v -keystore ~/.android/debug.keystore \
  -alias androiddebugkey -storepass android -keypass android | grep SHA1
```

Khoá release, dùng cho bản thử Firebase App Distribution:

```bash
keytool -list -v -keystore duong/dan/release.jks -alias <ALIAS> | grep SHA1
```

Khoá Play App Signing, **chỉ có sau khi tải bản đầu lên Play**: Play Console > **Test and release** > **Setup** > **App signing** > SHA-1 của *App signing key certificate*.

Cái thứ ba là chỗ hay sập nhất: Play ký lại app bằng khoá của họ, nên chữ ký bản trên Play **khác** bản bạn tự ký. Đăng nhập chạy ngon ở bản thử rồi chết ở bản Play là vì quên vân tay này.

## 4. Sửa project id trong app

`lib/services/report.dart`, dòng đầu:

```dart
const firebaseProjectId = 'ruinspam';
```

Đổi `ruinspam` thành `<PROJECT_ID>` thật. Endpoint được dựng từ đây.

Và điền client id Web vào chỗ khởi tạo `GoogleIdTokenSource(...)` khi nối vào giao diện.

## 5. Deploy

```bash
firebase use --add            # chọn <PROJECT_ID>, đặt alias "prod"
firebase deploy --only firestore:rules,firestore:indexes
firebase deploy --only functions
```

`functions/.env.ruinspam` đã có sẵn trong repo với `GOOGLE_CLIENT_ID`, nên CLI **không hỏi gì**. Client id không phải bí mật nên commit được; `.gitignore` chỉ chặn `functions/.env` chứ không chặn `functions/.env.<PROJECT_ID>`.

Lệnh deploy function mất năm tới mười phút lần đầu và có thể xin bật thêm API của Google Cloud. Xong thì nó in `Function URL (report(asia-southeast1)): https://...`.

Đừng bỏ qua `firestore:indexes`. Function đếm báo cáo trong ngày bằng truy vấn lọc theo `tai_khoan` và `ngay` cùng lúc, Firestore bắt buộc phải có composite index cho kiểu truy vấn này. Thiếu index thì hạn mức mỗi ngày không chạy và function trả lỗi.

## 6. Kiểm thử

Function cố ý để công khai: ai gọi cũng được, việc xác thực nằm trong code. Gọi không kèm token phải bị từ chối:

```bash
curl -i -X POST -H 'Content-Type: application/json' -d '{}' \
  https://asia-southeast1-<PROJECT_ID>.cloudfunctions.net/report
```

Mong đợi `HTTP/2 401` và body `{"loi":"token khong hop le"}`.

**Phải có `-d '{}'`.** Thiếu nó thì curl gửi POST không kèm `Content-Length`, và Google Front End trả `411 Length Required` trước khi chạm tới function. Gặp 411 nghĩa là địa chỉ có thật và có thứ gì đó đang phục vụ ở đó, chỉ là lệnh sai.

Token bịa cũng phải 401:

```bash
curl -i -X POST -H 'Content-Type: application/json' \
  -H 'Authorization: Bearer bia-dat' -d '{}' \
  https://asia-southeast1-<PROJECT_ID>.cloudfunctions.net/report
```

Ra 401 ở cả hai lệnh nghĩa là function đã sống và đang kiểm token. Muốn thử đường thành công thì phải có ID token thật, dễ nhất là chạy app trên máy sau khi nối giao diện.

Xem log: `firebase functions:log --only report`

## 6b. Cần kiểm ngay sau lần deploy đầu

```bash
firebase functions:list --project ruinspam
```

Tên tài nguyên của Cloud Functions không nhận dấu gạch dưới. Hàm Python tên `delete_account` **có thể bị đổi thành `delete-account`** khi deploy. Nếu danh sách in ra `delete-account` thì `lib/services/report.dart` đang gọi sai đường dẫn và phải sửa chuỗi `'delete_account'` trong `deleteAccount()`. Hàm `report` không có gạch dưới nên không dính.

Chưa ai xác nhận điểm này, vì chưa lần deploy nào chạy xong.

## 7. Những chỗ dễ sai

| Hiện tượng | Nguyên nhân thường gặp |
| --- | --- |
| Luôn 401 dù đã đăng nhập được | `GOOGLE_CLIENT_ID` của function khác `serverClientId` trong app |
| Đăng nhập hiện lỗi ngay trên máy | Thiếu client id Android, hoặc sai SHA-1, hoặc sai package name |
| Chạy tốt bản thử, chết bản trên Play | Quên SHA-1 của Play App Signing |
| 500 khi báo cáo | Thiếu composite index, xem bước 5 |
| Deploy bị từ chối quyền gọi công khai | Chính sách tổ chức chặn `allUsers` trên Cloud Run. Tài khoản cá nhân thường không gặp |
| Chỉ mình đăng nhập được, người khác không | Màn hình đồng ý còn ở chế độ Testing, chưa Publish |

## 7b. Deploy từ CI (hiện chưa dùng được)

Đã thử ngày 21/12/2026 bằng `.github/workflows/deploy-functions.yml` với secret `FIREBASE_SERVICE_ACCOUNT`. Thất bại ngay bước đầu:

```
HTTP Error: 403, Permission denied to get service [firestore.googleapis.com]
```

Service account đó được tạo cho App Distribution nên không có quyền deploy. Muốn CI deploy được thì phải cấp thêm cho nó, trong Google Cloud Console > IAM:

| Vai trò | Để làm gì |
| --- | --- |
| Firebase Admin | Quy tắc và index Firestore |
| Cloud Functions Admin | Tạo và sửa function |
| Cloud Run Admin | Function thế hệ 2 chạy trên Cloud Run |
| Service Account User | Để deploy thay mặt service account chạy function |
| Cloud Build Editor | Đóng gói function |
| Artifact Registry Writer | Lưu ảnh đã đóng gói |
| Service Usage Consumer | Kiểm tra API đã bật chưa |

Cân nhắc trước khi cấp: file JSON của service account này nằm trong secret của GitHub và đang dùng chung cho App Distribution. Cấp thêm bảy vai trò trên là nếu nó lộ, người lấy được có thể sửa cả function lẫn quy tắc Firestore. Với dự án một người, deploy bằng tay từ máy an toàn hơn và cũng không mất thêm thời gian.

## 8. Sau khi deploy xong

Job `.github/workflows/community.yml` chạy 2h17 sáng mỗi ngày, cần secret `FIREBASE_SERVICE_ACCOUNT` có quyền đọc Firestore. Secret này đã có sẵn cho App Distribution; kiểm lại xem service account đó có vai trò đọc Firestore chưa, nếu chưa thì cấp thêm **Cloud Datastore User** trong IAM.
