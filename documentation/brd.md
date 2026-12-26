# BRD — RuinSpam

Tài liệu yêu cầu nghiệp vụ. Viết sau khi phần lõi Android đã chạy, nên nó vừa ghi lại
điều đã có vừa định hướng phần còn lại. Kiến trúc chức năng tách riêng cho từng nền tảng:
[functional-android.md](functional-android.md), [functional-ios.md](functional-ios.md).

## 1. Mục tiêu kinh doanh

Hai chân doanh thu:

1. **Pro bán theo tháng (10.000 VND) hoặc theo năm (59.000 VND), giá thấp để số đông tiếp cận
   được** — chân chính.
2. **Quảng cáo ở bản miễn phí** — chân phụ, đồng thời là động cơ nâng cấp lên Pro. Đây là
   động cơ mua Premium mạnh nhất của Truecaller, nên nó phục vụ cả hai mục đích.

Chân thứ ba — **thu phí tổ chức để được xác thực** (mô hình Truecaller for Business) — đã
được cân nhắc và **hoãn lại cho tới khi có quy mô người dùng**. Không bán được cho ngân hàng
khi chưa có ai dùng app.

Không nhắm tăng trưởng vô hạn. Chủ dự án chấp nhận một trần doanh thu ổn định, đổi lại chi
phí vận hành gần bằng không và không phụ thuộc nhà đầu tư.

**Vì sao chuyển từ trọn đời sang thuê bao:** mua trọn đời cho doanh thu một lần trên mỗi
người, trong khi chi phí phục vụ người đó lặp lại mãi (quét Firestore hằng đêm, băng thông
phát hành kho, và trên iOS là server PIR thường trú). Thuê bao năm đưa doanh thu về cùng
nhịp với chi phí.

## 2. Người dùng mục tiêu

Người dùng điện thoại phổ thông tại Việt Nam bị làm phiền bởi cuộc gọi rác và **tin nhắn
giả danh có chứa liên kết lạ**. Không phải người am hiểu kỹ thuật. Đặc điểm quyết định
thiết kế: họ không muốn giao danh bạ và lịch sử cuộc gọi cho một app lạ — đó là lý do app
không xin `READ_CONTACTS`, `READ_CALL_LOG`, `READ_SMS`, và là điểm khác biệt chính so với
Truecaller.

## 3. Phạm vi

**Trong phạm vi**

| | Hạng mục | Trạng thái |
|---|---|---|
| S1 | Chặn cuộc gọi theo đầu số do người dùng tự khai | Đã chạy (Android) |
| S2 | Bộ số uy tín của tổ chức VN + chống giả mạo tổng đài | **Mới, chưa làm** |
| S3 | Cảnh báo số bị cộng đồng báo spam | Đã chạy (Android) |
| S4 | Kiểm tra liên kết lạ, hoàn toàn offline | Đã chạy (Android) |
| S5 | Báo cáo spam của người dùng + chấm điểm tập trung | Đã chạy |
| S6 | Hiển thị nhận diện lúc chuông đổ (cửa sổ nổi) | **Mới, chưa làm** |
| S7 | Pro theo tháng và theo năm | Đã làm (Android), chưa thử mua thật trên Play |
| S8 | Bản iOS | Chưa làm, phạm vi khác hẳn — xem `functional-ios.md` |
| S9 | Quảng cáo ở bản miễn phí | **Mới, chưa làm** |
| S11 | Tab Tra cứu số lạ: tra số, hướng dẫn, báo sai | Đợt 1 đã làm. Chiêu trò, mức bằng chứng, số mới bị báo: chưa |
| S10 | Màn thống kê liên lạc | **Mới, chưa làm** — điều kiện cần để S9 có doanh thu |

**Ngoài phạm vi**

- Đồng bộ danh bạ, lịch sử cuộc gọi, tin nhắn lên máy chủ.
- Diễn đàn, hỏi đáp, mạng xã hội quanh số điện thoại.
- Chặn tin nhắn trên Android (phải trở thành app nhắn tin mặc định; người dùng mất RCS và
  mất bộ lọc của Google Messages — cái giá quá lớn so với giá trị thêm).
- Thu phí tổ chức để được gắn nhãn xác thực (hoãn, không loại bỏ — xem mục 1).
- Diễn đàn, hỏi đáp quanh số điện thoại.

**Phản mục tiêu** — những điều làm sản phẩm thất bại kể cả khi chạy đúng:

