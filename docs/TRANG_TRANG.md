# Số bị nhận xét trên Trang Trắng (dữ liệu tạm)

Màn hình tra cứu đọc `assets/trang-trang.json`. Dữ liệu này không dùng để chặn hay gắn nhãn
cuộc gọi đến: nhận xét chưa ai kiểm chứng, và có cả số thật của tổ chức.

Giao diện không nêu tên Trang Trắng (theo yêu cầu của chủ dự án), chỉ ghi "Đã bị N báo cáo, nhiều
nhất là ...". N là tổng mọi nhận xét, nguồn không tách theo loại, nên **không được ghi N là số báo
cáo lừa đảo**.

**File trong repo phải luôn rỗng** (`test/lookup_test.dart` kiểm tra). Repo công khai, bộ số có
cả số cá nhân, và chưa xin phép trangtrang.com.

Bộ số thật nằm trong `data/trang-trang.bin`, đã mã hoá. `distribute.yml` giải mã bằng secret
`TRANG_TRANG_KEY` lúc build bản thử. Bản phát hành (`release.yml`) không có bộ này.
Ai có file APK bản thử vẫn lấy được dữ liệu ra, nên chỉ gửi bản thử cho người quen.

## Cập nhật

```
python3 tool/trang_trang.py <file.csv> <ngày quét> /tmp/tt.json
gzip -9nc /tmp/tt.json | openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt \
  -pass file:<file khoá> -out data/trang-trang.bin
```

## Gỡ bỏ

Xoá `data/trang-trang.bin`, `assets/trang-trang.json` (cả dòng trong `pubspec.yaml`),
`lib/models/trang_trang.dart`, `tool/trang_trang.py`, file này, bước "Chèn bộ số Trang Trắng"
trong `distribute.yml`, và những chỗ gọi `trangTrang`, `loadTrangTrang`, `lookupTrangTrang`.
Xoá thêm secret `TRANG_TRANG_KEY`.
