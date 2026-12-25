# Kiến trúc chức năng — Android

Nền tảng chính. Yêu cầu nghiệp vụ: [brd.md](brd.md). Hiện trạng kỹ thuật:
[architecture.md](architecture.md). Bản iOS khác hẳn: [functional-ios.md](functional-ios.md).

## Vì sao Android là nền tảng chính

`CallScreeningService` cho app **quyết định từng cuộc gọi tại thời điểm cuộc gọi đến**. Đây
là thứ duy nhất làm được quy tắc *tiền tố + số chữ số* mà không phải liệt kê từng số. Toàn bộ
mô hình dữ liệu của sản phẩm dựa trên khả năng này; iOS không có nó (xem `functional-ios.md`).

**Lưu ý về khác biệt hoá.** Bản thân việc chặn theo đầu số **không phải lợi thế riêng**:
Truecaller Premium đã có chặn theo dải số, trên cả Android lẫn iOS. Khác biệt thật của
RuinSpam nằm ở chỗ làm được điều đó **mà không xin quyền danh bạ, không xin nhật ký cuộc gọi,
không bắt tạo tài khoản, và không có quảng cáo bám theo người dùng** — cộng với chống giả mạo
tổng đài Việt Nam, thứ Truecaller không làm. Mọi thông điệp sản phẩm phải dựa vào vế sau.

## Bốn kho dữ liệu, bốn mục đích khác nhau

Tách bạch bốn kho là quyết định kiến trúc quan trọng nhất của vòng này. Trước đây bảng
`rules` gánh cả việc chặn lẫn bộ dựng sẵn; bộ số uy tín là **dữ liệu ngược chiều** nên không
thể dùng chung bảng.

| Kho | Bản chất | Nguồn | Tác động khi khớp | Pro? |
|---|---|---|---|---|
| **Quy tắc chặn** (`rules`) | Người dùng tự khai | Người dùng | **Từ chối cuộc gọi** | Miễn phí 2–3, Pro không giới hạn |
| **Danh sách cho phép** (`whitelist`) | Người dùng tự khai | Người dùng | Bỏ qua mọi quy tắc chặn | Miễn phí |
| **Bộ số uy tín** (mới) | Danh mục nhận diện | Dự án thu thập, có ghi nguồn | **Không bao giờ chặn** + hiện nhãn xanh | **Chỉ Pro** |
| **Kho cộng đồng** (`community_numbers`) | Thống kê báo cáo | Người dùng báo, chấm điểm tập trung | Cảnh báo, **không chặn** | Miễn phí |

Bộ số uy tín cần bảng riêng, không dùng lại `rules`, vì nó mang trường mà `rules` không có:
tên tổ chức, loại tổ chức, nguồn công bố, ngày kiểm chứng.

## Thứ tự quyết định khi có cuộc gọi đến

Thứ tự này là hợp đồng nghiệp vụ, không phải chi tiết cài đặt. Phản mục tiêu P1 (chặn nhầm
số quan trọng) quyết định rằng **mọi thứ cho phép phải đứng trước mọi thứ chặn**.

```
1. Công tắc tổng tắt?            → cho qua, không làm gì
2. Số nằm trong danh bạ?         → hệ điều hành không gọi tới app (BR-02)
3. Số trong danh sách cho phép?  → cho qua
4. Số trong bộ số uy tín?        → cho qua + overlay XANH "<Tổ chức> · tổng đài chính thức"
5. Khớp quy tắc chặn?            → TỪ CHỐI, ghi block_log, không overlay
6. Giống tổng đài uy tín nhưng không khớp? → cho qua + overlay ĐỎ "nghi giả mạo"
7. Có trong kho cộng đồng?       → cho qua + overlay VÀNG "N người báo · <nhãn>"
8. Còn lại                       → cho qua, có thể gợi ý "Chặn số tương tự?"
```

Bước 4 **trước** bước 5 có chủ ý: nếu người dùng lỡ khai một quy tắc phủ lên tổng đài ngân
hàng, bộ số uy tín phải thắng. Đây là giá trị trực tiếp của Pro.

Bước 6 chỉ chạy khi **có Pro**; không có Pro thì bỏ qua 4 và 6.

Khi cuộc gọi được cho qua, tên và loại người dùng tự ghi (`callers`) được hiện trước, rồi tới
cảnh báo spam, rồi tới loại do cộng đồng báo (`community_kinds`). Nếu số có tên riêng mà cũng bị
báo spam thì hiện cả hai. Hiện bằng cửa sổ nổi (`CallerOverlay.kt`), không vẽ được
thì bằng thông báo. Thẻ xanh và đỏ ở trên chưa làm: chưa có bộ số uy tín.

