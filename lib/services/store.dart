import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// Mua "Pro trọn đời" qua Google Play.
class ProStore {
  ProStore({InAppPurchase? iap}) : _iap = iap ?? InAppPurchase.instance;

  /// Phải trùng product ID tạo trên Play Console (task 21.1).
  static const productId = 'pro_lifetime';

  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  /// [onPro] chạy khi giao dịch đã mua hoặc khôi phục; [onError] khi thất bại.
  void listen({
    required Future<void> Function() onPro,
    required void Function() onError,
  }) {
    _sub = _iap.purchaseStream.listen((all) async {
      for (final p in all) {
        final paid =
            p.status == PurchaseStatus.purchased ||
            p.status == PurchaseStatus.restored;
        if (p.productID == productId && paid) await onPro();
        if (p.status == PurchaseStatus.error) onError();
        // Không xác nhận thì Google tự hoàn tiền sau 3 ngày.
        if (p.pendingCompletePurchase) await _iap.completePurchase(p);
      }
    }, onError: (_) => onError());
  }

  /// null nếu cửa hàng không sẵn sàng hoặc sản phẩm chưa được tạo.
  Future<ProductDetails?> product() async {
    if (!await _iap.isAvailable()) return null;
    final r = await _iap.queryProductDetails({productId});
    return r.productDetails.firstOrNull;
  }

  Future<void> buy(ProductDetails p) =>
      _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));

  Future<void> restore() => _iap.restorePurchases();

  void dispose() => _sub?.cancel();
}