- P1. Chặn nhầm một cuộc gọi thật sự quan trọng (bệnh viện, ngân hàng, trường học).
- P1b. Đặt quảng cáo vào màn cảnh báo lừa đảo hoặc cửa sổ nổi lúc chuông đổ. Quảng cáo
  cạnh dòng "liên kết này nghi lừa đảo" làm chính app trông như trò lừa.
- P2. Phải xin thêm bất kỳ quyền nhạy cảm nào trong nhóm danh bạ / nhật ký gọi / tin nhắn.
- P3. Người dùng phải tạo tài khoản mới dùng được tính năng chặn.
- P4. Chi phí vận hành tăng theo số người dùng cũ.

## 4. Mô hình doanh thu

| | Miễn phí | Pro (tháng hoặc năm) |
|---|---|---|
| Quy tắc chặn tự khai | Tối đa **2–3**, tiền tố tối thiểu **3–4 chữ số** | Không giới hạn |
| Bộ số uy tín (ngân hàng, công ty tài chính, bệnh viện, trường học…) | **Không có** | Có, cập nhật định kỳ |
| Chống giả mạo tổng đài | Không | Có |
| Cảnh báo số bị cộng đồng báo | Có | Có |
| Kiểm tra liên kết lạ | **Có** | Có |
| Gửi báo cáo spam | **Có** | Có |

Quảng cáo: hiện ở bản miễn phí, **gỡ sạch khi có Pro**.

**Lý do đặt ranh giới ở đây:** thu tiền đúng vào thứ tốn chi phí vận hành và cần cập nhật
liên tục (bộ số uy tín). Kiểm tra liên kết và báo cáo spam để miễn phí có chủ ý — báo cáo
chính là **nguồn cung** của kho cộng đồng, thu phí ở đó là tự cắt nguồn dữ liệu.

Giới hạn tiền tố tối thiểu 3–4 chữ số ở bản miễn phí nhằm hai việc: tránh người dùng chặn
nhầm cả một dải nhà mạng, và giữ cho bản miễn phí không thay thế được Pro.

### Đối chuẩn Truecaller (quý 3/2026)

Dùng để đặt kỳ vọng, không phải để bắt chước.

| Chỉ số | Truecaller | Ý nghĩa với RuinSpam |
|---|---|---|
| Quảng cáo | ~52% doanh thu, đang giảm 15%/năm | Chân quảng cáo có thật và lớn, nhưng đang teo toàn ngành |
| Premium | ~27%, tăng 32%/năm | Hướng dịch chuyển đúng |
| Truecaller for Business | ~18% | Chân thứ ba, hoãn |
| Người trả phí | ~4,06 triệu / ~400 triệu người dùng | **Tỷ lệ chuyển đổi ~1%.** Không nên lập kế hoạch trên con số cao hơn |
| ARPU premium Ấn Độ | ~6,90 SEK/tháng vs 9,86 toàn cầu | Thị trường đang phát triển trả ít hơn hẳn; VN nhiều khả năng còn thấp hơn |

**Phép tính trần doanh thu**, giả sử mọi người mua gói năm 59.000 VND, Google giữ 15%, chuyển đổi
1%. Ai trả gói tháng đủ 12 tháng thì mang về 120.000 VND, khoảng gấp đôi:

| Lượt cài | Người trả | Doanh thu năm |
|---|---|---|
| 10.000 | 100 | 5 triệu VND |
| 100.000 | 1.000 | 50 triệu VND |
| 1.000.000 | 10.000 | 502 triệu VND |

Phải tới khoảng **một triệu lượt cài** mới thành thu nhập đáng kể. Đây là ràng buộc nghiệp vụ
quan trọng nhất của cả tài liệu, và nó phải được chấp nhận trước khi đầu tư thêm công sức.

## 5. Yêu cầu nghiệp vụ

### Chặn cuộc gọi

- **BR-01** Người dùng khai quy tắc dạng *tiền tố + số chữ số theo sau*; cuộc gọi khớp bị
  từ chối trước khi đổ chuông.
- **BR-02** Số trong danh bạ **không bao giờ** bị chặn. Thực thi bằng việc không xin
  `READ_CONTACTS`, nên hệ điều hành không chuyển cuộc gọi đó cho app.
- **BR-03** Người dùng có danh sách cho phép, thắng mọi quy tắc chặn.
- **BR-04** Có công tắc tổng để tắt toàn bộ việc chặn.
- **BR-05** Lỗi nội bộ phải cho cuộc gọi đi qua, không được chặn nhầm.
- **BR-06** Bản miễn phí: tối đa 2–3 quy tắc, tiền tố ≥ 3–4 chữ số. Bản Pro: không giới hạn.

