# Trang công khai và SEO

## Đây không phải SPA

`site/` là các file HTML tĩnh, viết tay, đẩy lên Firebase Hosting. Không có JavaScript dựng nội
dung, không có prerender, không có edge function, không có phân luồng bot và người. Mọi thứ
bot thấy đúng bằng thứ người thấy. Đó là lý do phần lớn rủi ro SEO của ứng dụng hiện đại
không áp dụng ở đây.

## Danh mục route

| Route | Cần SEO | Chỉ chứa dữ liệu công khai | Ghi chú |
|---|---|---|---|
| `/` (`site/index.html`) | Có | Có | Trang giới thiệu |
| `/privacy.html` | Có | Có | Cần điền người chịu trách nhiệm và email |
| `/terms.html` | Có | Có | Điều khoản |
| `/presets/manifest.json` | Không | Có | App đọc, không phải người |
| `/presets/presets.json` | Không | Có | Bộ đầu số dựng sẵn |
| `/delete-account.html` | Có | Có | Google Play đòi trang này |

## Metadata không được sinh động

Không có metadata nào được dựng từ dữ liệu người dùng, nên không có bề mặt chèn mã vào thẻ
`<meta>` hay Open Graph. Tất cả viết cứng trong HTML.

## Còn phải điền

`privacy.html`, `terms.html` và `delete-account.html` còn chỗ trống `[Tên người chịu trách nhiệm]` và
`[Email liên hệ]`. `release.yml` không cho build khi chưa điền. Kho cộng đồng không còn nằm trên trang.

## robots / sitemap

Không có `robots.txt`, không có `sitemap.xml`. Trang chỉ còn nội dung công khai nên không cần.
