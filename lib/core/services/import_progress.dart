enum ImportProgressPhase {
  pending,
  parsing,
  writing,
  completed,
  failed,
}

class ImportProgress {
  const ImportProgress({
    required this.phase,
    this.importFileId,
    this.message,
    this.totalRows = 0,
    this.processedRows = 0,
  });

  final ImportProgressPhase phase;
  final String? importFileId;
  final String? message;
  final int totalRows;
  final int processedRows;
}
