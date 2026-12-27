// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/services.dart';

import '../../store_kit_2_wrappers.dart';
import '../in_app_purchase_apis.dart';

/// A wrapper around StoreKit2's ProductType
/// https://developer.apple.com/documentation/storekit/product/producttype
/// The types of in-app purchases.
enum SK2ProductType {
  /// A consumable in-app purchase.
  consumable,

  /// A non-consumable in-app purchase.
  nonConsumable,

  /// A non-renewing subscription.
  nonRenewable,

  /// An auto-renewable subscription.
  autoRenewable,
}

extension on SK2ProductTypeMessage {
  /// Convert the equivalent pigeon class of [SK2ProductTypeMessage] into an instance of [SK2ProductType].
  SK2ProductType convertFromPigeon() {
    switch (this) {
      case SK2ProductTypeMessage.autoRenewable:
        return SK2ProductType.autoRenewable;
      case SK2ProductTypeMessage.consumable:
        return SK2ProductType.consumable;
      case SK2ProductTypeMessage.nonConsumable:
        return SK2ProductType.nonConsumable;
      case SK2ProductTypeMessage.nonRenewable:
        return SK2ProductType.nonRenewable;
    }
  }
}

extension on SK2ProductType {
  SK2ProductTypeMessage convertToPigeon() {
    switch (this) {
      case SK2ProductType.autoRenewable:
        return SK2ProductTypeMessage.autoRenewable;
      case SK2ProductType.consumable:
        return SK2ProductTypeMessage.consumable;
      case SK2ProductType.nonConsumable:
        return SK2ProductTypeMessage.nonConsumable;
      case SK2ProductType.nonRenewable:
        return SK2ProductTypeMessage.nonRenewable;
    }
  }
}

/// A wrapper around StoreKit2's SubscriptionOfferType
/// https://developer.apple.com/documentation/appstoreserverapi/offertype/
/// The subscription offer types.
enum SK2SubscriptionOfferType {
  /// An introductory offer.
  introductory,

  /// A promotional offer.
  promotional,

  /// A win-back offer.
  winBack,
}

extension on SK2SubscriptionOfferTypeMessage {
  SK2SubscriptionOfferType convertFromPigeon() {
    switch (this) {
      case SK2SubscriptionOfferTypeMessage.introductory:
        return SK2SubscriptionOfferType.introductory;
      case SK2SubscriptionOfferTypeMessage.promotional:
        return SK2SubscriptionOfferType.promotional;
      case SK2SubscriptionOfferTypeMessage.winBack:
        return SK2SubscriptionOfferType.winBack;
    }
  }
}

/// A wrapper around StoreKit2's SubscriptionOffer
/// https://developer.apple.com/documentation/storekit/product/subscriptionoffer
/// Information about a subscription offer on a product.
class SK2SubscriptionOffer {
  /// Creates a new [SK2SubscriptionOffer]
  SK2SubscriptionOffer({
    this.id,
    required this.price,
    required this.type,
    required this.period,
    required this.periodCount,
    required this.paymentMode,
  });

  /// The subscription offer identifier.
  final String? id;

  /// The decimal representation of the discounted price of the subscription offer.
  final double price;

  /// The type of subscription offer, either introductory or promotional.
  final SK2SubscriptionOfferType type;

  /// The subscription period for the subscription offer.
  final SK2SubscriptionPeriod period;

  /// The number of periods that the subscription offer renews for.
  final int periodCount;

  /// The payment modes for subscription offers that apply to a transaction.
  final SK2SubscriptionOfferPaymentMode paymentMode;
}

extension on SK2SubscriptionOfferMessage {
  SK2SubscriptionOffer convertFromPigeon() {
    return SK2SubscriptionOffer(
      id: id,
      price: price,
      type: type.convertFromPigeon(),
      period: period.convertFromPigeon(),
      periodCount: periodCount,
      paymentMode: paymentMode.convertFromPigeon(),
    );
  }
}

