import '../../data/enums/category_source.dart';
import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_direction.dart';
import '../../data/enums/transaction_source.dart';
import '../../data/models/transaction_model.dart';
import '../classification/category_classifier.dart';

class ParsedTransaction {
  const ParsedTransaction({
    required this.taskId,
    required this.importFileId,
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
    required this.transactionFingerprint,
    required this.rawDataJson,
    this.categoryId,
    this.categoryRule,
  });

  final String taskId;
  final String? importFileId;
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
  final String transactionFingerprint;
  final String rawDataJson;
  final String? categoryId;
  final String? categoryRule;

  TransactionModel toTransactionModel({
    required String id,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final classification = categoryId == null
        ? CategoryClassifier.classify(
            merchant: merchant,
            description: description,
            rawDescription: rawDescription,
            platform: platform,
          )
        : null;
    final now = DateTime.now().toUtc();

    return TransactionModel(
      id: id,
      taskId: taskId,
      importFileId: importFileId,
      categoryId: categoryId ?? classification!.categoryId,
      source: source,
      paymentChannel: paymentChannel,
      direction: direction,
      amountCent: amountCent,
      currency: currency,
      transactionTime: transactionTime,
      merchant: merchant,
      platform: platform,
      description: description,
      rawDescription: rawDescription,
      externalTransactionId: externalTransactionId,
      transactionFingerprint: transactionFingerprint,
      categorySource: categoryId == null ? CategorySource.auto : CategorySource.imported,
      categoryRule: categoryRule ?? classification?.categoryRule,
      isDuplicateSuspected: false,
      rawDataJson: rawDataJson,
      createdAt: createdAt ?? now,
      updatedAt: updatedAt ?? createdAt ?? now,
    );
  }
}
