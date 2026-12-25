# Luồng có đụng tới quyền và tác dụng phụ

Chỉ ghi những luồng chạm tới phân quyền, toàn vẹn dữ liệu, tác dụng phụ ra ngoài, tiền,
quyền riêng tư hoặc an toàn vận hành. Các luồng giao diện thuần không nằm ở đây.

---

## F1 — Chặn một cuộc gọi đến

**Tác nhân:** Android Telecom (không phải người dùng).
**Điều kiện trước:** app giữ vai trò `ROLE_CALL_SCREENING`.
**Kết quả thành công:** cuộc gọi bị từ chối trước khi đổ chuông, có bản ghi trong `block_log`.

| # | Bước | Nơi chạy | Kiểm quyền | Tác dụng phụ |
|---|---|---|---|---|
| 1 | Hệ thống bind `BlockScreeningService` | Android | `BIND_SCREENING_SERVICE` — **chỉ hệ thống** bind được | — |
| 2 | `onScreenCall(details)` lấy `details.handle` | Kotlin | Không | — |
| 3 | `RuleStore.check(number)` mở `ruinspam.db` | Kotlin, cùng UID | Không — cùng tiến trình app | Ghi `seen_log` (giữ 50 dòng gần nhất), ghi `block_log` nếu chặn |
| 4 | Trả `CallResponse` | Kotlin → Android | Không | **Từ chối cuộc gọi**, có thể ẩn khỏi nhật ký nếu bật `skip_call_log` |
| 5 | Nếu không bị chặn và số có trong `callers`, `community_numbers` hoặc `community_kinds` → thông báo tên, cảnh báo hoặc loại | Kotlin | `POST_NOTIFICATIONS` (API 33+), kiểm bằng `canNotify()`. App xin quyền một lần khi kho cộng đồng bắt đầu có số (`AppState._askNotifications`) | Hiện thông báo |

**Ca từ chối cần kiểm:** số nằm trong `whitelist` phải **không** bị chặn dù khớp quy tắc
(`RuleStore.check`: `blocked = rule.takeIf { s.enabled && n !in s.allowed }`). Khi
`settings.enabled = '0'`, mọi cuộc gọi phải qua.

**Chống hỏng:** mọi ngoại lệ trong bước 3 đều bị nuốt và trả về "cho qua"
(`BlockScreeningService.onScreenCall` catch). Chủ ý: thà lọt một cuộc gọi rác còn hơn để
hệ thống chờ hết giờ. Hệ quả rà soát: **một lỗi DB làm việc chặn im lặng ngừng hoạt động**,
người dùng không được báo gì.

---

## F2 — Gửi một báo cáo spam

**Tác nhân:** người dùng đã đăng nhập.
**Điều kiện trước:** có tài khoản, **email đã xác minh**, chưa dùng hết 10 báo cáo/24 giờ.
**Kết quả thành công:** một document trong `reports/<uid>_<số>`, bộ đếm `accounts/<uid>.dem` tăng 1.

| # | Bước | Nơi chạy | Kiểm quyền | Tác dụng phụ |
|---|---|---|---|---|
| 1 | Lấy ID token; nếu chưa `verified` thì làm mới token một lần | App | Đọc claim, **không kiểm chữ ký** — chỉ để vẽ giao diện | — |
| 2 | Chặn tại chỗ nếu chưa đăng nhập / chưa xác minh | App | Kiểm phía client, **có thể bỏ qua được** | — |
| 3 | `:batchGet accounts/<uid>` để đọc bộ đếm và **giờ của server** | App → Firestore | `allow get: laChu(uid)` | — |
| 4 | Nếu `dem >= 10` → dừng với `quaHanMuc` | App | Kiểm phía client, **có thể bỏ qua được** | — |
| 5 | `:commit` hai write trong **một giao dịch**: tăng bộ đếm + ghi báo cáo | App → Firestore | **`firestore.rules` — lớp kiểm thật** | Ghi 2 document |

**Kiểm thật ở bước 5** (`firestore.rules`):
- `laChu(uid)` — uid trong dữ liệu phải trùng uid trong token.
- `daXacMinh()` — `request.auth.token.email_verified == true`. Không có bước này thì một người
  tạo hàng loạt email bịa là đủ ba "người báo" để gắn nhãn số của người khác.
