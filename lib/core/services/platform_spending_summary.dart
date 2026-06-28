class PlatformSpendingSummary {
  const PlatformSpendingSummary({
    required this.platform,
    required this.totalExpenseCent,
    required this.transactionCount,
    required this.percentage,
  });

  final String platform;
  final int totalExpenseCent;
  final int transactionCount;
  final double percentage;
}
