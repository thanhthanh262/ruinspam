import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:ruinspam/services/store.dart';

class FakeIap implements InAppPurchase {
  bool available = true;
  final completed = <PurchaseDetails>[];

  @override
  Future<bool> isAvailable() async => available;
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

void main() {
  late FakeIap iap;
  setUp(() => iap = FakeIap());

  Future<bool?> active(List<GooglePlayPurchaseDetails> past, {IAPError? e}) =>
      ProStore(
        iap: iap,
        queryPast: () async =>
            QueryPurchaseDetailsResponse(pastPurchases: past, error: e),
      ).active();

  test('còn thuê bao năm thì là Pro và được xác nhận với Play', () async {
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

  test('không hỏi được Play thì trả null, không phải hết hạn', () async {
    final loi = IAPError(source: 'google_play', code: 'x', message: '');
    expect(await active([], e: loi), isNull);
    iap.available = false;
    expect(await active([]), isNull);
  });
}
