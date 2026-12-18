// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/sk2_pigeon.g.dart',
    swiftOut:
        'darwin/in_app_purchase_storekit/Sources/in_app_purchase_storekit/StoreKit2/StoreKit2Messages.g.swift',
    copyrightHeader: 'pigeons/copyright.txt',
  ),
)
enum SK2ProductTypeMessage {
  /// A consumable in-app purchase.
  consumable,

  /// A non-consumable in-app purchase.
  nonConsumable,

  /// A non-renewing subscription.
  nonRenewable,

  /// An auto-renewable subscription.
  autoRenewable,
}

enum SK2SubscriptionOfferTypeMessage { introductory, promotional, winBack }

enum SK2SubscriptionOfferPaymentModeMessage { payAsYouGo, payUpFront, freeTrial }

class SK2SubscriptionOfferMessage {
  const SK2SubscriptionOfferMessage({
    this.id,
    required this.price,
    required this.type,
    required this.period,
    required this.periodCount,
    required this.paymentMode,
  });
  final String? id;
  final double price;
  final SK2SubscriptionOfferTypeMessage type;
  final SK2SubscriptionPeriodMessage period;
  final int periodCount;
  final SK2SubscriptionOfferPaymentModeMessage paymentMode;
}

enum SK2SubscriptionPeriodUnitMessage { day, week, month, year }

class SK2SubscriptionPeriodMessage {
  const SK2SubscriptionPeriodMessage({required this.value, required this.unit});

  /// The number of units that the period represents.
  final int value;

  /// The unit of time that this period represents.
  final SK2SubscriptionPeriodUnitMessage unit;
}

/// The way a subscription bills: up front for the whole period, or monthly
/// under a 12-month commitment.
/// https://developer.apple.com/documentation/storekit/product/subscriptioninfo/billingplantype
enum SK2BillingPlanTypeMessage { upFront, monthly, unknown }

/// Details of the 12-month commitment attached to a monthly billing plan.
/// https://developer.apple.com/documentation/storekit/product/subscriptioninfo/commitmentinfo
class SK2CommitmentInfoMessage {
  const SK2CommitmentInfoMessage({
    required this.price,
    required this.displayPrice,
    required this.period,
  });

  /// The total price of the full commitment.
  final double price;

  /// The localized total price of the full commitment, suitable for display.
  final String displayPrice;

  /// How long the commitment lasts.
  final SK2SubscriptionPeriodMessage period;
}

/// One billing plan available for a subscription.
/// https://developer.apple.com/documentation/storekit/product/subscriptioninfo/pricingterms-swift.struct
class SK2PricingTermsMessage {
  const SK2PricingTermsMessage({
    required this.billingPlanType,
    required this.billingPrice,
    required this.billingDisplayPrice,
    required this.billingPeriod,
    required this.subscriptionOffers,
    this.commitmentInfo,
  });

  /// Whether this plan bills up front or monthly.
  final SK2BillingPlanTypeMessage billingPlanType;

  /// The price charged for each billing period.
  final double billingPrice;

  /// The localized price charged for each billing period, suitable for display.
  final String billingDisplayPrice;

  /// How often this plan bills.
  final SK2SubscriptionPeriodMessage billingPeriod;

  /// The offers available on this billing plan specifically.
  final List<SK2SubscriptionOfferMessage> subscriptionOffers;

  /// Only set when [billingPlanType] is [SK2BillingPlanTypeMessage.monthly].
  final SK2CommitmentInfoMessage? commitmentInfo;
}

class SK2SubscriptionInfoMessage {
  const SK2SubscriptionInfoMessage({
    required this.subscriptionGroupID,
    required this.promotionalOffers,
    required this.subscriptionPeriod,
    this.pricingTerms,
  });

  /// An array of all the promotional offers configured for this subscription.
  final List<SK2SubscriptionOfferMessage> promotionalOffers;

  /// The group identifier for this subscription.
  final String subscriptionGroupID;

  /// The duration that this subscription lasts before auto-renewing.
  final SK2SubscriptionPeriodMessage subscriptionPeriod;

  /// Every billing plan available for this subscription in the current
  /// storefront. Returns `null` below iOS 26.4, where the API does not exist.
  final List<SK2PricingTermsMessage>? pricingTerms;
}

/// A Pigeon message class representing a Product
/// https://developer.apple.com/documentation/storekit/product
class SK2ProductMessage {
  const SK2ProductMessage({
    required this.displayName,
    required this.displayPrice,
    required this.id,
    required this.localizedDescription,
    required this.price,
    required this.priceLocale,
    required this.type,
    this.subscription,
  });

  /// The unique product identifier.
  final String id;

  /// The localized display name of the product, if it exists.
  final String displayName;

  /// The localized description of the product.
  final String localizedDescription;

  /// The localized string representation of the product price, suitable for display.
  final double price;

  /// The localized price of the product as a string.
  final String displayPrice;

