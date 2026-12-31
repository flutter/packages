// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sk_payment_transaction_wrappers.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SKPaymentTransactionWrapper _$SKPaymentTransactionWrapperFromJson(Map json) =>
    SKPaymentTransactionWrapper(
      payment: SKPaymentWrapper.fromJson(Map<String, dynamic>.from(json['payment'] as Map)),
      transactionState: const SKTransactionStatusConverter().fromJson(
        (json['transactionState'] as num?)?.toInt(),
      ),
      originalTransaction: json['originalTransaction'] == null
          ? null
          : SKPaymentTransactionWrapper.fromJson(
              Map<String, dynamic>.from(json['originalTransaction'] as Map),
            ),
      transactionTimeStamp: (json['transactionTimeStamp'] as num?)?.toDouble(),
      transactionIdentifier: json['transactionIdentifier'] as String?,
      error: json['error'] == null
          ? null
          : SKError.fromJson(Map<String, dynamic>.from(json['error'] as Map)),
    );

Map<String, dynamic> _$SKPaymentTransactionWrapperToJson(SKPaymentTransactionWrapper instance) =>
    <String, dynamic>{
      'transactionState': const SKTransactionStatusConverter().toJson(instance.transactionState),
      'payment': instance.payment,
      'originalTransaction': instance.originalTransaction,
      'transactionTimeStamp': instance.transactionTimeStamp,
      'transactionIdentifier': instance.transactionIdentifier,
      'error': instance.error,
    };

const _$SKPaymentTransactionStateWrapperEnumMap = {
  SKPaymentTransactionStateWrapper.purchasing: 0,
  SKPaymentTransactionStateWrapper.purchased: 1,
  SKPaymentTransactionStateWrapper.failed: 2,
  SKPaymentTransactionStateWrapper.restored: 3,
  SKPaymentTransactionStateWrapper.deferred: 4,
  SKPaymentTransactionStateWrapper.unspecified: -1,
};
