# Kho số bị báo spam (cộng đồng)

Quyết định ngày 21/12/2026: **cảnh báo chứ không chặn**, **bắt đăng nhập**, **sẽ lên Google Play công khai**.

Đổi ngày 22/12/2026: đăng nhập bằng **email và mật khẩu** thay cho Google, và **bỏ Cloud Function** vì gói Spark không chạy được. Cách bật: [ACCOUNTS.md](ACCOUNTS.md).

## Đã cài đặt tới đâu

| Phần | Trạng thái |
| --- | --- |
| Đường đọc: tải kho từ Firestore, bảng `community_numbers`, Kotlin cảnh báo | Xong |
| Bộ chấm điểm `functions/scoring.py` | Xong, có test |
| Kiểm báo cáo bằng `firestore.rules` | Xong, test với emulator, **chưa deploy** |
| Client gửi báo cáo `lib/services/report.dart` | Xong, có test |
| Tài khoản email và mật khẩu `lib/services/auth.dart` | Xong, test với emulator, **chưa chạy trên máy thật** |
| Job xuất bản theo lịch `.github/workflows/community.yml` | Viết xong, chưa chạy |
| Giao diện báo spam và đăng nhập | Xong |
| Khiếu nại trong app, gỡ nhãn khi chủ số chứng minh được | Xong |
| Hàng đợi kiểm duyệt | Chưa làm |

Còn phải làm bằng tay trước khi chạy được: các bước trong [ACCOUNTS.md](ACCOUNTS.md).

## Vì sao không gọi mạng lúc có cuộc gọi

Android cho service tối đa 5 giây, và máy không đổ chuông cho tới khi service trả lời. Gọi API lúc đó là mỗi cuộc gọi trễ chuông vài giây trên mạng kém, kể cả cuộc gọi sạch. Vì vậy đường đọc và đường ghi tách hẳn nhau.

```
Báo spam:   App ──HTTPS──► Firestore (rules kiểm) ──► job GitHub Actions (hằng ngày)
                                                                      │
                                                            kho/cong_dong trong Firestore
                                                                      │
Lúc có cuộc gọi:   BlockScreeningService ──► SQLite (đã đồng bộ sẵn) ─┘
```

Đường đọc: `lib/data/community.dart` hỏi `version` của document `kho/cong_dong`, khác bản trên máy mới tải. Chỉ tài khoản đã xác minh email đọc được. Không thêm Firebase SDK vào app, chi phí Firestore không phụ thuộc số cuộc gọi.

## Thực thể mới, không dùng bảng `rules`

`Rule` là tiền tố cộng số chữ số, dùng để **chặn**. Số cộng đồng là một số cụ thể kèm số đếm, dùng để **cảnh báo**. Gộp chung sẽ phá `covers()` và `checkRule()`.

Bảng mới `community_numbers`:

| Cột | Kiểu | Ghi chú |
| --- | --- | --- |
| `so` | TEXT PK | Đã chuẩn hoá bằng `normalizePhone` |
| `so_nguoi_bao` | INTEGER | Số thiết bị khác nhau, không phải số lượt báo |
| `diem` | REAL | Điểm đã tính sẵn ở server |
| `trang_thai` | TEXT | `nghi_ngo` hoặc `spam` |
| `nhan` | TEXT | Nhãn nhiều phiếu nhất: quảng cáo, lừa đảo, đòi nợ, khác |
| `cap_nhat` | INTEGER | Lần báo spam gần nhất, millisecondsSinceEpoch. Khiếu nại và báo loại không tính |
| `cung_nhan` | INTEGER | Bao nhiêu người báo chọn đúng `nhan`. Trống nếu file từ bộ chấm cũ |

Flutter tạo và nâng cấp schema, Kotlin chỉ đọc — giữ đúng quy ước trong ARCHITECTURE.md. Kotlin tra bảng này sau khi `PrefixMatcher` không khớp quy tắc nào.

## Bộ rule đánh giá

Chạy ở server, không chạy trên máy. App chỉ nhận kết quả.

Mã nguồn: `functions/scoring.py`, test ở `tool/test_scoring.py`. Việc chấm điểm nằm ở job theo lịch chứ không nằm ở lúc nhận báo cáo, để một báo cáo ác ý không đổi được trạng thái một số ngay lập tức.

**Trọng số**

