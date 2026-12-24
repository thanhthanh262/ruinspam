# Kho đầu số của tổ chức

Số điện thoại các tổ chức đã công bố, chia theo nhóm ngành. App tải từ
`https://thanhthanh262.github.io/ruinspam/to-chuc/manifest.json` rồi `to-chuc.json`,
cùng cách với kho cộng đồng: so `version`, tải, kiểm `sha256`.

**Có tên trong kho không có nghĩa cuộc gọi là thật.** Số hiển thị có thể bị làm giả, nên app
chỉ hiện tên và nguồn, không ghi "an toàn".

## Sửa dữ liệu

1. Sửa `data/to-chuc/<nhóm>.csv`. Nếu dùng Excel, để cột `so` ở dạng Text kẻo mất số 0 ở đầu.
2. Chạy `python3 tool/to_chuc.py`. Version tự tăng khi nội dung đổi.
3. Commit cả `data/to-chuc/` và `site/to-chuc/`.

## Định dạng `to-chuc.json`

`{schema, version, nhom: [{id, ten, so: [...]}], gia_danh: [...]}`. Mọi giá trị trong mục số là chuỗi, để trống nếu không biết.

| Trường | Ý nghĩa |
|---|---|
| `so` | Đã chuẩn hoá như `normalizePhone` |
| `ten`, `nganh` | Tên tổ chức, ngành con trong nhóm |
| `chieu` | `goi_ra` tổ chức gọi khách, `goi_vao` khách gọi tổ chức, `chua_ro`. Số `goi_vao` mà gọi đến thì có thể là giả mạo |
| `muc_dich` | Dùng để làm gì |
| `nguon` | `to_chuc` tự công bố, `bao_chi` báo hoặc hiệp hội dẫn lại, `ben_thu_ba` trang khác ghi |
| `ngay_nguon`, `ngay_xem` | Ngày của nguồn (`YYYY-MM-DD` hoặc `YYYY`) và ngày ta xem nguồn |
| `link`, `ghi_chu` | Trang nguồn, lưu ý |

`gia_danh` là các số bị nêu là giả, không trộn với số của tổ chức: `so`, `kieu`
(`so` là khớp cả số, `dau_so` là khớp phần đầu), `mao_danh` (tổ chức bị giả danh), `nguon`, `ngay_nguon`, `link`.
