import '../parsers/parsed_transaction.dart';

class ImportPreview {
  const ImportPreview({
    required this.success,
    required this.totalRows,
    required this.parsedRows,
    required this.failedRows,
    required this.previewTransactions,
    required this.errors,
    this.errorMessage,
  });

  final bool success;
  final int totalRows;
  final int parsedRows;
  final int failedRows;
  final List<ParsedTransaction> previewTransactions;
  final List<String> errors;
  final String? errorMessage;
}
