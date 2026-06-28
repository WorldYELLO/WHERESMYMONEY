import '../../data/enums/import_file_status.dart';

class ImportResult {
  const ImportResult({
    required this.success,
    required this.importFileId,
    required this.status,
    required this.totalRows,
    required this.parsedRows,
    required this.failedRows,
    required this.insertedRows,
    required this.skippedDuplicateRows,
    required this.warnings,
    required this.errors,
    this.errorMessage,
  });

  final bool success;
  final String importFileId;
  final ImportFileStatus status;
  final int totalRows;
  final int parsedRows;
  final int failedRows;
  final int insertedRows;
  final int skippedDuplicateRows;
  final List<String> warnings;
  final List<String> errors;
  final String? errorMessage;
}
