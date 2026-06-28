import '../../data/enums/transaction_source.dart';
import '../classification/category_classifier.dart';
import '../utils/transaction_fingerprint.dart';
import 'bill_parser.dart';
import 'csv_parser_utils.dart';
import 'parse_result.dart';
import 'parsed_transaction.dart';

class GenericCsvBillParser implements BillParser {
  const GenericCsvBillParser();

  static const _headerGroups = [
    ['transaction_time', '交易时间'],
    ['amount', '金额'],
    ['direction', '收支类型', '收/支', '收支'],
  ];

  @override
  String get parserName => 'generic_csv_bill_parser';

  @override
  TransactionSource get supportedSource => TransactionSource.bank;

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
      return ParseResult.formatError('无法识别通用 CSV 表头。');
    }

    final transactions = <ParsedTransaction>[];
    final errors = <ParseError>[];

    for (final record in table.records) {
      try {
        final transactionTime = parseFlexibleDateTime(
          _requiredValue(record, ['transaction_time', '交易时间']),
        );
        final amountText = _requiredValue(record, ['amount', '金额']);
        final amountCent = parseAmountCent(amountText);
        final direction = parseDirectionFromText(
          _requiredValue(record, ['direction', '收支类型', '收/支', '收支']),
        );
        final merchant = valueFor(record.values, ['merchant', '商户']);
        final paymentChannel = parsePaymentChannel(
          valueFor(record.values, ['payment_channel', '支付渠道']),
        );
        final platformFromFile = valueFor(record.values, ['platform', '消费平台']);
        final description = valueFor(record.values, ['description', '备注']);
        final externalTransactionId = valueFor(
          record.values,
          ['external_transaction_id', '交易号'],
        );
        final rawDescription = joinDescription([merchant, description]);
        final platform = platformFromFile?.trim().isNotEmpty == true
            ? platformFromFile!.trim()
            : detectPlatform(merchant, description);
        final categoryLabel = valueFor(record.values, ['category', '分类']);
        final categoryId = CategoryClassifier.categoryIdForLabel(categoryLabel);
        final fingerprint = TransactionFingerprint.generate(
          source: TransactionSource.bank,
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
            source: TransactionSource.bank,
            paymentChannel: paymentChannel,
            direction: direction,
            amountCent: amountCent,
            currency: 'CNY',
            transactionTime: transactionTime,
            merchant: merchant,
            platform: platform,
            description: description,
            rawDescription: rawDescription.isEmpty ? null : rawDescription,
            externalTransactionId: externalTransactionId,
            transactionFingerprint: fingerprint,
            rawDataJson: record.toJson(),
            categoryId: categoryId,
            categoryRule: categoryId == null ? null : 'generic_csv.category',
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
      errorMessage: transactions.isEmpty ? '未解析到有效通用 CSV 交易。' : null,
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
