enum TransactionDirection {
  expense('expense'),
  income('income'),
  transfer('transfer');

  const TransactionDirection(this.databaseValue);

  final String databaseValue;

  static TransactionDirection fromDatabaseValue(String? value) {
    return TransactionDirection.values.firstWhere(
      (direction) => direction.databaseValue == value,
      orElse: () => TransactionDirection.expense,
    );
  }
}
