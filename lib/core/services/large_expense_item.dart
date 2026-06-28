import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_source.dart';

class LargeExpenseItem {
  const LargeExpenseItem({
    required this.transactionId,
    required this.transactionTime,
    required this.amountCent,
    this.merchant,
    this.description,
    this.categoryName,
    required this.source,
    required this.paymentChannel,
  });

  final String transactionId;
  final DateTime transactionTime;
  final int amountCent;
  final String? merchant;
  final String? description;
  final String? categoryName;
  final TransactionSource source;
  final PaymentChannel paymentChannel;
}