  /// The types of in-app purchases.
  final SK2ProductTypeMessage type;

  /// The subscription information for an auto-renewable subscription.
  final SK2SubscriptionInfoMessage? subscription;

  /// The currency and locale information for this product
  final SK2PriceLocaleMessage priceLocale;
}

class SK2PriceLocaleMessage {
  SK2PriceLocaleMessage({required this.currencyCode, required this.currencySymbol});

  final String currencyCode;
  final String currencySymbol;
}

/// A Pigeon message class representing a Signature
/// https://developer.apple.com/documentation/storekit/product/subscriptionoffer/signature
class SK2SubscriptionOfferSignatureMessage {
  SK2SubscriptionOfferSignatureMessage({
    required this.keyID,
    required this.nonce,
    required this.timestamp,
    required this.signature,
  });

  final String keyID;
  final String nonce;
  final int timestamp;
  final String signature;
}

class SK2SubscriptionOfferPurchaseMessage {
  SK2SubscriptionOfferPurchaseMessage({
    required this.promotionalOfferId,
    required this.promotionalOfferSignature,
  });

  final String promotionalOfferId;
  final SK2SubscriptionOfferSignatureMessage promotionalOfferSignature;
}

class SK2ProductPurchaseOptionsMessage {
  SK2ProductPurchaseOptionsMessage({
    this.appAccountToken,
    this.quantity = 1,
    this.promotionalOffer,
    this.winBackOfferId,
    this.introductoryOfferEligibilityCompactJWS,
    this.billingPlanType = SK2BillingPlanTypeMessage.upFront,
  });

  final String? appAccountToken;
  final int? quantity;
  final SK2SubscriptionOfferPurchaseMessage? promotionalOffer;
  final String? winBackOfferId;

  /// A compact JWS, signed by the developer's server, that sets the customer's
  /// eligibility for an introductory offer on this purchase.
  ///
  /// This is passed to StoreKit verbatim; it is never parsed or validated
  /// client-side.
  final String? introductoryOfferEligibilityCompactJWS;

  /// Which billing plan to purchase. Defaults to the up-front plan.
  final SK2BillingPlanTypeMessage billingPlanType;
}

class SK2TransactionMessage {
  SK2TransactionMessage({
    required this.id,
    required this.originalId,
    required this.productId,
    this.purchaseDate,
    this.expirationDate,
    this.purchasedQuantity = 1,
    this.appAccountToken,
    this.error,
    this.receiptData,
    this.jsonRepresentation,
    required this.status,
  });
  final int id;
  final int originalId;
  final String productId;
  final double? purchaseDate;
  final double? expirationDate;
  final int purchasedQuantity;
  final String? appAccountToken;
  final String? receiptData;
  final SK2ErrorMessage? error;
  final String? jsonRepresentation;

  /// The status of this purchase transaction.
  /// Set by native side to communicate the result state to Dart layer.
  final SK2PurchaseStatusMessage status;
}

class SK2ErrorMessage {
  const SK2ErrorMessage({required this.code, required this.domain, required this.userInfo});

  final int code;
  final String domain;
  final Map<String, Object>? userInfo;
}

enum SK2ProductPurchaseResultMessage { success, unverified, userCancelled, pending }

/// The status of a purchase transaction.
/// Used to communicate the result state to Dart layer via purchaseStream.
enum SK2PurchaseStatusMessage {
  /// Purchase completed successfully.
  purchased,

  /// Purchase is pending (e.g., Ask to Buy).
  pending,

  /// Purchase was cancelled by the user.
  cancelled,

  /// Purchase was restored.
  restored,
}

@HostApi()
abstract class InAppPurchase2API {
  // https://developer.apple.com/documentation/storekit/appstore/3822277-canmakepayments
  bool canMakePayments();

  // https://developer.apple.com/documentation/storekit/product/3851116-products
  @async
  List<SK2ProductMessage> products(List<String> identifiers);

  // https://developer.apple.com/documentation/storekit/product/3791971-purchase
  @async
  SK2ProductPurchaseResultMessage purchase(String id, {SK2ProductPurchaseOptionsMessage? options});

  @async
  bool isWinBackOfferEligible(String productId, String offerId);

  @async
  bool isIntroductoryOfferEligible(String productId);

  @async
  List<SK2TransactionMessage> transactions();

  @async
  List<SK2TransactionMessage> unfinishedTransactions();

  @async
  List<SK2TransactionMessage> currentEntitlements();

  @async
  void finish(int id);

  void startListeningToTransactions();

  void stopListeningToTransactions();

  @async
  void restorePurchases();

  @async
  String countryCode();

  @async
  void sync();

  @async
  void presentOfferCodeRedeemSheet();

  @async
  void showManageSubscriptions();
}

@FlutterApi()
abstract class InAppPurchase2CallbackAPI {
  void onTransactionsUpdated(List<SK2TransactionMessage> newTransactions);
}
