import '../../data/enums/payment_channel.dart';

class ChannelSpendingSummary {
  const ChannelSpendingSummary({
    required this.paymentChannel,
    required this.totalExpenseCent,
    required this.transactionCount,
    required this.percentage,
  });

  final PaymentChannel paymentChannel;
  final int totalExpenseCent;
  final int transactionCount;
  final double percentage;
}
