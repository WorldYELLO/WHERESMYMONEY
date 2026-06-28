enum PaymentChannel {
  wechat('wechat'),
  alipay('alipay'),
  bankCard('bank_card'),
  cash('cash'),
  other('other');

  const PaymentChannel(this.databaseValue);

  final String databaseValue;

  static PaymentChannel fromDatabaseValue(String? value) {
    return PaymentChannel.values.firstWhere(
      (channel) => channel.databaseValue == value,
      orElse: () => PaymentChannel.other,
    );
  }
}
