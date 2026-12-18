// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

import '../../store_kit_2_wrappers.dart';
import 'sk2_promotional_offer.dart';

/// Apple StoreKit2's AppStore specific parameter object for generating a purchase.
class Sk2PurchaseParam extends PurchaseParam {
  /// Creates a new [Sk2PurchaseParam] object with the given data.
  Sk2PurchaseParam({
    required super.productDetails,
    super.applicationUserName,
    this.quantity = 1,
    this.winBackOfferId,
    this.promotionalOffer,
    this.introductoryOfferEligibilityCompactJWS,
    this.billingPlanType = SK2BillingPlanType.upFront,
  });

  /// Creates a [Sk2PurchaseParam] from a [ProductDetails] and a [SK2SubscriptionOffer].
  ///
  /// Depending on the [offer.type], this factory will:
  /// - For [SK2SubscriptionOfferType.winBack]: set [winBackOfferId] to [offer.id].
  /// - For [SK2SubscriptionOfferType.promotional]: set [promotionalOffer] using [offer.id] and [signature].
  /// - For [SK2SubscriptionOfferType.introductory]: create a default [Sk2PurchaseParam].
  ///
  /// [productDetails]: The details of the product to purchase.
  /// [offer]: The subscription offer to apply.
  /// [signature]: The promotional offer signature, required for promotional offers.
  factory Sk2PurchaseParam.fromOffer({
    required ProductDetails productDetails,
    required SK2SubscriptionOffer offer,
    SK2SubscriptionOfferSignature? signature,
  }) {
    switch (offer.type) {
      case SK2SubscriptionOfferType.winBack:
        return Sk2PurchaseParam(productDetails: productDetails, winBackOfferId: offer.id);
      case SK2SubscriptionOfferType.promotional:
        return Sk2PurchaseParam(
          productDetails: productDetails,
          promotionalOffer: SK2PromotionalOffer(offerId: offer.id ?? '', signature: signature!),
        );
      case SK2SubscriptionOfferType.introductory:
        return Sk2PurchaseParam(productDetails: productDetails);
    }
  }

  /// Quantity of the product user requested to buy.
  final int quantity;

  /// The win back offer identifier to apply to the purchase.
  final String? winBackOfferId;

  /// The promotional offer identifier to apply to the purchase.
  final SK2PromotionalOffer? promotionalOffer;

  /// A compact JWS, signed by your server, that sets the customer's
  /// eligibility for an introductory offer on this purchase.
  ///
  /// When non-null this is forwarded verbatim to StoreKit as
  /// [`Product.PurchaseOption.introductoryOfferEligibility(compactJWS:)`](https://developer.apple.com/documentation/storekit/product/purchaseoption/introductoryoffereligibility(compactjws:)).
  /// When null, no such purchase option is set and the App Store applies its
  /// own default introductory offer eligibility.
  ///
  /// The JWS is signed on your server with an App Store Connect In-App
  /// Purchase key; see
  /// [Generating JWS to sign App Store requests](https://developer.apple.com/documentation/storekit/generating-jws-to-sign-app-store-requests).
  /// Its `allowIntroductoryOffer` claim determines whether the customer is
  /// eligible, and can both grant an introductory offer to a customer the App
  /// Store would consider ineligible and block one for a customer it would
  /// consider eligible.
  ///
  /// This value is passed through untouched: the plugin never generates,
  /// parses, validates or inspects it.
  ///
  /// This is **not** the same as [InAppPurchaseStoreKitPlatformAddition.isIntroductoryOfferEligible],
  /// which reports the App Store's *default* eligibility for a product. This
  /// property is a pricing decision supplied by a trusted server, and is
  /// neither entitlement nor purchase verification.
  ///
  /// Available on iOS 15.0+ and macOS 12.0+; the underlying StoreKit API is
  /// back deployed, so no additional OS version check is required.
  final String? introductoryOfferEligibilityCompactJWS;

  /// Which billing plan to purchase.
  ///
  /// Defaults to [SK2BillingPlanType.upFront], the standard plan.
  /// [SK2BillingPlanType.monthly] buys a yearly subscription as monthly
  /// payments under a 12-month commitment, and is forwarded to StoreKit as
  /// [`Product.PurchaseOption.billingPlanType(_:)`](https://developer.apple.com/documentation/storekit/product/purchaseoption/billingplantype(_:)).
  ///
  /// A monthly billing plan must be configured for the subscription in App
  /// Store Connect, and is not offered in every storefront. Check
  /// [SK2SubscriptionInfo.pricingTerms] for an [SK2BillingPlanType.monthly]
  /// entry before offering it.
  ///
  /// Requesting [SK2BillingPlanType.monthly] requires iOS 26.4+ or macOS 26.4+.
  /// On earlier versions the purchase fails with a
  /// `storekit2_billing_plan_unsupported` error instead of falling back to the
  /// up-front plan.
  final SK2BillingPlanType billingPlanType;
}
