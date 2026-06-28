import '../../data/enums/transaction_source.dart';
import 'parse_result.dart';

abstract class BillParser {
  String get parserName;

  TransactionSource get supportedSource;

  bool canParse(String content);

  ParseResult parse(
    String content, {
    required String taskId,
    required String? importFileId,
  });
}