/// A wrapper around StoreKit2's SubscriptionInfo
/// https://developer.apple.com/documentation/storekit/product/subscriptioninfo
/// Information about an auto-renewable subscription,
/// such as its status, period, subscription group, and subscription offer details.
class SK2SubscriptionInfo {
  /// Creates a new instance of [SK2SubscriptionInfo]
  const SK2SubscriptionInfo({
    required this.subscriptionGroupID,
    required this.promotionalOffers,
    required this.subscriptionPeriod,
    this.pricingTerms,
  });

  /// An array of all the promotional offers configured for this subscription.
  final List<SK2SubscriptionOffer> promotionalOffers;

  /// The group identifier for this subscription.
  final String subscriptionGroupID;

  /// The duration that this subscription lasts before auto-renewing.
  final SK2SubscriptionPeriod subscriptionPeriod;

  /// Every billing plan available for this subscription in the customer's
  /// storefront.
  ///
  /// Returns `null` on iOS below 26.4, where StoreKit has no such concept. A standard
  /// subscription has a single [SK2BillingPlanType.upFront] entry; a yearly
  /// subscription with a 12-month commitment configured also has an
  /// [SK2BillingPlanType.monthly] one, but only where that plan is available.
  final List<SK2PricingTerms>? pricingTerms;
}

/// The way a subscription bills.
/// https://developer.apple.com/documentation/storekit/product/subscriptioninfo/billingplantype
enum SK2BillingPlanType {
  /// Billed in full, up front, for the whole period. The default.
  upFront,

  /// Billed monthly for the duration of a 12-month commitment.
  monthly,

  /// A billing plan this version of the plugin does not recognize.
  unknown,
}

/// A wrapper around StoreKit2's CommitmentInfo
/// https://developer.apple.com/documentation/storekit/product/subscriptioninfo/commitmentinfo
/// The total commitment behind a [SK2BillingPlanType.monthly] plan.
class SK2CommitmentInfo {
  /// Creates a new instance of [SK2CommitmentInfo]
  const SK2CommitmentInfo({required this.price, required this.displayPrice, required this.period});

  /// The total price of the full commitment.
  final double price;

  /// The localized total price of the full commitment, suitable for display.
  final String displayPrice;

  /// How long the commitment lasts, as configured in App Store Connect.
  ///
  /// Read this rather than assuming twelve months.
  final SK2SubscriptionPeriod period;
}

/// A wrapper around StoreKit2's PricingTerms
/// https://developer.apple.com/documentation/storekit/product/subscriptioninfo/pricingterms-swift.struct
/// One billing plan available for a subscription.
class SK2PricingTerms {
  /// Creates a new instance of [SK2PricingTerms]
  const SK2PricingTerms({
    required this.billingPlanType,
    required this.billingPrice,
    required this.billingDisplayPrice,
    required this.billingPeriod,
    required this.subscriptionOffers,
    this.commitmentInfo,
  });

  /// Whether this plan bills up front or monthly.
  final SK2BillingPlanType billingPlanType;

  /// The price charged for each billing period.
  final double billingPrice;

  /// The localized price charged for each billing period, suitable for display.
  final String billingDisplayPrice;

  /// How often this plan bills.
  ///
  /// A [SK2BillingPlanType.monthly] plan bills monthly even though
  /// [SK2SubscriptionInfo.subscriptionPeriod] is a year.
  final SK2SubscriptionPeriod billingPeriod;

  /// The offers available on this billing plan specifically.
  ///
  /// This is not the same as [SK2SubscriptionInfo.promotionalOffers], which
  /// lists the offers of the subscription as a whole; an offer may be
  /// configured for one billing plan and not another.
  final List<SK2SubscriptionOffer> subscriptionOffers;

  /// Only set when [billingPlanType] is [SK2BillingPlanType.monthly].
  final SK2CommitmentInfo? commitmentInfo;
}

extension on SK2BillingPlanTypeMessage {
  SK2BillingPlanType convertFromPigeon() {
    return switch (this) {
      SK2BillingPlanTypeMessage.upFront => SK2BillingPlanType.upFront,
      SK2BillingPlanTypeMessage.monthly => SK2BillingPlanType.monthly,
      SK2BillingPlanTypeMessage.unknown => SK2BillingPlanType.unknown,
    };
  }
}

