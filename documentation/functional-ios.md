# Kiến trúc chức năng — iOS

Yêu cầu nghiệp vụ: [brd.md](brd.md). Bản Android: [functional-android.md](functional-android.md).
Thẩm định kỹ thuật gốc: `docs/IOS.md`.

> **Cập nhật 26/12/2026:** bản iOS đầu tiên đã dựng, xem `docs/IOS.md`. Nhận định "đúng một tới
> hai quy tắc" bên dưới không còn đúng: dùng nhiều extension cùng lúc thì chứa được khoảng 12 triệu
> số, nên chặn theo đầu số vẫn có trong bản đầu.

## iOS không phải bản chuyển nguyên trạng của Android

Đây là kết luận phải nắm trước mọi thứ khác: **tính năng lõi hiện nay là thứ iOS làm dở
nhất, còn tính năng Pro mới là thứ iOS làm tốt nhất.**

| Tính năng | Android | iOS |
|---|---|---|
| Chặn theo đầu số người dùng tự khai | Chạy tốt | **Rất kém** — phải liệt kê từng số |
| Bộ số uy tín + nhận diện người gọi | Phải tự vẽ cửa sổ nổi | **Tốt hơn Android** — hệ thống hiển thị sẵn |
| Chống giả mạo tổng đài | Chạy trên máy | **Khó** — không chạy được mã lúc có cuộc gọi |
| Cảnh báo số bị cộng đồng báo | Chạy tốt | **Rất tốt** nếu dùng Live Caller ID Lookup |
| Kiểm tra liên kết lạ | Chạy tốt | Chạy tốt, cơ chế khác |
| Lọc tin nhắn rác | Không làm được nếu không thay app nhắn tin | **Làm được** — `ILMessageFilterExtension` |

Hệ quả nghiệp vụ: trên iOS, **bộ số uy tín trở thành tính năng lõi**, còn chặn theo đầu số
tụt xuống hàng phụ. Ranh giới Pro vì thế cũng phải đổi.

## Ràng buộc nền tảng

**iOS không gọi app lúc có cuộc gọi đến.** Không có thứ tương đương `CallScreeningService`.
Chỉ có hai cơ chế, và cả hai đều là *nạp sẵn dữ liệu*, không phải *hỏi lúc cần*:

### Cơ chế 1 — Call Directory Extension (iOS 10+)

Extension nạp sẵn một danh sách **số cụ thể**, sắp xếp tăng dần, mỗi số là một `Int64`.
Hệ thống tra danh sách đó; app không được chạy lúc có cuộc gọi.

Đây là chỗ mô hình dữ liệu của sản phẩm vỡ:

| Quy tắc | Số mục phải nạp |
|---|---|
| `0868xxxxxx` | 1.000.000 |
| `024*` (mọi độ dài) | Không liệt kê được |

**Ngưỡng đã có đáp án, không cần tự đo.** Theo báo cáo của lập trình viên trên diễn đàn
Apple: trần thực tế khoảng **1–2 triệu mục**, nghẽn ở **bộ nhớ** chứ không ở số lượng — một
ca bị hệ thống giết ở mức trần 12 MB, một ca khác nạp 561.495 mục với đỉnh 2,9 MB, một ca
báo trần ~1,8 triệu. Apple có mã lỗi `maximumEntriesExceeded` nhưng không công bố con số.

Đối chiếu: một quy tắc `0868xxxxxx` = 1.000.000 mục. Nghĩa là Call Directory cho **đúng một
tới hai quy tắc**, không hơn. Quá thấp để bán.

**Truecaller cũng không giải được bài toán này — họ đi vòng.** Đến 2024, bản iOS của
Truecaller **không có** chặn theo đầu số (đánh giá App Store 2021 ghi rõ; diễn đàn Apple nói
phải chặn từng số một). Từ tháng 1/2025 họ chuyển sang Live Caller ID Lookup, và thông cáo
của họ nói thẳng rằng tra cứu thời gian thực *"xoá bỏ những hạn chế này"*.

Cơ chế này **hợp với bộ số uy tín**: danh mục hữu hạn, biết trước, thay đổi chậm. Và nó cho
sẵn thứ Android phải tự vẽ — `addIdentificationEntry` làm hệ thống **hiển thị tên tổ chức
ngay trên màn hình cuộc gọi**, không cần cửa sổ nổi, không cần quyền gì thêm.

