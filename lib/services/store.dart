import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// Thuê bao Pro theo năm qua Google Play.
class ProStore {
  ProStore({InAppPurchase? iap, this.queryPast = _queryPast})
    : _iap = iap ?? InAppPurchase.instance;

  /// Phải trùng ID gói thuê bao tạo trên Play Console (task 21.1).
  static const productId = 'pro_yearly';

  /// Trang quản lý và huỷ thuê bao của Google Play.
  static const manageUrl =
      'https://play.google.com/store/account/subscriptions'
      '?sku=$productId&package=vn.thanh.chandauso';

  final InAppPurchase _iap;
  final Future<QueryPurchaseDetailsResponse> Function() queryPast;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  static Future<QueryPurchaseDetailsResponse> _queryPast() => InAppPurchase
      .instance
      .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
      .queryPastPurchases();

  /// [onPro] chạy khi giao dịch đã mua; [onError] khi thất bại.
  void listen({
    required Future<void> Function() onPro,
    required void Function() onError,
  }) {
    _sub = _iap.purchaseStream.listen((all) async {
      for (final p in all) {
        if (_paid(p)) await onPro();
        if (p.status == PurchaseStatus.error) onError();
        await _confirm(p);
      }
    }, onError: (_) => onError());
  }

  /// Thuê bao còn hiệu lực không, theo Google Play. Play chỉ trả về thuê bao
  /// còn hạn, nên hết hạn hay hoàn tiền đều thành false. null nếu không hỏi
  /// được Play.
  Future<bool?> active() async {
    try {
      if (!await _iap.isAvailable()) return null;
      final r = await queryPast();
      if (r.error != null) return null;
      for (final p in r.pastPurchases) {
        await _confirm(p);
      }
      return r.pastPurchases.any(_paid);
    } catch (_) {
      return null;
    }
  }

  static bool _paid(PurchaseDetails p) =>
      p.productID == productId &&
      (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored);

  /// Không xác nhận thì Google tự hoàn tiền sau 3 ngày.
  Future<void> _confirm(PurchaseDetails p) async {
    if (p.pendingCompletePurchase) await _iap.completePurchase(p);
  }

  /// null nếu cửa hàng không sẵn sàng hoặc gói chưa được tạo.
  Future<ProductDetails?> product() async {
    if (!await _iap.isAvailable()) return null;
    final r = await _iap.queryProductDetails({productId});
    return r.productDetails.firstOrNull;
  }

  /// Trên Android, thư viện dùng chung hàm này cho cả thuê bao.
  Future<void> buy(ProductDetails p) =>
      _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));

  void dispose() => _sub?.cancel();
}
