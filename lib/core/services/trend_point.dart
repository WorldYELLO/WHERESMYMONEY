class TrendPoint {
  const TrendPoint({
    this.date,
    this.month,
    required this.expenseCent,
    required this.transactionCount,
  });

  final String? date;
  final String? month;
  final int expenseCent;
  final int transactionCount;
}
