class CategorySpendingSummary {
  const CategorySpendingSummary({
    required this.categoryId,
    required this.categoryName,
    required this.categoryCode,
    this.icon,
    this.colorHex,
    required this.totalExpenseCent,
    required this.transactionCount,
    required this.percentage,
  });

  final String categoryId;
  final String categoryName;
  final String categoryCode;
  final String? icon;
  final String? colorHex;
  final int totalExpenseCent;
  final int transactionCount;
  final double percentage;
}