extension on SK2BillingPlanType {
  SK2BillingPlanTypeMessage convertToPigeon() {
    return switch (this) {
      SK2BillingPlanType.upFront => SK2BillingPlanTypeMessage.upFront,
      SK2BillingPlanType.monthly => SK2BillingPlanTypeMessage.monthly,
      SK2BillingPlanType.unknown => SK2BillingPlanTypeMessage.unknown,
    };
  }
}

extension on SK2CommitmentInfoMessage {
  SK2CommitmentInfo convertFromPigeon() {
    return SK2CommitmentInfo(
      price: price,
      displayPrice: displayPrice,
      period: period.convertFromPigeon(),
    );
  }
}

extension on SK2PricingTermsMessage {
  SK2PricingTerms convertFromPigeon() {
    return SK2PricingTerms(
      billingPlanType: billingPlanType.convertFromPigeon(),
      billingPrice: billingPrice,
      billingDisplayPrice: billingDisplayPrice,
      billingPeriod: billingPeriod.convertFromPigeon(),
      subscriptionOffers: subscriptionOffers
          .map((SK2SubscriptionOfferMessage offer) => offer.convertFromPigeon())
          .toList(),
      commitmentInfo: commitmentInfo?.convertFromPigeon(),
    );
  }
}

extension on SK2SubscriptionInfoMessage {
  SK2SubscriptionInfo convertFromPigeon() {
    return SK2SubscriptionInfo(
      subscriptionGroupID: subscriptionGroupID,
      promotionalOffers: promotionalOffers
          .map((SK2SubscriptionOfferMessage offer) => offer.convertFromPigeon())
          .toList(),
      subscriptionPeriod: subscriptionPeriod.convertFromPigeon(),
      pricingTerms: pricingTerms
          ?.map((SK2PricingTermsMessage terms) => terms.convertFromPigeon())
          .toList(),
    );
  }
}

/// A wrapper around StoreKit2's SubscriptionPeriod
/// https://developer.apple.com/documentation/storekit/product/subscriptionperiod
/// Values that represent the duration of time between subscription renewals.
class SK2SubscriptionPeriod {
  /// Creates a new instance of [SK2SubscriptionPeriod]
  const SK2SubscriptionPeriod({required this.value, required this.unit});

  /// The number of units that the period represents.
  final int value;

  /// The unit of time that this period represents.
  final SK2SubscriptionPeriodUnit unit;
}

extension on SK2SubscriptionPeriodMessage {
  SK2SubscriptionPeriod convertFromPigeon() {
    return SK2SubscriptionPeriod(value: value, unit: unit.convertFromPigeon());
  }
}

/// A wrapper around StoreKit2's SubscriptionPeriodUnit
/// https://developer.apple.com/documentation/storekit/product/subscriptionperiod/3749576-unit
/// The increment of time for the subscription period.
enum SK2SubscriptionPeriodUnit {
  /// A subscription period unit of a day.
  day,

  /// A subscription period unit of a week.
  week,

  /// A subscription period unit of a month.
  month,

  /// A subscription period unit of a year.
  year,
}

extension on SK2SubscriptionPeriodUnitMessage {
  SK2SubscriptionPeriodUnit convertFromPigeon() {
    switch (this) {
      case SK2SubscriptionPeriodUnitMessage.day:
        return SK2SubscriptionPeriodUnit.day;
      case SK2SubscriptionPeriodUnitMessage.week:
        return SK2SubscriptionPeriodUnit.week;
      case SK2SubscriptionPeriodUnitMessage.month:
        return SK2SubscriptionPeriodUnit.month;
      case SK2SubscriptionPeriodUnitMessage.year:
        return SK2SubscriptionPeriodUnit.year;
    }
  }
}

/// A wrapper around StoreKit2's [PaymentMode](https://developer.apple.com/documentation/storekit/product/subscriptionoffer/paymentmode)
/// The payment modes for subscription offers that apply to a transaction.
enum SK2SubscriptionOfferPaymentMode {
  /// A payment mode of a product discount that applies over a single billing period or multiple billing periods.
  payAsYouGo,

  /// A payment mode of a product discount that applies the discount up front.
  payUpFront,

