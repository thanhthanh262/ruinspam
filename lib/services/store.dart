import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

enum ProPeriod { month, year }

/// Một gói Pro đang bán, kèm giá cửa hàng trả về cho nước của người dùng.
class ProPlan {
  const ProPlan(this.period, this.details);
  final ProPeriod period;
  final ProductDetails details;
  String get price => details.price;
}

/// Trả theo năm rẻ hơn 12 tháng trả lẻ bao nhiêu phần trăm. Làm tròn xuống để
/// không nói quá; 0 nếu không rẻ hơn.
int yearlySaving(num month, num year) =>
    month <= 0 ? 0 : (100 - year * 100 / (month * 12)).floor().clamp(0, 100);

/// Thuê bao Pro theo tháng hoặc theo năm qua Google Play hoặc App Store.
class ProStore {
  ProStore({InAppPurchase? iap, this.queryPast = _queryPast})
    : _iap = iap ?? InAppPurchase.instance;

  /// Phải trùng ID thuê bao tạo trên Play Console (task 21.1). Gói tháng và
  /// gói năm là hai base plan của cùng thuê bao này, nên một người không thể
  /// lỡ trả tiền cho cả hai.
  static const productId = 'pro';

  /// App Store không có base plan: hai gói là hai thuê bao trong cùng một nhóm,
  /// và Apple chỉ cho mỗi người giữ một thuê bao trong nhóm.
  static const appleIds = {'pro_thang', 'pro_nam'};

  static bool get _apple => defaultTargetPlatform == TargetPlatform.iOS;
  static Set<String> get _ids => _apple ? appleIds : const {productId};

  /// Trang quản lý và huỷ thuê bao của cửa hàng.
  static String get manageUrl => _apple
      ? 'https://apps.apple.com/account/subscriptions'
      : 'https://play.google.com/store/account/subscriptions'
            '?sku=$productId&package=vn.thanh.chandauso';

  /// Giá niêm yết, trùng với proListMonth và proListYear trong app_vi.arb. Chỉ
  /// dùng khi chưa hỏi được giá thật.
  static const listMonth = 10000, listYear = 59000;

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

  /// Thuê bao còn hiệu lực không, theo cửa hàng. Cửa hàng chỉ trả về thuê bao
  /// còn hạn, nên hết hạn hay hoàn tiền đều thành false. null nếu không hỏi
  /// được.
  Future<bool?> active() async {
    try {
      if (!await _iap.isAvailable()) return null;
      if (_apple) {
        final owned = await SK2Transaction.currentEntitlements();
        return owned.any((t) => _ids.contains(t.productId));
      }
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
      _ids.contains(p.productID) &&
      (p.status == PurchaseStatus.purchased ||
          p.status == PurchaseStatus.restored);

  /// Không xác nhận thì Google tự hoàn tiền sau 3 ngày.
  Future<void> _confirm(PurchaseDetails p) async {
    if (p.pendingCompletePurchase) await _iap.completePurchase(p);
  }

  /// Gói tháng rồi gói năm. Rỗng nếu cửa hàng không sẵn sàng hoặc chưa có gói.
  Future<List<ProPlan>> plans() async {
    if (!await _iap.isAvailable()) return const [];
    final r = await _iap.queryProductDetails(_ids);
    return [for (final p in r.productDetails) ?_plan(p)]
      ..sort((a, b) => a.period.index.compareTo(b.period.index));
  }

  /// Nhận gói theo chu kỳ trả tiền chứ không theo tên base plan. Bỏ qua ưu đãi
  /// (offerId): giao diện chưa ghi điều kiện của giá khuyến mãi hay dùng thử.
  static ProPlan? _plan(ProductDetails p) {
    if (p is AppStoreProduct2Details) {
      final period = p.sk2Product.subscription?.subscriptionPeriod;
      return switch ((period?.value, period?.unit)) {
        (1, SK2SubscriptionPeriodUnit.month) => ProPlan(ProPeriod.month, p),
        (1, SK2SubscriptionPeriodUnit.year) => ProPlan(ProPeriod.year, p),
        _ => null,
      };
    }
    if (p is! GooglePlayProductDetails) return null;
    final i = p.subscriptionIndex;
    if (i == null) return null;
    final offer = p.productDetails.subscriptionOfferDetails![i];
    if (offer.offerId != null) return null;
    return switch (offer.pricingPhases.last.billingPeriod) {
      'P1M' => ProPlan(ProPeriod.month, p),
      'P1Y' || 'P12M' => ProPlan(ProPeriod.year, p),
      _ => null,
    };
  }

  /// Trên cả hai hệ điều hành, thư viện dùng chung hàm này cho cả thuê bao.
  Future<void> buy(ProPlan p) => _iap.buyNonConsumable(
    purchaseParam: PurchaseParam(productDetails: p.details),
  );

  void dispose() => _sub?.cancel();
}
