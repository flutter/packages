// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

import '../../in_app_purchase_android.dart';

/// Google Play specific parameter object for generating a purchase.
class GooglePlayPurchaseParam extends PurchaseParam {
  /// Creates a new [GooglePlayPurchaseParam] object with the given data.
  GooglePlayPurchaseParam({
    required super.productDetails,
    super.applicationUserName,
    this.changeSubscriptionParam,
    this.offerToken,
    this.obfuscatedProfileId,
  });

  /// The 'changeSubscriptionParam' containing information for upgrading or
  /// downgrading an existing subscription.
  final ChangeSubscriptionParam? changeSubscriptionParam;

  /// The token of the offer to buy.
  ///
  /// For one-time products, this is optional. To buy a specific offer, such as
  /// a discount, use the [OneTimePurchaseOfferDetailsWrapper.offerToken] of an
  /// entry in [ProductDetailsWrapper.oneTimePurchaseOfferDetailsList].
  ///
  /// For subscriptions, to get the offer token corresponding to the selected
  /// offer call productDetails.subscriptionOfferDetails?.get(selectedOfferIndex)?.offerToken
  final String? offerToken;

  /// An optional obfuscated profile ID associated with the user's profile.
  ///
  /// This is useful when an app allows multiple profiles under a single account.
  /// Google Play can use this value to detect irregular activity and to associate
  /// the purchase with the profile that initiated it. If specified, consider also
  /// setting [applicationUserName], which maps to the obfuscated account ID.
  final String? obfuscatedProfileId;
}