- `soHopLe()` — `^[+]?[0-9]{3,15}$`.
- `id == tai_khoan + '_' + so` — mỗi tài khoản một báo cáo cho mỗi số.
- `ngay == request.time` — không cho khai khống thời điểm.
- `daDem()` dùng `getAfter(...)` — bắt buộc bộ đếm trong **cùng commit** phải trỏ `so_cuoi`
  đúng số đang báo. Đây là thứ ràng mỗi lần tăng bộ đếm chỉ mở đường cho đúng một báo cáo.
- `conHan()` / `ngayMoi()` — `dem <= 10`, hoặc đặt lại khi đã qua 24 giờ tính từ `moc`.

**Ca từ chối cần kiểm:** chưa xác minh email → từ chối; `dem` nhảy quá 1 → từ chối; sửa
`accounts.tao` → từ chối; **xoá** `accounts/<uid>` → từ chối (xoá rồi tạo lại là đặt lại
được hạn mức). Test: `test/emulator_test.dart`, chạy trong job `rules` của CI.

---

## F3 — Xoá toàn bộ báo cáo của mình

**Tác nhân:** người dùng đã đăng nhập (không cần email đã xác minh).

| # | Bước | Kiểm quyền | Tác dụng phụ |
|---|---|---|---|
| 1 | `:runQuery` lấy `__name__` các báo cáo có `tai_khoan == uid`, theo trang 200 | `allow get, list: laChu(resource.data.tai_khoan)` | — |
| 2 | `:commit` xoá theo lô, lặp đến hết | `allow delete: laChu(...)` | Xoá document |
| 3 | Đặt `accounts/<uid>.so_cuoi = ''`, **giữ nguyên** `dem` và `moc` | `xoaSoCuoi()` — chỉ cho đổi đúng `so_cuoi` về rỗng | Ghi 1 document |

Bước 3 là chủ ý: bản ghi hạn mức ở lại để không ai tự đặt lại hạn mức bằng cách xoá dữ liệu.

---

## F4 — Xoá tài khoản

**Tác nhân:** người dùng, ngay sau khi nhập lại mật khẩu.
**Bắt buộc với Google Play** vì app có đăng nhập.

`AppState.deleteAccount(password)` làm đúng thứ tự, và thứ tự này là bắt buộc:

| # | Bước | Vì sao phải theo thứ tự này |
|---|---|---|
| 1 | `signIn(email, password)` | Firebase chỉ cho xoá ngay sau khi đăng nhập |
| 2 | `deleteReports()` — toàn bộ F3 | **Xoá tài khoản trước thì không còn quyền xoá báo cáo nữa**: `allow delete` đòi `laChu(resource.data.tai_khoan)`, mà uid đã biến mất |
| 3 | `auth.delete()` **chỉ khi bước 2 thành công** | Nếu xoá báo cáo hỏng, tài khoản được giữ lại để thử lại |

Sau khi xong, `accounts/<uid>` **vẫn còn** với `so_cuoi = ''`, giữ nguyên `tao`, `dem`, `moc`.
Đây là chủ ý chống lạm dụng và đã được nói rõ trong `site/privacy.html`: *"Chúng tôi giữ lại
một mã tài khoản ngẫu nhiên, ngày tạo và số lần báo để chống lạm dụng."*

Hệ quả cần biết khi rà soát: `tool/community.py` bỏ qua báo cáo không tìm thấy `accounts`
tương ứng (`if tk is None: continue`), nên bản ghi còn lại này không làm sai lệch điểm —
báo cáo đã xoá rồi, chỉ còn vỏ tài khoản.

---

## F5 — Chấm điểm và phát hành kho cộng đồng (chạy theo lịch)

**Tác nhân:** GitHub Actions, 19:17 UTC hằng ngày. Chi tiết: [cron.md](cron.md).

| # | Bước | Kiểm quyền | Tác dụng phụ |
|---|---|---|---|
| 1 | Đọc toàn bộ `reports` và `accounts` bằng service account | Bỏ qua `firestore.rules` (quyền admin) | — |
| 2 | `scoring.tong_hop` chấm điểm theo số | — | — |
| 3 | Chỉ giữ số mà quá nửa người báo nói là lừa đảo | — | — |
| 4 | Ghi document `kho/cong_dong` | Vai trò Cloud Datastore User | Chỉ tài khoản đã xác minh đọc được |

Ràng buộc chấm điểm: tối thiểu **3 tài khoản khác nhau**, mỗi tài khoản chỉ tính một lần
(lấy báo cáo nặng nhất), báo từ cuộc gọi thật nặng gấp 4 lần số nhập tay, tài khoản dưới 3
ngày tuổi chỉ còn 0,3 trọng số, suy giảm một nửa sau 90 ngày, phản biện trừ 0,8. Tuổi tài
khoản và `tin_cay` lấy từ `accounts` chứ không từ báo cáo, **vì báo cáo do client ghi**.

