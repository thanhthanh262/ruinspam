# Công việc chạy theo lịch

Chỉ có **một** công việc theo lịch. Không có job nào chạy trong app, không có `WorkManager`,
không có `AlarmManager`, không có Cloud Scheduler.

## Danh mục

| Công việc | Lịch | Nơi chạy | Hàm | Bí mật | Giới hạn | Thử lại |
|---|---|---|---|---|---|---|
| Chấm điểm và ghi kho cộng đồng | `17 19 * * *` (19:17 UTC, tức 02:17 giờ VN) + chạy tay | GitHub Actions, `community.yml` | `tool/community.py --firestore` | `FIREBASE_SERVICE_ACCOUNT` | **Không có** — đọc toàn bộ collection `reports` và `accounts` mỗi lần | **Không có.** Hỏng thì chờ 24 giờ sau |

`hosting.yml` không phải cron: nó chạy khi `site/**` thay đổi trên `main`.

## Tính bình phương (idempotency)

Công việc này **dựng lại toàn bộ kho từ đầu** mỗi lần chạy, không ghi thêm vào bản cũ. Chạy
hai lần liên tiếp cho cùng kết quả, trừ phần `now_ms` dùng để suy giảm theo thời gian.

Chống ghi thừa: `kho_moi()` so sánh nội dung với document `kho/cong_dong` đang có; **không đổi
thì không ghi**, nên máy người dùng không tải lại vô ích.

Một chi tiết đáng giữ: `scoring.tong_hop` làm tròn điểm **trước** khi xếp ngưỡng. Lệch vài
mili giây giữa lúc báo và lúc chấm biến 6.0 thành 5.999999, khiến điểm công bố mâu thuẫn
với trạng thái công bố.

## Lệnh gọi nội bộ xác thực thế nào

Không có lệnh gọi nội bộ nào. Công việc đọc Firestore trực tiếp bằng service account qua
`GOOGLE_APPLICATION_CREDENTIALS`, **bỏ qua `firestore.rules`** vì quyền admin. File credential
được ghi vào `$RUNNER_TEMP/sa.json` rồi `rm -f` ngay sau khi chạy xong.

Nếu secret trống, job in thông báo và `exit 0` — **không fail**. Chủ ý, để fork và máy chưa
cấu hình không thấy CI đỏ. Mặt trái: **secret hết hạn thì job xanh nhưng kho đứng im**, và
không ai được báo.

## Xem lần chạy gần nhất ở đâu

- GitHub → Actions → "Kho cộng đồng"
- Dòng log cuối in `"<n> số, version <v>"`
- Firestore Console → `kho/cong_dong`: `version` và giờ cập nhật cho biết kho đổi khi nào

## Rủi ro vận hành

| Rủi ro | Chi tiết |
|---|---|
| **Quyền ghi Firestore** | Service account cần vai trò Cloud Datastore User. Job không có quyền ghi vào repo. Xem R6. |
| **Không có giới hạn đọc** | Quét toàn bộ collection mỗi đêm. Khi dữ liệu lớn lên, chi phí và thời gian tăng tuyến tính, không có phân trang, không có bộ lọc theo ngày. |
| **Không có cảnh báo khi hỏng** | Job fail hoặc secret hết hạn đều không gửi thông báo cho ai. |
| **Không khôi phục được** | Không có retry, không có hàng đợi. Lỡ một đêm là kho cũ thêm 24 giờ. Tác động thấp vì dữ liệu vốn suy giảm chậm (nửa chu kỳ 90 ngày). |
