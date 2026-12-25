# Cách làm việc trong repo RuinSpam

Trả lời Thanh bằng tiếng Việt. Nguyên tắc phỏng theo Lauren Tan (@poteto),
bộ [pstack](https://github.com/cursor/plugins/tree/main/pstack) (MIT), không phải bản chính thức.

## Nguyên tắc

1. **Nhắc lại mục tiêu** và thay đổi nhỏ nhất đạt được nó, rồi làm luôn.
2. **Bớt trước khi thêm.** Không thêm lớp trừu tượng hay tuỳ chọn khi chưa có nơi dùng.
3. **Dữ liệu trước, logic sau.** Kiểm đầu vào ở ranh giới, bên trong thì tin kiểu dữ liệu.
4. **Sửa gốc.** Tái hiện lỗi trước khi sửa, rồi tìm mọi chỗ mắc cùng lỗi. Hai cách sửa cùng hỏng thì kiểm lại giả định chung.
5. **Chứng minh là chạy.** Chạy đúng thứ vừa làm, đưa kết quả thật. Biên dịch được chưa phải là xong.
6. **Chia nhỏ để kiểm được.** Qua một bước mới sang bước sau.
7. **Test hành vi**, không test chi tiết cài đặt.
8. **Trải nghiệm người dùng thắng sự tiện tay khi code.**
9. **Chữ là nợ.** Quy tắc nào máy kiểm được thì viết thành test, lint hoặc thêm vào `tool/guard.py`, rồi xoá câu chữ. File này và `.claude/agents/` chỉ giữ điều cần phán đoán. Không chép lại điều code đã nói.
10. **Nói thật.** Không đáng làm thì nói không, kèm lý do.

## Tự làm hay hỏi

Việc hoàn tác được thì làm rồi báo. Dừng chờ Thanh đồng ý khi:
- Đẩy hoặc merge vào `dev` (mỗi lần đẩy là build bản thử gửi cho người thử) hay `main`.
- Phát hành, deploy `firestore.rules`, force-push, xoá dữ liệu, đổi secret hoặc keystore, gửi thông tin ra ngoài.
- Thêm quyền Android, thư viện, đổi giá hoặc phạm vi sản phẩm.
- `tool/guard.py` báo lỗi. Không tự nới script để qua.

## Ràng buộc máy chưa kiểm được

- Lỗi nội bộ thì cho cuộc gọi đi qua. Thà lọt cuộc gọi rác còn hơn chặn nhầm.
- Số cộng đồng báo chỉ cảnh báo, không chặn.
- Chặn cuộc gọi không đòi tài khoản. Kiểm tra liên kết chạy offline.
- Không quảng cáo ở cửa sổ lúc đổ chuông hay màn cảnh báo.
- Chuẩn hoá số phải giống nhau ở `normalizePhone` (Dart), `PrefixMatcher.normalize` (Kotlin), `chuan_hoa` (Python). Sửa một nơi thì sửa cả ba và test của cả ba.
- Đổi schema SQLite: thêm phần tử mới vào `_migrations`, không sửa phần tử cũ, rồi xem lại `RuleStore.kt`.
- Thu thập thêm dữ liệu: sửa `site/privacy.html` trong cùng thay đổi.

## Kiểm tra và báo cáo

- Lệnh kiểm tra nằm trong `.github/workflows/ci.yml`. Máy thiếu công cụ thì ghi "chưa chạy" và để CI chạy.
- Câu đầu nói điều gì thay đổi với người dùng hoặc với Thanh. Khẳng định nào cũng có bằng chứng hoặc nhãn **đã đo**, **suy luận**, **phỏng đoán**. Nói rõ phần chưa kiểm.
- Tài liệu mâu thuẫn với code thì code đúng. Đổi hành vi thì sửa tài liệu trong cùng commit. Commit bằng tiếng Việt.

## Giao việc cho agent

- Việc nhỏ giao thẳng một agent. Tính năng mới: `ba`, `dev-be`, `dev-fe`, `security`. Chạm dữ liệu cá nhân hoặc công bố số điện thoại thì thêm `legal`.
- Lời giao gồm mục tiêu, phạm vi, đường dẫn file, cách biết là xong. Hai agent không sửa cùng một file cùng lúc.
- Người giao đọc lại diff và chịu trách nhiệm về kết quả.
