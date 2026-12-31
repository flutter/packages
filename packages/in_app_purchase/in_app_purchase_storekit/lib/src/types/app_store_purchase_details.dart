// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

import '../../in_app_purchase_storekit.dart';
import '../../store_kit_wrappers.dart';
import '../store_kit_2_wrappers/sk2_transaction_wrapper.dart';
import '../store_kit_wrappers/sk_payment_transaction_wrappers.dart'
    show SKTransactionStatusConverter;

/// The class represents the information of a purchase made with the Apple
/// AppStore.
class AppStorePurchaseDetails extends PurchaseDetails {
  /// Creates a new AppStore specific purchase details object with the provided
  /// details.
  AppStorePurchaseDetails({
    super.purchaseID,
    required super.productID,
    required super.verificationData,
    required super.transactionDate,
    required this.skPaymentTransaction,
    required PurchaseStatus status,
  }) : super(status: status) {
    this.status = status;
  }

  /// Generate a [AppStorePurchaseDetails] object based on an iOS
  /// [SKPaymentTransactionWrapper] object.
  factory AppStorePurchaseDetails.fromSKTransaction(
    SKPaymentTransactionWrapper transaction,
    String base64EncodedReceipt,
  ) {
    final purchaseDetails = AppStorePurchaseDetails(
      productID: transaction.payment.productIdentifier,
      purchaseID: transaction.transactionIdentifier,
      skPaymentTransaction: transaction,
      status: const SKTransactionStatusConverter().toPurchaseStatus(
        transaction.transactionState,
        transaction.error,
      ),
      transactionDate: transaction.transactionTimeStamp != null
          ? (transaction.transactionTimeStamp! * 1000).toInt().toString()
          : null,
      verificationData: PurchaseVerificationData(
        localVerificationData: base64EncodedReceipt,
        serverVerificationData: base64EncodedReceipt,
        source: kIAPSource,
      ),
    );

    if (purchaseDetails.status == PurchaseStatus.error ||
        purchaseDetails.status == PurchaseStatus.canceled) {
      purchaseDetails.error = IAPError(
        source: kIAPSource,
        code: kPurchaseErrorCode,
        message: transaction.error?.domain ?? '',
        details: transaction.error?.userInfo,
      );
    }

    return purchaseDetails;
  }

  /// Points back to the [SKPaymentTransactionWrapper] which was used to
  /// generate this [AppStorePurchaseDetails] object.
  final SKPaymentTransactionWrapper skPaymentTransaction;

  late PurchaseStatus _status;

  /// The status that this [PurchaseDetails] is currently on.
  @override
  PurchaseStatus get status => _status;
  @override
  set status(PurchaseStatus status) {
    _pendingCompletePurchase = status != PurchaseStatus.pending;
    _status = status;
  }

  bool _pendingCompletePurchase = false;
  @override
  bool get pendingCompletePurchase => _pendingCompletePurchase;
}

/// The class represents the information of a purchase made with the Apple
/// AppStore, when using Storekit2
class SK2PurchaseDetails extends PurchaseDetails {
  /// Creates new instance of [SK2PurchaseDetails]
  SK2PurchaseDetails({
    required super.productID,
    required super.purchaseID,
    required super.verificationData,
    required super.transactionDate,
    required super.status,
    this.appAccountToken,
    this.expirationDate,
    this.sk2Transaction,
  });

  /// A UUID that associates the transaction with a user on your own service.
  /// This is the value set when making the purchase via appAccountToken option.
  final String? appAccountToken;

  /// The date the subscription expires or renews, in milliseconds since epoch.
  ///
  /// Null if the purchased product is not a subscription.
  final String? expirationDate;

  /// Points back to the [SK2Transaction] which was used to generate this
  /// [SK2PurchaseDetails] object.
  ///
  /// Null if the purchase has not produced a transaction (for example, when
  /// [status] is [PurchaseStatus.pending] or [PurchaseStatus.canceled]).
  final SK2Transaction? sk2Transaction;

  @override
  bool get pendingCompletePurchase => status == PurchaseStatus.purchased;
}