| Nguồn | Trọng số | Lý do |
| --- | --- | --- |
| Báo kèm cuộc gọi thật app ghi nhận trong 7 ngày | 1,0 | Khó giả mạo |
| Nhập tay số chưa từng gọi đến | 0,25 | Dễ bị lạm dụng nhất |
| Tài khoản tạo dưới 3 ngày | nhân 0,3 | Chống tài khoản dùng một lần |
| Báo "không phải spam" | −0,8 | Cơ chế phản biện |

**Điều kiện cứng**

- Một tài khoản chỉ tính một lần cho một số.
- Tối đa 10 báo cáo mỗi tài khoản mỗi ngày.
- Dưới 3 tài khoản khác nhau thì số không ra khỏi trạng thái chưa đủ dữ liệu, dù điểm bao nhiêu.
- Allowlist không bao giờ bị gắn nhãn: 113, 114, 115, 111, tổng đài nhà mạng, hotline ngân hàng đã xác minh.
- Tài khoản có trên 30% báo cáo bị phản biện thì hạ trọng số còn 0,2.

**Điểm và trạng thái**

```
diem = Σ(trọng số × 0,5^(số ngày / 90)) − 0,8 × Σ(phản biện)
```

Suy giảm theo thời gian là bắt buộc: số bị thu hồi rồi cấp lại cho người khác.

| Điểm | Trạng thái | App làm gì |
| --- | --- | --- |
| < 2, hoặc dưới 3 người báo | Chưa đủ dữ liệu | Không vào kho |
| 2 đến dưới 6 | `nghi_ngo` | Hiện màn hình cảnh báo, vẫn đổ chuông |
| Từ 6 | `spam` | Cảnh báo đậm, vẫn đổ chuông |

## Loại người gọi

Ngoài báo spam, người dùng báo được một số là ngân hàng, chứng khoán, bệnh viện, giao hàng... Danh sách mã nằm ở `callerKinds` (`lib/models/caller.dart`) và phải trùng `firestore.rules`, `functions/scoring.py`, `CallerInfo.kt`; `tool/test_scoring.py` kiểm điều này.

- **Ghi:** dùng chung collection `reports`, vẫn một báo cáo cho mỗi số và chung hạn mức. `nhan` là loại, `phan_bien` bắt buộc `true` để không bộ chấm điểm nào tính nhầm thành báo spam.
- **Chấm:** `tong_hop_loai`. Cần 3 tài khoản cùng loại, trọng số từ 2, và chiếm ít nhất 75% trọng số tính cả báo spam. Số đã có nhãn spam thì không có loại.
- **Xuất:** khoá `loai` trong kho, tách khỏi `numbers`. Bật mọi loại từ 26/12/2026 (`LOAI_CONG_BO`). Trên máy là bảng `community_kinds`.
- **Hiện:** luôn là "Được người dùng báo là", kèm số người báo và "chưa xác minh". Ba tài khoản giả vẫn đủ để gắn loại sai cho một số, nên không được trình bày như xác nhận an toàn.
- **Khác** (`loai_khac`): không công bố và không hiện lúc có cuộc gọi, nhưng là phiếu chống khi chấm các loại còn lại.
- **Chi tiết** (`chi_tiet`, không bắt buộc, mọi loại): chữ người dùng tự gõ, có thể chứa thông tin riêng. Chỉ chủ dự án đọc trong Firestore Console, không được đưa vào kho.
- Không có loại công an hay cơ quan nhà nước, vì đó là vai kẻ lừa đảo hay đóng nhất.

Tên người dùng tự đặt nằm ở bảng `callers`, chỉ trên máy, không có đường gửi lên server.

**Thứ tự phát hành:** bộ chấm điểm mới phải lên `main` và `firestore.rules` mới phải được deploy trước khi app gửi được loại. Chưa deploy thì app báo lỗi khi gửi, còn tên và loại vẫn lưu trên máy.

## Khiếu nại

