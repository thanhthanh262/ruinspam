# Số bị nhận xét trên Trang Trắng (dữ liệu tạm)

Màn hình tra cứu đọc `assets/trang-trang.json`. Dữ liệu này không dùng để chặn hay gắn nhãn
cuộc gọi đến: nhận xét chưa ai kiểm chứng, và có cả số thật của tổ chức.

**File trong repo phải luôn rỗng** (`test/lookup_test.dart` kiểm tra). Repo công khai, bộ số có
cả số cá nhân, và chưa xin phép trangtrang.com.

Tạo file từ CSV: `python3 tool/trang_trang.py <file.csv> <ngày quét> <file ra.json>`.

## Gỡ bỏ

Xoá `assets/trang-trang.json`, `lib/models/trang_trang.dart`, `tool/trang_trang.py`, file này, và
những chỗ gọi `trangTrang`, `loadTrangTrang`, `lookupTrangTrang`.
