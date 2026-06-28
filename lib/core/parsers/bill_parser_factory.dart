import '../../data/enums/transaction_source.dart';
import 'alipay_bill_parser.dart';
import 'bill_parser.dart';
import 'generic_csv_bill_parser.dart';
import 'wechat_bill_parser.dart';

class BillParserFactory {
  BillParserFactory({
    List<BillParser>? parsers,
  }) : _parsers = parsers ??
            const [
              WeChatBillParser(),
              AlipayBillParser(),
              GenericCsvBillParser(),
            ];

  final List<BillParser> _parsers;

  BillParser? bySource(TransactionSource source) {
    for (final parser in _parsers) {
      if (parser.supportedSource == source) {
        return parser;
      }
    }

    if (source == TransactionSource.other || source == TransactionSource.bank) {
      return const GenericCsvBillParser();
    }

    return null;
  }

  BillParser? detect(String content) {
    for (final parser in _parsers) {
      if (parser.canParse(content)) {
        return parser;
      }
    }

    return null;
  }
}
