class DuplicateDetectionResult {
  const DuplicateDetectionResult({
    required this.success,
    required this.taskId,
    required this.scannedTransactions,
    required this.createdGroups,
    required this.createdItems,
    required this.markedTransactions,
    required this.warnings,
    required this.errors,
    this.errorMessage,
  });

  final bool success;
  final String taskId;
  final int scannedTransactions;
  final int createdGroups;
  final int createdItems;
  final int markedTransactions;
  final List<String> warnings;
  final List<String> errors;
  final String? errorMessage;
}