### Cơ chế 2 — Live Caller ID Lookup (iOS 18+)

Hệ thống hỏi server của dự án khi có cuộc gọi đến, qua mã hoá đồng cấu: **server trả lời
được mà không biết số điện thoại trong truy vấn**, Apple giấu cả địa chỉ IP của máy.

Hợp hoàn hảo với kho cộng đồng: không bị giới hạn kích thước như Call Directory, và quyền
riêng tư tốt hơn hẳn bản Android — không phải phát tán cả tệp `community.json`, nên rủi ro
theo Nghị định 13/2023 giảm đáng kể (R-E).

**Cái giá, và nó mâu thuẫn với C1:**

| Việc | Ghi chú |
|---|---|
| Server PIR thường trú | Apple có bản mẫu chạy được, nhưng là server Swift thường trú, **không phải hàm serverless** |
| Dữ liệu phải biên dịch trước | Cập nhật kho nghĩa là sinh lại `.binpb` và triển khai lại |
| Cần Apple duyệt | Có biểu mẫu đăng ký riêng — **phải hỏi trước khi bỏ công làm** |
| Chi phí | Thường trú, khác hẳn mô hình hiện tại gần như 0 đồng |

### Chi phí thật của server PIR

Số liệu hiệu năng duy nhất công khai đến từ **Bannin**, một app caller ID đang chạy chính
server PIR của Apple: **~28 KB mỗi truy vấn, ~25 KB mỗi phản hồi, ~50 ms CPU**, dữ liệu chia
256 mảnh. Đây là nguồn tự công bố của một nhà cung cấp; Apple không công bố yêu cầu phần cứng.

Điểm quyết định: **mỗi cuộc gọi đến là một truy vấn, không cache được** — đó là bản chất của
PIR, server không biết số nào nên không lưu được kết quả. Chi phí tỉ lệ với *số cuộc gọi*,
không phải số người dùng.

Giả định 10 cuộc gọi đến/người/ngày:

| Người dùng iOS | Truy vấn/ngày | CPU trung bình | Băng thông ra/tháng |
|---|---|---|---|
| 10.000 | 100.000 | ~0,06 vCPU | ~75 GB |
| 100.000 | 1 triệu | ~0,6 vCPU | ~750 GB |
| 1.000.000 | 10 triệu | ~6 vCPU | ~7,5 TB |

Nhân 3–5 lần cho giờ cao điểm. Chi phí theo nhà cung cấp:

| Quy mô | Hetzner / VPS châu Âu | AWS / GCP |
|---|---|---|
| 10.000 người | ~€6/tháng, 20 TB traffic kèm sẵn → **~170k VND** | ~24 USD + egress ≈ **~800k VND** |
| 100.000 người | ~€14 → **~390k VND** | ~24 USD + 67 USD egress ≈ **~2,4 triệu VND** |
| 1.000.000 người | ~€100–150 → **~3–4 triệu VND** | egress riêng ~675 USD ≈ **~20 triệu VND** |

**Băng thông ra là thứ quyết định, không phải CPU.** Hetzner tính 20 TB kèm sẵn mỗi máy nên
gần như miễn phí ở mọi mức trên; AWS/GCP đắt gấp 5–6 lần vì egress.

### Đánh giá lại ràng buộc C1

Bản đầu của tài liệu này coi server thường trú là **xung đột nghiêm trọng** với C1. Nhìn vào
số thì **nhận định đó sai**. Ở mức 100.000 người dùng iOS, chuyển đổi 1%, Pro 59.000 VND/năm:
doanh thu ~4,2 triệu VND/tháng, server ~390k VND/tháng — **khoảng 9% doanh thu**.

Vấn đề thật không phải tiền, mà là bốn thứ khác:

| | Vấn đề | Vì sao nặng hơn tiền |
|---|---|---|
| 1 | **Apple phải duyệt** | Có biểu mẫu đăng ký riêng. **Không mua được bằng tiền.** Nếu Apple không chấp nhận một dự án cá nhân từ VN thì cả nhánh iOS phải thiết kế lại |
| 2 | Nghĩa vụ vận hành 24/7 | Server chết thì tính năng chết âm thầm. Với một người làm một mình, đây là gánh nặng lớn nhất |
| 3 | Mỗi lần cập nhật kho là một lần triển khai lại | Dữ liệu PIR phải biên dịch trước thành `.binpb`. `community.yml` hiện chỉ commit một file JSON; nay phải sinh lại CSDL PIR và đẩy lên server |
| 4 | Chi phí sàn từ người dùng đầu tiên | 100 người dùng iOS vẫn phải trả €6/tháng. Là đáy cố định, không phải đường dốc |

