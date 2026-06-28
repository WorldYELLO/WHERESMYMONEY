import 'package:flutter_test/flutter_test.dart';
import 'package:wheres_my_money/core/parsers/alipay_bill_parser.dart';
import 'package:wheres_my_money/data/enums/transaction_direction.dart';

void main() {
  const parser = AlipayBillParser();

  const content = '''
支付宝交易记录明细查询
交易号,商家订单号,交易创建时间,付款时间,最近修改时间,交易来源地,类型,交易对方,商品名称,金额（元）,收/支,交易状态,服务费（元）,成功退款（元）,备注,资金状态
ali001,order001,2026-06-01 10:00:00,2026-06-01 10:01:00,2026-06-01 10:02:00,,即时到账,肯德基,早餐,¥28.00,支出,交易成功,0,0,,
ali002,order002,2026-06-02 20:00:00,2026-06-02 20:00:30,2026-06-02 20:01:00,,消费,淘宝店铺,衣服," 199.90 ",支出,交易成功,0,0,,
ali003,order003,2026-06-03 08:00:00,2026-06-03 08:00:00,2026-06-03 08:00:00,,转账,朋友B,转账给朋友,500.00,支出,交易成功,0,0,,
bad004,order004,2026-06-04 08:00:00,2026-06-04 08:00:00,2026-06-04 08:00:00,,消费,坏数据,错误金额,abc,支出,交易成功,0,0,,
''';

  test('parses expenses transfer amount cents and row errors', () {
    expect(parser.canParse(content), isTrue);

    final result = parser.parse(
      content,
      taskId: 'task_1',
      importFileId: 'file_ali',
    );

    expect(result.success, isTrue);
    expect(result.totalRows, 4);
    expect(result.parsedRows, 3);
    expect(result.failedRows, 1);
    expect(
      result.transactions.where(
        (tx) => tx.direction == TransactionDirection.expense,
      ),
      hasLength(2),
    );
    expect(
      result.transactions.where(
        (tx) => tx.direction == TransactionDirection.transfer,
      ),
      hasLength(1),
    );
    expect(result.transactions[0].amountCent, 2800);
    expect(result.transactions[1].amountCent, 19990);
    expect(result.transactions[2].amountCent, 50000);
    expect(result.transactions[2].transactionFingerprint, isNotEmpty);
  });

  test('parses newer alipay export headers', () {
    const newerExport = '''
------------------------------------------------------------------------------------
导出信息：
姓名：测试用户
------------------------支付宝支付科技有限公司  电子客户回单------------------------
交易时间,交易分类,交易对方,对方账号,商品说明,收/支,金额,收/付款方式,交易状态,交易订单号,商家订单号,备注,
2026-06-01 12:00:00,餐饮美食,淘宝闪购,test@example.com,午餐,支出,32.50,银行卡,交易成功,ali_new_001,merchant_001,,
2026-06-02 08:00:00,交通出行,沈阳地铁,test@example.com,地铁乘车,支出,6.00,银行卡,交易成功,ali_new_002,merchant_002,,
''';

    expect(parser.canParse(newerExport), isTrue);

    final result = parser.parse(
      newerExport,
      taskId: 'task_1',
      importFileId: 'file_ali_new',
    );

    expect(result.success, isTrue);
    expect(result.totalRows, 2);
    expect(result.parsedRows, 2);
    expect(result.failedRows, 0);
    expect(result.transactions.first.amountCent, 3250);
    expect(result.transactions.first.externalTransactionId, 'ali_new_001');
    expect(result.transactions.first.description, '午餐');
  });
}
