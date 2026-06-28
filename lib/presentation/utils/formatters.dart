import '../../data/enums/import_file_status.dart';
import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_direction.dart';
import '../../data/enums/transaction_source.dart';

String formatMoney(int amountCent) {
  final sign = amountCent < 0 ? '-' : '';
  final abs = amountCent.abs();
  final yuan = abs ~/ 100;
  final cent = (abs % 100).toString().padLeft(2, '0');
  return '$sign¥$yuan.$cent';
}

String formatDate(DateTime date) {
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

String formatDateTime(DateTime date) {
  final local = date.toLocal();
  return '${formatDate(local)} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String sourceLabel(TransactionSource source) {
  switch (source) {
    case TransactionSource.wechat:
      return '微信支付';
    case TransactionSource.alipay:
      return '支付宝';
    case TransactionSource.bank:
      return '银行卡';
    case TransactionSource.manual:
      return '手动记录';
    case TransactionSource.other:
      return '其他';
  }
}

String paymentChannelLabel(PaymentChannel channel) {
  switch (channel) {
    case PaymentChannel.wechat:
      return '微信';
    case PaymentChannel.alipay:
      return '支付宝';
    case PaymentChannel.bankCard:
      return '银行卡';
    case PaymentChannel.cash:
      return '现金';
    case PaymentChannel.other:
      return '其他';
  }
}

String directionLabel(TransactionDirection direction) {
  switch (direction) {
    case TransactionDirection.expense:
      return '支出';
    case TransactionDirection.income:
      return '收入';
    case TransactionDirection.transfer:
      return '转账';
  }
}

String importStatusLabel(ImportFileStatus status) {
  switch (status) {
    case ImportFileStatus.pending:
      return '待解析';
    case ImportFileStatus.parsing:
      return '解析中';
    case ImportFileStatus.parsed:
      return '解析成功';
    case ImportFileStatus.failed:
      return '解析失败';
    case ImportFileStatus.partialSuccess:
      return '部分成功';
    case ImportFileStatus.confirmed:
      return '已确认';
  }
}

String platformLabel(String? platform) {
  const labels = {
    'taobao': '淘宝',
    'jd': '京东',
    'meituan': '美团',
    'pinduoduo': '拼多多',
    'eleme': '饿了么',
    'didi': '滴滴',
    'offline': '线下',
    'bank': '银行',
    'other': '其他',
  };
  final value = platform?.trim();
  if (value == null || value.isEmpty) {
    return '其他';
  }
  return labels[value] ?? value;
}
