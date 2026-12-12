// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_example/readme_examples.dart';

void main() {
  group('findBasePlanOrOffer', () {
    // Two subscriptions that share a base plan ID, expanded into one entry per
    // base plan and offer, as queryProductDetails does on Android. The offer
    // comes before its base plan so that finding the base plan depends on
    // matching a null offer ID.
    final products = <ProductDetails>[
      ..._expand('premium', <SubscriptionOfferDetailsWrapper>[
        _offer('premium-monthly-trial', basePlanId: 'monthly', offerId: 'free-trial'),
        _offer('premium-monthly', basePlanId: 'monthly'),
        _offer('premium-yearly', basePlanId: 'yearly'),
      ]),
      ..._expand('basic', <SubscriptionOfferDetailsWrapper>[
        _offer('basic-monthly', basePlanId: 'monthly'),
      ]),
    ];

    test('finds the base plan when no offer ID is given', () {
      final GooglePlayProductDetails? result = findBasePlanOrOffer(products, 'premium', 'monthly');

      expect(result?.offerToken, 'premium-monthly');
    });

    test('finds an offer of a base plan', () {
      final GooglePlayProductDetails? result = findBasePlanOrOffer(
        products,
        'premium',
        'monthly',
        offerId: 'free-trial',
      );

      expect(result?.offerToken, 'premium-monthly-trial');
    });

    test('only matches the requested product', () {
      final GooglePlayProductDetails? result = findBasePlanOrOffer(products, 'basic', 'monthly');

      expect(result?.offerToken, 'basic-monthly');
    });

    test('returns null when nothing matches', () {
      expect(findBasePlanOrOffer(products, 'premium', 'weekly'), isNull);
      expect(findBasePlanOrOffer(products, 'premium', 'yearly', offerId: 'free-trial'), isNull);
      expect(findBasePlanOrOffer(products, 'unknown', 'monthly'), isNull);
    });
  });
}

List<GooglePlayProductDetails> _expand(
  String productId,
  List<SubscriptionOfferDetailsWrapper> offers,
) {
  return GooglePlayProductDetails.fromProductDetails(
    ProductDetailsWrapper(
      description: 'description',
      name: productId,
      productId: productId,
      productType: ProductType.subs,
      subscriptionOfferDetails: offers,
      title: productId,
    ),
  );
}

SubscriptionOfferDetailsWrapper _offer(
  String offerIdToken, {
  required String basePlanId,
  String? offerId,
}) {
  return SubscriptionOfferDetailsWrapper(
    basePlanId: basePlanId,
    offerId: offerId,
    offerTags: const <String>[],
    offerIdToken: offerIdToken,
    pricingPhases: const <PricingPhaseWrapper>[
      PricingPhaseWrapper(
        billingCycleCount: 0,
        billingPeriod: 'P1M',
        formattedPrice: r'$1.99',
        priceAmountMicros: 1990000,
        priceCurrencyCode: 'USD',
        recurrenceMode: RecurrenceMode.infiniteRecurring,
      ),
    ],
  );
}
