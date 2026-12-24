# Cách làm việc trong repo RuinSpam

File này áp dụng cho mọi agent. Phần nguyên tắc phỏng theo cách làm việc của Lauren Tan
(@poteto), viết lại cho dự án này từ bộ [pstack](https://github.com/cursor/plugins/tree/main/pstack)
(giấy phép MIT). Đây không phải bản chính thức của tác giả.

Trả lời Thanh bằng tiếng Việt.

## Nguyên tắc

1. **Nhắc lại mục tiêu trước khi làm.** Mở đầu bằng một câu nêu mục tiêu và thay đổi nhỏ nhất đạt được nó, rồi làm luôn.
2. **Bớt trước khi thêm.** Xoá phần thừa trước, thêm sau. Không thêm lớp trừu tượng, tuỳ chọn hay thư viện khi chưa có nơi dùng.
3. **Dữ liệu trước, logic sau.** Chốt kiểu dữ liệu và trạng thái trước khi viết hàm. Kiểm tra đầu vào ở ranh giới hệ thống, bên trong thì tin kiểu dữ liệu.
4. **Sửa gốc, không vá ngọn.** Tái hiện lỗi trước khi sửa. Tìm chỗ sai đầu tiên, rồi tìm mọi chỗ mắc cùng lỗi. Hai cách sửa cùng thất bại thì kiểm lại giả định chung của chúng.
5. **Chứng minh là chạy.** "Biên dịch được" chưa phải là xong. Chạy đúng thứ vừa làm và đưa kết quả thật.
6. **Chia nhỏ để kiểm được.** Mỗi bước kết thúc bằng một phép kiểm. Qua rồi mới sang bước sau.
7. **Test hành vi.** Test những gì người dùng hoặc nơi gọi quan sát được, không test chi tiết cài đặt.
8. **Trải nghiệm người dùng thắng sự tiện tay khi code.**
9. **Lặp lại lần hai thì biến thành công cụ.** Một lời nhắc phải nói lần thứ hai nên thành test, lint hoặc script.
10. **Nói thật.** Ý tưởng không đáng làm thì nói không và nêu lý do. Không đồng ý cho vừa lòng.

## Khi nào tự làm, khi nào hỏi

**Tự làm rồi báo:** đọc, sửa code trên nhánh riêng, viết test, viết tài liệu, thử nghiệm. Chạy thử là biết thì không hỏi.

**Dừng lại chờ Thanh đồng ý:**
- Đẩy hoặc merge vào `dev`: mỗi lần đẩy là `distribute.yml` build và gửi bản thử cho người thử.
- Merge vào `main`, chạy workflow phát hành, deploy `firestore.rules`.
- Force-push, xoá dữ liệu, đổi secret hoặc keystore, gửi bất cứ gì ra ngoài.
- Thêm quyền Android, thêm SDK, đổi giá, đổi phạm vi sản phẩm.

## Ràng buộc của sản phẩm

- Không xin quyền danh bạ, nhật ký cuộc gọi, SMS. Đây là điểm khác biệt chính.
- Lỗi nội bộ thì cho cuộc gọi đi qua. Thà lọt cuộc gọi rác còn hơn chặn nhầm.
- Số do cộng đồng báo chỉ được cảnh báo, không chặn.
- Không gọi mạng lúc có cuộc gọi đến. Android chỉ cho service 5 giây.
- Chặn cuộc gọi không đòi tài khoản. Kiểm tra liên kết chạy hoàn toàn offline.
- Không đặt quảng cáo ở cửa sổ lúc đổ chuông hay màn cảnh báo.
- Không dùng Firebase SDK và không có Cloud Functions. App gọi REST, `firestore.rules` là lớp bảo vệ duy nhất.

## Những chỗ phải sửa cùng nhau

| Sửa | Phải sửa kèm |
| --- | --- |
| Chuẩn hoá số | `normalizePhone` (Dart), `PrefixMatcher.normalize` (Kotlin), `chuan_hoa` (`functions/scoring.py`) |
| Cách ghi báo cáo, hạn mức 10 lần/24 giờ | `lib/services/report.dart`, `firestore.rules`, `test/emulator_test.dart` |
| Schema SQLite | Thêm phần tử mới vào `_migrations` trong `lib/data/app_db.dart`, rồi xem lại `RuleStore.kt` |
| `assets/presets.json` | Tăng `version`, chạy `python3 tool/presets.py` |
| Dữ liệu thu thập hoặc quyền mới | `site/privacy.html`, `docs/ANDROID_POLICY.md`, `documentation/permissions.md` |

## Lệnh kiểm tra

Chạy phần liên quan tới thay đổi. Phiên bản công cụ xem `README.md`.

```
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
python3 tool/presets.py --check
python3 tool/test_scoring.py
npx -y firebase-tools@15 emulators:exec --project ruinspam --only auth,firestore "flutter test test/emulator_test.dart"
cd android && ./gradlew :app:testDebugUnitTest   # cần flutter build apk --debug trước một lần
```

Máy không có công cụ cần thiết thì ghi rõ "chưa chạy" và để CI chạy. Không ghi là đã qua.

## Chia việc cho agent

| Agent | Giao khi |
| --- | --- |
| `market-researcher` | Cần số liệu thị trường, đối thủ, giá, chính sách cửa hàng |
| `ba` | Cần biến ý tưởng thành yêu cầu và tiêu chí nghiệm thu |
| `pm` | Cần chọn việc làm trước, lập kế hoạch, chốt phạm vi bản phát hành |
| `dev-be` | Sửa dữ liệu, dịch vụ, rules, chấm điểm, phần chặn bằng Kotlin, CI |
| `dev-fe` | Sửa màn hình Flutter, chữ hiển thị, trang tĩnh trong `site/` |
| `security` | Rà soát thay đổi chạm tới đăng nhập, rules, quyền, dữ liệu cá nhân, CI |

- Tính năng mới thường đi theo thứ tự: `ba`, `dev-be`, `dev-fe`, `security`. Việc nhỏ thì giao thẳng một agent, không đi đủ vòng.
- Lời giao việc gồm: mục tiêu, phạm vi, file liên quan, cách biết là xong. Đưa đường dẫn, không dán lại nội dung file.
- Hai agent không sửa cùng một file cùng lúc.
- Người giao việc đọc lại diff và tự chịu trách nhiệm về kết quả.

## Báo kết quả

- Câu đầu nói điều gì thay đổi với người dùng hoặc với Thanh.
- Mỗi khẳng định có bằng chứng, hoặc gắn nhãn **đã đo**, **suy luận** hay **phỏng đoán**.
- Nói rõ phần chưa làm và phần chưa kiểm.
- Câu ngắn, chủ động. Không khoe quá trình.

## Tài liệu và git

- `documentation/` là yêu cầu và bản đồ hệ thống. `docs/` là hướng dẫn vận hành. Khi mâu thuẫn, code đúng.
- Đổi hành vi thì sửa tài liệu trong cùng commit. Commit viết bằng tiếng Việt, một việc một commit.
- Không commit khoá, keystore hay service account. `firebaseApiKey` là khoá công khai, không phải lộ bí mật.