## Chống giả mạo tổng đài (BR-10)

Lõi của Pro. Phát hiện số *trông giống* tổng đài chính thống mà không phải:

| Kiểu giả mạo | Ví dụ |
|---|---|
| Thêm chữ số vào đuôi | `19005454` thật → `190054541` giả |
| Bớt hoặc đổi một chữ số | `1900545415` → `1900545416` |
| Đổi đầu số cố định sang di động | `024xxxxxxx` → `086xxxxxxx` cùng đuôi |
| Thêm tiền tố quốc tế giả | `+84` lặp, `00084` |

Quy tắc chấm: khoảng cách sửa đổi ≤ 1, hoặc khớp đuôi ≥ 6 chữ số với một số uy tín mà toàn
bộ không khớp. Ngưỡng cần hiệu chỉnh trên dữ liệu thật; **phải đặt theo tỷ lệ cảnh báo nhầm,
không theo độ chính xác tổng** — một cảnh báo nhầm với số thật của ngân hàng gây hại hơn
nhiều so với bỏ sót một số giả (R-A).

Toàn bộ phép so khớp chạy **trên máy**, trong `RuleStore`, không gọi mạng — ràng buộc bắt
buộc vì `CallScreeningService` chỉ có vài trăm mili giây trước khi hệ thống chờ hết giờ.

## Hiển thị lúc chuông đổ

Android **không có API hiển thị tên người gọi**. Cách duy nhất là vẽ cửa sổ nổi đè lên màn
hình cuộc gọi bằng `WindowManager` + `SYSTEM_ALERT_WINDOW`, đúng cách Truecaller làm.

Điểm thuận lợi quyết định: từ **Android 11**, app đang giữ `ROLE_CALL_SCREENING` mà xin
`SYSTEM_ALERT_WINDOW` thì **được cấp tự động**, và mất quyền ngay khi mất vai trò. App đã
giữ vai trò đó → không thêm bước nào cho người dùng, không thêm quyền phải khai với Play.

| Màu | Khi nào | Nội dung |
|---|---|---|
| Xanh | Khớp bộ số uy tín | Tên tổ chức + "tổng đài chính thức" |
| Đỏ | Nghi giả mạo | "Không phải số chính thức của \<Tổ chức\>" |
| Vàng | Có trong kho cộng đồng | Số người báo + nhãn |

**Dự phòng bắt buộc:** Xiaomi, Oppo, Vivo thường chặn cửa sổ nổi bằng quyền riêng của hãng
(R-D). Khi không vẽ được, phải lùi về thông báo thường — vốn đã có sẵn cho cảnh báo cộng
đồng. Không được im lặng.

**Thẻ xanh có giá trị thấp hơn tưởng tượng.** Theo Nghị định 91/2020/NĐ-CP, doanh nghiệp VN
gọi ra đã **bắt buộc** gắn tên định danh (Voice Brandname) mua từ nhà mạng — nghĩa là khi
ngân hàng gọi, tên họ đã hiện sẵn, miễn phí với người nhận. Thẻ xanh của ta trùng lặp với
thứ đó (R-K).

Thẻ **đỏ** mới là thứ không ai có: Voice Brandname chỉ hiện tên cho số đã đăng ký, nó
**không cảnh báo được số giả mạo** — kẻ lừa đảo gọi từ số di động thường thì chẳng có gì hiện
ra. Vì vậy ưu tiên phát triển là **đỏ trước, xanh sau**; xanh chỉ tồn tại để làm nền so sánh
cho đỏ và để thực thi BR-07 (không bao giờ chặn số uy tín).

## Phân phối bộ số uy tín

Dùng lại nguyên khuôn đã có của bộ dựng sẵn và kho cộng đồng: JSON trên Firebase Hosting,
`manifest.json` mang version + SHA-256, app đối chiếu băm rồi mới ghi cache, nạp vào SQLite.
Lý do dùng lại: khuôn này đã được kiểm chứng, giữ chi phí bằng không (C1), và service Kotlin
chỉ đọc được SQLite lúc có cuộc gọi nên mọi thứ buộc phải tải sẵn từ trước.

Khác một điểm: tệp này **chỉ tải khi có Pro**. Đây là ranh giới thu phí, nhưng nó là ranh
giới *mềm* — tệp nằm trên URL công khai. Chấp nhận có chủ ý: khoá bằng máy chủ sẽ phá vỡ C1.

