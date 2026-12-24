# Trang công khai và SEO

## Đây không phải SPA

`site/` là các file HTML tĩnh, viết tay, đẩy lên GitHub Pages. Không có JavaScript dựng nội
dung, không có prerender, không có edge function, không có phân luồng bot và người. Mọi thứ
bot thấy đúng bằng thứ người thấy. Đó là lý do phần lớn rủi ro SEO của ứng dụng hiện đại
không áp dụng ở đây.

## Danh mục route

| Route | Cần SEO | Chỉ chứa dữ liệu công khai | Ghi chú |
|---|---|---|---|
| `/` (`site/index.html`) | Có | Có | Trang giới thiệu |
| `/privacy.html` | Có | Có | **Cần rà lại** — xem bên dưới |
| `/terms.html` | Có | Có | Điều khoản |
| `/presets/manifest.json` | Không | Có | App đọc, không phải người |
| `/presets/presets.json` | Không | Có | Bộ đầu số dựng sẵn |
| `/community/manifest.json` | Không | Có | App đọc |
| `/community/community.json` | Không | **Cần cân nhắc** | Xem bên dưới |

## Metadata không được sinh động

Không có metadata nào được dựng từ dữ liệu người dùng, nên không có bề mặt chèn mã vào thẻ
`<meta>` hay Open Graph. Tất cả viết cứng trong HTML.

## Hai điểm cần quyết định

**`community.json` công khai số điện thoại.** File này chứa số điện thoại thật, kèm nhãn
(`lua_dao`, `doi_no`…), điểm và số người báo, phục vụ ở URL ai cũng truy cập được, **và nằm
trong lịch sử git vĩnh viễn**. Về kỹ thuật thì đúng ý đồ: app cần tải được kho mà không cần
đăng nhập. Nhưng hệ quả là một danh sách số điện thoại bị gắn nhãn công khai, không có cơ chế
kháng nghị, không xoá được khỏi lịch sử. Cần xác nhận đây là lựa chọn có ý thức và nói rõ
trong trang chính sách. Xem R8.

**`privacy.html` vẫn là bản nháp.** Nội dung đã **khớp đúng** với mã nguồn — đã đối chiếu:
nó nói rõ dữ liệu chỉ rời máy khi người dùng tạo tài khoản và tự gửi báo cáo, rằng GitHub có
thể ghi nhận IP khi tải bộ đầu số, rằng Firebase giữ email và mật khẩu đã băm, và rằng dự án
giữ lại mã tài khoản + ngày tạo + số lần báo sau khi xoá tài khoản (đúng như F4 thực hiện).

Vấn đề không nằm ở độ chính xác mà ở trạng thái: dòng đầu file vẫn là
`<!-- BẢN NHÁP: cần chủ dự án duyệt và điền email liên hệ trước khi phát hành -->`, và chỗ
liên hệ vẫn là `[Email liên hệ]`. **Play Console đòi một địa chỉ liên hệ thật trong chính sách
quyền riêng tư**, nên đây là việc chặn phát hành, không phải việc làm cho đẹp.

## robots / sitemap

Không có `robots.txt`, không có `sitemap.xml`. Với bốn trang tĩnh thì không cần sitemap,
nhưng **thiếu `robots.txt` nghĩa là `community.json` được phép lập chỉ mục**. Nếu không
muốn số điện thoại xuất hiện trong kết quả tìm kiếm, nên thêm `robots.txt` chặn
`/community/` — vẫn phục vụ được cho app, chỉ là không mời bot vào.