  /// A payment mode of a product discount that indicates a free trial offer.
  freeTrial,
}

extension on SK2SubscriptionOfferPaymentModeMessage {
  SK2SubscriptionOfferPaymentMode convertFromPigeon() {
    switch (this) {
      case SK2SubscriptionOfferPaymentModeMessage.payAsYouGo:
        return SK2SubscriptionOfferPaymentMode.payAsYouGo;
      case SK2SubscriptionOfferPaymentModeMessage.payUpFront:
        return SK2SubscriptionOfferPaymentMode.payUpFront;
      case SK2SubscriptionOfferPaymentModeMessage.freeTrial:
        return SK2SubscriptionOfferPaymentMode.freeTrial;
    }
  }
}

/// A wrapper around StoreKit2's [Locale](https://developer.apple.com/documentation/foundation/locale)
/// The payment modes for subscription offers that apply to a transaction.
class SK2PriceLocale {
  /// Creates a new instance of [SK2PriceLocale]
  SK2PriceLocale({required this.currencyCode, required this.currencySymbol});

  /// The currency code this format style uses.
  final String currencyCode;

  /// The currency symbol this format style uses.
  final String currencySymbol;

  /// Convert this instance of [SK2PriceLocale] to [SK2PriceLocaleMessage]
  SK2PriceLocaleMessage convertToPigeon() {
    return SK2PriceLocaleMessage(currencyCode: currencyCode, currencySymbol: currencySymbol);
  }
}

extension on SK2PriceLocaleMessage {
  SK2PriceLocale convertFromPigeon() {
    return SK2PriceLocale(currencyCode: currencyCode, currencySymbol: currencySymbol);
  }
}

/// Wrapper around [PurchaseResult]
/// https://developer.apple.com/documentation/storekit/product/purchaseresult
enum SK2ProductPurchaseResult {
  /// The purchase succeeded and results in a transaction signed by the App Store.
  success,

  /// The purchase succeeded but the transation could not be verified.
  unverified,

  /// The user canceled the purchase.
  userCancelled,

  /// The purchase is pending, and requires action from the customer.
  pending,
}

/// Wrapper around [PurchaseOption]
/// https://developer.apple.com/documentation/storekit/product/purchaseoption
class SK2ProductPurchaseOptions {
  /// Creates a new instance of [SK2ProductPurchaseOptions].
  SK2ProductPurchaseOptions({
    this.appAccountToken,
    this.quantity,
    this.promotionalOffer,
    this.winBackOfferId,
    this.introductoryOfferEligibilityCompactJWS,
    this.billingPlanType = SK2BillingPlanType.upFront,
  });

  /// Sets a UUID to associate the purchase with an account in your system.
  final String? appAccountToken;

  /// Indicates the quantity of items the customer is purchasing.
  final int? quantity;

  /// Sets a promotional offer to a purchase.
  final SK2SubscriptionOfferPurchaseMessage? promotionalOffer;

  /// Sets a win back offer to a purchase.
  final String? winBackOfferId;

  /// Sets the customer's introductory offer eligibility for this purchase,
  /// as a compact JWS signed by your server.
  ///
  /// See [Sk2PurchaseParam.introductoryOfferEligibilityCompactJWS].
  final String? introductoryOfferEligibilityCompactJWS;

  /// Selects which billing plan to purchase.
  ///
  /// See [Sk2PurchaseParam.billingPlanType].
  final SK2BillingPlanType billingPlanType;

  /// Convert to pigeon representation [SK2ProductPurchaseOptionsMessage].
  SK2ProductPurchaseOptionsMessage convertToPigeon() {
    return SK2ProductPurchaseOptionsMessage(
      appAccountToken: appAccountToken,
      quantity: quantity,
      winBackOfferId: winBackOfferId,
      promotionalOffer: promotionalOffer,
      introductoryOfferEligibilityCompactJWS: introductoryOfferEligibilityCompactJWS,
      billingPlanType: billingPlanType.convertToPigeon(),
    );
  }
}

