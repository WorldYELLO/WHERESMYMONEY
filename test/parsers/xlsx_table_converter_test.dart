import 'package:excel/excel.dart' as xls;
import 'package:flutter_test/flutter_test.dart';
import 'package:wheres_my_money/core/parsers/wechat_bill_parser.dart';
import 'package:wheres_my_money/core/parsers/xlsx_table_converter.dart';

void main() {
  test('converts xlsx first non-empty sheet to csv content', () {
    final bytes = _buildXlsxBytes([
      ['交易时间', '交易对方', '商品', '收/支', '金额(元)', '交易单号'],
      ['2026-06-01 08:30:00', '奶茶店', '奶茶', '支出', '18.00', 'wx_1'],
      ['2026-06-01 09:00:00', '朋友', '转账收款', '收入', '100.00', 'wx_2'],
    ]);

    final csvContent = xlsxBytesToCsvContent(bytes);

    expect(csvContent, contains('交易时间,交易对方,商品,收/支,金额(元),交易单号'));
    expect(csvContent, contains('奶茶店'));

    final parser = const WeChatBillParser();
    final result = parser.parse(
      csvContent,
      taskId: 'task_1',
      importFileId: 'import_1',
    );

    expect(result.success, isTrue);
    expect(result.parsedRows, 2);
    expect(result.transactions.first.amountCent, 1800);
  });
}

List<int> _buildXlsxBytes(List<List<String>> rows) {
  final workbook = xls.Excel.createExcel();
  final sheet = workbook['Sheet1'];

  for (final row in rows) {
    sheet.appendRow(
      row.map((value) => xls.TextCellValue(value)).toList(growable: false),
    );
  }

  final bytes = workbook.encode();
  if (bytes == null) {
    throw StateError('Failed to encode test workbook.');
  }
  return bytes;
}
