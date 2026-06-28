import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_source.dart';
import '../utils/transaction_fingerprint.dart';
import 'bill_parser.dart';
import 'csv_parser_utils.dart';
import 'parse_result.dart';
import 'parsed_transaction.dart';

class WeChatBillParser implements BillParser {
  const WeChatBillParser();

  static const _headerGroups = [
    ['交易时间'],
    ['交易对方'],
    ['金额(元)', '金额（元）'],
    ['收/支', '收支'],
  ];

  @override
  String get parserName => 'wechat_bill_parser';

  @override
  TransactionSource get supportedSource => TransactionSource.wechat;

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
      return ParseResult.formatError('无法识别微信支付账单 CSV 表头。');
    }

    final transactions = <ParsedTransaction>[];
    final errors = <ParseError>[];

    for (final record in table.records) {
      try {
        final transactionTime = parseFlexibleDateTime(
          _requiredValue(record, ['交易时间']),
        );
        final amountCent = parseAmountCent(
          _requiredValue(record, ['金额(元)', '金额（元）']),
        );
        final transactionType = valueFor(record.values, ['交易类型']);
        final merchant = valueFor(record.values, ['交易对方']);
        final product = valueFor(record.values, ['商品']);
        final remark = valueFor(record.values, ['备注']);
        final direction = parseDirectionFromText(
          valueFor(record.values, ['收/支', '收支']),
          typeText: transactionType,
        );
        final description = joinDescription([product, remark]);
        final rawDescription = joinDescription([
          transactionType,
          merchant,
          product,
          remark,
        ]);
        final externalTransactionId = valueFor(record.values, ['交易单号']) ??
            valueFor(record.values, ['商户单号']);
        final platform = detectPlatform(merchant, description);
        final fingerprint = TransactionFingerprint.generate(
          source: TransactionSource.wechat,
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
            source: TransactionSource.wechat,
            paymentChannel: PaymentChannel.wechat,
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
      errorMessage: transactions.isEmpty ? '未解析到有效微信支付交易。' : null,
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
