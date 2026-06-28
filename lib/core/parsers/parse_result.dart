import 'parsed_transaction.dart';

class ParseResult {
  const ParseResult({
    required this.success,
    required this.totalRows,
    required this.parsedRows,
    required this.failedRows,
    required this.transactions,
    required this.errors,
    this.errorMessage,
  });

  final bool success;
  final int totalRows;
  final int parsedRows;
  final int failedRows;
  final List<ParsedTransaction> transactions;
  final List<ParseError> errors;
  final String? errorMessage;

  factory ParseResult.formatError(String message) {
    return ParseResult(
      success: false,
      totalRows: 0,
      parsedRows: 0,
      failedRows: 0,
      transactions: const [],
      errors: const [],
      errorMessage: message,
    );
  }
}

class ParseError {
  const ParseError({
    required this.rowNumber,
    required this.message,
    this.rawData,
  });

  final int rowNumber;
  final String message;
  final Map<String, String>? rawData;
}