- **Trong app** (`lib/ui/complaint_screen.dart`): gửi báo cáo `nhan: khac`, `phan_bien: true`, lý do nằm trong `chi_tiet`. Trừ điểm theo công thức ở trên. Chỉ nặng 1,0 khi máy từng nhận cuộc gọi từ số đó. Người chọn là chủ số thì app chuyển sang email, không gửi phiếu.
- **Chủ số gửi email kèm bằng chứng:** phản hồi trong 2 ngày làm việc, có kết quả trong 10 ngày, gia hạn một lần tối đa 10 ngày và phải báo lý do. Đây là mốc ngắn nhất (yêu cầu chỉnh sửa) ở Điều 5 Nghị định 356/2025/NĐ-CP; phản đối là 15 ngày, xoá là 20 ngày. Đồng ý gỡ thì vào Firestore Console, tạo document trong collection `go_nhan` với ID là số điện thoại (ví dụ `0877123456`), không cần trường nào. Lần chấm kế tiếp bỏ mọi báo cáo có trước lúc tạo. Muốn gỡ lần nữa thì xoá document rồi tạo lại.
- Người dùng đọc điều kiện hợp lệ ở bài `validComplaint` trong `lib/ui/guides.dart`. Nhận ảnh màn Số điện thoại trên VNeID, ảnh thông tin thuê bao trong app nhà mạng, hợp đồng hoặc hoá đơn cước. Chỉ duyệt khi đọc rõ và ghi đúng số đang khiếu nại.
- Ảnh chụp màn hình dễ bị sửa, và theo hướng dẫn công khai thì màn Số điện thoại trên VNeID chỉ hiện nhà mạng và số, không có tên. Trước khi duyệt nên gọi vào chính số đó để xác nhận người gửi email đang giữ số.
- Chỉ mở ảnh khi người gửi đã tự gõ ĐỒNG Ý (Điều 6 cấm đặt sẵn mặc định đồng ý). Giữ lại thư đồng ý để chứng minh, xoá ảnh khi có kết quả. Ảnh thẻ căn cước là dữ liệu nhạy cảm (Điều 4): xoá, không dùng, xin bằng chứng khác.
- Từ chối cũng phải trả lời kèm lý do.
- Rules không mở `go_nhan`, nên app không đọc hay ghi được.
- Khiếu nại không đổi số lượt lấy từ Trang Trắng, vì bộ đó chỉ để tra cứu và không qua bộ chấm điểm.

## Hiển thị lúc có cuộc gọi

Tài liệu Android khuyên app làm caller ID thì mở một activity từ `onScreenCall()`. Nội dung: số, số người đã báo, nhãn, và nút "Không phải spam" để phản biện ngay.

Không chặn, theo quyết định ngày 21/12. Dữ liệu cộng đồng sai thì hậu quả là mất cuộc gọi thật, nặng hơn nhiều so với nghe nhầm một cuộc quảng cáo.

## Thay đổi kéo theo

- **Nhật ký phải ghi cả cuộc gọi không bị chặn.** Hiện chỉ ghi cuộc bị chặn, nên không có gì để gắn báo cáo vào. Đây là dữ liệu nhạy cảm, chỉ lưu trên máy, tự xoá sau 7 ngày, đủ cho điều kiện trọng số 1,0.
- **Đăng nhập email và mật khẩu.** Gọi REST API của Firebase Authentication, không thêm `firebase_auth`. App vẫn không có Firebase SDK.
- **Xoá tài khoản trong app.** Google Play bắt buộc với app có đăng nhập. Xoá tài khoản phải xoá luôn báo cáo của người đó và tính lại điểm các số liên quan.

## Google Play và pháp lý

Chọn công khai trên Play nên ba việc sau thành bắt buộc, không còn là tuỳ chọn:

| Yêu cầu | Việc phải làm |
| --- | --- |
| Nội dung do người dùng tạo | Cần cơ chế báo cáo nội dung sai và kiểm duyệt. Hàng đợi review thủ công cho số bị tranh chấp |
| App có đăng nhập | Xoá tài khoản ngay trong app, và một đường dẫn web để xoá |
| Luật 91/2025/QH15, Nghị định 356/2025/NĐ-CP | Số điện thoại là dữ liệu cá nhân. Cần đường khiếu nại gỡ nhãn, và `site/privacy.html` phải nói rõ thu thập gì |

Kho không nằm trong repo hay trang công khai. Nó chỉ chứa số đã qua ngưỡng mà quá nửa người báo nói là lừa đảo, kèm số đếm, không kèm ai đã báo. Bản phát hành công khai bật phần cộng đồng (chủ dự án chọn ngày 26/12/2026); muốn tắt thì thêm `--dart-define=CONG_DONG=false` vào `release.yml`.

## Chưa quyết

- Ngưỡng 3 người và mốc điểm 2/6 là phỏng đoán cho lượng người dùng nhỏ. Phải chỉnh lại sau khi có dữ liệu thật.
- Kho vượt 1 MB thì phải chia nhiều document; `tool/community.py` sẽ báo lỗi.
- Tín hiệu tự động chưa dùng: cuộc gọi dưới 10 giây, và một số gọi nhiều người dùng khác nhau trong 24 giờ. Cái thứ hai là vân tay rõ nhất của telesales nhưng cần gửi thêm dữ liệu lên server.
