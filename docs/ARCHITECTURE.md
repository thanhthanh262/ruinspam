# Kiến trúc

```
Flutter (lib/)  ──ghi──►  SQLite ruinspam.db  ◄──đọc quy tắc, ghi nhật ký──  Kotlin (BlockScreeningService)
       └───────────── MethodChannel: quyền, "đọc lại quy tắc", số được chia sẻ ─────────────┘
```

Service phải chạy được khi app không mở, và Android cho tối đa 5 giây để trả lời. Vì vậy service không khởi động Flutter mà đọc thẳng SQLite.

| Phần | File |
| --- | --- |
| Chuẩn hoá số, nhà mạng | `lib/models/phone.dart` |
| Quy tắc và kiểm tra hợp lệ | `lib/models/rule.dart` |
| Schema và truy vấn | `lib/data/app_db.dart` |
| Trạng thái, giới hạn Free | `lib/app_state.dart` |
| So khớp bằng trie | `PrefixMatcher.kt` |
| Đọc DB, quyết định, ghi nhật ký | `RuleStore.kt` |
| Trả lời hệ thống, thông báo tên người gọi, gợi ý và cảnh báo | `BlockScreeningService.kt` |
| Tên và loại tự ghi, danh sách loại | `lib/models/caller.dart` |
| Chọn thứ để hiện khi có cuộc gọi | `CallerInfo.kt` |
| Cửa sổ nổi lúc đổ chuông | `CallerOverlay.kt` |
| Kho số cộng đồng (tải, kiểm băm) | `lib/data/community.dart` |
| Kho đầu số tổ chức, xem [TO_CHUC.md](TO_CHUC.md) | `lib/data/org.dart`, `lib/models/org.dart` |
| Tải và kiểm băm dùng chung cho các kho | `lib/data/pages.dart` |
| Tra cứu số, chỉ đọc dữ liệu trên máy | `lib/ui/lookup.dart` |

## Quy ước phải giữ giống nhau ở Dart và Kotlin
- **Chuẩn hoá số:** `normalizePhone` (Dart), `PrefixMatcher.normalize` (Kotlin) và `scoring.chuan_hoa` (Python, phía server). Lệch một trong ba là server và máy hiểu khác nhau về cùng một số.
- **Mẫu quy tắc:** `0868xxxxxx` là đúng độ dài, `024*` là mọi độ dài (`so_chu_so_x = -1`).
- **Schema:** Flutter tạo và nâng cấp, Kotlin chỉ dùng. Migration chỉ thêm phần tử mới vào `_migrations`.

## Quyết định
- **Giữ `applicationId` là `vn.thanh.chandauso`.** Đổi id thì người dùng cũ phải cài app mới. Sau khi lên Google Play sẽ không đổi được nữa.
- **Nâng cấp từ bản Kotlin 1.0:** lần mở đầu tiên, danh sách cũ trong SharedPreferences được chép sang SQLite. Trước lúc đó service vẫn chặn theo danh sách cũ.
- **Không xin quyền danh bạ.** Khi app không có quyền này, Android không chuyển cuộc gọi từ danh bạ tới service, nên người quen không bị chặn.
- **Service lỗi thì cho cuộc gọi qua.** Lọt một cuộc gọi rác ít hại hơn chặn nhầm.
- **Bộ dựng sẵn** lưu chung bảng `rules` với `nguon = 'preset:<id>'`. SHA-256 trong manifest phát hiện file tải lỗi. Nó không chống được người chiếm quyền repo, vì manifest nằm cùng chỗ.

Kho số bị cộng đồng báo spam đi đường riêng, xem [COMMUNITY_REPORTS.md](COMMUNITY_REPORTS.md): nó cảnh báo chứ không chặn, nên nằm ở bảng `community_numbers` chứ không trộn vào `rules`.

## iOS (giai đoạn sau)
Dùng lại `lib/`. Hai extension Swift (Call Directory, Message Filter) đọc cùng schema qua App Group, nên DB cần đặt trong thư mục App Group. iOS cần danh sách số hữu hạn, vì thế quy tắc "mọi độ dài" sẽ không áp dụng được. Đánh giá đầy đủ: [IOS.md](IOS.md).