extension on SK2ProductPurchaseResultMessage {
  SK2ProductPurchaseResult convertFromPigeon() {
    return switch (this) {
      SK2ProductPurchaseResultMessage.success => SK2ProductPurchaseResult.success,
      SK2ProductPurchaseResultMessage.userCancelled => SK2ProductPurchaseResult.userCancelled,
      SK2ProductPurchaseResultMessage.pending => SK2ProductPurchaseResult.pending,
      SK2ProductPurchaseResultMessage.unverified => SK2ProductPurchaseResult.unverified,
    };
  }
}

/// A wrapper around StoreKit2's [Product](https://developer.apple.com/documentation/storekit/product).
/// The Product type represents the in-app purchases that you configure in
/// App Store Connect and make available for purchase within your app.
class SK2Product {
  /// Creates a new [SKStorefrontWrapper] with the provided information.
  SK2Product({
    required this.id,
    required this.displayName,
    required this.displayPrice,
    required this.description,
    required this.price,
    required this.type,
    required this.priceLocale,
    this.subscription,
  });

  /// The unique product identifier.
  final String id;

  /// The localized display name of the product, if it exists.
  final String displayName;

  /// The localized description of the product.
  final String description;

  /// The localized string representation of the product price, suitable for display.
  final double price;

  /// The localized price of the product as a string.
  final String displayPrice;

  /// The types of in-app purchases.
  final SK2ProductType type;

  /// The subscription information for an auto-renewable subscription.
  final SK2SubscriptionInfo? subscription;

  /// The locale and currency information for this product.
  final SK2PriceLocale priceLocale;

  /// https://developer.apple.com/documentation/storekit/product/3851116-products
  /// Given a list of identifiers, return a list of products
  /// If any of the identifiers are invalid or can't be found, they are excluded
  /// from the returned list.
  static Future<List<SK2Product>> products(List<String> identifiers) async {
    final List<SK2ProductMessage?> productsMsg = await hostApi2.products(identifiers);
    if (productsMsg.isEmpty && identifiers.isNotEmpty) {
      throw PlatformException(
        code: 'storekit_no_response',
        message: 'StoreKit: Failed to get response from platform.',
      );
    }

    return productsMsg
        .whereType<SK2ProductMessage>()
        .map((SK2ProductMessage product) => product.convertFromPigeon())
        .toList();
  }

  /// Wrapper for StoreKit's [Product.purchase]
  /// https://developer.apple.com/documentation/storekit/product/3791971-purchase
  /// Initiates a purchase for the product with the App Store and displays the confirmation sheet.
  static Future<SK2ProductPurchaseResult> purchase(
    String id, {
    SK2ProductPurchaseOptions? options,
  }) async {
    SK2ProductPurchaseResultMessage result;
    if (options != null) {
      result = await hostApi2.purchase(id, options: options.convertToPigeon());
    } else {
      result = await hostApi2.purchase(id);
    }
    return result.convertFromPigeon();
  }

  /// Checks if the user is eligible for an introductory offer.
  /// The product must be an auto-renewable subscription.
  static Future<bool> isIntroductoryOfferEligible(String productId) async {
    final bool result = await hostApi2.isIntroductoryOfferEligible(productId);

    return result;
  }

  /// Checks if the user is eligible for a specific win back offer.
  static Future<bool> isWinBackOfferEligible(String productId, String offerId) async {
    final bool result = await hostApi2.isWinBackOfferEligible(productId, offerId);

    return result;
  }

  /// Converts this instance of [SK2Product] to it's pigeon representation [SK2ProductMessage]
  SK2ProductMessage convertToPigeon() {
    return SK2ProductMessage(
      displayName: displayName,
      displayPrice: displayPrice,
      id: id,
      localizedDescription: description,
      price: price,
      priceLocale: priceLocale.convertToPigeon(),
      type: type.convertToPigeon(),
    );
  }
}

extension on SK2ProductMessage {
  SK2Product convertFromPigeon() {
    return SK2Product(
      id: id,
      displayName: displayName,
      displayPrice: displayPrice,
      price: price,
      description: localizedDescription,
      type: type.convertFromPigeon(),
      subscription: subscription?.convertFromPigeon(),
      priceLocale: priceLocale.convertFromPigeon(),
    );
  }
}
