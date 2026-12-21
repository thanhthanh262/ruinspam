/// Dữ liệu tĩnh cho bộ kiểm tra liên kết. Tất cả nằm trong app, không tải về.
library;

/// Hậu tố nhiều nhãn, để tách được tên miền đăng ký thật (eTLD+1).
///
/// Ví dụ `vietcombank.com.vn` phải tính là một tên miền, không phải `com.vn`.
/// Đây là tập rút gọn của Public Suffix List, đủ cho các đuôi gặp ở Việt Nam.
const publicSuffixes = {
  'com.vn', 'net.vn', 'org.vn', 'edu.vn', 'gov.vn', 'int.vn', 'ac.vn',
  'biz.vn', 'info.vn', 'name.vn', 'pro.vn', 'health.vn', 'id.vn',
  'com.au', 'net.au', 'org.au', 'co.uk', 'org.uk', 'ac.uk', 'gov.uk',
  'co.jp', 'or.jp', 'ne.jp', 'com.cn', 'net.cn', 'org.cn', 'gov.cn',
  'com.sg', 'com.my', 'co.th', 'in.th', 'com.ph', 'co.id', 'com.hk',
  'com.tw', 'co.kr', 'com.br', 'com.mx', 'co.in', 'com.tr', 'co.za',
  'com.ua', 'co.nz', 'com.ar', 'com.co', 'com.pk', 'com.bd', 'com.kh',
  'com.la', 'com.mm', 'co.ke', 'com.eg', 'com.sa', 'com.ng',
};

/// Tên thương hiệu hay bị mạo danh → tên hiển thị cho người dùng.
///
/// Khoá phải viết thường, không dấu, và là chuỗi xuất hiện trong tên miền.
const brandNames = <String, String>{
  'vietcombank': 'Vietcombank',
  'vcb': 'Vietcombank',
  'vietinbank': 'VietinBank',
  'bidv': 'BIDV',
  'agribank': 'Agribank',
  'techcombank': 'Techcombank',
  'mbbank': 'MB Bank',
  'vpbank': 'VPBank',
  'sacombank': 'Sacombank',
  'tpbank': 'TPBank',
  'acb': 'ACB',
  'vib': 'VIB',
  'msb': 'MSB',
  'shb': 'SHB',
  'hdbank': 'HDBank',
  'ocb': 'OCB',
  'seabank': 'SeABank',
  'eximbank': 'Eximbank',
  'lpbank': 'LPBank',
  'abbank': 'ABBANK',
  'namabank': 'Nam A Bank',
  'pvcombank': 'PVcomBank',
  'bacabank': 'Bac A Bank',
  'vietabank': 'VietABank',
  'kienlongbank': 'KienlongBank',
  'baovietbank': 'BaoVietBank',
  'saigonbank': 'Saigonbank',
  'vietbank': 'VietBank',
  'momo': 'MoMo',
  'zalopay': 'ZaloPay',
  'vnpay': 'VNPAY',
  'shopeepay': 'ShopeePay',
  'viettel': 'Viettel',
  'viettelpay': 'Viettel Money',
  'vinaphone': 'VinaPhone',
  'mobifone': 'MobiFone',
  'vnpt': 'VNPT',
  'vneid': 'VNeID',
  'dichvucong': 'Cổng dịch vụ công',
  'chinhphu': 'Chính phủ',
  'baohiemxahoi': 'Bảo hiểm xã hội',
  'thuedientu': 'Thuế điện tử',
  'shopee': 'Shopee',
  'lazada': 'Lazada',
  'tiki': 'Tiki',
  'sendo': 'Sendo',
  'zalo': 'Zalo',
  'facebook': 'Facebook',
  'grab': 'Grab',
};

/// Thương hiệu là ngân hàng → hiện thêm câu nhắc "ngân hàng không gửi link".
const bankBrands = {
  'vietcombank', 'vcb', 'vietinbank', 'bidv', 'agribank', 'techcombank',
  'mbbank', 'vpbank', 'sacombank', 'tpbank', 'acb', 'vib', 'msb', 'shb',
  'hdbank', 'ocb', 'seabank', 'eximbank', 'lpbank', 'abbank', 'namabank',
  'pvcombank', 'bacabank', 'vietabank', 'kienlongbank', 'baovietbank',
  'saigonbank', 'vietbank',
};

