import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruinspam/app_state.dart';
import 'package:ruinspam/l10n/app_localizations.dart';
import 'package:ruinspam/services/store.dart';
import 'package:ruinspam/ui/paywall.dart';
import 'package:ruinspam/ui/theme.dart';

import 'helpers.dart';

class FakeIap implements InAppPurchase {
  bool available = true;
  final completed = <PurchaseDetails>[];
  List<ProductDetails> products = [];

  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async =>
      ProductDetailsResponse(productDetails: products, notFoundIDs: const []);
  @override
  Future<void> completePurchase(PurchaseDetails p) async => completed.add(p);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

GooglePlayPurchaseDetails bought(
  String id, {
  PurchaseStateWrapper state = PurchaseStateWrapper.purchased,
}) => GooglePlayPurchaseDetails.fromPurchase(
  PurchaseWrapper(
    orderId: 'o',
    packageName: 'vn.thanh.chandauso',
    purchaseTime: 0,
    purchaseToken: 't',
    signature: 's',
    products: [id],
    isAutoRenewing: true,
    originalJson: '{}',
    isAcknowledged: false,
    purchaseState: state,
  ),
).single;

SubscriptionOfferDetailsWrapper offer(
  String period,
  String price, {
  String? offerId,
  int gia = 0,
}) => SubscriptionOfferDetailsWrapper(
  basePlanId: period.toLowerCase(),
  offerId: offerId,
  offerTags: const [],
  offerIdToken: 'token',
  pricingPhases: [
    PricingPhaseWrapper(
      billingCycleCount: 0,
      billingPeriod: period,
      formattedPrice: price,
      priceAmountMicros: gia * 1000000,
      priceCurrencyCode: 'VND',
      recurrenceMode: RecurrenceMode.infiniteRecurring,
    ),
  ],
);

void main() {
  late FakeIap iap;
  setUp(() => iap = FakeIap());

  Future<bool?> active(List<GooglePlayPurchaseDetails> past, {IAPError? e}) =>
      ProStore(
        iap: iap,
        queryPast: () async =>
            QueryPurchaseDetailsResponse(pastPurchases: past, error: e),
      ).active();

  test('còn thuê bao thì là Pro và được xác nhận với Play', () async {
    expect(await active([bought(ProStore.productId)]), isTrue);
    expect(iap.completed, hasLength(1));
  });

  test(
    'hết hạn, gói khác hoặc đang chờ thanh toán thì không phải Pro',
    () async {
      expect(await active([]), isFalse);
      expect(await active([bought('goi_khac')]), isFalse);
      expect(
        await active([
          bought(ProStore.productId, state: PurchaseStateWrapper.pending),
        ]),
        isFalse,
      );
    },
  );

  test('đọc được gói tháng và gói năm, bỏ ưu đãi và chu kỳ lạ', () async {
    iap.products = GooglePlayProductDetails.fromProductDetails(
      ProductDetailsWrapper(
        description: '',
        name: 'Pro',
        title: 'Pro',
        productId: ProStore.productId,
        productType: ProductType.subs,
        subscriptionOfferDetails: [
          offer('P1Y', '59.000 ₫'),
          offer('P1Y', '1 ₫', offerId: 'khuyen-mai'),
          offer('P1M', '10.000 ₫'),
          offer('P1W', '3.000 ₫'),
        ],
      ),
    );
    final plans = await ProStore(iap: iap).plans();
    expect(
      [for (final p in plans) (p.period, p.price)],
      [(ProPeriod.month, '10.000 ₫'), (ProPeriod.year, '59.000 ₫')],
    );
    iap.available = false;
    expect(await ProStore(iap: iap).plans(), isEmpty);
  });

  test('phần trăm tiết kiệm của gói năm, làm tròn xuống', () {
    expect(yearlySaving(10000, 59000), 50); // đúng ra là 50,83
    expect(yearlySaving(10000, 120000), 0);
    expect(yearlySaving(10000, 150000), 0);
    expect(yearlySaving(0, 59000), 0);
  });

  testWidgets('màn Pro ghi phần trăm tiết kiệm theo giá đang bán', (t) async {
    final db = (await t.runAsync(memoryDb))!;
    addTearDown(db.db.close);
    final state = AppState(db, FakeNative(), presetRepo());
    await t.runAsync(state.init);
    Future<void> show(int year) async {
      iap.products = GooglePlayProductDetails.fromProductDetails(
        ProductDetailsWrapper(
          description: '',
          name: 'Pro',
          title: 'Pro',
          productId: ProStore.productId,
          productType: ProductType.subs,
          subscriptionOfferDetails: [
            offer('P1M', '10.000 ₫', gia: 10000),
            offer('P1Y', '$year ₫', gia: year),
          ],
        ),
      );
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey(year),
          theme: appTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PaywallSheet(
              state: state,
              store: ProStore(iap: iap),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show(59000);
    expect(find.text('Tiết kiệm 50% so với trả theo tháng'), findsOneWidget);
    await show(90000);
    expect(find.text('Tiết kiệm 25% so với trả theo tháng'), findsOneWidget);
    await show(120000);
    expect(find.textContaining('Tiết kiệm'), findsNothing);
  });

  test('không hỏi được Play thì trả null, không phải hết hạn', () async {
    final loi = IAPError(source: 'google_play', code: 'x', message: '');
    expect(await active([], e: loi), isNull);
    iap.available = false;
    expect(await active([]), isNull);
  });
}