### Bộ số uy tín và chống giả mạo (mới)

- **BR-07** Bộ số uy tín là **danh mục nhận diện, không phải danh sách chặn**. Số trong đó
  không bao giờ bị chặn.
- **BR-08** Phân nhóm theo loại tổ chức: ngân hàng, công ty tài chính, bệnh viện, trường
  học, cơ quan nhà nước, nhà mạng.
- **BR-09** Chỉ nhận số **công bố công khai** bởi chính tổ chức. Mỗi mục phải ghi nguồn.
- **BR-10** Khi số gọi đến *trông giống* một tổng đài uy tín mà không khớp chính xác, app
  cảnh báo nghi giả mạo. Đây là tính năng lõi của Pro.
- **BR-11** Không chặn số nghi giả mạo, chỉ cảnh báo. Dữ liệu có thể sai.

### Cộng đồng

- **BR-12** Người dùng đã xác minh email báo một số là spam, tối đa 10 lần/24 giờ, mỗi số
  một lần.
- **BR-13** Một số chỉ được gắn nhãn khi có **≥ 3 tài khoản khác nhau** báo và đủ điểm.
- **BR-14** Chấm điểm chạy tập trung theo lịch, **không** chạy lúc nhận báo cáo.
- **BR-15** Số bị cộng đồng báo chỉ được **cảnh báo**, không chặn.
- **BR-16** Số cấp cứu và tổng đài thiết yếu không bao giờ bị gắn nhãn.
- **BR-16a** Người dùng báo được loại người gọi (ngân hàng, giao hàng...). Loại chỉ hiện dưới
  dạng "Được người dùng báo là ...", chưa xác minh.
- **BR-16b** Tên người dùng tự đặt chỉ nằm trên máy, không gửi lên cộng đồng.
- **BR-17** Người dùng xoá được toàn bộ báo cáo và tài khoản của mình.

### Liên kết

- **BR-18** Kiểm tra liên kết chạy **hoàn toàn offline**, không gọi mạng.
- **BR-19** Cảnh báo khi tên miền mạo danh thương hiệu VN, dùng link rút gọn, IP thô,
  punycode, TLD rủi ro, hoặc chứa từ khoá lừa đảo.
- **BR-20** Không bao giờ tự chặn; người dùng luôn mở được liên kết sau cảnh báo.

### Tài khoản và thanh toán

- **BR-21** Tài khoản **không bắt buộc**; chỉ cần khi gửi báo cáo.
- **BR-22** Pro bán theo tháng và theo năm. App phải tự khoá tính năng Pro khi thuê bao hết hạn.
- **BR-23** Khôi phục được quyền Pro khi cài lại máy hoặc đổi máy.

### Quảng cáo

- **BR-24** Quảng cáo chỉ hiện ở bản miễn phí; có Pro là gỡ sạch.
- **BR-25** Quảng cáo chỉ được đặt ở màn quản lý: nhật ký, thống kê, danh sách quy tắc, bộ
  mẫu, và màn xác nhận sau khi hoàn tất thao tác.
- **BR-26** **Cấm tuyệt đối** quảng cáo trên cửa sổ nổi lúc chuông đổ, màn cảnh báo liên kết
  và mọi màn cảnh báo lừa đảo (P1b).
- **BR-27** Phải khai đúng trong Data safety của Play và sửa `site/privacy.html` trước khi
  bật quảng cáo. Trang chính sách hiện ghi *"không dùng quảng cáo hay công cụ theo dõi"*.

### Thống kê liên lạc

- **BR-28** Màn thống kê dựng từ `seen_log` và `block_log` đã có sẵn trên máy: số cuộc gọi
  đã chặn, đã nhận, theo thời gian, theo đầu số.
- **BR-29** Không xin thêm bất kỳ quyền nào cho tính năng này. Dữ liệu không rời máy.

Lý do BR-28 tồn tại: **RuinSpam là app "cài xong rồi quên"**. Không có lượt mở thì không có
lượt hiển thị quảng cáo, bất kể đặt ở đâu. Truecaller kiếm được tiền quảng cáo vì app của họ
thay thế trình quay số và được mở mỗi ngày. Thống kê là cách rẻ nhất để tạo lý do mở app, vì
dữ liệu đã nằm sẵn trong SQLite.

### Tra cứu số lạ