**Kết luận:** đừng để chi phí loại bỏ hướng này. Nhưng **gửi biểu mẫu đăng ký cho Apple trước
khi làm bất cứ thứ gì khác** cho iOS — một lá đơn tiết kiệm được hàng tuần công sức.

## Đề xuất phạm vi bản iOS đầu tiên

Có hai kịch bản, và chúng khác nhau về bản chất chứ không về mức độ.

**Kịch bản A — không có Live Caller ID** (Apple từ chối, hoặc bạn chọn không vận hành server).
Bản iOS v1 gồm:

| | Tính năng | Cơ chế |
|---|---|---|
| 1 | Bộ số uy tín + hiển thị tên tổ chức | Call Directory, `addIdentificationEntry` |
| 2 | Chặn danh sách số cụ thể | Call Directory, `addBlockingEntry` |
| 3 | Chặn theo đầu số, **giới hạn số lượng** | Call Directory, sau khi đã đo ngưỡng |
| 4 | Lọc tin nhắn rác + liên kết lạ | `ILMessageFilterExtension` |
| 5 | Kiểm tra liên kết lạ thủ công | Share Extension |
| 6 | Gửi báo cáo spam | Giống Android, REST tới Firestore |

Không có: cảnh báo số bị cộng đồng báo lúc có cuộc gọi, chống giả mạo theo thời gian thực.
Tính năng 3 gần như vô nghĩa vì trần 1–2 quy tắc — nên cân nhắc **bỏ hẳn** thay vì bán một
thứ người dùng sẽ thất vọng.

**Kịch bản B — có Live Caller ID.** Thêm được: chặn theo đầu số đúng nghĩa, cảnh báo cộng
đồng thời gian thực, chống giả mạo thời gian thực. Bản iOS khi đó **mạnh hơn bản Android** về
quyền riêng tư, vì server không biết ai hỏi về số nào và không phải phát tán `community.json`.

Đổi lại là bốn gánh nặng ở mục trên. Quyết định giữa A và B **không phải quyết định kỹ
thuật** — nó phụ thuộc câu trả lời của Apple và việc bạn có sẵn lòng nhận nghĩa vụ vận hành
một server thường trú hay không.

Chống giả mạo trên iOS chỉ làm được **gián tiếp**: nạp sẵn các biến thể giả mạo đã biết của
tổng đài uy tín vào Call Directory dưới dạng mục chặn hoặc mục nhận diện mang nhãn cảnh báo.
Nghĩa là phải **sinh trước** danh sách biến thể, không tính tại chỗ như Android.

## Ranh giới Pro trên iOS

Khác Android, vì thứ tự giá trị đảo ngược:

| | Miễn phí | Pro (tháng hoặc năm) |
|---|---|---|
| Chặn danh sách số cụ thể | Giới hạn số lượng | Không giới hạn |
| Bộ số uy tín + hiện tên tổ chức | **Không có** | Có |
| Biến thể giả mạo đã biết | **Không có** | Có |
| Lọc tin nhắn rác | Có | Có |
| Kiểm tra liên kết | Có | Có |
| Gửi báo cáo spam | Có | Có |

Giữ nguyên nguyên tắc của BRD: thu tiền vào bộ số uy tín, để miễn phí những gì nuôi dữ liệu.

## Việc phải làm trước khi cam kết làm iOS

1. **Hỏi Apple** về Live Caller ID Lookup qua biểu mẫu đăng ký. **Việc đầu tiên, trước mọi
   thứ khác.** Câu trả lời quyết định kịch bản A hay B.
2. ~~Đo ngưỡng Call Directory~~ — **đã có đáp án**: 1–2 triệu mục, quá thấp để bán tính năng
   chặn theo đầu số. Không cần đo lại.
3. **Quyết định về nghĩa vụ vận hành**, không phải về chi phí: bạn có nhận trực một server
   24/7 hay không.
4. Tài khoản Apple Developer 99 USD/năm — chi phí cố định hằng năm, khác hẳn Play 25 USD một lần.
