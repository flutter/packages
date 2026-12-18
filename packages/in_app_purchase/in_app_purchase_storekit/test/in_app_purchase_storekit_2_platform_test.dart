// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/src/in_app_purchase_apis.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

import 'fakes/fake_storekit_platform.dart';

void main() {
  final dummyProductWrapper = SK2Product(
    id: '2',
    displayName: 'name',
    displayPrice: '0.99',
    description: 'desc',
    price: 0.99,
    type: SK2ProductType.consumable,
    priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
  );

  TestWidgetsFlutterBinding.ensureInitialized();

  final fakeStoreKit2Platform = FakeStoreKit2Platform();
  final fakeStoreKitPlatform = FakeStoreKitPlatform();

  late InAppPurchaseStoreKitPlatform iapStoreKitPlatform;

  setUpAll(() {
    setInAppPurchaseHostApis(api: fakeStoreKitPlatform, api2: fakeStoreKit2Platform);
  });

  setUp(() {
    InAppPurchaseStoreKitPlatform.registerPlatform();
    iapStoreKitPlatform = InAppPurchasePlatform.instance as InAppPurchaseStoreKitPlatform;
    fakeStoreKit2Platform.reset();
  });

  tearDown(() => fakeStoreKit2Platform.reset());

  group('isAvailable', () {
    test('true', () async {
      expect(await iapStoreKitPlatform.isAvailable(), isTrue);
    });
  });

  group('query product list', () {
    test('should get product list and correct invalid identifiers', () async {
      final connection = InAppPurchaseStoreKitPlatform();
      final ProductDetailsResponse response = await connection.queryProductDetails(<String>{
        '123',
        '456',
        '789',
      });
      final List<ProductDetails> products = response.productDetails;
      expect(products.first.id, '123');
      expect(products[1].id, '456');
      expect(response.notFoundIDs, <String>['789']);
      expect(response.error, isNull);
      expect(response.productDetails.first.currencySymbol, r'$');
      expect(response.productDetails[1].currencySymbol, r'$');
    });
    test('should expose the billing plans of a subscription', () async {
      fakeStoreKit2Platform.subscriptionInfo['123'] = SK2SubscriptionInfoMessage(
        promotionalOffers: <SK2SubscriptionOfferMessage>[],
        subscriptionGroupID: 'group',
        subscriptionPeriod: SK2SubscriptionPeriodMessage(
          value: 1,
          unit: SK2SubscriptionPeriodUnitMessage.year,
        ),
        pricingTerms: <SK2PricingTermsMessage>[
          SK2PricingTermsMessage(
            billingPlanType: SK2BillingPlanTypeMessage.upFront,
            billingPrice: 119.88,
            billingDisplayPrice: r'$119.88',
            billingPeriod: SK2SubscriptionPeriodMessage(
              value: 1,
              unit: SK2SubscriptionPeriodUnitMessage.year,
            ),
            subscriptionOffers: <SK2SubscriptionOfferMessage>[],
          ),
          SK2PricingTermsMessage(
            billingPlanType: SK2BillingPlanTypeMessage.monthly,
            billingPrice: 9.99,
            billingDisplayPrice: r'$9.99',
            billingPeriod: SK2SubscriptionPeriodMessage(
              value: 1,
              unit: SK2SubscriptionPeriodUnitMessage.month,
            ),
            subscriptionOffers: <SK2SubscriptionOfferMessage>[
              SK2SubscriptionOfferMessage(
                id: 'monthly_intro',
                price: 0,
                type: SK2SubscriptionOfferTypeMessage.introductory,
                period: SK2SubscriptionPeriodMessage(
                  value: 1,
                  unit: SK2SubscriptionPeriodUnitMessage.month,
                ),
                periodCount: 1,
                paymentMode: SK2SubscriptionOfferPaymentModeMessage.freeTrial,
              ),
            ],
            commitmentInfo: SK2CommitmentInfoMessage(
              price: 119.88,
              displayPrice: r'$119.88',
              period: SK2SubscriptionPeriodMessage(
                value: 12,
                unit: SK2SubscriptionPeriodUnitMessage.month,
              ),
            ),
          ),
        ],
      );

      final connection = InAppPurchaseStoreKitPlatform();
      final ProductDetailsResponse response = await connection.queryProductDetails(<String>{'123'});

      final details = response.productDetails.first as AppStoreProduct2Details;
      final List<SK2PricingTerms> terms = details.sk2Product.subscription!.pricingTerms!;

      expect(terms, hasLength(2));
      expect(terms.first.billingPlanType, SK2BillingPlanType.upFront);
      expect(terms.first.billingDisplayPrice, r'$119.88');
      expect(terms.first.billingPeriod.unit, SK2SubscriptionPeriodUnit.year);
      expect(terms.first.subscriptionOffers, isEmpty);
      expect(terms.first.commitmentInfo, isNull);
      expect(terms[1].billingPlanType, SK2BillingPlanType.monthly);
      expect(terms[1].billingPrice, 9.99);
      expect(terms[1].billingDisplayPrice, r'$9.99');
      expect(terms[1].billingPeriod.value, 1);
      expect(terms[1].billingPeriod.unit, SK2SubscriptionPeriodUnit.month);
      expect(terms[1].subscriptionOffers, hasLength(1));
      expect(terms[1].subscriptionOffers.first.id, 'monthly_intro');
      expect(terms[1].commitmentInfo!.price, 119.88);
      expect(terms[1].commitmentInfo!.displayPrice, r'$119.88');
      expect(terms[1].commitmentInfo!.period.value, 12);
      expect(terms[1].commitmentInfo!.period.unit, SK2SubscriptionPeriodUnit.month);
    });

    test('should expose no billing plans when the platform reports none', () async {
      fakeStoreKit2Platform.subscriptionInfo['123'] = SK2SubscriptionInfoMessage(
        promotionalOffers: <SK2SubscriptionOfferMessage>[],
        subscriptionGroupID: 'group',
        subscriptionPeriod: SK2SubscriptionPeriodMessage(
          value: 1,
          unit: SK2SubscriptionPeriodUnitMessage.year,
        ),
      );

      final connection = InAppPurchaseStoreKitPlatform();
      final ProductDetailsResponse response = await connection.queryProductDetails(<String>{'123'});

      final details = response.productDetails.first as AppStoreProduct2Details;
      expect(details.sk2Product.subscription!.pricingTerms, isNull);
    });

    test('if query products throws error, should get error object in the response', () async {
      fakeStoreKit2Platform.queryProductException = PlatformException(
        code: 'error_code',
        message: 'error_message',
        details: <Object, Object>{'info': 'error_info'},
      );
      final connection = InAppPurchaseStoreKitPlatform();
      final ProductDetailsResponse response = await connection.queryProductDetails(<String>{
        '123',
        '456',
        '789',
      });
      expect(response.productDetails, <ProductDetails>[]);
      expect(response.notFoundIDs, <String>['123', '456', '789']);
      expect(response.error, isNotNull);
      expect(response.error!.source, kIAPSource);
      expect(response.error!.code, 'error_code');
      expect(response.error!.message, 'error_message');
      expect(response.error!.details, <Object, Object>{'info': 'error_info'});
    });
  });

  group('make payment', () {
    test(
      'buying non consumable, should get purchase objects in the purchase update callback',
      () async {
        final details = <PurchaseDetails>[];
        final completer = Completer<List<PurchaseDetails>>();
        final Stream<List<PurchaseDetails>> stream = iapStoreKitPlatform.purchaseStream;

        late StreamSubscription<List<PurchaseDetails>> subscription;
        subscription = stream.listen((List<PurchaseDetails> purchaseDetailsList) {
          details.addAll(purchaseDetailsList);
          if (purchaseDetailsList.first.status == PurchaseStatus.purchased) {
            completer.complete(details);
            subscription.cancel();
          }
        });
        final purchaseParam = AppStorePurchaseParam(
          productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
          applicationUserName: 'appName',
        );
        await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

        final List<PurchaseDetails> result = await completer.future;
        expect(result.length, 1);
        expect(result.first.productID, dummyProductWrapper.id);
        expect(result.first.status, PurchaseStatus.purchased);
        expect(result.first.pendingCompletePurchase, true);
        expect(result.first.transactionDate, (123123.121 * 1000).round().toString());
      },
    );

    test(
      'buying consumable, should get purchase objects in the purchase update callback',
      () async {
        final details = <PurchaseDetails>[];
        final completer = Completer<List<PurchaseDetails>>();
        final Stream<List<PurchaseDetails>> stream = iapStoreKitPlatform.purchaseStream;

        late StreamSubscription<List<PurchaseDetails>> subscription;
        subscription = stream.listen((List<PurchaseDetails> purchaseDetailsList) {
          details.addAll(purchaseDetailsList);
          if (purchaseDetailsList.first.status == PurchaseStatus.purchased) {
            completer.complete(details);
            subscription.cancel();
          }
        });
        final purchaseParam = AppStorePurchaseParam(
          productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
          applicationUserName: 'appName',
        );
        await iapStoreKitPlatform.buyConsumable(purchaseParam: purchaseParam);

        final List<PurchaseDetails> result = await completer.future;
        expect(result.length, 1);
        expect(result.first.productID, dummyProductWrapper.id);
        expect(result.first.transactionDate, (123123.121 * 1000).round().toString());
      },
    );

    test('buying consumable, should throw when autoConsume is false', () async {
      final purchaseParam = AppStorePurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'appName',
      );
      expect(
        () => iapStoreKitPlatform.buyConsumable(purchaseParam: purchaseParam, autoConsume: false),
        throwsA(isInstanceOf<AssertionError>()),
      );
    });

    test(
      'buying consumable, should get PurchaseVerificationData with serverVerificationData, localVerificationData, and appAccountToken',
      () async {
        final details = <PurchaseDetails>[];
        final completer = Completer<List<PurchaseDetails>>();
        final Stream<List<PurchaseDetails>> stream = iapStoreKitPlatform.purchaseStream;

        late final StreamSubscription<List<PurchaseDetails>> subscription;
        subscription = stream.listen((List<PurchaseDetails> purchaseDetailsList) {
          details.addAll(purchaseDetailsList);
          if (purchaseDetailsList.first.status == PurchaseStatus.purchased) {
            completer.complete(details);
            subscription.cancel();
          }
        });
        final purchaseParam = AppStorePurchaseParam(
          productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
          applicationUserName: 'appName',
        );
        await iapStoreKitPlatform.buyConsumable(purchaseParam: purchaseParam);

        final List<PurchaseDetails> result = await completer.future;
        expect(result.length, 1);
        expect(result.first.productID, dummyProductWrapper.id);
        expect(result.first.verificationData.serverVerificationData, 'receiptData');
        expect(result.first.verificationData.localVerificationData, 'jsonRepresentation');
        final sk2Details = result.first as SK2PurchaseDetails;
        expect(sk2Details.appAccountToken, 'appAccountToken');
        expect(sk2Details.expirationDate, (321321.32 * 1000).round().toString());
        expect(sk2Details.sk2Transaction, isNotNull);
        expect(sk2Details.sk2Transaction!.id, '1');
        expect(sk2Details.sk2Transaction!.originalId, '2');
        expect(sk2Details.sk2Transaction!.productId, dummyProductWrapper.id);
        expect(sk2Details.sk2Transaction!.purchaseDate, (123123.121 * 1000).round().toString());
        expect(sk2Details.sk2Transaction!.expirationDate, (321321.32 * 1000).round().toString());
        expect(sk2Details.sk2Transaction!.appAccountToken, 'appAccountToken');
        expect(sk2Details.sk2Transaction!.receiptData, 'receiptData');
        expect(sk2Details.sk2Transaction!.jsonRepresentation, 'jsonRepresentation');
      },
    );

    test('should process Sk2PurchaseParam with winBackOfferId only', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
        winBackOfferId: 'winBack123',
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.appAccountToken, 'testUser');
      expect(lastPurchaseOptions.quantity, 1);
      expect(lastPurchaseOptions.winBackOfferId, 'winBack123');
      expect(lastPurchaseOptions.promotionalOffer, isNull);
    });

    test('should process Sk2PurchaseParam with promotionalOffer only', () async {
      final fakeSignature = SK2SubscriptionOfferSignature(
        keyID: 'key123',
        signature: 'signature123',
        nonce: 'nonce123',
        timestamp: 1234567890,
      );

      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
        quantity: 2,
        promotionalOffer: SK2PromotionalOffer(signature: fakeSignature, offerId: 'promo123'),
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.appAccountToken, 'testUser');
      expect(lastPurchaseOptions.quantity, 2);
      expect(lastPurchaseOptions.promotionalOffer!.promotionalOfferId, 'promo123');
      expect(lastPurchaseOptions.promotionalOffer!.promotionalOfferSignature.keyID, 'key123');
      expect(lastPurchaseOptions.winBackOfferId, isNull);
    });

    test('should process Sk2PurchaseParam with no winBackOfferId or promotionalOffer', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.appAccountToken, 'testUser');
      expect(lastPurchaseOptions.quantity, 1);
      expect(lastPurchaseOptions.winBackOfferId, isNull);
      expect(lastPurchaseOptions.promotionalOffer, isNull);
    });

    test('should not set introductory offer eligibility JWS when it is null', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      expect(
        fakeStoreKit2Platform.lastPurchaseOptions!.introductoryOfferEligibilityCompactJWS,
        isNull,
      );
    });

    test('should forward introductory offer eligibility JWS unchanged', () async {
      const compactJWS = 'eyJhbGciOiJFUzI1NiJ9.eyJhdWQiOiJ0ZXN0In0.c2ln';

      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        introductoryOfferEligibilityCompactJWS: compactJWS,
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      expect(
        fakeStoreKit2Platform.lastPurchaseOptions!.introductoryOfferEligibilityCompactJWS,
        compactJWS,
      );
    });

    test('should send introductory offer eligibility JWS alongside other options', () async {
      final fakeSignature = SK2SubscriptionOfferSignature(
        keyID: 'key123',
        signature: 'signature123',
        nonce: 'nonce123',
        timestamp: 1234567890,
      );

      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
        quantity: 2,
        winBackOfferId: 'winBack123',
        promotionalOffer: SK2PromotionalOffer(signature: fakeSignature, offerId: 'promo123'),
        introductoryOfferEligibilityCompactJWS: 'jws-value',
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.appAccountToken, 'testUser');
      expect(lastPurchaseOptions.quantity, 2);
      expect(lastPurchaseOptions.winBackOfferId, 'winBack123');
      expect(lastPurchaseOptions.promotionalOffer!.promotionalOfferId, 'promo123');
      expect(lastPurchaseOptions.introductoryOfferEligibilityCompactJWS, 'jws-value');
    });

    test('should default to the up-front billing plan type', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      expect(
        fakeStoreKit2Platform.lastPurchaseOptions!.billingPlanType,
        SK2BillingPlanTypeMessage.upFront,
      );
    });

    test('should forward the monthly billing plan type', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        billingPlanType: SK2BillingPlanType.monthly,
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      expect(
        fakeStoreKit2Platform.lastPurchaseOptions!.billingPlanType,
        SK2BillingPlanTypeMessage.monthly,
      );
    });

    test('should forward a billing plan type alongside the other options', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
        quantity: 2,
        winBackOfferId: 'winBack123',
        billingPlanType: SK2BillingPlanType.monthly,
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.appAccountToken, 'testUser');
      expect(lastPurchaseOptions.quantity, 2);
      expect(lastPurchaseOptions.winBackOfferId, 'winBack123');
      expect(lastPurchaseOptions.billingPlanType, SK2BillingPlanTypeMessage.monthly);
    });

    test('should forward the quantity together with a monthly billing plan', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        billingPlanType: SK2BillingPlanType.monthly,
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.quantity, 1);
      expect(lastPurchaseOptions.billingPlanType, SK2BillingPlanTypeMessage.monthly);
    });

    test('should use the up-front billing plan type for a generic PurchaseParam', () async {
      final purchaseParam = PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      expect(
        fakeStoreKit2Platform.lastPurchaseOptions!.billingPlanType,
        SK2BillingPlanTypeMessage.upFront,
      );
    });

    test('should not set introductory offer eligibility JWS for a generic PurchaseParam', () async {
      final purchaseParam = PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
      );

      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      expect(
        fakeStoreKit2Platform.lastPurchaseOptions!.introductoryOfferEligibilityCompactJWS,
        isNull,
      );
    });

    test('should pass quantity for consumable product with Sk2PurchaseParam', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        quantity: 3,
        applicationUserName: 'testUser',
      );

      await iapStoreKitPlatform.buyConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.appAccountToken, 'testUser');
      expect(lastPurchaseOptions.quantity, 3);
      expect(lastPurchaseOptions.winBackOfferId, isNull);
      expect(lastPurchaseOptions.promotionalOffer, isNull);
    });

    test('should default to quantity = 1 when not provided in Sk2PurchaseParam', () async {
      final purchaseParam = Sk2PurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'testUser',
      );

      await iapStoreKitPlatform.buyConsumable(purchaseParam: purchaseParam);

      final SK2ProductPurchaseOptionsMessage lastPurchaseOptions =
          fakeStoreKit2Platform.lastPurchaseOptions!;

      expect(lastPurchaseOptions.quantity, 1);
    });

    test('user cancelled purchase should emit canceled status to purchaseStream', () async {
      fakeStoreKit2Platform.simulatedPurchaseResult = SK2ProductPurchaseResultMessage.userCancelled;

      final completer = Completer<List<PurchaseDetails>>();
      final Stream<List<PurchaseDetails>> stream = iapStoreKitPlatform.purchaseStream;

      late StreamSubscription<List<PurchaseDetails>> subscription;
      subscription = stream.listen((List<PurchaseDetails> purchaseDetailsList) {
        completer.complete(purchaseDetailsList);
        subscription.cancel();
      });

      final purchaseParam = AppStorePurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'appName',
      );
      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final List<PurchaseDetails> result = await completer.future;
      expect(result.length, 1);
      expect(result.first.productID, dummyProductWrapper.id);
      expect(result.first.status, PurchaseStatus.canceled);
      expect(result.first.pendingCompletePurchase, false);
      expect((result.first as SK2PurchaseDetails).sk2Transaction, isNull);
    });

    test('pending purchase should emit pending status to purchaseStream', () async {
      fakeStoreKit2Platform.simulatedPurchaseResult = SK2ProductPurchaseResultMessage.pending;

      final completer = Completer<List<PurchaseDetails>>();
      final Stream<List<PurchaseDetails>> stream = iapStoreKitPlatform.purchaseStream;

      late StreamSubscription<List<PurchaseDetails>> subscription;
      subscription = stream.listen((List<PurchaseDetails> purchaseDetailsList) {
        completer.complete(purchaseDetailsList);
        subscription.cancel();
      });

      final purchaseParam = AppStorePurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'appName',
      );
      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final List<PurchaseDetails> result = await completer.future;
      expect(result.length, 1);
      expect(result.first.productID, dummyProductWrapper.id);
      expect(result.first.status, PurchaseStatus.pending);
      expect(result.first.pendingCompletePurchase, false);
      expect((result.first as SK2PurchaseDetails).sk2Transaction, isNull);
    });

    test('unverified purchase should receive transaction with purchased status', () async {
      fakeStoreKit2Platform.simulatedPurchaseResult = SK2ProductPurchaseResultMessage.unverified;

      final completer = Completer<List<PurchaseDetails>>();
      final Stream<List<PurchaseDetails>> stream = iapStoreKitPlatform.purchaseStream;

      late StreamSubscription<List<PurchaseDetails>> subscription;
      subscription = stream.listen((List<PurchaseDetails> purchaseDetailsList) {
        completer.complete(purchaseDetailsList);
        subscription.cancel();
      });

      final purchaseParam = AppStorePurchaseParam(
        productDetails: AppStoreProduct2Details.fromSK2Product(dummyProductWrapper),
        applicationUserName: 'appName',
      );
      await iapStoreKitPlatform.buyNonConsumable(purchaseParam: purchaseParam);

      final List<PurchaseDetails> result = await completer.future;
      expect(result.length, 1);
      expect(result.first.productID, dummyProductWrapper.id);
      // Native side sends the transaction for unverified case
      // The transaction comes with purchased status from native side
      expect(result.first.status, PurchaseStatus.purchased);
      expect(result.first.pendingCompletePurchase, true);
    });
  });

  group('restore purchases', () {
    test('should emit restored transactions on purchase stream', () async {
      fakeStoreKit2Platform.transactionList.add(
        fakeStoreKit2Platform.createRestoredTransaction('foo', 'RT1'),
      );
      fakeStoreKit2Platform.transactionList.add(
        fakeStoreKit2Platform.createRestoredTransaction('foo', 'RT2'),
      );
      final completer = Completer<List<PurchaseDetails>>();
      final Stream<List<PurchaseDetails>> stream = iapStoreKitPlatform.purchaseStream;

      late StreamSubscription<List<PurchaseDetails>> subscription;
      subscription = stream.listen((List<PurchaseDetails> purchaseDetailsList) {
        if (purchaseDetailsList.first.status == PurchaseStatus.restored) {
          subscription.cancel();
          completer.complete(purchaseDetailsList);
        }
      });

      await iapStoreKitPlatform.restorePurchases();
      final List<PurchaseDetails> details = await completer.future;

      expect(details.length, 2);
      for (var i = 0; i < fakeStoreKit2Platform.transactionList.length; i++) {
        final SK2TransactionMessage expected = fakeStoreKit2Platform.transactionList[i];
        final PurchaseDetails actual = details[i];

        expect(actual.purchaseID, expected.id.toString());
        expect(actual.verificationData, isNotNull);
        expect(actual.status, PurchaseStatus.restored);
        // In storekit 2, restored purchases don't have to finished.
        expect(actual.pendingCompletePurchase, false);
        final sk2Details = actual as SK2PurchaseDetails;
        expect(sk2Details.sk2Transaction, isNotNull);
        expect(sk2Details.sk2Transaction!.id, expected.id.toString());
        expect(sk2Details.sk2Transaction!.originalId, expected.originalId.toString());
      }
    });
  });

  group('billing configuration', () {
    test('country_code', () async {
      const expectedCountryCode = 'ABC';
      final String countryCode = await iapStoreKitPlatform.countryCode();
      expect(countryCode, expectedCountryCode);
    });
  });

  group('manage subscriptions', () {
    test('forwards the call to the platform', () async {
      await InAppPurchaseStoreKitPlatformAddition().showManageSubscriptions();
      expect(fakeStoreKit2Platform.showManageSubscriptionsCallCount, 1);
    });
  });

  group('win back offers eligibility', () {
    late FakeStoreKit2Platform fakeStoreKit2Platform;

    setUp(() async {
      fakeStoreKit2Platform = FakeStoreKit2Platform();
      fakeStoreKit2Platform.reset();
      setInAppPurchaseHostApis(api2: fakeStoreKit2Platform);
      await InAppPurchaseStoreKitPlatform.enableStoreKit2();
    });

    test('should return true when offer is eligible', () async {
      fakeStoreKit2Platform.validProductIDs = <String>{'sub1'};
      fakeStoreKit2Platform.eligibleWinBackOffers['sub1'] = <String>{'winback1'};
      fakeStoreKit2Platform.validProducts['sub1'] = SK2Product(
        id: 'sub1',
        displayName: 'Subscription',
        displayPrice: r'$9.99',
        description: 'Monthly subscription',
        price: 9.99,
        type: SK2ProductType.autoRenewable,
        subscription: const SK2SubscriptionInfo(
          subscriptionGroupID: 'group1',
          promotionalOffers: <SK2SubscriptionOffer>[],
          subscriptionPeriod: SK2SubscriptionPeriod(
            value: 1,
            unit: SK2SubscriptionPeriodUnit.month,
          ),
        ),
        priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
      );

      final bool result = await iapStoreKitPlatform.isWinBackOfferEligible('sub1', 'winback1');

      expect(result, isTrue);
    });

    test('should return false when offer is not eligible', () async {
      fakeStoreKit2Platform.validProductIDs = <String>{'sub1'};
      fakeStoreKit2Platform.eligibleWinBackOffers = <String, Set<String>>{};
      fakeStoreKit2Platform.validProducts['sub1'] = SK2Product(
        id: 'sub1',
        displayName: 'Subscription',
        displayPrice: r'$9.99',
        description: 'Monthly subscription',
        price: 9.99,
        type: SK2ProductType.autoRenewable,
        subscription: const SK2SubscriptionInfo(
          subscriptionGroupID: 'group1',
          promotionalOffers: <SK2SubscriptionOffer>[],
          subscriptionPeriod: SK2SubscriptionPeriod(
            value: 1,
            unit: SK2SubscriptionPeriodUnit.month,
          ),
        ),
        priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
      );

      final bool result = await iapStoreKitPlatform.isWinBackOfferEligible('sub1', 'winback1');

      expect(result, isFalse);
    });

    test('should throw product not found error for invalid product', () async {
      expect(
        () => iapStoreKitPlatform.isWinBackOfferEligible('invalid_product', 'winback1'),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException e) => e.code,
            'code',
            'storekit2_failed_to_fetch_product',
          ),
        ),
      );
    });

    test('should throw subscription error for non-subscription product', () async {
      fakeStoreKit2Platform.validProductIDs = <String>{'consumable1'};
      fakeStoreKit2Platform.validProducts['consumable1'] = SK2Product(
        id: 'consumable1',
        displayName: 'Coins',
        displayPrice: r'$0.99',
        description: 'Game currency',
        price: 0.99,
        type: SK2ProductType.consumable,
        priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
      );

      expect(
        () => iapStoreKitPlatform.isWinBackOfferEligible('consumable1', 'winback1'),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException e) => e.code,
            'code',
            'storekit2_not_subscription',
          ),
        ),
      );
    });

    test('should throw platform exception when StoreKit2 is not supported', () async {
      await InAppPurchaseStoreKitPlatform.enableStoreKit1();

      expect(
        () => iapStoreKitPlatform.isWinBackOfferEligible('sub1', 'winback1'),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException e) => e.code,
            'code',
            'storekit2_not_enabled',
          ),
        ),
      );
    });
  });

  group('introductory offers eligibility', () {
    late FakeStoreKit2Platform fakeStoreKit2Platform;

    setUp(() async {
      fakeStoreKit2Platform = FakeStoreKit2Platform();
      fakeStoreKit2Platform.reset();
      setInAppPurchaseHostApis(api2: fakeStoreKit2Platform);
      await InAppPurchaseStoreKitPlatform.enableStoreKit2();
    });

    test('should return true when introductory offer is eligible', () async {
      fakeStoreKit2Platform.validProductIDs = <String>{'sub1'};
      fakeStoreKit2Platform.eligibleIntroductoryOffers['sub1'] = true;
      fakeStoreKit2Platform.validProducts['sub1'] = SK2Product(
        id: 'sub1',
        displayName: 'Subscription',
        displayPrice: r'$9.99',
        description: 'Monthly subscription',
        price: 9.99,
        type: SK2ProductType.autoRenewable,
        subscription: const SK2SubscriptionInfo(
          subscriptionGroupID: 'group1',
          promotionalOffers: <SK2SubscriptionOffer>[],
          subscriptionPeriod: SK2SubscriptionPeriod(
            value: 1,
            unit: SK2SubscriptionPeriodUnit.month,
          ),
        ),
        priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
      );

      final bool result = await iapStoreKitPlatform.isIntroductoryOfferEligible('sub1');

      expect(result, isTrue);
    });

    test('should return false when introductory offer is not eligible', () async {
      fakeStoreKit2Platform.validProductIDs = <String>{'sub1'};
      fakeStoreKit2Platform.eligibleIntroductoryOffers['sub1'] = false;
      fakeStoreKit2Platform.validProducts['sub1'] = SK2Product(
        id: 'sub1',
        displayName: 'Subscription',
        displayPrice: r'$9.99',
        description: 'Monthly subscription',
        price: 9.99,
        type: SK2ProductType.autoRenewable,
        subscription: const SK2SubscriptionInfo(
          subscriptionGroupID: 'group1',
          promotionalOffers: <SK2SubscriptionOffer>[],
          subscriptionPeriod: SK2SubscriptionPeriod(
            value: 1,
            unit: SK2SubscriptionPeriodUnit.month,
          ),
        ),
        priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
      );

      final bool result = await iapStoreKitPlatform.isIntroductoryOfferEligible('sub1');

      expect(result, isFalse);
    });

    test('should throw product not found error for invalid product', () async {
      expect(
        () => iapStoreKitPlatform.isIntroductoryOfferEligible('invalid_product'),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException e) => e.code,
            'code',
            'storekit2_failed_to_fetch_product',
          ),
        ),
      );
    });

    test('should throw subscription error for non-subscription product', () async {
      fakeStoreKit2Platform.validProductIDs = <String>{'consumable1'};
      fakeStoreKit2Platform.validProducts['consumable1'] = SK2Product(
        id: 'consumable1',
        displayName: 'Coins',
        displayPrice: r'$0.99',
        description: 'Game currency',
        price: 0.99,
        type: SK2ProductType.consumable,
        priceLocale: SK2PriceLocale(currencyCode: 'USD', currencySymbol: r'$'),
      );

      expect(
        () => iapStoreKitPlatform.isIntroductoryOfferEligible('consumable1'),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException e) => e.code,
            'code',
            'storekit2_not_subscription',
          ),
        ),
      );
    });

    test('should throw platform exception when StoreKit2 is not supported', () async {
      await InAppPurchaseStoreKitPlatform.enableStoreKit1();

      expect(
        () => iapStoreKitPlatform.isIntroductoryOfferEligible('sub1'),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException e) => e.code,
            'code',
            'storekit2_not_enabled',
          ),
        ),
      );
    });
  });

  group('unfinished transactions', () {
    test('should return unfinished transactions', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.unfinishedTransactions();

      expect(transactions, isNotEmpty);
      expect(transactions.first.id, '123');
      expect(transactions.first.productId, 'product_id');
      expect(transactions.first.expirationDate, (321321.32 * 1000).round().toString());
    });

    test('should expose receiptData (JWS) in unfinished transactions', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.unfinishedTransactions();

      expect(transactions, isNotEmpty);
      expect(transactions.first.receiptData, isNotNull);
      expect(transactions.first.receiptData, 'fake_jws_representation');
    });

    test('should expose appAccountToken in unfinished transactions', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.unfinishedTransactions();

      expect(transactions, isNotEmpty);
      expect(transactions.first.appAccountToken, isNotNull);
      expect(transactions.first.appAccountToken, 'fake_app_account_token');
    });

    test('should expose purchased quantity in unfinished transactions', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.unfinishedTransactions();

      expect(transactions, isNotEmpty);
      expect(transactions.first.quantity, 3);
    });
  });

  group('transactions', () {
    test('should return transactions', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.transactions();

      expect(transactions, isNotEmpty);
      expect(transactions.first.id, '123');
      expect(transactions.first.productId, 'product_id');
      expect(transactions.first.quantity, 2);
    });
  });

  group('current entitlements', () {
    test('should return current entitlements', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.currentEntitlements();

      expect(transactions, isNotEmpty);
      expect(transactions.first.id, '123');
      expect(transactions.first.productId, 'product_id');
      expect(transactions.first.expirationDate, (321321.32 * 1000).round().toString());
    });

    test('should expose receiptData (JWS) in current entitlements', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.currentEntitlements();

      expect(transactions, isNotEmpty);
      expect(transactions.first.receiptData, isNotNull);
      expect(transactions.first.receiptData, 'fake_jws_representation');
    });

    test('should expose appAccountToken in current entitlements', () async {
      final List<SK2Transaction> transactions = await SK2Transaction.currentEntitlements();

      expect(transactions, isNotEmpty);
      expect(transactions.first.appAccountToken, isNotNull);
      expect(transactions.first.appAccountToken, 'fake_app_account_token');
    });
  });
}