- **BR-30** Tra cứu là một tab riêng, chạy trên máy, dùng được khi mất mạng và chưa đăng nhập.
- **BR-31** Tên tổ chức đã có nguồn đứng trước số lượt báo, và số đó không bị ghi là lừa đảo.
- **BR-32** Mức bằng chứng nói bằng câu thường: `nghi_ngo` là còn ít người báo, `spam` là
  nhiều người báo. Luôn kèm "chưa ai xác minh".
- **BR-32a** Chỉ ghi tên loại ở tiêu đề khi quá nửa số người báo chọn loại đó. Có người chọn khác
  thì ghi thêm tỉ lệ.
- **BR-32b** Ghi lần báo gần nhất. Quá 180 ngày thì nhắc báo cáo đã cũ, số có thể đã đổi chủ.
- **BR-32c** Công bố mọi nhãn mà quá nửa người báo chọn, và loại người gọi đủ đồng thuận (chủ dự án chọn
  ngày 26/12/2026, chưa có ý kiến luật sư). Luôn ghi "Được người dùng báo là" (`tool/community.py`).
- **BR-32d** Kho cộng đồng nằm trong Firestore, chỉ tài khoản đã xác minh đọc được. Không ghi vào
  repo hay trang công khai.
- **BR-32e** Bản phát hành công khai bật tài khoản, báo cáo và kho cộng đồng (chủ dự án chọn ngày 26/12/2026),
  nhưng không có bộ số Trang Trắng; `release.yml` dừng build nếu bộ này lọt vào.
- **BR-32f** Phải tự tích ô đồng ý trước khi tạo tài khoản hoặc gửi báo cáo; giờ đồng ý lưu ở
  `dong_y/<uid>`.
- **BR-33** (chưa làm) Chọn tối đa 3 chiêu trò khi báo; từ 3 tài khoản mới công bố.
- **BR-34** (chưa làm) Danh sách số mới bị báo trong 7 ngày, ẩn khi có dưới 20 số.
- **BR-35** Khiếu nại trong app là một phiếu phản biện, trừ 0,8 lần trọng số của người gửi. Mỗi
  tài khoản một phiếu cho mỗi số; khiếu nại thay báo cáo cũ của chính người đó.
- **BR-35a** Chủ số không gửi phiếu trong app mà gửi bằng chứng qua email: ảnh số điện thoại trên VNeID, ảnh app nhà
  mạng, hợp đồng hoặc hoá đơn cước. Được duyệt thì bỏ mọi báo cáo trước lúc duyệt; báo cáo
  sau đó vẫn tính.
- **BR-35b** Trả lời trong 2 ngày làm việc, có kết quả trong 10 ngày (Nghị định 356/2025/NĐ-CP,
  Điều 5). Người gửi tự gõ đồng ý; ảnh bị xoá khi có kết quả; không nhận ảnh thẻ căn cước.
- **BR-36** Bài hướng dẫn nằm sẵn trong app.

Nhận xét công khai của người dùng vẫn ngoài phạm vi (Thanh chọn ngày 25/12/2026).

## 6. Ràng buộc

| | Ràng buộc | Nguồn |
|---|---|---|
| C1 | Chi phí vận hành phải **nhỏ so với doanh thu**, và không tăng nhanh hơn doanh thu | Mô hình doanh thu có trần. *Đã nới so với bản đầu: xem `functional-ios.md`, server PIR chỉ chiếm ~9% doanh thu ở mức 100.000 người dùng iOS — vấn đề là nghĩa vụ vận hành 24/7, không phải tiền* |
| C2 | Không xin quyền danh bạ / nhật ký gọi / tin nhắn | Định vị sản phẩm, P2 |
| C3 | Chỉ **một** app giữ được vai trò chặn cuộc gọi trên máy | Android RoleManager |
| C4 | Hai nền tảng cần hai thiết kế chức năng khác nhau, không chuyển nguyên trạng | `docs/IOS.md` |
| C5 | Android 10 trở lên | `CallScreeningService` |
| C6 | Dữ liệu số điện thoại thuộc phạm vi Luật 91/2025/QH15 và Nghị định 356/2025: phản hồi yêu cầu xoá trong 2 ngày làm việc, thực hiện trong 20 ngày | Pháp lý VN |
| C7 | Bộ số uy tín phải thu thập và kiểm chứng thủ công | Không có nguồn máy đọc được |

## 7. Chỉ số thành công

