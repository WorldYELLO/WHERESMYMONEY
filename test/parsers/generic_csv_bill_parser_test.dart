import 'package:flutter_test/flutter_test.dart';
import 'package:wheres_my_money/core/parsers/bill_parser_factory.dart';
import 'package:wheres_my_money/core/parsers/generic_csv_bill_parser.dart';
import 'package:wheres_my_money/data/enums/payment_channel.dart';
import 'package:wheres_my_money/data/enums/transaction_direction.dart';
import 'package:wheres_my_money/data/enums/transaction_source.dart';

void main() {
  const parser = GenericCsvBillParser();

  const content = '''
transaction_time,amount,direction,merchant,payment_channel,platform,category,description,external_transaction_id
2026-06-01 11:00:00,12.34,expense,便利店,cash,offline,餐饮,早餐,g001
2026-06-02 12:00:00,"￥8,000.00",income,公司,bank_card,bank,,工资,g002
2026-06-03 18:00:00,66.66,expense,滴滴,wechat,didi,交通,打车,g003
2026-06-04 18:00:00,abc,expense,坏数据,wechat,other,其他,错误,g004
''';

  const chineseContent = '''
交易时间,金额,收支类型,商户,支付渠道,消费平台,分类,备注,交易号
2026/06/05 10:00:00,￥99.99,支出,京东,支付宝,jd,购物,键盘,g005
''';

  test('parses generic csv with category field and row errors', () {
    expect(parser.canParse(content), isTrue);

    final result = parser.parse(
      content,
      taskId: 'task_1',
      importFileId: 'file_generic',
    );

    expect(result.success, isTrue);
    expect(result.totalRows, 4);
    expect(result.parsedRows, 3);
    expect(result.failedRows, 1);
    expect(result.transactions[0].amountCent, 1234);
    expect(result.transactions[1].amountCent, 800000);
    expect(result.transactions[0].direction, TransactionDirection.expense);
    expect(result.transactions[1].direction, TransactionDirection.income);
    expect(result.transactions[0].paymentChannel, PaymentChannel.cash);
    expect(result.transactions[2].paymentChannel, PaymentChannel.wechat);
    expect(result.transactions[0].categoryId, 'cat_food');
    expect(result.transactions[2].categoryId, 'cat_transport');
    expect(result.transactions[0].transactionFingerprint, isNotEmpty);

    final model = result.transactions[0].toTransactionModel(id: 'tx_generic_1');
    expect(model.taskId, 'task_1');
    expect(model.importFileId, 'file_generic');
    expect(model.categoryId, 'cat_food');
  });

  test('parses chinese generic headers', () {
    final result = parser.parse(
      chineseContent,
      taskId: 'task_1',
      importFileId: 'file_generic_cn',
    );

    expect(result.success, isTrue);
    expect(result.parsedRows, 1);
    expect(result.transactions.first.amountCent, 9999);
    expect(result.transactions.first.categoryId, 'cat_shopping');
    expect(result.transactions.first.paymentChannel, PaymentChannel.alipay);
  });

  test('factory detects generic parser and source lookup works', () {
    final factory = BillParserFactory();

    expect(factory.detect(content), isA<GenericCsvBillParser>());
    expect(factory.bySource(TransactionSource.bank), isA<GenericCsvBillParser>());
  });
}
