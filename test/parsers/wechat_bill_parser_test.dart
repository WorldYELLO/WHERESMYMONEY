import 'package:flutter_test/flutter_test.dart';
import 'package:wheres_my_money/core/classification/category_classifier.dart';
import 'package:wheres_my_money/core/parsers/wechat_bill_parser.dart';
import 'package:wheres_my_money/data/enums/transaction_direction.dart';

void main() {
  const parser = WeChatBillParser();

  const content = '''
微信支付账单明细
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-06-01 12:00:00,商户消费,美团外卖,午餐套餐,支出,¥35.50,零钱,支付成功,wx001,,午饭
2026-06-02 18:30:00,商户消费,京东商城,耳机,支出,"￥1,234.00",零钱,支付成功,wx002,,数码
2026-06-03 09:00:00,转账收款,朋友A,转账,收入," 2,000.00 ",零钱,支付成功,wx003,,还款
2026-06-04 09:00:00,商户消费,坏数据,测试,支出,not-a-number,零钱,支付成功,wx004,,
''';

  test('parses expenses income amount cents errors and stable fingerprint', () {
    expect(parser.canParse(content), isTrue);

    final result = parser.parse(
      content,
      taskId: 'task_1',
      importFileId: 'file_1',
    );
    final transactions = result.transactions;

    expect(result.success, isTrue);
    expect(result.totalRows, 4);
    expect(result.parsedRows, 3);
    expect(result.failedRows, 1);
    expect(result.errors, hasLength(1));
    expect(
      transactions.where((tx) => tx.direction == TransactionDirection.expense),
      hasLength(2),
    );
    expect(
      transactions.where((tx) => tx.direction == TransactionDirection.income),
      hasLength(1),
    );
    expect(transactions[0].amountCent, 3550);
    expect(transactions[1].amountCent, 123400);
    expect(transactions[2].amountCent, 200000);
    expect(transactions[0].transactionFingerprint, isNotEmpty);
    expect(transactions[0].toTransactionModel(id: 'tx_1').categoryId, 'cat_food');

    final secondResult = parser.parse(
      content,
      taskId: 'task_1',
      importFileId: 'file_1',
    );
    expect(
      secondResult.transactions.first.transactionFingerprint,
      transactions.first.transactionFingerprint,
    );
  });

  test('classifies food shopping and transport keywords', () {
    expect(
      CategoryClassifier.classifyText('美团外卖 午餐').categoryId,
      'cat_food',
    );
    expect(
      CategoryClassifier.classifyText('滴滴 打车').categoryId,
      'cat_transport',
    );
    expect(
      CategoryClassifier.classifyText('京东 商城').categoryId,
      'cat_shopping',
    );
  });
}