---

## F6 — Máy người dùng tải bộ đầu số / số tổ chức

Kho cộng đồng đi đường khác: `CommunityRepository` đọc `kho/cong_dong` trong Firestore bằng token
đã xác minh email, nhiều nhất một lần mỗi ngày. Đăng xuất thì xoá kho trên máy.

**Tác nhân:** app, khi người dùng mở hoặc bấm cập nhật.

| # | Bước | Kiểm | Tác dụng phụ |
|---|---|---|---|
| 1 | `GET manifest.json` từ Firebase Hosting | HTTPS; kiểm `version` là int, `sha256` là string | — |
| 2 | Bỏ qua nếu `version <= current` | — | — |
| 3 | `GET` file dữ liệu | **Đối chiếu SHA-256 với manifest** | — |
| 4 | Kiểm schema và `version` khớp manifest | Ném `FormatException` nếu lệch | — |
| 5 | Ghi file `.tmp` rồi `rename` | Thay thế nguyên tử | Ghi cache |

Đây là ranh giới tin cậy duy nhất ngoài Firestore có kiểm chủ động. Nội dung tải về không
được tin cho tới khi băm khớp **và** schema hợp lệ. Lưu ý: SHA-256 chống sửa đổi trên đường
truyền, **không** chống việc chính kho phát hành bị đầu độc — manifest và dữ liệu cùng một nguồn.

---

## F7 — Mua Pro

**Tác nhân:** người dùng.

| # | Bước | Kiểm quyền | Tác dụng phụ |
|---|---|---|---|
| 1 | `queryProductDetails({'pro_yearly'})` | Google Play | — |
| 2 | `buyNonConsumable` | Google Play xử lý thanh toán | Tính tiền |
| 3 | `purchaseStream` báo `purchased`/`restored` | **Không xác minh biên nhận** | Gọi `onPro()` |
| 4 | `unlockPro()` ghi `settings.pro = '1'` | Không | Ghi SQLite cục bộ, bật lại phần đã tắt khi hết hạn |
| 5 | `completePurchase(p)` | Bắt buộc, nếu không Google hoàn tiền sau 3 ngày | — |
| 6 | Mỗi lần mở app: `ProStore.active()` rồi `syncPro()` | Hỏi Google Play | Hết hạn thì tắt phần vượt mức miễn phí |

**Đây là rủi ro R1.** Không có server nào xác minh biên nhận, và trạng thái Pro chỉ là một
dòng trong SQLite. Giới hạn bản miễn phí (3 quy tắc, 1 bộ dựng sẵn) được thực thi hoàn toàn
ở client. Chấp nhận được hay không là quyết định kinh doanh, nhưng phải là quyết định có ý thức.

---

## F8 — Người dùng bấm vào một liên kết lạ

**Tác nhân:** người dùng, từ app nhắn tin bất kỳ.
**Chạy hoàn toàn offline** — `checkUrl` không gọi mạng.

Ba đường vào: `ACTION_VIEW` (hiếm khi kích hoạt từ Android 12 vì link đi thẳng tới trình
duyệt mặc định), `ACTION_PROCESS_TEXT` (bôi đen chữ), `ACTION_SEND` (chia sẻ).

| # | Bước | Kiểm | Tác dụng phụ |
|---|---|---|---|
| 1 | `MainActivity` đọc URL từ intent, giới hạn `MAX_URL = 4096` | Chặn chuỗi quá dài | — |
| 2 | Flutter lấy qua `takeUrl`, hoặc `extractUrl` từ văn bản chia sẻ | Chỉ nhận chuỗi có sẵn `http://`/`https://` | — |
| 3 | `checkUrl` chấm điểm bằng dữ liệu tĩnh | Không gọi mạng | — |
| 4 | Hiện màn cảnh báo | — | — |
| 5 | Nếu người dùng vẫn mở: `openUrl` dựng chooser **loại chính app ra** | `EXTRA_EXCLUDE_COMPONENTS` | Mở trình duyệt |

Bước 5 quan trọng: nếu không loại chính mình ra, app sẽ tự nhận lại liên kết và lặp vô hạn.

**Khe hở đã biết:** khi app đang mở mà người dùng **chưa qua onboarding**, cú bấm liên kết
bị bỏ qua, vì chỉ `HomeScreen` đăng ký listener. Trường hợp mở từ liên kết lúc app chưa
chạy đã được xử lý trong `main.dart`.