## Pro theo tháng và theo năm

| Việc | Cách làm |
|---|---|
| Sản phẩm | Thuê bao `pro` trên Play Console, hai base plan: tháng 10.000 VND, năm 59.000 VND |
| Kiểm trạng thái | `ProStore.active()` hỏi Google Play mỗi lần mở hoặc quay lại app; Play là nguồn sự thật |
| Hết hạn | Khoá bộ số uy tín và chống giả mạo. **Không** xoá quy tắc người dùng đã tạo |
| Vượt hạn mức sau khi hết hạn | Quy tắc thứ 4 và bộ có sẵn thứ 2 trở đi chuyển sang tắt, không xoá; gia hạn thì bật lại |
| Khôi phục | Nút ở màn Pro, cũng gọi `ProStore.active()` |

`settings.pro` chỉ là bản nhớ của câu trả lời gần nhất từ Play, kèm `settings.pro_checked` là lúc
hỏi được. Play không cho app biết ngày hết hạn nếu không có server, nên app không lưu ngày đó:
Play thôi trả về thuê bao là đã hết hạn. Không hỏi được Play quá 14 ngày thì khoá Pro.

## Quảng cáo và lý do mở app

Quảng cáo là chân doanh thu thứ hai (BR-24 đến BR-27), đồng thời là động cơ nâng cấp Pro.

| Màn | Quảng cáo | Lý do |
|---|---|---|
| Nhật ký cuộc gọi, **thống kê** | Có | Người dùng chủ động mở, tâm thế thư thả |
| Danh sách quy tắc, bộ mẫu | Có | Màn quản lý, không khẩn cấp |
| Xác nhận sau thao tác | Có | Khoảnh khắc hài lòng |
| **Cửa sổ nổi lúc chuông đổ** | **Cấm** | Phá thứ duy nhất khiến người ta tin app |
| **Màn cảnh báo liên kết / lừa đảo** | **Cấm** | Quảng cáo cạnh "nghi lừa đảo" làm app trông như trò lừa |

**Vấn đề lớn hơn vị trí: app này không có lý do để mở.** RuinSpam là app "cài xong rồi quên".
Không có lượt mở thì không có lượt hiển thị, bất kể đặt ở đâu. Truecaller kiếm 52% doanh thu
từ quảng cáo vì app của họ **thay thế trình quay số** và được mở mỗi ngày.

Vì vậy **màn thống kê (BR-28) là điều kiện cần của chân quảng cáo, không phải tính năng phụ**:

- Dựng từ `seen_log` và `block_log` — dữ liệu **đã có sẵn** trong SQLite.
- **Không thêm quyền nào.** `CallScreeningService` đã miễn cho app nhu cầu `READ_CALL_LOG`
  từ API 29, nên app tự ghi log của mình và không phải khai gì với Play.
- Cần sửa một điểm trong hiện trạng: `RuleStore` đang xoá `seen_log` chỉ giữ **50 dòng gần
  nhất**. Thống kê theo tháng cần giữ lâu hơn — nên nâng hạn mức và dọn theo thời gian thay
  vì theo số dòng.

## Thay đổi so với bản đang chạy

| Hạng mục | Hiện tại | Cần đổi |
|---|---|---|
| Bộ dựng sẵn | `assets/presets.json`, 1 bộ nháp "nháy máy quốc tế", nạp vào `rules` để **chặn** | Thành bộ số uy tín, bảng riêng, để **nhận diện** |
| Giới hạn miễn phí | 3 quy tắc, 1 bộ dựng sẵn | 2–3 quy tắc, tiền tố ≥ 3–4 chữ số, 0 bộ uy tín |
| Pro | Thuê bao tháng hoặc năm, hỏi Play mỗi lần mở app | Đã xong |
| Hiển thị | Chỉ thông báo | Cửa sổ nổi, thông báo là dự phòng |
| Chống giả mạo | Chưa có | Mới hoàn toàn, **ưu tiên cao nhất** |
| Quảng cáo | Không có | Thêm ở màn quản lý, gỡ khi có Pro |
| Thống kê | Không có | Mới; `seen_log` phải giữ dài hơn 50 dòng |

Phần chặn cuộc gọi lõi (`PrefixMatcher`, `BlockScreeningService`, `rules`, `whitelist`,
`block_log`) **không đổi**. Kho cộng đồng và kiểm tra liên kết **không đổi**.
