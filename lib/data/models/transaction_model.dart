import '../enums/category_source.dart';
import '../enums/payment_channel.dart';
import '../enums/transaction_direction.dart';
import '../enums/transaction_source.dart';
import 'model_map_utils.dart';

class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.taskId,
    this.importFileId,
    required this.categoryId,
    required this.source,
    required this.paymentChannel,
    required this.direction,
    required this.amountCent,
    required this.currency,
    required this.transactionTime,
    this.merchant,
    this.platform,
    this.description,
    this.rawDescription,
    this.externalTransactionId,
    this.transactionFingerprint,
    required this.categorySource,
    this.categoryRule,
    required this.isDuplicateSuspected,
    this.rawDataJson,
    this.note,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String taskId;
  final String? importFileId;
  final String categoryId;
  final TransactionSource source;
  final PaymentChannel paymentChannel;
  final TransactionDirection direction;
  final int amountCent;
  final String currency;
  final DateTime transactionTime;
  final String? merchant;
  final String? platform;
  final String? description;
  final String? rawDescription;
  final String? externalTransactionId;
  final String? transactionFingerprint;
  final CategorySource categorySource;
  final String? categoryRule;
  final bool isDuplicateSuspected;
  final String? rawDataJson;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  factory TransactionModel.fromMap(Map<String, Object?> map) {
    return TransactionModel(
      id: map['id'] as String,
      taskId: map['task_id'] as String,
      importFileId: map['import_file_id'] as String?,
      categoryId: map['category_id'] as String,
      source: TransactionSource.fromDatabaseValue(map['source'] as String?),
      paymentChannel:
          PaymentChannel.fromDatabaseValue(map['payment_channel'] as String?),
      direction:
          TransactionDirection.fromDatabaseValue(map['direction'] as String?),
      amountCent: map['amount_cent'] as int,
      currency: map['currency'] as String,
      transactionTime: dateTimeFromDb(map['transaction_time']),
      merchant: map['merchant'] as String?,
      platform: map['platform'] as String?,
      description: map['description'] as String?,
      rawDescription: map['raw_description'] as String?,
      externalTransactionId: map['external_transaction_id'] as String?,
      transactionFingerprint: map['transaction_fingerprint'] as String?,
      categorySource:
          CategorySource.fromDatabaseValue(map['category_source'] as String?),
      categoryRule: map['category_rule'] as String?,
      isDuplicateSuspected: boolFromDb(map['is_duplicate_suspected']),
      rawDataJson: map['raw_data_json'] as String?,
      note: map['note'] as String?,
      createdAt: dateTimeFromDb(map['created_at']),
      updatedAt: dateTimeFromDb(map['updated_at']),
      deletedAt: nullableDateTimeFromDb(map['deleted_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'task_id': taskId,
      'import_file_id': importFileId,
      'category_id': categoryId,
      'source': source.databaseValue,
      'payment_channel': paymentChannel.databaseValue,
      'direction': direction.databaseValue,
      'amount_cent': amountCent,
      'currency': currency,
      'transaction_time': dateTimeToDb(transactionTime),
      'merchant': merchant,
      'platform': platform,
      'description': description,
      'raw_description': rawDescription,
      'external_transaction_id': externalTransactionId,
      'transaction_fingerprint': transactionFingerprint,
      'category_source': categorySource.databaseValue,
      'category_rule': categoryRule,
      'is_duplicate_suspected': boolToDb(isDuplicateSuspected),
      'raw_data_json': rawDataJson,
      'note': note,
      'created_at': dateTimeToDb(createdAt),
      'updated_at': dateTimeToDb(updatedAt),
      'deleted_at': nullableDateTimeToDb(deletedAt),
    };
  }

  TransactionModel copyWith({
    String? id,
    String? taskId,
    Object? importFileId = unsetValue,
    String? categoryId,
    TransactionSource? source,
    PaymentChannel? paymentChannel,
    TransactionDirection? direction,
    int? amountCent,
    String? currency,
    DateTime? transactionTime,
    Object? merchant = unsetValue,
    Object? platform = unsetValue,
    Object? description = unsetValue,
    Object? rawDescription = unsetValue,
    Object? externalTransactionId = unsetValue,
    Object? transactionFingerprint = unsetValue,
    CategorySource? categorySource,
    Object? categoryRule = unsetValue,
    bool? isDuplicateSuspected,
    Object? rawDataJson = unsetValue,
    Object? note = unsetValue,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = unsetValue,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      importFileId: identical(importFileId, unsetValue)
          ? this.importFileId
          : importFileId as String?,
      categoryId: categoryId ?? this.categoryId,
      source: source ?? this.source,
      paymentChannel: paymentChannel ?? this.paymentChannel,
      direction: direction ?? this.direction,
      amountCent: amountCent ?? this.amountCent,
      currency: currency ?? this.currency,
      transactionTime: transactionTime ?? this.transactionTime,
      merchant: identical(merchant, unsetValue) ? this.merchant : merchant as String?,
      platform: identical(platform, unsetValue) ? this.platform : platform as String?,
      description: identical(description, unsetValue)
          ? this.description
          : description as String?,
      rawDescription: identical(rawDescription, unsetValue)
          ? this.rawDescription
          : rawDescription as String?,
      externalTransactionId: identical(externalTransactionId, unsetValue)
          ? this.externalTransactionId
          : externalTransactionId as String?,
      transactionFingerprint: identical(transactionFingerprint, unsetValue)
          ? this.transactionFingerprint
          : transactionFingerprint as String?,
      categorySource: categorySource ?? this.categorySource,
      categoryRule: identical(categoryRule, unsetValue)
          ? this.categoryRule
          : categoryRule as String?,
      isDuplicateSuspected:
          isDuplicateSuspected ?? this.isDuplicateSuspected,
      rawDataJson: identical(rawDataJson, unsetValue)
          ? this.rawDataJson
          : rawDataJson as String?,
      note: identical(note, unsetValue) ? this.note : note as String?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, unsetValue)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}