| Chỉ số | Vì sao chọn |
|---|---|
| Tỷ lệ chuyển đổi sang Pro | Đo trực tiếp mô hình doanh thu |
| **Tỷ lệ gia hạn năm thứ hai** | Quan trọng hơn chuyển đổi: thuê bao chỉ có lãi khi người dùng ở lại |
| Số báo cáo spam / tháng | Sức khoẻ nguồn cung kho cộng đồng |
| Số tài khoản khác nhau có báo cáo | BR-13 cần ≥3 tài khoản mỗi số; đây là chỉ số chặn |
| Số lần người dùng tự thêm số vào danh sách cho phép | Đại diện cho chặn nhầm — P1 |
| Chi phí hạ tầng / người dùng hoạt động | Canh chừng C1 |

## 8. Rủi ro

| | Rủi ro | Mức | Giảm nhẹ |
|---|---|---|---|
| R-A | Bộ số uy tín **sai hoặc lỗi thời** → cảnh báo nhầm số thật của ngân hàng là giả mạo | Cao | Ghi nguồn từng mục; rà định kỳ; chỉ cảnh báo, không chặn (BR-11) |
| R-B | Trạng thái Pro hiện lưu cục bộ, không xác minh server | Cao với thuê bao | Xem Phụ lục |
| R-C | Mất vai trò chặn cuộc gọi khi người dùng cài app khác | Trung bình | Phát hiện và hướng dẫn bật lại |
| R-D | OEM (Xiaomi, Oppo) chặn cửa sổ nổi bằng quyền riêng của hãng | Trung bình | Dự phòng bằng thông báo thường |
| R-E | Kho cộng đồng công khai số điện thoại kèm nhãn, không có cơ chế kháng nghị | Trung bình | Cần quy trình gỡ nhãn trước khi mở rộng |
| R-F | Thu thập bộ số uy tín là việc thủ công, không mở rộng được | Trung bình | Giới hạn phạm vi ban đầu ở ngân hàng + nhà mạng |
| R-G | Bị Google Play từ chối vì vai trò chặn cuộc gọi | Trung bình | `docs/ANDROID_POLICY.md` |
| R-H | **Chặn theo đầu số không phải lợi thế riêng.** Truecaller Premium đã có chặn theo dải số trên cả Android lẫn iOS | Cao | Khác biệt phải dựa vào *không xin quyền danh bạ / nhật ký gọi*, app nhẹ, và chống giả mạo tổng đài VN — không dựa vào bản thân tính năng chặn |
| R-I | Quảng cáo không có doanh thu vì người dùng không mở app | Cao | BR-28 (thống kê) là điều kiện cần |
| R-J | Thêm SDK quảng cáo làm app nặng và phải khai thu thập mã định danh — ngược định vị "nhẹ, không theo dõi" | Trung bình | Cân nhắc mạng quảng cáo không dùng ID, hoặc chấp nhận và nói rõ trong chính sách |
| R-K | **Voice Brandname của nhà mạng đã làm sẵn phần hiện tên tổ chức** theo Nghị định 91/2020 | Trung bình | Thẻ xanh "tổng đài chính thức" bị trùng lặp. Giá trị thật nằm ở cảnh báo **giả mạo** — thứ Voice Brandname không làm được |

## Phụ lục — các hướng đã cân nhắc

**Ranh giới miễn phí / Pro.** (a) Theo số lượng quy tắc — đã code. Nhận định ban đầu rằng
đây là "thu tiền trên thứ rẻ nhất" **đã được sửa**: Truecaller đặt chặn theo dải số sau
paywall Premium, tức là thị trường đã kiểm chứng người dùng chịu trả tiền cho đúng tính năng
này. Điểm yếu còn lại chỉ là đa số người dùng có thể không bao giờ chạm trần. (b) Theo tính năng, tính cả báo cáo
spam — cắt mất nguồn cung dữ liệu. (c) **Đã chọn:** thu tiền vào bộ số uy tín và chống giả
mạo, giữ miễn phí những thứ nuôi dữ liệu.

**Dùng bộ số uy tín để làm gì.** (a) Chỉ cho phép, không hiện gì — rẻ nhất nhưng người dùng
không thấy giá trị. (b) Chỉ hiển thị tên người gọi. (c) **Đã chọn:** chống giả mạo làm lõi,
cho phép đi kèm, hiển thị bằng cửa sổ nổi.

**Xác minh thuê bao.** (a) **Đã chọn cho Android:** chỉ dựa vào Google Play qua
`restorePurchases`, không hạ tầng, giữ C1. Đánh đổi: ai sửa được DB cục bộ thì bật được Pro.
(b) RevenueCat khi làm iOS, vì lúc đó phải hợp nhất hai cửa hàng. (c) Tự viết server xác
minh biên nhận — đúng chuẩn nhất nhưng mâu thuẫn trực tiếp với C1.