/// Tên miền đăng ký chính thức. Khớp ở đây thì mọi cảnh báo mạo danh bị bỏ qua.
const officialDomains = {
  'vietcombank.com.vn', 'vietinbank.vn', 'bidv.com.vn', 'agribank.com.vn',
  'techcombank.com.vn', 'mbbank.com.vn', 'vpbank.com.vn', 'sacombank.com.vn',
  'tpb.vn', 'tpbank.com.vn', 'acb.com.vn', 'vib.com.vn', 'msb.com.vn',
  'shb.com.vn', 'hdbank.com.vn', 'ocb.com.vn', 'seabank.com.vn',
  'eximbank.com.vn', 'lpbank.com.vn', 'abbank.vn', 'namabank.com.vn',
  'pvcombank.com.vn', 'bacabank.com.vn', 'vietabank.com.vn',
  'kienlongbank.com', 'baovietbank.vn', 'saigonbank.com.vn', 'vietbank.com.vn',
  'momo.vn', 'zalopay.vn', 'vnpay.vn', 'shopeepay.vn',
  'viettel.vn', 'viettelmoney.vn', 'vinaphone.com.vn', 'mobifone.vn',
  'vnpt.com.vn', 'vneid.gov.vn', 'dichvucong.gov.vn', 'chinhphu.vn',
  'baohiemxahoi.gov.vn', 'gdt.gov.vn', 'mof.gov.vn',
  'shopee.vn', 'shopee.com', 'lazada.vn', 'lazada.com.vn', 'tiki.vn',
  'tiki.com.vn', 'sendo.vn', 'zalo.me', 'zalo.vn', 'zaloapp.com',
  'facebook.com', 'facebook.net', 'fb.com', 'messenger.com',
  'grab.com', 'grab.vn',
  // Công ty con dùng chung tên thương hiệu, nếu thiếu sẽ bị cảnh báo nhầm.
  'viettel.com.vn', 'viettelpost.com.vn', 'viettelstore.vn',
  'viettelidc.com.vn', 'vietteltelecom.vn', 'vnpayqr.vn',
};

/// Đuôi tên miền có tỷ lệ lạm dụng cao, hay thấy trong tin nhắn giả danh.
const riskyTlds = {
  'top', 'xyz', 'life', 'icu', 'buzz', 'cyou', 'rest', 'click', 'link',
  'cfd', 'sbs', 'bond', 'quest', 'monster', 'lol', 'cc', 'tk', 'ml', 'ga',
  'gq', 'work', 'support', 'fit', 'review', 'date', 'loan', 'men', 'win',
};

/// Dịch vụ rút gọn liên kết: không nhìn thấy đích thật nên luôn đáng ngờ.
const shorteners = {
  'bit.ly', 'tinyurl.com', 't.co', 'goo.gl', 'is.gd', 'v.gd', 'ow.ly',
  'cutt.ly', 'rebrand.ly', 'shorturl.at', 'rb.gy', 's.id', 'tiny.cc',
  'short.io', 'bitly.com', 'lnkd.in', 'tiny.one', 'vo.la', 'link.vn',
};

/// Từ khoá hay gặp ở trang lừa đảo, so trên đường dẫn và tham số.
const scamKeywords = {
  'login', 'signin', 'verify', 'secure', 'update', 'confirm', 'account',
  'password', 'otp', 'token', 'wallet', 'dangnhap', 'xacminh', 'xacthuc',
  'capnhat', 'nhantien', 'ruttien', 'trungthuong', 'khuyenmai', 'uudai',
  'nhanqua', 'hotro', 'khoataikhoan', 'dinhdanh', 'sinhtrac',
};

/// Ký tự thường bị thay để né so khớp tên thương hiệu.
const leetMap = <String, String>{
  '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't',
  '@': 'a', r'$': 's', '|': 'i',
};
