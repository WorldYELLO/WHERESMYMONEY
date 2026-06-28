enum TransactionSource {
  wechat('wechat'),
  alipay('alipay'),
  bank('bank'),
  manual('manual'),
  other('other');

  const TransactionSource(this.databaseValue);

  final String databaseValue;

  static TransactionSource fromDatabaseValue(String? value) {
    return TransactionSource.values.firstWhere(
      (source) => source.databaseValue == value,
      orElse: () => TransactionSource.other,
    );
  }
}
