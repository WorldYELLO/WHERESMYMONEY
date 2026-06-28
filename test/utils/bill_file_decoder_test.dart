import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wheres_my_money/core/parsers/alipay_bill_parser.dart';
import 'package:wheres_my_money/core/utils/bill_file_decoder.dart';

void main() {
  test('decodes utf8 csv bytes', () {
    final content = '交易时间,金额\n2026-06-01 10:00:00,12.34';

    expect(
      BillFileDecoder.decodeCsvBytes(content.codeUnits),
      content,
    );
  });

  test('decodes gbk alipay csv bytes for mobile import', () {
    const content = '''
交易时间,交易分类,交易对方,对方账号,商品说明,收/支,金额,收/付款方式,交易状态,交易订单号,商家订单号,备注,
2026-06-01 12:00:00,餐饮美食,淘宝闪购,test@example.com,午餐,支出,32.50,银行卡,交易成功,ali_new_001,merchant_001,,
''';
    final bytes = gbk.encode(content);

    final decoded = BillFileDecoder.decodeCsvBytes(bytes);
    final parser = const AlipayBillParser();

    expect(decoded, contains('交易时间'));
    expect(parser.canParse(decoded), isTrue);
  });
}
