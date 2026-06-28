import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_source.dart';
import '../utils/transaction_fingerprint.dart';
import 'bill_parser.dart';
import 'csv_parser_utils.dart';
import 'parse_result.dart';
import 'parsed_transaction.dart';

class AlipayBillParser implements BillParser {
  const AlipayBillParser();

  static const _headerGroups = [
    ['交易号', '交易订单号'],
    ['交易创建时间', '付款时间', '交易时间'],
    ['金额(元)', '金额（元）', '金额'],
    ['收/支', '收支'],
  ];

  @override
  String get parserName => 'alipay_bill_parser';

  @override
  TransactionSource get supportedSource => TransactionSource.alipay;

  @override
  bool canParse(String content) {
    return parseCsvTableByHeaderAliases(
          content,
          headerAliasGroups: _headerGroups,
        ) !=
        null;
  }

  @override
  ParseResult parse(
    String content, {
    required String taskId,
    required String? importFileId,
  }) {
    final table = parseCsvTableByHeaderAliases(
      content,
      headerAliasGroups: _headerGroups,
    );
    if (table == null) {
      return ParseResult.formatError('无法识别支付宝账单 CSV 表头。');
    }

    final transactions = <ParsedTransaction>[];
    final errors = <ParseError>[];

    for (final record in table.records) {
      try {
        final timeText = valueFor(record.values, ['付款时间']) ??
            valueFor(record.values, ['交易创建时间']) ??
            valueFor(record.values, ['交易时间']);
        if (timeText == null || timeText.isEmpty) {
          throw const FormatException(
            'Missing required field: 付款时间/交易创建时间/交易时间',
          );
        }

        final transactionTime = parseFlexibleDateTime(timeText);
        final amountCent = parseAmountCent(
          _requiredValue(record, ['金额(元)', '金额（元）', '金额']),
        );
        final type = valueFor(record.values, ['类型', '交易分类']);
        final merchant = valueFor(record.values, ['交易对方']);
        final product = valueFor(record.values, ['商品名称', '商品说明']);
        final remark = valueFor(record.values, ['备注']);
        final direction = parseDirectionFromText(
          valueFor(record.values, ['收/支', '收支']),
          typeText: type,
          preferTransferKeywords: true,
        );
        final description = joinDescription([product, remark]);
        final rawDescription =
            joinDescription([type, merchant, product, remark]);
        final externalTransactionId = valueFor(record.values, ['交易号']) ??
            valueFor(record.values, ['交易订单号']) ??
            valueFor(record.values, ['商家订单号']);
        final platform = detectPlatform(merchant, description);
        final fingerprint = TransactionFingerprint.generate(
          source: TransactionSource.alipay,
          transactionTime: transactionTime,
          amountCent: amountCent,
          merchant: merchant,
          rawDescription: rawDescription,
          externalTransactionId: externalTransactionId,
        );

        transactions.add(
          ParsedTransaction(
            taskId: taskId,
            importFileId: importFileId,
            source: TransactionSource.alipay,
            paymentChannel: PaymentChannel.alipay,
            direction: direction,
            amountCent: amountCent,
            currency: 'CNY',
            transactionTime: transactionTime,
            merchant: merchant,
            platform: platform,
            description: description.isEmpty ? null : description,
            rawDescription: rawDescription.isEmpty ? null : rawDescription,
            externalTransactionId: externalTransactionId,
            transactionFingerprint: fingerprint,
            rawDataJson: record.toJson(),
          ),
        );
      } catch (error) {
        errors.add(
          ParseError(
            rowNumber: record.rowNumber,
            message: error.toString(),
            rawData: record.values,
          ),
        );
      }
    }

    return ParseResult(
      success: transactions.isNotEmpty,
      totalRows: table.records.length,
      parsedRows: transactions.length,
      failedRows: errors.length,
      transactions: transactions,
      errors: errors,
      errorMessage: transactions.isEmpty ? '未解析到有效支付宝交易。' : null,
    );
  }

  String _requiredValue(CsvRecord record, List<String> aliases) {
    final value = valueFor(record.values, aliases);
    if (value == null || value.isEmpty) {
      throw FormatException('Missing required field: ${aliases.first}');
    }
    return value;
  }
}
